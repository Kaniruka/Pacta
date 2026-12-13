#!/usr/bin/env python3
"""Offline tests for scripts/check_all.py."""

import sys
import tempfile
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import check_all  # noqa: E402


class CheckAllDiscoveryTests(unittest.TestCase):
    def test_discovers_all_current_mcp_test_suites(self):
        discovered = check_all.discover_node_mcp_tests()
        self.assertEqual(
            discovered,
            (
                'supabase/functions/national-focus-mcp/card_edits.test.ts',
                'supabase/functions/national-focus-mcp/handler.test.ts',
                'supabase/functions/national-focus-mcp/history.test.ts',
                'supabase/functions/national-focus-mcp/open_capabilities.test.ts',
                'supabase/functions/national-focus-mcp/personal_memory.test.ts',
            ),
        )

    def test_auto_discovers_newly_added_mcp_test_file(self):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            mcp_dir = root / check_all.MCP_DIR_RELATIVE
            mcp_dir.mkdir(parents=True)
            (mcp_dir / 'alpha.test.ts').write_text('', encoding='utf-8')
            (mcp_dir / 'beta.test.ts').write_text('', encoding='utf-8')
            (mcp_dir / 'helper.ts').write_text('', encoding='utf-8')

            discovered = check_all.discover_node_mcp_tests(root)
            self.assertEqual(
                discovered,
                (
                    'supabase/functions/national-focus-mcp/alpha.test.ts',
                    'supabase/functions/national-focus-mcp/beta.test.ts',
                ),
            )

    def test_build_steps_includes_discovered_mcp_tests_and_concurrency(self):
        steps = dict(check_all.build_steps(full=True, concurrency=3))
        self.assertIn(
            'supabase/functions/national-focus-mcp/personal_memory.test.ts',
            steps['Node MCP tests'],
        )
        self.assertEqual(
            steps['supabase migrations'],
            [sys.executable, 'scripts/check_supabase_migrations.py'],
        )
        self.assertEqual(
            steps['static Dart guardrails'],
            ['dart', 'run', 'tool/check_dart_guardrails.dart'],
        )
        self.assertIn('--concurrency=3', steps['full Flutter tests'])

    def test_build_steps_raises_when_no_mcp_tests_exist(self):
        with tempfile.TemporaryDirectory() as temporary:
            with self.assertRaises(RuntimeError):
                check_all.build_steps(root=Path(temporary))


if __name__ == '__main__':
    unittest.main()
