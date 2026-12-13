#!/usr/bin/env python3
"""Fail when Supabase migration filenames violate naming or prefix uniqueness."""

import argparse
import re
import sys
from collections import defaultdict
from pathlib import Path

MIGRATION_NAME_PATTERN = re.compile(r'^(\d{12,14})_([a-z0-9_]+)\.sql$')


def check_migrations_dir(migrations_dir):
    """Return a list of error strings for invalid or colliding migrations."""
    migrations_dir = Path(migrations_dir)
    if not migrations_dir.is_dir():
        return ['missing migrations directory: {}'.format(migrations_dir)]

    errors = []
    by_prefix = defaultdict(list)
    entries = sorted(p for p in migrations_dir.iterdir() if p.is_file())
    if not entries:
        return ['no migration files found in {}'.format(migrations_dir)]

    for entry in entries:
        match = MIGRATION_NAME_PATTERN.match(entry.name)
        if not match:
            errors.append(
                'invalid migration filename {!r}: expected YYYYMMDDNNNN_slug.sql '
                '(12-14 digits + lowercase snake_case)'.format(entry.name)
            )
            continue
        by_prefix[match.group(1)].append(entry.name)

    for prefix, names in sorted(by_prefix.items()):
        if len(names) > 1:
            errors.append(
                'duplicate migration timestamp prefix {}: {}'.format(
                    prefix, ', '.join(sorted(names))
                )
            )
    return errors


def main(argv=None):
    parser = argparse.ArgumentParser(
        description='Validate Supabase migration filenames and unique prefixes.'
    )
    parser.add_argument(
        '--dir',
        default=str(Path(__file__).resolve().parents[1] / 'supabase' / 'migrations'),
        help='Migrations directory to check.',
    )
    args = parser.parse_args(argv)
    errors = check_migrations_dir(args.dir)
    if errors:
        for err in errors:
            print('check_supabase_migrations: {}'.format(err), file=sys.stderr)
        return 1
    count = len(list(Path(args.dir).glob('*.sql')))
    print('supabase migrations: OK ({} file(s), unique prefixes)'.format(count))
    return 0


if __name__ == '__main__':
    sys.exit(main())
