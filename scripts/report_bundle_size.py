#!/usr/bin/env python3
"""Report Pacta's packaged asset payload and flag known-doomed assets.

The Android SDK is not available on every dev machine, so this measures the
`flutter build windows --release` bundle instead: `flutter_assets` is the same
payload (fonts, icon fonts, fixtures, holiday tables) the Android APK ships.
Run it after a release build:

    flutter build windows --release
    python scripts/report_bundle_size.py

Exit code 1 when the payload exceeds the budget, so CI can fail on a regression.
"""

from __future__ import annotations

import subprocess
import sys
from pathlib import Path

REPO = Path(__file__).resolve().parents[1]

# `flutter build windows` writes here on all hosts.
ASSETS = REPO / 'build' / 'windows' / 'x64' / 'runner' / 'Release' / 'data' / 'flutter_assets'

# Above this the bundle is considered regressed. Today's baseline is ~35 MB,
# of which 23 MB is the three MiSans weights; see the report below.
BUDGET_BYTES = 24 * 1024 * 1024


def tree_sizes(root: Path) -> list[tuple[int, Path]]:
    sizes: dict[Path, int] = {}
    for path in root.rglob('*'):
        if not path.is_file():
            continue
        size = path.stat().st_size
        for parent in [path, *path.parents]:
            if parent == root.parent:
                break
            sizes[parent] = sizes.get(parent, 0) + size
    return sorted(((size, path) for path, size in sizes.items()), reverse=True)


def total(root: Path) -> int:
    return sum(path.stat().st_size for path in root.rglob('*') if path.is_file())


def mb(byte_count: int) -> str:
    return f'{byte_count / 1024 / 1024:6.2f} MB'


def main() -> int:
    if not ASSETS.is_dir():
        print(f'No release bundle at {ASSETS}', file=sys.stderr)
        print('Run `flutter build windows --release` first.', file=sys.stderr)
        return 2

    payload = total(ASSETS)
    print(f'flutter_assets: {mb(payload)}')
    print()

    for size, path in tree_sizes(ASSETS)[:12]:
        if path.is_file():
            continue
        print(f'{mb(size)}  {path.relative_to(ASSETS)}')

    print()
    fonts = ASSETS / 'assets' / 'fonts'
    if fonts.is_dir():
        weights = sorted(fonts.glob('MiSans-*.ttf'))
        weight_bytes = sum(f.stat().st_size for f in weights)
        print(f'MiSans weights: {len(weights)} files, {mb(weight_bytes)}')
        for weight in weights:
            print(f'{mb(weight.stat().st_size)}  {weight.name}')

    packages = ASSETS / 'packages'
    if packages.is_dir():
        for package in sorted(packages.iterdir()):
            print(f'{mb(total(package))}  packages/{package.name}')

    fixture = ASSETS / 'assets' / 'fixtures' / 'national_focus_tree' / 'reference_v13_8_18.json'
    print()
    if fixture.is_file():
        # Also read by test/support + integration_test on device via rootBundle,
        # so this fixture is a deliberate release asset, not a leak.
        print(f'fixture packaged (on-device canvas gesture test): {mb(fixture.stat().st_size)} {fixture.name}')
    else:
        print('fixture missing from bundle: on-device gesture test cannot load it')

    if payload > BUDGET_BYTES:
        print(f'\nFAIL: {mb(payload)} exceeds the {mb(BUDGET_BYTES)} budget.')
        return 1
    print(f'\nOK: {mb(payload)} is within the {mb(BUDGET_BYTES)} budget.')
    return 0


if __name__ == '__main__':
    sys.exit(main())
