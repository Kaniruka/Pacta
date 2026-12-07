#!/usr/bin/env python3
"""Offline tests for scripts/install_git_hooks.py.

A throwaway repository proves the installer writes the three hooks, keeps the
hygiene checker byte-for-byte in sync, and that the installed commit-msg hook
actually rejects a trailer through git's own hook execution.
"""

import shutil
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

SCRIPT = Path(__file__).with_name('install_git_hooks.py')
SOURCE_ROOT = SCRIPT.resolve().parent.parent
GIT = shutil.which('git')


@unittest.skipUnless(GIT, 'git executable is required for hook installer tests')
class InstallGitHooksTests(unittest.TestCase):
    def setUp(self):
        self._temporary = tempfile.TemporaryDirectory()
        self.addCleanup(self._temporary.cleanup)
        self.repo = Path(self._temporary.name) / 'repo'
        self.repo.mkdir()
        self.git('init', '--quiet', '-b', 'main')
        self.git('config', 'user.email', 'hooks@example.invalid')
        self.git('config', 'user.name', 'Hooks Test')
        self.git('config', 'commit.gpgsign', 'false')
        scripts = self.repo / 'scripts'
        scripts.mkdir()
        shutil.copy2(
            SOURCE_ROOT / 'scripts' / 'check_commit_msg.py',
            scripts / 'check_commit_msg.py',
        )

    def git(self, *arguments, check=True):
        completed = subprocess.run(
            ['git', '-C', str(self.repo), *arguments],
            stdout=subprocess.PIPE,
            stderr=subprocess.PIPE,
            check=False,
        )
        if check and completed.returncode != 0:
            self.fail(
                'git {} failed: {}'.format(
                    ' '.join(arguments), completed.stderr.decode('utf-8', 'replace')
                )
            )
        return completed

    def run_installer(self):
        return subprocess.run(
            [sys.executable, str(SCRIPT), '--repo', str(self.repo)],
            stdout=subprocess.PIPE,
            stderr=subprocess.PIPE,
            text=True,
            encoding='utf-8',
            errors='replace',
            check=False,
        )

    def test_installer_writes_hooks_and_syncs_checker(self):
        completed = self.run_installer()
        self.assertEqual(completed.returncode, 0, completed.stderr)

        hooks = self.repo / '.git' / 'hooks'
        for name in (
            'pre-commit',
            'commit-msg',
            'check_repository_hygiene.py',
            'check_commit_msg.py',
        ):
            self.assertTrue((hooks / name).is_file(), name)
        for checker in ('check_repository_hygiene.py', 'check_commit_msg.py'):
            self.assertEqual(
                (hooks / checker).read_bytes(),
                (SOURCE_ROOT / 'scripts' / checker).read_bytes(),
                'the installed checker must match the tracked checker byte-for-byte',
            )
        pre_commit = (hooks / 'pre-commit').read_text(encoding='utf-8')
        self.assertIn('sync_mcp_skills.py --check', pre_commit)
        self.assertIn('check_version_sync.py', pre_commit)
        commit_msg = (hooks / 'commit-msg').read_text(encoding='utf-8')
        self.assertIn('check_commit_msg.py', commit_msg)

        second = self.run_installer()
        self.assertEqual(second.returncode, 0, second.stderr)
        self.assertIn('0 installed', second.stdout)

    def test_installed_commit_msg_hook_rejects_a_trailer(self):
        completed = self.run_installer()
        self.assertEqual(completed.returncode, 0, completed.stderr)

        rejected = self.git(
            'commit',
            '--allow-empty',
            '-m',
            'feat: clean subject',
            '-m',
            'Co-Authored-By: Claude <noreply@anthropic.com>',
            check=False,
        )
        self.assertNotEqual(rejected.returncode, 0)
        self.assertIn(
            'AI attribution', rejected.stderr.decode('utf-8', 'replace')
        )

        clean = self.git(
            'commit', '--allow-empty', '-m', 'feat: clean subject', check=False
        )
        self.assertEqual(clean.returncode, 0, clean.stderr.decode('utf-8', 'replace'))


if __name__ == '__main__':
    unittest.main()
