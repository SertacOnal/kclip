"""Run bundled Terminal actions against a fake brew; never update the real machine."""
import json
import os
from pathlib import Path
import subprocess
import tempfile
import unittest

SCRIPT = Path(__file__).resolve().parents[2] / 'Resources/Updates/homebrew.sh'


class HomebrewActionTests(unittest.TestCase):
    def test_start_receipt_is_written_by_the_running_command(self):
        with tempfile.TemporaryDirectory() as directory:
            result=subprocess.run(['/bin/bash','-c','source "$1"; kclip_mark_started check','test',str(SCRIPT)],env=dict(os.environ,HOME=directory),capture_output=True,text=True)
            self.assertEqual(result.returncode,0,result.stderr)
            marker=Path(directory)/'Library/Caches/local.kclip.updates/check.started'
            self.assertEqual(marker.read_text(),'check\n')
            self.assertEqual(marker.stat().st_mode & 0o777,0o600)

    def test_receipt_rejects_symlink_directory_and_unknown_action(self):
        with tempfile.TemporaryDirectory() as directory:
            root=Path(directory);cache=root/'Library/Caches';cache.mkdir(parents=True)
            (cache/'local.kclip.updates').symlink_to(root,target_is_directory=True)
            for action in ('check','../unexpected'):
                result=subprocess.run(['/bin/bash','-c','source "$1"; kclip_mark_started "$2"','test',str(SCRIPT),action],env=dict(os.environ,HOME=directory),capture_output=True,text=True)
                self.assertNotEqual(result.returncode,0)
            self.assertFalse((root/'check.started').exists())

    def invoke(self, case, action='check'):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            fake = root / 'brew'
            fake.write_text('''#!/usr/bin/python3
import json, os, sys
from pathlib import Path
with Path(os.environ['CALLS']).open('a') as f: f.write(' '.join(sys.argv[1:]) + '\\n')
case=os.environ['CASE']; command=sys.argv[1]
if command=='update' and case=='refresh-fails': sys.exit(1)
if command=='info': print(json.dumps({'casks':[{'version':'0.1.1','installed':None if case=='manual' else '0.1.0'}]}))
if command=='outdated':
 if case=='invalid': print('not JSON'); sys.exit(1)
 available=case=='available'
 print(json.dumps({'formulae':[],'casks':[{'name':'kclip'}] if available else []}))
 sys.exit(1 if available else 0)
if command=='upgrade' and case=='upgrade-fails': sys.exit(1)
''')
            fake.chmod(0o700)
            # Replace only the app launch in the test copy. Never launch the installed app during tests.
            script = root / 'homebrew.sh'
            script.write_text(SCRIPT.read_text().replace('/usr/bin/open /Applications/kclip.app', 'printf "REOPEN\\n"'))
            result = subprocess.run(['/bin/bash', '-c', 'source "$1"; kclip_homebrew "$2" "$3"', 'test', str(script), action, str(fake)],
                                    env=dict(os.environ, CASE=case, CALLS=str(root/'calls')),capture_output=True,text=True)
            calls=(root/'calls').read_text().splitlines() if (root/'calls').exists() else []
            return result, calls

    def test_available_exit_one_is_valid_result(self):
        result,calls=self.invoke('available')
        self.assertEqual(result.returncode,0,result.stderr)
        self.assertIn('An update is available',result.stdout)
        self.assertFalse(any(c.startswith('upgrade') for c in calls))

    def test_up_to_date(self):
        result,_=self.invoke('current')
        self.assertEqual(result.returncode,0,result.stderr)
        self.assertIn('up to date',result.stdout)

    def test_failed_refresh_stops_before_check_or_upgrade(self):
        result,calls=self.invoke('refresh-fails','update')
        self.assertNotEqual(result.returncode,0)
        self.assertEqual(calls,['update'])

    def test_invalid_result_is_not_called_up_to_date(self):
        result,_=self.invoke('invalid')
        self.assertNotEqual(result.returncode,0)
        self.assertNotIn('up to date',result.stdout)

    def test_manual_install_check_is_clear(self):
        result,calls=self.invoke('manual')
        self.assertEqual(result.returncode,0,result.stderr)
        self.assertIn('not managed by Homebrew',result.stdout)
        self.assertEqual(len(calls),2)

    def test_update_targets_only_kclip_and_reopens_on_success(self):
        result,calls=self.invoke('available','update')
        self.assertEqual(result.returncode,0,result.stderr)
        self.assertIn('upgrade --cask SertacOnal/tap/kclip',calls)
        self.assertIn('REOPEN',result.stdout)

    def test_failed_update_does_not_report_success_or_reopen(self):
        result,_=self.invoke('upgrade-fails','update')
        self.assertNotEqual(result.returncode,0)
        self.assertNotIn('REOPEN',result.stdout)
        self.assertNotIn('Update finished',result.stdout)

    def test_manual_install_adopts_without_force(self):
        result,calls=self.invoke('manual','update')
        self.assertEqual(result.returncode,0,result.stderr)
        self.assertIn('install --cask --adopt SertacOnal/tap/kclip',calls)
        self.assertFalse(any('--force' in c for c in calls))

    def test_invalid_action_performs_no_commands(self):
        result,calls=self.invoke('current','arbitrary')
        self.assertNotEqual(result.returncode,0)
        self.assertEqual(calls,[])


if __name__ == '__main__': unittest.main()
