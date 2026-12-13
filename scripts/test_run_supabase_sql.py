#!/usr/bin/env python3
"""Offline tests for scripts/run_supabase_sql.py."""

import io
import json
import sys
import tempfile
import unittest
from pathlib import Path
from unittest import mock

sys.path.insert(0, str(Path(__file__).resolve().parent))
import run_supabase_sql as subject  # noqa: E402


class _FakeResponse:
    def __init__(self, payload):
        self._payload = payload

    def __enter__(self):
        return self

    def __exit__(self, exc_type, exc, tb):
        return False

    def read(self):
        return json.dumps(self._payload).encode('utf-8')


class RunSupabaseSqlTests(unittest.TestCase):
    def test_resolve_credentials_reads_env_file(self):
        with tempfile.TemporaryDirectory() as tmp:
            env_file = Path(tmp) / '.env'
            env_file.write_text(
                'SUPABASE_URL="https://abcdefgh.supabase.co"\n'
                'SUPABASE_ACCESS_TOKEN=sbp_test_token_123\n',
                encoding='utf-8',
            )
            ref, token = subject.resolve_credentials(env_file=env_file, environ={})
            self.assertEqual('abcdefgh', ref)
            self.assertEqual('sbp_test_token_123', token)

    def test_execute_sql_posts_query_with_bearer_header(self):
        captured = {}

        def fake_opener(req, timeout=None):
            captured['url'] = req.full_url
            captured['auth'] = req.headers.get('Authorization')
            captured['body'] = json.loads(req.data.decode('utf-8'))
            captured['timeout'] = timeout
            return _FakeResponse([{'ok': 1}])

        out = subject.execute_sql(
            'select 1;',
            project_ref='myref',
            access_token='sbp_secret',
            timeout=45,
            opener=fake_opener,
        )
        self.assertEqual([{'ok': 1}], out)
        self.assertEqual('https://api.supabase.com/v1/projects/myref/database/query', captured['url'])
        self.assertEqual('Bearer sbp_secret', captured['auth'])
        self.assertEqual({'query': 'select 1;'}, captured['body'])
        self.assertEqual(45, captured['timeout'])

    def test_main_never_prints_token_on_error(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            env_file = root / '.env'
            env_file.write_text(
                'SUPABASE_URL=https://myref.supabase.co\n'
                'SUPABASE_ACCESS_TOKEN=sbp_DO_NOT_LEAK\n',
                encoding='utf-8',
            )
            sql_file = root / 'probe.sql'
            sql_file.write_text('select 1;', encoding='utf-8')

            stderr = io.StringIO()
            with mock.patch.object(
                subject, 'execute_sql', side_effect=RuntimeError('SQL syntax error')
            ), mock.patch('sys.stderr', stderr):
                rc = subject.main(['--file', str(sql_file), '--env-file', str(env_file)])
            self.assertEqual(1, rc)
            self.assertNotIn('sbp_DO_NOT_LEAK', stderr.getvalue())


if __name__ == '__main__':
    unittest.main()
