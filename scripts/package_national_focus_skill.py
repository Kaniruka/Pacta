#!/usr/bin/env python3
"""Build a reproducible, credential-free Pacta skill ZIP (stdlib only)."""
import argparse
import hashlib
from pathlib import Path
from zipfile import ZIP_STORED, ZipFile, ZipInfo

DEFAULT_SKILL = 'better-national-focus'


def discover_skill_files(source: Path) -> list[str]:
    """Return deterministic allowlisted Markdown paths under `source`."""
    skill_md = source / 'SKILL.md'
    if not skill_md.is_file():
        raise FileNotFoundError(f'Missing required skill file: {skill_md}')
    files = ['SKILL.md']
    refs_dir = source / 'references'
    if refs_dir.is_dir():
        for ref in sorted(refs_dir.glob('*.md'), key=lambda item: item.name):
            files.append(f'references/{ref.name}')
    return files


def package_skill(skill_name: str, output_dir: Path, skills_root: Path | None = None) -> tuple[Path, Path, str]:
    root = skills_root or (Path(__file__).resolve().parents[1] / 'skills')
    source = root / skill_name
    # Explicit allowlist (SKILL.md + references/*.md) excludes credentials, caches and editor files.
    files = discover_skill_files(source)
    payloads = [(rel, (source / rel).read_bytes()) for rel in files]
    output_dir.mkdir(parents=True, exist_ok=True)
    archive = output_dir / f'{skill_name}.zip'
    with ZipFile(archive, 'w', compression=ZIP_STORED) as bundle:
        for rel, data in payloads:
            entry = ZipInfo(f'{skill_name}/{rel}', date_time=(1980, 1, 1, 0, 0, 0))
            entry.create_system = 3
            entry.external_attr = 0o100644 << 16
            bundle.writestr(entry, data)
    digest = hashlib.sha256(archive.read_bytes()).hexdigest()
    checksum = archive.with_suffix('.zip.sha256')
    checksum.write_text(f'{digest}  {archive.name}\n', encoding='ascii')
    return archive, checksum, digest


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--skill', default=DEFAULT_SKILL)
    parser.add_argument('--output', type=Path, default=Path('build/skills'))
    args = parser.parse_args()
    archive, checksum, digest = package_skill(args.skill, args.output)
    print(f'{archive}\n{checksum}\nSHA-256: {digest}')


if __name__ == '__main__':
    main()
