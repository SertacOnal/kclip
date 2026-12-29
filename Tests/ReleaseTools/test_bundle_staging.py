import importlib.util
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

spec = importlib.util.spec_from_file_location('bundle_staging', Path(__file__).resolve().parents[2] / 'scripts/bundle-staging.py')
staging = importlib.util.module_from_spec(spec)
spec.loader.exec_module(staging)


class BundleStagingTests(unittest.TestCase):
    def fixture(self, root):
        app = root / 'stage/kclip.app'
        framework = root / 'Sparkle.framework'
        (framework / 'Versions/B').mkdir(parents=True)
        (framework / 'Versions/B/Sparkle').write_text('synthetic framework')
        (framework / 'Versions/Current').symlink_to('B')
        (framework / 'Sparkle').symlink_to('Versions/Current/Sparkle')
        import shutil
        shutil.copytree(framework, app / 'Contents/Frameworks/Sparkle.framework', symlinks=True)
        for name in ['Info.plist', 'MacOS/kclip', 'Resources/AppIcon.icns', 'Resources/Sparkle-LICENSE.txt',
                     'XPCServices/kclip-paste.xpc/Contents/Info.plist',
                     'XPCServices/kclip-paste.xpc/Contents/MacOS/kclip-paste']:
            p = app / 'Contents' / name
            p.parent.mkdir(parents=True, exist_ok=True)
            p.write_text('synthetic')
        return app, framework

    def test_new_build_replaces_instead_of_merging_stale_files(self):
        with tempfile.TemporaryDirectory() as d:
            root = Path(d)
            app, framework = self.fixture(root)
            old = root / 'kclip.app'
            (old / 'Contents/Resources').mkdir(parents=True)
            (old / 'Contents/Resources/STALE.txt').write_text('must not ship')
            staging.validate(app, framework)
            staging.publish(app, old)
            self.assertFalse((old / 'Contents/Resources/STALE.txt').exists())
            self.assertTrue((old / 'Contents/MacOS/kclip').is_file())

    def test_unexpected_resource_rejected_before_signing(self):
        with tempfile.TemporaryDirectory() as d:
            app, framework = self.fixture(Path(d))
            (app / 'Contents/Resources/UNEXPECTED.txt').write_text('must not ship')
            with self.assertRaises(ValueError): staging.validate(app, framework)

    def test_framework_symlink_cannot_escape_bundle(self):
        with tempfile.TemporaryDirectory() as d:
            root = Path(d)
            app, framework = self.fixture(root)
            (root / 'outside').write_text('must not read')
            link = app / 'Contents/Frameworks/Sparkle.framework/Sparkle'
            link.unlink()
            link.symlink_to(root / 'outside')
            with self.assertRaises(ValueError): staging.validate(app, framework)

    def test_symlink_output_rejected_without_touching_target(self):
        with tempfile.TemporaryDirectory() as d:
            root = Path(d)
            app, _ = self.fixture(root)
            victim = root / 'keep'; victim.mkdir()
            marker = victim / 'marker'; marker.write_text('keep')
            destination = root / 'kclip.app'; destination.symlink_to(victim)
            with self.assertRaises(ValueError): staging.publish(app, destination)
            self.assertEqual(marker.read_text(), 'keep')
            self.assertTrue(app.exists())

    def test_failed_replacement_restores_previous_build(self):
        with tempfile.TemporaryDirectory() as d:
            root = Path(d)
            app, _ = self.fixture(root)
            old = root / 'kclip.app'; old.mkdir()
            (old / 'marker').write_text('previous')
            rename = staging.os.rename
            def fail_new(source, destination):
                if source == app: raise OSError('synthetic rename failure')
                rename(source, destination)
            with patch.object(staging.os, 'rename', side_effect=fail_new):
                with self.assertRaises(OSError): staging.publish(app, old)
            self.assertEqual((old / 'marker').read_text(), 'previous')
            self.assertTrue(app.exists())
