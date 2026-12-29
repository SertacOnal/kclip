#!/usr/bin/env python3
"""Publish a committed kclip version locally; credentials stay in Keychain."""
import argparse
import fcntl
import hashlib
import json
import os
from pathlib import Path
import re
import subprocess
import sys
import tempfile
import time

ROOT = Path(__file__).resolve().parents[1]
REPO = 'SertacOnal/kclip'
TAP = 'SertacOnal/homebrew-tap'


def run(*args, cwd=ROOT, capture=False, **kwargs):
    result = subprocess.run([str(a) for a in args], cwd=cwd, check=True,
                            text=True, capture_output=capture, **kwargs)
    return result.stdout.strip() if capture else ''


def save(path, data):
    path.parent.mkdir(parents=True, exist_ok=True)
    temporary = path.with_suffix('.tmp')
    temporary.write_text(json.dumps(data, indent=2) + '\n')
    temporary.replace(path)


def version_tuple(value):
    if not re.fullmatch(r'(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)', value):
        raise ValueError('Version must be x.y.z (no leading zeros or prerelease suffix).')
    return tuple(map(int, value.split('.')))


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def require_clean(path):
    if run('git', 'status', '--porcelain', cwd=path, capture=True):
        raise ValueError(f'Commit or stash changes first: {path}')


def check_origin(path, repo):
    remote = run('git', 'remote', 'get-url', 'origin', cwd=path, capture=True)
    if remote not in (f'https://github.com/{repo}.git', f'https://github.com/{repo}',
                      f'git@github.com:{repo}.git'):
        raise ValueError(f'Unexpected origin for {path}: {remote}')


def release_info(tag):
    # List API errors must propagate; do not mistake an authentication/network error for absence.
    pages = run('gh', 'api', '--paginate', '--slurp', f'repos/{REPO}/releases?per_page=100', capture=True)
    return next((r for page in json.loads(pages) for r in page if r['tag_name'] == tag), None)


def visible_release(tag, names=()):
    # GitHub's list API can briefly lag release creation or asset uploads.
    for attempt in range(6):
        result = release_info(tag)
        if result and set(names).issubset({a['name'] for a in result['assets']}):
            return result
        if attempt < 5: time.sleep(2)
    raise ValueError('GitHub release metadata is not visible yet; rerun the same command to resume.')


def check_asset(asset, path):
    if asset.get('digest') == 'sha256:' + digest(path):
        return
    # Older GitHub assets may not include a digest. Download to verify actual bytes.
    with tempfile.TemporaryDirectory() as temporary:
        run('gh', 'release', 'download', asset['release_tag'], '--repo', REPO,
            '--pattern', path.name, '--dir', temporary)
        if digest(Path(temporary) / path.name) != digest(path):
            raise ValueError('Existing GitHub asset differs; refusing to overwrite: ' + path.name)


def publish_assets(tag, files, notes):
    release = release_info(tag)
    if release is None:
        run('gh', 'release', 'create', tag, '--repo', REPO, '--verify-tag', '--draft',
            '--title', 'kclip ' + tag[1:], '--notes-file', notes)
        release = visible_release(tag)
    for path in files:
        asset = next((a for a in release['assets'] if a['name'] == path.name), None)
        if asset:
            check_asset(dict(asset, release_tag=tag), path)
        elif release['draft']:
            run('gh', 'release', 'upload', tag, path, '--repo', REPO)
        else:
            raise ValueError('Published release is missing an asset; refusing to modify it.')
    release = visible_release(tag, [p.name for p in files])
    for path in files:
        asset = next(a for a in release['assets'] if a['name'] == path.name)
        check_asset(dict(asset, release_tag=tag), path)
    return release


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('version', type=version_tuple, help='New semantic version, e.g. 0.1.1')
    parser.add_argument('--build', type=int, required=True, help='Increasing CFBundleVersion, e.g. 2')
    parser.add_argument('--notes', type=Path, help='Optional release notes file; otherwise use commit subjects')
    parser.add_argument('--check', action='store_true', help='Read-only preflight; no build, submit or publish')
    args = parser.parse_args()
    version = '.'.join(map(str, args.version))
    if not 1 <= args.build <= 9999:
        parser.error('--build must be between 1 and 9999')
    check_origin(ROOT, REPO)
    require_clean(ROOT)
    if run('git', 'branch', '--show-current', capture=True) != 'main':
        raise ValueError('Publish from main only.')
    commit = run('git', 'rev-parse', 'HEAD', capture=True)
    state_path = ROOT / 'work/publish' / version / 'state.json'
    state = json.loads(state_path.read_text()) if state_path.exists() else None
    identity = {'version': version, 'build': args.build, 'commit': commit}
    if state and any(state.get(k) != v for k, v in identity.items()):
        raise ValueError('Resume requires the same source commit, version and build.')
    config = json.loads((ROOT / '.signing.local.json').read_text()) if (ROOT / '.signing.local.json').exists() else {}
    env = dict(os.environ, KCLIP_VERSION=version, KCLIP_BUILD=str(args.build))
    for name, key in [('KCLIP_SIGN_IDENTITY', 'identity'), ('KCLIP_TEAM_ID', 'team_id'), ('KCLIP_NOTARY_PROFILE', 'notary_profile')]:
        if not env.get(name): env[name] = config.get(key, '')
        if not isinstance(env[name], str) or not env[name] or '\n' in env[name]:
            raise ValueError('Missing/invalid signing configuration: ' + name)
    run('gh', 'auth', 'status')
    for repo in (REPO, TAP):
        permissions = json.loads(run('gh', 'api', f'repos/{repo}', capture=True))['permissions']
        if not permissions.get('push'): raise ValueError('No push permission: ' + repo)
    latest = json.loads(run('gh', 'api', f'repos/{REPO}/releases/latest', capture=True))
    tag = 'v' + version
    if not state and args.version <= version_tuple(latest['tag_name'].removeprefix('v')):
        raise ValueError('Choose a version newer than the latest public release.')
    if args.version < version_tuple(latest['tag_name'].removeprefix('v')):
        raise ValueError('A newer release exists; refusing to downgrade the tap/latest release.')
    if not state:
        # Inspect the previous public package metadata without launching its code.
        import zipfile
        import plistlib
        with tempfile.TemporaryDirectory() as directory:
            run('gh', 'release', 'download', latest['tag_name'], '--repo', REPO,
                '--pattern', 'kclip-*-arm64.zip', '--dir', directory)
            previous = next(Path(directory).glob('*.zip'))
            with zipfile.ZipFile(previous) as archive:
                previous_build = int(plistlib.loads(archive.read('kclip.app/Contents/Info.plist'))['CFBundleVersion'])
            if args.build <= previous_build:
                raise ValueError(f'--build must be greater than {previous_build}')
        if release_info(tag) is not None:
            raise ValueError('This release already exists without a local resume journal.')
        if run('git', 'ls-remote', '--tags', 'origin', f'refs/tags/{tag}', capture=True):
            raise ValueError('Remote tag already exists; choose a new version.')
    # Check local signing identity availability without exporting any keys.
    identities = run('security', 'find-identity', '-v', '-p', 'codesigning', capture=True)
    if env['KCLIP_SIGN_IDENTITY'] not in identities:
        raise ValueError('Configured signing identity is not available in Keychain.')
    run('xcrun', 'notarytool', 'history', '--keychain-profile', env['KCLIP_NOTARY_PROFILE'],
        '--output-format', 'json', capture=True)
    import plistlib
    if not (ROOT / '.build/artifacts/kclip/Sparkle/bin/generate_keys').exists():
        run('swift', 'package', 'resolve')
    sparkle_key = run(ROOT / '.build/artifacts/kclip/Sparkle/bin/generate_keys', '--account', 'kclip-updates', '-p', capture=True)
    if sparkle_key != plistlib.loads((ROOT / 'Resources/Info.plist').read_bytes())['SUPublicEDKey']:
        raise ValueError('Sparkle signing key does not match the app')
    if args.check:
        print(f'Preflight passed: {tag}, build {args.build}, commit {commit[:12]}. No publication performed.')
        return
    state_path.parent.mkdir(parents=True, exist_ok=True)
    with (ROOT / 'work/publish.lock').open('w') as lock:
        fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
        run('git', 'fetch', 'origin', 'main')
        run('git', 'merge-base', '--is-ancestor', 'origin/main', commit)
        run(sys.executable, '-m', 'unittest', 'discover', '-s', 'Tests/ReleaseTools')
        run('./scripts/verify.sh')
        run('./scripts/security-tests.sh', env=env)
        require_clean(ROOT)
        if state is None:
            state = dict(identity)
            save(state_path, state)
        run(sys.executable, 'scripts/release.py', env=env)
        require_clean(ROOT)
        if run('git', 'rev-parse', 'HEAD', capture=True) != commit:
            raise ValueError('Source changed during release; stopping.')
        output = ROOT / 'dist/releases' / version
        manifest = json.loads((output / 'manifest.json').read_text())
        if any(manifest.get(k) != v for k, v in identity.items()):
            raise ValueError('Artifact provenance does not match this release.')
        archive = output / f'kclip-{version}-arm64.zip'
        if manifest['sha256'] != digest(archive): raise ValueError('Artifact checksum mismatch')
        for name in ('SHA256SUMS', 'kclip.rb', 'appcast.xml'):
            if manifest.get('files', {}).get(name) != digest(output / name):
                raise ValueError('Package metadata mismatch: ' + name)
        notes = state_path.parent / 'notes.md'
        if not notes.exists():
            if args.notes:
                notes.write_text(args.notes.resolve().read_text())
            else:
                run('git', 'fetch', 'origin', f"refs/tags/{latest['tag_name']}:refs/tags/{latest['tag_name']}")
                changes = run('git', 'log', '--format=- %s', f"{latest['tag_name']}..{commit}", capture=True)
                notes.write_text(f'# kclip {version}\n\n{changes}\n\nDeveloper ID signed and notarized. Apple Silicon, macOS 13+.\n\nInstall: `brew install --cask SertacOnal/tap/kclip`\n\nUpdate: `brew update && brew upgrade --cask SertacOnal/tap/kclip`\n')
        run('git', 'push', 'origin', f'{commit}:refs/heads/main')
        local_tag = run('git', 'tag', '--list', tag, capture=True)
        if local_tag:
            if run('git', 'rev-parse', f'{tag}^{{commit}}', capture=True) != commit:
                raise ValueError('Local tag points to different source.')
        else:
            run('git', 'tag', tag, commit)
        run('git', 'push', 'origin', f'refs/tags/{tag}')
        release = publish_assets(tag, [archive, output / 'SHA256SUMS', output / 'appcast.xml'], notes)
        tap = state_path.parent / 'tap'
        if not tap.exists(): run('gh', 'repo', 'clone', TAP, tap)
        check_origin(tap, TAP)
        # Only this dedicated clone is modified; unrelated working checkouts are never touched.
        cask = tap / 'Casks/kclip.rb'
        status = run('git', 'status', '--porcelain', cwd=tap, capture=True)
        if status and status != 'M Casks/kclip.rb':
            raise ValueError('Unexpected changes in release tap checkout.')
        if not status: run('git', 'pull', '--ff-only', 'origin', 'main', cwd=tap)
        current = re.search(r'version "([^"]+)"', cask.read_text())
        if current and version_tuple(current[1]) > args.version:
            raise ValueError('Tap has a newer version; refusing downgrade.')
        cask.write_text((output / 'kclip.rb').read_text())
        brew_env = dict(os.environ, HOMEBREW_NO_AUTO_UPDATE='1', HOMEBREW_DEVELOPER='1')
        run('git', 'add', 'Casks/kclip.rb', cwd=tap)
        if run('git', 'diff', '--cached', '--name-only', cwd=tap, capture=True):
            run('git', 'commit', '-m', f'Update kclip to {version}', cwd=tap)
        # Modern brew audit requires a registered tap, not a filesystem path.
        audit_tap = 'kclip-release/verify-' + commit[:12]
        registered = run('brew', 'tap', capture=True).splitlines()
        if audit_tap in registered:
            audit_path = Path(run('brew', '--repository', audit_tap, capture=True))
            if run('git', 'remote', 'get-url', 'origin', cwd=audit_path, capture=True) != str(tap):
                raise ValueError('Unexpected temporary audit tap origin')
            require_clean(audit_path)
            run('git', 'pull', '--ff-only', cwd=audit_path)
        else:
            run('brew', 'tap', audit_tap, tap, env=brew_env)
        try:
            run('brew', 'style', '--cask', audit_tap + '/kclip', env=brew_env)
            run('brew', 'trust', '--cask', audit_tap + '/kclip', env=brew_env)
            if release['draft']:
                run('gh', 'release', 'edit', tag, '--repo', REPO, '--draft=false', '--latest')
            run('brew', 'audit', '--cask', '--online', audit_tap + '/kclip', env=brew_env)
        finally:
            try:
                run('brew', 'untrust', '--cask', audit_tap + '/kclip', env=brew_env)
            finally:
                run('brew', 'untap', audit_tap, env=brew_env)
        run('git', 'push', 'origin', 'HEAD:main', cwd=tap)
        remote_cask = run('gh', 'api', f'repos/{TAP}/contents/Casks/kclip.rb',
                          '-H', 'Accept: application/vnd.github.raw+json', capture=True)
        if remote_cask != cask.read_text().strip(): raise ValueError('Remote tap verification failed')
        state['complete'] = True
        save(state_path, state)
        print(f'Published https://github.com/{REPO}/releases/tag/{tag}')
        print('Homebrew tap updated. Users: brew update && brew upgrade --cask SertacOnal/tap/kclip')


if __name__ == '__main__':
    try:
        main()
    except (ValueError, OSError, subprocess.CalledProcessError, KeyError) as error:
        sys.exit(f'Publication stopped: {error}\nFix the issue and rerun the same command to resume. Published assets are never overwritten.')
