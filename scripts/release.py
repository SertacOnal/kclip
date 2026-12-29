#!/usr/bin/env python3
"""Prepare a resumable signed/notarized package. No GitHub/tap publication."""
import fcntl
import json
import os
from pathlib import Path
import platform
import re
import subprocess
import sys
import textwrap
from publish import ROOT, digest as file_digest, require_clean, run, save, version_tuple


def prepare():
    os.chdir(ROOT)
    config_path = ROOT / '.signing.local.json'
    config = json.loads(config_path.read_text()) if config_path.exists() else {}
    for name, key in [('KCLIP_SIGN_IDENTITY', 'identity'), ('KCLIP_TEAM_ID', 'team_id'), ('KCLIP_NOTARY_PROFILE', 'notary_profile')]:
        if name not in os.environ and key in config: os.environ[name] = config[key]
    for name in ['KCLIP_SIGN_IDENTITY', 'KCLIP_TEAM_ID', 'KCLIP_VERSION', 'KCLIP_BUILD', 'KCLIP_NOTARY_PROFILE']:
        if not os.environ.get(name): raise ValueError('Missing ' + name)
    version = os.environ['KCLIP_VERSION']
    version_tuple(version)
    if not re.fullmatch(r'[1-9][0-9]{0,3}', os.environ['KCLIP_BUILD']):
        raise ValueError('Build must be 1..9999')
    identity = os.environ['KCLIP_SIGN_IDENTITY']
    team = os.environ['KCLIP_TEAM_ID']
    profile = os.environ['KCLIP_NOTARY_PROFILE']
    if not (identity.startswith('Developer ID Application: ') or re.fullmatch(r'[A-Fa-f0-9]{40}', identity)):
        raise ValueError('Public release requires Developer ID Application')
    if not re.fullmatch(r'[A-Z0-9]{10}', team): raise ValueError('Invalid Apple Team ID')
    if platform.machine() != 'arm64': raise ValueError('Initial release supports Apple Silicon only')
    require_clean(ROOT)
    commit = run('git', 'rev-parse', 'HEAD', capture=True)
    provenance = {'version': version, 'build': int(os.environ['KCLIP_BUILD']), 'commit': commit, 'team': team}
    staging = ROOT / 'work/notarization' / version
    staging.mkdir(parents=True, exist_ok=True)
    with (ROOT / 'work/release.lock').open('w') as lock:
        fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
        package(version, profile, provenance, staging)


def package(version, profile, provenance, staging):
    output = ROOT / 'dist/releases' / version
    archive = output / f'kclip-{version}-arm64.zip'
    manifest_path = output / 'manifest.json'
    if archive.exists():
        if not manifest_path.exists(): raise ValueError('Existing archive has no provenance manifest; refusing reuse')
        manifest = json.loads(manifest_path.read_text())
        if any(manifest.get(k) != v for k, v in provenance.items()) or manifest['sha256'] != file_digest(archive):
            raise ValueError('Existing artifact does not match source/build/checksum')
        for name in ('SHA256SUMS', 'kclip.rb', 'appcast.xml'):
            if manifest.get('files', {}).get(name) != file_digest(output / name):
                raise ValueError('Package metadata changed: ' + name)
        print('Reusing verified package:', archive, flush=True)
        return
    state_path = staging / 'state.json'
    state = json.loads(state_path.read_text()) if state_path.exists() else dict(provenance)
    if any(state.get(k) != v for k, v in provenance.items()):
        raise ValueError('Notarization resume requires unchanged source/build/team')
    app = staging / 'kclip.app'
    submission = staging / f'kclip-{version}-{provenance["commit"][:12]}.zip'
    if not state.get('built'):
        run('./scripts/build.sh', env=dict(os.environ, KCLIP_RELEASE='1'))
        require_clean(ROOT)
        if run('git', 'rev-parse', 'HEAD', capture=True) != provenance['commit']:
            raise ValueError('Source changed during build')
        if app.exists():
            import shutil
            shutil.rmtree(app)  # Own incomplete staging bundle only; never the installed app.
        run('ditto', ROOT / 'dist/kclip.app', app)
        run('ditto', '-c', '-k', '--sequesterRsrc', '--keepParent', app, submission)
        state.update(built=True, submission_sha256=file_digest(submission))
        save(state_path, state)
    if file_digest(submission) != state['submission_sha256']:
        raise ValueError('Submitted package changed')
    run(sys.executable, 'scripts/check-release-signature.py', app, provenance['team'])
    if not state.get('submission_id'):
        if state.get('submitting'):
            raise ValueError('Submission response was interrupted. Inspect notarytool history; do not resubmit blindly. Recover the matching submission ID into this version\'s state.json.')
        state['submitting'] = True
        save(state_path, state)
        result = json.loads(run('xcrun', 'notarytool', 'submit', submission,
                                '--keychain-profile', profile, '--output-format', 'json', capture=True))
        state['submission_id'] = result['id']
        save(state_path, state)
    submission_id = state['submission_id']
    print('Notarization submission:', submission_id, '(rerun the same command to resume)', flush=True)
    receipt = json.loads(run('xcrun', 'notarytool', 'info', submission_id,
                            '--keychain-profile', profile, '--output-format', 'json', capture=True))
    if receipt.get('name') != submission.name:
        raise ValueError('Notarization submission name does not match this artifact')
    if receipt['status'] == 'In Progress':
        # The ID is already durable; interruption/timeout will not cause another submission.
        run('xcrun', 'notarytool', 'wait', submission_id, '--keychain-profile', profile, '--timeout', '60m')
        receipt = json.loads(run('xcrun', 'notarytool', 'info', submission_id,
                                '--keychain-profile', profile, '--output-format', 'json', capture=True))
    save(staging / 'receipt.json', receipt)
    if receipt['status'] != 'Accepted': raise ValueError('Notarization not accepted; inspect receipt and Apple log')
    run('xcrun', 'stapler', 'staple', app)
    run('xcrun', 'stapler', 'validate', app)
    run('spctl', '--assess', '--type', 'execute', '--verbose=2', app)
    run(sys.executable, 'scripts/check-release-signature.py', app, provenance['team'])
    output.mkdir(parents=True, exist_ok=True)
    partial = output / 'package.partial.zip'
    partial.unlink(missing_ok=True)
    run('ditto', '-c', '-k', '--sequesterRsrc', '--keepParent', app, partial)
    digest = file_digest(partial)
    (output / 'SHA256SUMS').write_text(digest + '  ' + archive.name + '\n')
    cask = f'''    cask "kclip" do
      version "{version}"
      sha256 "{digest}"

      url "https://github.com/SertacOnal/kclip/releases/download/v#{{version}}/kclip-#{{version}}-arm64.zip"
      name "kclip"
      desc "Local encrypted clipboard history"
      homepage "https://github.com/SertacOnal/kclip"

      depends_on arch: :arm64
      depends_on macos: :ventura

      app "kclip.app"

      uninstall quit: "local.kclip"
    end
    '''
    (output / 'kclip.rb').write_text(textwrap.dedent(cask))
    run(sys.executable, 'scripts/sparkle-feed.py', partial, version, str(provenance['build']), output / 'appcast.xml')
    save(manifest_path, dict(provenance, sha256=digest, submission_id=submission_id,
                             files={name: file_digest(output / name) for name in ('SHA256SUMS', 'kclip.rb', 'appcast.xml')}))
    partial.replace(archive)
    print('Verified release artifacts prepared in', output)
    print('No GitHub release or Homebrew tap was published.')


if __name__ == '__main__':
    try:
        prepare()
    except (ValueError, OSError, KeyError, subprocess.CalledProcessError) as error:
        sys.exit(f'Release stopped: {error}')
