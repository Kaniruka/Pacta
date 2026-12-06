#!/usr/bin/env python3
"""Verify that all five version-sync locations match pubspec.yaml.

`pubspec.yaml` (`version: MAJOR.MINOR.PATCH+BUILD`) is the single source of
truth. This check enforces parity across:
  1. `lib/src/profile/about_pacta_page.dart` (`pactaAppVersion`)
  2. `windows/runner/Runner.rc` (`#else` fallback `VERSION_AS_NUMBER` and
     `VERSION_AS_STRING`)
  3. `windows/packaging/pacta.iss` (`MyAppVersion`, `MAJOR.MINOR.PATCH` only)
  4. `README.md` (top shields.io version badge)
  5. `README.en.md` (top shields.io version badge)

Exit codes
  0  every location matches `pubspec.yaml`
  1  missing file, malformed version, or drift detected
"""
from __future__ import annotations

import argparse
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]

PUBSPEC_VERSION_RE = re.compile(
    r'^version:\s*(\d+)\.(\d+)\.(\d+)\+(\d+)\b',
    re.MULTILINE,
)
ABOUT_VERSION_RE = re.compile(
    r"""const\s+String\s+pactaAppVersion\s*=\s*['"]([^'"]+)['"]\s*;""",
)
ELSE_BLOCK_RE = re.compile(
    r'^\s*#else\b(.*?)^\s*#endif\b',
    re.MULTILINE | re.DOTALL,
)
RUNNER_NUMBER_RE = re.compile(
    r'^\s*#define\s+VERSION_AS_NUMBER\s+([^\r\n]+?)\s*$',
    re.MULTILINE,
)
RUNNER_STRING_RE = re.compile(
    r'^\s*#define\s+VERSION_AS_STRING\s+"([^"]+)"',
    re.MULTILINE,
)
ISS_VERSION_RE = re.compile(
    r'^\s*#define\s+MyAppVersion\s+"([^"]+)"',
    re.MULTILINE,
)
README_BADGE_RE = re.compile(
    r'https://img\.shields\.io/badge/version-([^\s\)]+?)-[A-Za-z0-9_]+',
)


def _read_text(repo: Path, relative_path: str, violations: list[str]) -> str | None:
    target = repo / relative_path
    if not target.is_file():
        violations.append(f'{relative_path}: file not found')
        return None
    return target.read_text(encoding='utf-8')


def check_version_sync(repo: Path) -> tuple[str | None, list[str]]:
    """Return `(full_version, violations)` for the given repository root."""
    violations: list[str] = []
    pubspec_text = _read_text(repo, 'pubspec.yaml', violations)
    if pubspec_text is None:
        return None, violations

    match = PUBSPEC_VERSION_RE.search(pubspec_text)
    if match is None:
        return None, [
            'pubspec.yaml: missing version in MAJOR.MINOR.PATCH+BUILD format'
        ]

    major, minor, patch, build = match.groups()
    short_version = f'{major}.{minor}.{patch}'
    full_version = f'{short_version}+{build}'
    rc_number = f'{major},{minor},{patch},{build}'
    badge_version = f'{short_version}%2B{build}'

    # 1. lib/src/profile/about_pacta_page.dart
    about_path = 'lib/src/profile/about_pacta_page.dart'
    about_text = _read_text(repo, about_path, violations)
    if about_text is not None:
        about_match = ABOUT_VERSION_RE.search(about_text)
        if about_match is None:
            violations.append(
                f'{about_path}: missing pactaAppVersion constant '
                f'(expected {full_version})'
            )
        elif about_match.group(1) != full_version:
            violations.append(
                f'{about_path}: pactaAppVersion is {about_match.group(1)!r}, '
                f'expected {full_version!r}'
            )

    # 2. windows/runner/Runner.rc (#else fallbacks)
    rc_path = 'windows/runner/Runner.rc'
    rc_text = _read_text(repo, rc_path, violations)
    if rc_text is not None:
        else_blocks = ELSE_BLOCK_RE.findall(rc_text)
        found_number = None
        found_string = None
        for block in else_blocks:
            if found_number is None:
                num_match = RUNNER_NUMBER_RE.search(block)
                if num_match is not None:
                    found_number = num_match.group(1).strip()
            if found_string is None:
                str_match = RUNNER_STRING_RE.search(block)
                if str_match is not None:
                    found_string = str_match.group(1).strip()

        if found_number is None:
            violations.append(
                f'{rc_path}: missing #else fallback VERSION_AS_NUMBER '
                f'(expected {rc_number})'
            )
        elif found_number != rc_number:
            violations.append(
                f'{rc_path}: #else VERSION_AS_NUMBER is {found_number!r}, '
                f'expected {rc_number!r}'
            )

        if found_string is None:
            violations.append(
                f'{rc_path}: missing #else fallback VERSION_AS_STRING '
                f'(expected "{full_version}")'
            )
        elif found_string != full_version:
            violations.append(
                f'{rc_path}: #else VERSION_AS_STRING is {found_string!r}, '
                f'expected {full_version!r}'
            )

    # 3. windows/packaging/pacta.iss
    iss_path = 'windows/packaging/pacta.iss'
    iss_text = _read_text(repo, iss_path, violations)
    if iss_text is not None:
        iss_match = ISS_VERSION_RE.search(iss_text)
        if iss_match is None:
            violations.append(
                f'{iss_path}: missing MyAppVersion macro (expected "{short_version}")'
            )
        elif iss_match.group(1) != short_version:
            violations.append(
                f'{iss_path}: MyAppVersion is {iss_match.group(1)!r}, '
                f'expected {short_version!r}'
            )

    # 4 & 5. README.md and README.en.md version badges
    for readme_path in ('README.md', 'README.en.md'):
        readme_text = _read_text(repo, readme_path, violations)
        if readme_text is None:
            continue
        badge_match = README_BADGE_RE.search(readme_text)
        if badge_match is None:
            violations.append(
                f'{readme_path}: missing shields.io version badge '
                f'(expected version-{badge_version})'
            )
        elif badge_match.group(1) != badge_version:
            violations.append(
                f'{readme_path}: version badge is {badge_match.group(1)!r}, '
                f'expected {badge_version!r}'
            )

    return full_version, violations


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        '--repo',
        type=Path,
        default=ROOT,
        help='repository root path (defaults to this checkout)',
    )
    args = parser.parse_args(argv)
    version, violations = check_version_sync(args.repo)
    if violations:
        print('version sync: FAILED', file=sys.stderr)
        for violation in violations:
            print(f'  - {violation}', file=sys.stderr)
        return 1
    print(f'version sync: OK ({version})')
    return 0


if __name__ == '__main__':
    sys.exit(main())
