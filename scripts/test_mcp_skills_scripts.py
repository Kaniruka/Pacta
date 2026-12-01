import re
import sys
import tempfile
import unittest
from pathlib import Path
from zipfile import ZipFile

SCRIPTS_DIR = Path(__file__).resolve().parent
ROOT = SCRIPTS_DIR.parent
if str(SCRIPTS_DIR) not in sys.path:
    sys.path.insert(0, str(SCRIPTS_DIR))

import package_national_focus_skill  # noqa: E402
import sync_mcp_skills  # noqa: E402


def _dart_lucide_keys() -> set[str]:
    source = (ROOT / 'lib/src/national_focus/national_focus_icons.dart').read_text(encoding='utf-8')
    return set(re.findall(r"key:\s*'(lucide:[a-z0-9-]+)'", source))


class McpSkillsScriptsTest(unittest.TestCase):
    def test_sync_mcp_skills_only_bundles_allowlisted_skills(self):
        skills = sync_mcp_skills.collect_skills()
        self.assertEqual([s['slug'] for s in skills], ['better-national-focus'])
        refs = [ref['path'] for ref in skills[0]['references']]
        self.assertEqual(
            refs,
            [
                'references/card-design.md',
                'references/card-patterns.md',
                'references/tree-and-recovery.md',
            ],
        )

    def test_sync_mcp_skills_check_succeeds(self):
        self.assertEqual(sync_mcp_skills.main(['--check']), 0)

    def test_package_national_focus_skill_includes_all_references(self):
        with tempfile.TemporaryDirectory() as tmp:
            archive, checksum, digest = package_national_focus_skill.package_skill(
                'better-national-focus',
                Path(tmp),
            )
            self.assertTrue(archive.is_file())
            self.assertTrue(checksum.is_file())
            self.assertIn(digest, checksum.read_text(encoding='ascii'))
            with ZipFile(archive) as zf:
                names = sorted(zf.namelist())
            self.assertEqual(
                names,
                [
                    'better-national-focus/SKILL.md',
                    'better-national-focus/references/card-design.md',
                    'better-national-focus/references/card-patterns.md',
                    'better-national-focus/references/tree-and-recovery.md',
                ],
            )

    def test_mcp_icons_and_skills_match_dart_lucide_catalog(self):
        dart_keys = _dart_lucide_keys()
        self.assertGreaterEqual(len(dart_keys), 50)

        icons_ts = (ROOT / 'supabase/functions/national-focus-mcp/icons.ts').read_text(encoding='utf-8')
        ts_keys = set(re.findall(r"key:\s*'(lucide:[a-z0-9-]+)'", icons_ts))
        self.assertEqual(ts_keys, dart_keys)

        skill_root = ROOT / 'skills/better-national-focus'
        for md in [skill_root / 'SKILL.md', *sorted((skill_root / 'references').glob('*.md'))]:
            text = md.read_text(encoding='utf-8')
            for referenced in set(re.findall(r'lucide:[a-z0-9-]+', text)):
                self.assertIn(referenced, dart_keys, f'{md.name} references unknown icon {referenced}')


if __name__ == '__main__':
    unittest.main()
