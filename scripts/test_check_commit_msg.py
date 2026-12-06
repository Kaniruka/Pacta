#!/usr/bin/env python3
"""Offline tests for scripts/check_commit_msg.py.

The message-file mode is tested directly; the --range mode builds a throwaway
repository so the contract is exactly the one the commit-msg hook and CI rely
on: exit codes and the offending line.
"""

import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

SCRIPT = Path(__file__).with_name('check_commit_msg.py')


class AttributionLineTests(unittest.TestCase):
    def run_checker(self, message, cwd=None):
        with tempfile.TemporaryDirectory() as temporary:
            message_file = Path(temporary) / 'COMMIT_EDITMSG'
            message_file.write_text(message, encoding='utf-8')
            completed = subprocess.run(
                [sys.executable, str(SCRIPT), str(message_file)],
                cwd=str(cwd or temporary),
                stdout=subprocess.PIPE,
                stderr=subprocess.PIPE,
                text=True,
                encoding='utf-8',
                errors='replace',
                check=False,
            )
        return completed.returncode, completed.stdout, completed.stderr

    def test_plain_conventional_commit_passes(self):
        returncode, stdout, stderr = self.run_checker(
            'feat(ui): stabilize board top slot\n\nBody without attribution.\n'
        )
        self.assertEqual(returncode, 0, stderr)
        self.assertIn('OK', stdout)

    def test_claude_co_author_is_rejected(self):
        returncode, stdout, stderr = self.run_checker(
            'fix(ui): keep header aligned\n\n'
            'Co-Authored-By: Claude <noreply@anthropic.com>\n'
        )
        self.assertEqual(returncode, 1, stderr)
        self.assertIn('Co-Authored-By: Claude', stderr)
        self.assertIn('AI co-author trailer', stderr)

    def test_generated_with_claude_code_is_rejected(self):
        returncode, stdout, stderr = self.run_checker(
            'feat(hooks): guard messages\n\n'
            'Generated with [Claude Code](https://claude.com/claude-code)\n'
        )
        self.assertEqual(returncode, 1, stderr)
        self.assertIn('generated-with-Claude attribution', stderr)

    def test_human_co_author_and_comment_lines_pass(self):
        returncode, stdout, stderr = self.run_checker(
            'docs: explain hooks\n\n'
            'Co-Authored-By: Alice <alice@example.com>\n'
            '# Co-Authored-By: Claude <noreply@anthropic.com>\n'
        )
        self.assertEqual(returncode, 0, stderr)

    def test_other_ai_vendors_are_rejected(self):
        for vendor in ('Codex', 'Gemini', 'Copilot'):
            with self.subTest(vendor=vendor):
                returncode, stdout, stderr = self.run_checker(
                    'chore: generated\n\n'
                    'Co-Authored-By: {} <bot@example.com>\n'.format(vendor)
                )
                self.assertEqual(returncode, 1, stderr)


class RevisionRangeTests(unittest.TestCase):
    def setUp(self):
        self._temporary = tempfile.TemporaryDirectory()
        self.addCleanup(self._temporary.cleanup)
        self.repo = Path(self._temporary.name) / 'repo'
        self.repo.mkdir()
        self.git('init', '--quiet', '-b', 'main')
        self.git('config', 'user.email', 'guard@example.invalid')
        self.git('config', 'user.name', 'Guard Test')
        self.git('config', 'commit.gpgsign', 'false')

    def git(self, *arguments):
        completed = subprocess.run(
            ['git', '-C', str(self.repo), *arguments],
            stdout=subprocess.PIPE,
            stderr=subprocess.PIPE,
            check=False,
        )
        if completed.returncode != 0:
            self.fail(
                'git {} failed: {}'.format(
                    ' '.join(arguments), completed.stderr.decode('utf-8', 'replace')
                )
            )
        return completed

    def run_checker(self, revision_range):
        completed = subprocess.run(
            [
                sys.executable,
                str(SCRIPT),
                '--repo',
                str(self.repo),
                '--range',
                revision_range,
            ],
            stdout=subprocess.PIPE,
            stderr=subprocess.PIPE,
            text=True,
            encoding='utf-8',
            errors='replace',
            check=False,
        )
        return completed.returncode, completed.stdout, completed.stderr

    def test_range_rejects_a_commit_with_a_trailer(self):
        self.git(
            'commit',
            '--allow-empty',
            '-m',
            'feat: clean subject',
            '-m',
            'Co-Authored-By: Claude <noreply@anthropic.com>',
        )
        returncode, stdout, stderr = self.run_checker('HEAD')
        self.assertEqual(returncode, 1, stderr)
        self.assertIn('AI co-author trailer', stderr)

    def test_range_accepts_clean_history(self):
        self.git('commit', '--allow-empty', '-m', 'feat: clean subject')
        returncode, stdout, stderr = self.run_checker('HEAD')
        self.assertEqual(returncode, 0, stderr)
        self.assertIn('OK', stdout)

    def test_unreadable_range_reports_git_failure(self):
        returncode, stdout, stderr = self.run_checker('missing-ref..HEAD')
        self.assertEqual(returncode, 2, stderr)
        self.assertIn('cannot read range', stderr)


if __name__ == '__main__':
    unittest.main()
