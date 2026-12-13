#!/usr/bin/env python3
"""Run a local SQL file against the configured Supabase project via Management API.

Reads SUPABASE_URL and SUPABASE_ACCESS_TOKEN from process environment or `.env`,
never prints secrets, and exits non-zero on config, HTTP, or SQL errors.
"""

import argparse
import json
import os
import sys
import urllib.error
import urllib.parse
import urllib.request
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parents[1]
DEFAULT_ENV_FILE = REPO_ROOT / '.env'
MANAGEMENT_BASE = 'https://api.supabase.com/v1'


def parse_env_file(path):
    """Parse KEY=VALUE lines from `.env`, stripping matching outer quotes."""
    values = {}
    env_path = Path(path)
    if not env_path.is_file():
        return values
    for raw_line in env_path.read_text(encoding='utf-8').splitlines():
        line = raw_line.strip()
        if not line or line.startswith('#') or '=' not in line:
            continue
        key, raw_value = line.split('=', 1)
        key = key.strip()
        if not key:
            continue
        val = raw_value.strip()
        if len(val) >= 2 and val[0] == val[-1] and val[0] in ('"', "'"):
            val = val[1:-1]
        elif ' #' in val:
            val = val.split(' #', 1)[0].rstrip()
        values[key] = val
    return values


def resolve_credentials(env_file=DEFAULT_ENV_FILE, environ=None):
    """Return `(project_ref, access_token)` from env or `.env`."""
    env_map = environ if environ is not None else os.environ
    file_map = parse_env_file(env_file)

    def pick(name):
        return (env_map.get(name) or file_map.get(name) or '').strip()

    url = pick('SUPABASE_URL')
    token = pick('SUPABASE_ACCESS_TOKEN')
    parsed = urllib.parse.urlsplit(url)
    if parsed.scheme != 'https' or not parsed.hostname:
        raise ValueError('invalid or missing SUPABASE_URL')
    ref = parsed.hostname.split('.')[0].strip()
    if not ref:
        raise ValueError('could not parse project ref from SUPABASE_URL')
    if not token:
        raise ValueError('missing SUPABASE_ACCESS_TOKEN in env or .env')
    return ref, token


def execute_sql(
    sql_text,
    *,
    project_ref,
    access_token,
    timeout=120,
    opener=urllib.request.urlopen,
):
    """Execute `sql_text` via Supabase Management API database/query endpoint."""
    endpoint = '{}/projects/{}/database/query'.format(MANAGEMENT_BASE, project_ref)
    body = json.dumps({'query': sql_text}).encode('utf-8')
    req = urllib.request.Request(
        endpoint,
        data=body,
        method='POST',
        headers={
            'Authorization': 'Bearer {}'.format(access_token),
            'Content-Type': 'application/json',
            'User-Agent': 'pacta-sql-runner',
        },
    )
    try:
        with opener(req, timeout=timeout) as resp:
            raw = resp.read().decode('utf-8', errors='replace')
            return json.loads(raw) if raw.strip() else None
    except urllib.error.HTTPError as err:
        detail = ''
        try:
            detail = err.read().decode('utf-8', errors='replace').strip()
        except Exception:
            detail = ''
        raise RuntimeError(
            'Supabase SQL HTTP {}: {}'.format(err.code, detail or err.reason)
        ) from None


def main(argv=None):
    parser = argparse.ArgumentParser(
        description='Execute a SQL file against Supabase Management API.'
    )
    parser.add_argument('--file', required=True, help='Path to the SQL file.')
    parser.add_argument(
        '--env-file',
        default=str(DEFAULT_ENV_FILE),
        help='Path to .env file (default: repo root .env).',
    )
    parser.add_argument(
        '--timeout',
        type=int,
        default=120,
        help='HTTP timeout in seconds (default: 120).',
    )
    parser.add_argument(
        '--json',
        action='store_true',
        help='Print raw JSON response from Management API.',
    )
    args = parser.parse_args(argv)

    sql_path = Path(args.file)
    if not sql_path.is_file():
        print('run_supabase_sql: file not found: {}'.format(sql_path), file=sys.stderr)
        return 2

    try:
        project_ref, access_token = resolve_credentials(args.env_file)
    except ValueError as err:
        print('run_supabase_sql: {}'.format(err), file=sys.stderr)
        return 2

    sql_text = sql_path.read_text(encoding='utf-8')
    try:
        result = execute_sql(
            sql_text,
            project_ref=project_ref,
            access_token=access_token,
            timeout=args.timeout,
        )
    except (RuntimeError, OSError) as err:
        print('run_supabase_sql: {}'.format(err), file=sys.stderr)
        return 1

    if args.json:
        print(json.dumps(result, ensure_ascii=False, indent=2))
    else:
        rows = len(result) if isinstance(result, list) else 0
        print('run_supabase_sql: OK ({}, {} row(s))'.format(sql_path.as_posix(), rows))
    return 0


if __name__ == '__main__':
    sys.exit(main())
