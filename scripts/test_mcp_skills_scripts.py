import contextlib
import io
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
    icons_dir = ROOT / 'lib/src/national_focus'
    sources = [icons_dir / 'national_focus_icons.dart', *sorted(icons_dir.glob('national_focus_icons_*_part.dart'))]
    text = ''.join(source.read_text(encoding='utf-8') for source in sources)
    return set(re.findall(r"key:\s*'(lucide:[a-z0-9-]+)'", text))


class McpSkillsScriptsTest(unittest.TestCase):
    def test_sync_mcp_skills_only_bundles_allowlisted_skills(self):
        skills = sync_mcp_skills.collect_skills()
        self.assertEqual(
            [s['slug'] for s in skills],
            ['better-national-focus', 'personal-memory'],
        )
        national_focus, personal_memory = skills
        self.assertEqual(
            [ref['path'] for ref in national_focus['references']],
            [
                'references/card-design.md',
                'references/card-patterns.md',
                'references/tree-and-recovery.md',
            ],
        )
        self.assertEqual(
            [ref['path'] for ref in personal_memory['references']],
            [
                'references/anti-sediment.md',
                'references/cold-start-grill.md',
                'references/writing-examples.md',
            ],
        )

    def test_sync_mcp_skills_uri_shape_for_every_bundled_skill(self):
        for skill in sync_mcp_skills.collect_skills():
            slug = skill['slug']
            self.assertEqual(skill['uri'], f'pacta://skills/{slug}/SKILL.md')
            self.assertTrue(skill['skill_md'].startswith('---\n'), f'{slug} frontmatter')
            self.assertIn('\nname: ' + slug, skill['skill_md'])
            for ref in skill['references']:
                self.assertEqual(ref['uri'], f"pacta://skills/{slug}/{ref['path']}")
                self.assertTrue(ref['path'].startswith('references/'))
                self.assertTrue(ref['path'].endswith('.md'))

    def test_sync_mcp_skills_check_succeeds(self):
        self.assertEqual(sync_mcp_skills.main(['--check']), 0)

    def test_sync_mcp_skills_check_detects_drift(self):
        with tempfile.TemporaryDirectory() as tmp:
            stale = Path(tmp) / 'skills_bundle.ts'
            stale.write_text('// stale bundle\n', encoding='utf-8')
            original = sync_mcp_skills.TARGET
            sync_mcp_skills.TARGET = stale
            try:
                with contextlib.redirect_stderr(io.StringIO()):
                    self.assertEqual(sync_mcp_skills.main(['--check']), 1)
            finally:
                sync_mcp_skills.TARGET = original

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

    def test_skills_document_national_focus_groups_and_mcp_group_tools(self):
        """The bundled skill must teach the 国策组 model and its MCP write surface."""
        skill_root = ROOT / 'skills/better-national-focus'
        skill = (skill_root / 'SKILL.md').read_text(encoding='utf-8')
        for tool in (
            'create_national_focus_group',
            'update_national_focus_group',
            'set_national_focus_group_members',
            'disband_national_focus_group',
        ):
            self.assertIn(tool, skill, f'SKILL.md must document {tool}')
        self.assertIn('国策组', skill)
        self.assertIn('allowed_failures', skill)

        tree_reference = (skill_root / 'references/tree-and-recovery.md').read_text(encoding='utf-8')
        for phrase in ('allowed_failures', 'cascade_source_group_id', 'Q10', 'pending_today_confirmation'):
            self.assertIn(phrase, tree_reference, f'tree-and-recovery.md must cover {phrase}')

        workflow = (ROOT / 'skills/pacta-workflow/SKILL.md').read_text(encoding='utf-8')
        self.assertIn('国策组', workflow)
        self.assertIn('batch_mutate_national_focus', workflow)

        bundle = (ROOT / 'supabase/functions/national-focus-mcp/skills_bundle.ts').read_text(encoding='utf-8')
        self.assertIn('create_national_focus_group', bundle)
        self.assertIn('member_card_ids', bundle)

    def test_skills_document_card_edit_history_and_single_batch_temp_ids(self):
        """The bundled skill must teach the C14 edit-history read tool and C9 temp_id batching."""
        skill_root = ROOT / 'skills/better-national-focus'
        skill = (skill_root / 'SKILL.md').read_text(encoding='utf-8')
        self.assertIn(
            'list_national_focus_card_edits',
            skill,
            'SKILL.md must tell the agent to read the hidden edit history before substantive changes',
        )
        self.assertIn(
            'temp_id',
            skill,
            'SKILL.md must document single-batch temp_id instead of the old two-batch workaround',
        )
        # The old two-batch instruction must be gone: it contradicts the writer.
        self.assertNotIn(
            '第一批',
            skill,
            'SKILL.md must not tell the agent to split creates into a first batch',
        )

        card_design = (skill_root / 'references/card-design.md').read_text(encoding='utf-8')
        self.assertIn('list_national_focus_card_edits', card_design)
        self.assertIn('changed_fields', card_design)

        tree_reference = (skill_root / 'references/tree-and-recovery.md').read_text(encoding='utf-8')
        self.assertIn('temp_id', tree_reference)

        workflow = (ROOT / 'skills/pacta-workflow/SKILL.md').read_text(encoding='utf-8')
        self.assertIn('temp_id', workflow)
        self.assertIn('list_national_focus_card_edits', workflow)

        bundle = (ROOT / 'supabase/functions/national-focus-mcp/skills_bundle.ts').read_text(encoding='utf-8')
        self.assertIn('list_national_focus_card_edits', bundle)
        self.assertIn('temp_id', bundle)

    def test_personal_memory_skill_documents_modes_contracts_and_limits(self):
        """The bundled personal-memory skill must carry all three modes and five writing rules."""
        skill_root = ROOT / 'skills/personal-memory'
        skill = (skill_root / 'SKILL.md').read_text(encoding='utf-8')

        # Tool surface the skill coordinates with.
        for tool in (
            'get_personal_memory_index',
            'get_personal_memory_entries',
            'mutate_personal_memory',
            'memory_changed',
        ):
            self.assertIn(tool, skill, f'SKILL.md must document {tool}')
        # Confirmation gate and CAS recovery.
        self.assertIn('expected_memory_revision', skill)
        # Three modes.
        for mode in ('深度梳理', '轻量增量', '修剪'):
            self.assertIn(mode, skill, f'SKILL.md must name the {mode} mode')
        # Five writing rules.
        for rule in (
            'when_to_read',
            'core_summary',
            'constraint',
            'pattern',
            'phase',
            'preference',
        ):
            self.assertIn(rule, skill, f'SKILL.md must document {rule}')
        # Sensitive-content sovereignty and the default clinical/medication ban.
        self.assertIn('临床诊断', skill)
        self.assertIn('用药', skill)
        self.assertIn('云端', skill)
        self.assertIn('第三方', skill)
        # No live snapshot state caching.
        self.assertIn('国策树', skill)

        cold_start = (skill_root / 'references/cold-start-grill.md').read_text(encoding='utf-8')
        for phrase in ('frontier', '推荐答案', '共同理解', 'design tree'):
            self.assertIn(phrase, cold_start, f'cold-start-grill.md must cover {phrase}')

        anti_sediment = (skill_root / 'references/anti-sediment.md').read_text(encoding='utf-8')
        for phrase in ('health_hints', 'phase', '合并', '删除'):
            self.assertIn(phrase, anti_sediment, f'anti-sediment.md must cover {phrase}')

        bundle = (ROOT / 'supabase/functions/national-focus-mcp/skills_bundle.ts').read_text(encoding='utf-8')
        self.assertIn('personal-memory', bundle)
        self.assertIn('get_personal_memory_index', bundle)


if __name__ == '__main__':
    unittest.main()
