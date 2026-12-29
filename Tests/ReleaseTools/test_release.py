"""Offline publication regression tests: no Apple, GitHub or Keychain mutations."""
import importlib.util
import json
from pathlib import Path
import sys
import tempfile
import unittest
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / 'scripts'))
import publish
import release


class PublicationTests(unittest.TestCase):
    def test_github_eventual_visibility_is_retried(self):
        draft = {'draft': True, 'assets': [{'name': 'app.zip'}]}
        with patch.object(publish, 'release_info', side_effect=[None, {'assets': []}, draft]), patch.object(publish.time, 'sleep'):
            self.assertEqual(publish.visible_release('v1.0.0', ['app.zip']), draft)

    def test_github_visibility_timeout_stops_without_recreating(self):
        with patch.object(publish, 'release_info', return_value=None), patch.object(publish.time, 'sleep'), patch.object(publish, 'run') as execute:
            with self.assertRaises(ValueError): publish.visible_release('v1.0.0')
            execute.assert_not_called()

    def test_versions_cannot_escape_paths(self):
        for value in ('../1.2.3', 'v1.2.3', '01.2.3', '1.2', '1.2.3;touch x'):
            with self.assertRaises(ValueError): publish.version_tuple(value)
        self.assertLess(publish.version_tuple('0.9.9'), publish.version_tuple('0.10.0'))

    def test_existing_asset_with_wrong_bytes_is_never_replaced(self):
        with tempfile.TemporaryDirectory() as d:
            artifact = Path(d) / 'kclip.zip'
            artifact.write_bytes(b'expected')
            def download(*args, **kwargs):
                Path(args[args.index('--dir') + 1], artifact.name).write_bytes(b'wrong')
            with patch.object(publish, 'run', side_effect=download) as commands:
                with self.assertRaises(ValueError):
                    publish.check_asset({'release_tag': 'v1.0.0'}, artifact)
                self.assertEqual(commands.call_args.args[:3], ('gh', 'release', 'download'))

    def test_partial_draft_upload_resumes_without_clobber(self):
        with tempfile.TemporaryDirectory() as d:
            files = [Path(d) / 'app.zip', Path(d) / 'SHA256SUMS']
            for p in files: p.write_text(p.name)
            draft = {'draft': True, 'assets': [{'name': files[0].name, 'digest': 'sha256:' + publish.digest(files[0])}]}
            calls = []
            def execute(*args, **kwargs):
                calls.append(args)
                if args[:3] == ('gh', 'release', 'upload'):
                    p = args[4]
                    draft['assets'].append({'name': p.name, 'digest': 'sha256:' + publish.digest(p)})
            with patch.object(publish, 'release_info', return_value=draft), patch.object(publish, 'run', side_effect=execute):
                publish.publish_assets('v1.0.0', files, Path(d) / 'notes')
            self.assertEqual(len(calls), 1)
            self.assertNotIn('--clobber', calls[0])
            self.assertEqual(calls[0][4], files[1])

    def test_public_release_missing_asset_is_not_modified(self):
        with patch.object(publish, 'release_info', return_value={'draft': False, 'assets': []}), patch.object(publish, 'run') as execute:
            with self.assertRaises(ValueError): publish.publish_assets('v1.0.0', [Path('app.zip')], Path('notes'))
            execute.assert_not_called()

    def staged(self, root, status='Accepted'):
        staging = root / 'work/notarization/1.2.3'
        staging.mkdir(parents=True)
        provenance = dict(version='1.2.3', build=2, commit='a' * 40, team='ABCDEFGHIJ')
        submission = staging / ('kclip-1.2.3-' + 'a' * 12 + '.zip')
        submission.write_bytes(b'signed submission')
        state = dict(provenance, built=True, submission_sha256=publish.digest(submission), submission_id='known-id')
        publish.save(staging / 'state.json', state)
        commands = []
        def execute(*args, **kwargs):
            commands.append(args)
            if args[:3] == ('xcrun', 'notarytool', 'info'):
                return json.dumps({'id': 'known-id', 'name': submission.name, 'status': status})
            if args[0] == 'ditto': Path(args[-1]).write_bytes(b'notarized zip')
            if len(args) > 1 and args[1] == 'scripts/sparkle-feed.py': Path(args[-1]).write_bytes(b'signed feed')
            return ''
        return staging, provenance, commands, execute

    def test_notarization_resume_reuses_submission_and_package(self):
        with tempfile.TemporaryDirectory() as d:
            root = Path(d)
            staging, provenance, commands, execute = self.staged(root)
            with patch.object(release, 'ROOT', root), patch.object(release, 'run', side_effect=execute):
                release.package('1.2.3', 'profile', provenance, staging)
                first = list(commands)
                release.package('1.2.3', 'profile', provenance, staging)
            self.assertEqual(commands, first)  # Completed artifact is reused without new signing/submission.
            self.assertFalse(any(c[:3] == ('xcrun', 'notarytool', 'submit') for c in commands))
            output = root / 'dist/releases/1.2.3'
            self.assertEqual(json.loads((output / 'manifest.json').read_text())['commit'], provenance['commit'])
            self.assertTrue((output / 'kclip.rb').read_text().startswith('cask "kclip" do\n  version'))

    def test_rejection_never_produces_final_archive(self):
        with tempfile.TemporaryDirectory() as d:
            root = Path(d)
            staging, provenance, commands, execute = self.staged(root, 'Invalid')
            with patch.object(release, 'ROOT', root), patch.object(release, 'run', side_effect=execute):
                with self.assertRaises(ValueError): release.package('1.2.3', 'profile', provenance, staging)
            self.assertFalse((root / 'dist/releases/1.2.3').exists())
            self.assertFalse(any(c[:2] == ('xcrun', 'stapler') for c in commands))

    def test_ambiguous_submission_is_not_resubmitted(self):
        with tempfile.TemporaryDirectory() as d:
            root = Path(d)
            staging, provenance, commands, execute = self.staged(root)
            state = json.loads((staging / 'state.json').read_text())
            del state['submission_id']
            state['submitting'] = True
            publish.save(staging / 'state.json', state)
            with patch.object(release, 'ROOT', root), patch.object(release, 'run', side_effect=execute):
                with self.assertRaises(ValueError): release.package('1.2.3', 'profile', provenance, staging)
            self.assertFalse(any(c[:3] == ('xcrun', 'notarytool', 'submit') for c in commands))

    def test_resume_rejects_changed_source_and_tampered_package(self):
        with tempfile.TemporaryDirectory() as d:
            root = Path(d)
            staging, provenance, commands, execute = self.staged(root)
            with patch.object(release, 'ROOT', root), patch.object(release, 'run', side_effect=execute):
                with self.assertRaises(ValueError): release.package('1.2.3', 'profile', dict(provenance, commit='b'*40), staging)
                release.package('1.2.3', 'profile', provenance, staging)
                (root / 'dist/releases/1.2.3/kclip-1.2.3-arm64.zip').write_bytes(b'changed')
                with self.assertRaises(ValueError): release.package('1.2.3', 'profile', provenance, staging)


if __name__ == '__main__': unittest.main()
