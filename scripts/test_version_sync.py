#!/usr/bin/env python3
"""Tests for scripts/check_version_sync.py and check_all.py gate wiring."""

import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SCRIPT = Path(__file__).with_name('check_version_sync.py')


def write_valid_fixture(repo: Path, version: str = '9.8.7+6') -> None:
    short, build = version.split('+', 1)
    major, minor, patch = short.split('.')
    files = {
        'pubspec.yaml': f'name: pacta\nversion: {version}\n',
        'lib/src/profile/about_pacta_page.dart': (
            f"const String pactaAppVersion = '{version}';\n"
        ),
        'windows/runner/Runner.rc': (
            '#if defined(FLUTTER_VERSION_MAJOR) && defined(FLUTTER_VERSION_MINOR) '
            '&& defined(FLUTTER_VERSION_PATCH) && defined(FLUTTER_VERSION_BUILD)\n'
            '#define VERSION_AS_NUMBER FLUTTER_VERSION_MAJOR,FLUTTER_VERSION_MINOR,'
            'FLUTTER_VERSION_PATCH,FLUTTER_VERSION_BUILD\n'
            '#else\n'
            f'#define VERSION_AS_NUMBER {major},{minor},{patch},{build}\n'
            '#endif\n\n'
            '#if defined(FLUTTER_VERSION)\n'
            '#define VERSION_AS_STRING FLUTTER_VERSION\n'
            '#else\n'
            f'#define VERSION_AS_STRING "{version}"\n'
            '#endif\n'
        ),
        'windows/packaging/pacta.iss': (
            '#ifndef MyAppVersion\n'
            f'  #define MyAppVersion "{short}"\n'
            '#endif\n'
        ),
        'README.md': (
            f'[![version](https://img.shields.io/badge/version-{short}%2B{build}-blue)]'
            '(pubspec.yaml)\n'
        ),
        'README.en.md': (
            f'[![version](https://img.shields.io/badge/version-{short}%2B{build}-blue)]'
            '(pubspec.yaml)\n'
        ),
    }
    for rel_path, content in files.items():
        target = repo / rel_path
        target.parent.mkdir(parents=True, exist_ok=True)
        target.write_text(content, encoding='utf-8')


class VersionSyncTest(unittest.TestCase):
    def setUp(self) -> None:
        self._temporary = tempfile.TemporaryDirectory()
        self.addCleanup(self._temporary.cleanup)
        self.repo = Path(self._temporary.name) / 'repo'
        self.repo.mkdir()
        write_valid_fixture(self.repo)

    def run_checker(self, repo: Path | None = None) -> tuple[int, str, str]:
        command = [sys.executable, str(SCRIPT)]
        if repo is not None:
            command.extend(['--repo', str(repo)])
        completed = subprocess.run(
            command,
            capture_output=True,
            check=False,
        )
        return (
            completed.returncode,
            completed.stdout.decode('utf-8', 'replace'),
            completed.stderr.decode('utf-8', 'replace'),
        )

    def test_valid_baseline_passes(self) -> None:
        code, stdout, stderr = self.run_checker(self.repo)
        self.assertEqual(code, 0, stderr)
        self.assertIn('OK', stdout)
        self.assertIn('9.8.7+6', stdout)

    def test_real_repository_passes(self) -> None:
        code, stdout, stderr = self.run_checker()
        self.assertEqual(code, 0, stderr)
        self.assertIn('OK', stdout)

    def test_about_pacta_page_drift_fails(self) -> None:
        target = self.repo / 'lib/src/profile/about_pacta_page.dart'
        target.write_text("const String pactaAppVersion = '9.8.7+5';\n", encoding='utf-8')

        code, _stdout, stderr = self.run_checker(self.repo)
        self.assertEqual(code, 1)
        self.assertIn('lib/src/profile/about_pacta_page.dart', stderr)
        self.assertIn('9.8.7+6', stderr)

    def test_runner_rc_version_as_number_drift_fails(self) -> None:
        target = self.repo / 'windows/runner/Runner.rc'
        target.write_text(
            target.read_text(encoding='utf-8').replace('9,8,7,6', '9,8,7,5'),
            encoding='utf-8',
        )

        code, _stdout, stderr = self.run_checker(self.repo)
        self.assertEqual(code, 1)
        self.assertIn('windows/runner/Runner.rc', stderr)
        self.assertIn('VERSION_AS_NUMBER', stderr)

    def test_runner_rc_version_as_string_drift_fails(self) -> None:
        target = self.repo / 'windows/runner/Runner.rc'
        target.write_text(
            target.read_text(encoding='utf-8').replace('"9.8.7+6"', '"9.8.7+5"'),
            encoding='utf-8',
        )

        code, _stdout, stderr = self.run_checker(self.repo)
        self.assertEqual(code, 1)
        self.assertIn('windows/runner/Runner.rc', stderr)
        self.assertIn('VERSION_AS_STRING', stderr)

    def test_pacta_iss_drift_fails(self) -> None:
        target = self.repo / 'windows/packaging/pacta.iss'
        target.write_text('#define MyAppVersion "9.8.6"\n', encoding='utf-8')

        code, _stdout, stderr = self.run_checker(self.repo)
        self.assertEqual(code, 1)
        self.assertIn('windows/packaging/pacta.iss', stderr)
        self.assertIn('MyAppVersion', stderr)

    def test_pacta_iss_with_build_suffix_fails(self) -> None:
        target = self.repo / 'windows/packaging/pacta.iss'
        target.write_text('#define MyAppVersion "9.8.7+6"\n', encoding='utf-8')

        code, _stdout, stderr = self.run_checker(self.repo)
        self.assertEqual(code, 1)
        self.assertIn('windows/packaging/pacta.iss', stderr)

    def test_readme_badge_drift_fails(self) -> None:
        target = self.repo / 'README.md'
        target.write_text(
            '[![version](https://img.shields.io/badge/version-9.8.6%2B6-blue)](pubspec.yaml)\n',
            encoding='utf-8',
        )

        code, _stdout, stderr = self.run_checker(self.repo)
        self.assertEqual(code, 1)
        self.assertIn('README.md', stderr)

    def test_readme_en_badge_drift_fails(self) -> None:
        target = self.repo / 'README.en.md'
        target.write_text(
            '[![version](https://img.shields.io/badge/version-9.8.7%2B5-blue)](pubspec.yaml)\n',
            encoding='utf-8',
        )

        code, _stdout, stderr = self.run_checker(self.repo)
        self.assertEqual(code, 1)
        self.assertIn('README.en.md', stderr)

    def test_missing_pubspec_version_fails(self) -> None:
        (self.repo / 'pubspec.yaml').write_text('name: pacta\n', encoding='utf-8')

        code, _stdout, stderr = self.run_checker(self.repo)
        self.assertEqual(code, 1)
        self.assertIn('pubspec.yaml', stderr)

    def test_missing_target_file_fails(self) -> None:
        (self.repo / 'windows/packaging/pacta.iss').unlink()

        code, _stdout, stderr = self.run_checker(self.repo)
        self.assertEqual(code, 1)
        self.assertIn('windows/packaging/pacta.iss', stderr)

    def test_check_all_wires_version_sync_and_all_mcp_tests(self) -> None:
        sys.path.insert(0, str(ROOT / 'scripts'))
        try:
            import check_all
        finally:
            sys.path.pop(0)

        fast_steps = dict(check_all.build_steps(full=False, python_executable='python'))
        self.assertIn('version sync', fast_steps)
        self.assertEqual(
            ['python', 'scripts/check_version_sync.py'],
            fast_steps['version sync'],
        )
        self.assertIn('Node MCP tests', fast_steps)
        mcp_cmd = fast_steps['Node MCP tests']
        self.assertIn('supabase/functions/national-focus-mcp/handler.test.ts', mcp_cmd)
        self.assertIn('supabase/functions/national-focus-mcp/history.test.ts', mcp_cmd)
        self.assertIn('supabase/functions/national-focus-mcp/card_edits.test.ts', mcp_cmd)
        self.assertNotIn('full Flutter tests', fast_steps)

        full_steps = dict(check_all.build_steps(full=True, python_executable='python'))
        self.assertIn('version sync', full_steps)
        self.assertIn('full Flutter tests', full_steps)


if __name__ == '__main__':
    unittest.main()
