#!/usr/bin/env python3
"""Offline tests for scripts/check_supabase_migrations.py."""

import sys
import tempfile
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import check_supabase_migrations as subject  # noqa: E402


class CheckSupabaseMigrationsTests(unittest.TestCase):
    def test_current_repo_migrations_pass(self):
        repo_migrations = Path(__file__).resolve().parents[1] / 'supabase' / 'migrations'
        self.assertEqual([], subject.check_migrations_dir(repo_migrations))

    def test_detects_duplicate_timestamp_prefix(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            (root / '202612130001_first.sql').write_text('-- 1', encoding='utf-8')
            (root / '202612130001_second.sql').write_text('-- 2', encoding='utf-8')
            errors = subject.check_migrations_dir(root)
            self.assertEqual(1, len(errors))
            self.assertIn('202612130001', errors[0])

    def test_detects_invalid_filename(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            (root / 'bad-name.sql').write_text('-- bad', encoding='utf-8')
            errors = subject.check_migrations_dir(root)
            self.assertEqual(1, len(errors))
            self.assertIn('bad-name.sql', errors[0])


if __name__ == '__main__':
    unittest.main()
