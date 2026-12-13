#!/usr/bin/env python3
"""Run the project checks through one cross-shell entry point.

PowerShell 5.1 and Git Bash disagree about `&&`, `head`, `rg`, here-docs and
quoting. This script owns the sequence instead: every step is a plain argument
list, so `python scripts/check_all.py --fast` works unchanged in any shell.

`--fast` runs the cheap static layers first (hygiene, version sync, generated
skill bundle, Python tooling tests, Node MCP tests, formatting, analyzer,
single-pass static Dart guardrails in `tool/check_dart_guardrails.dart`, and
guardrail self-tests). `--full` adds the complete `flutter test --no-pub` suite.

Exit codes
  0  every check passed
  2  a required tool is missing or Flutter dependencies are not installed
  N  the first failing check's exit code
"""

import argparse
import shutil
import subprocess
import sys
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
MCP_DIR_RELATIVE = Path('supabase/functions/national-focus-mcp')
DART_FORMAT_PATHS = ('lib', 'test', 'integration_test', 'test_driver', 'tool')


def discover_node_mcp_tests(root=ROOT):
    """Return sorted POSIX relative paths for every `*.test.ts` MCP suite."""
    mcp_dir = Path(root) / MCP_DIR_RELATIVE
    if not mcp_dir.is_dir():
        return ()
    return tuple(
        sorted(
            path.relative_to(root).as_posix()
            for path in mcp_dir.glob('*.test.ts')
            if path.is_file()
        )
    )


def run(title, command):
    """Run one check, streaming output; return 0 or its exit code."""
    print('\n==> {}'.format(title))
    print('    {}'.format(' '.join(command)))
    completed = subprocess.run(command, cwd=str(ROOT), check=False)
    if completed.returncode != 0:
        print(
            '\nFAILED: {} (exit {})'.format(title, completed.returncode),
            file=sys.stderr,
        )
    return completed.returncode


def find_tool(name):
    path = shutil.which(name)
    if path is None:
        print(
            'check_all: {} is not on PATH; install it or use an initialized '
            'checkout.'.format(name),
            file=sys.stderr,
        )
    return path


def ensure_flutter_dependencies(flutter):
    """Run one pub get when dependencies are absent; all later steps use --no-pub."""
    if (ROOT / '.dart_tool' / 'package_config.json').is_file():
        return 0
    return run('flutter pub get', [flutter, 'pub', 'get'])


def build_steps(
    *,
    full=False,
    python_executable=sys.executable,
    node='node',
    dart='dart',
    flutter='flutter',
    concurrency=None,
    root=ROOT,
):
    """Build the ordered check command list for `--fast` or `--full`."""
    mcp_tests = discover_node_mcp_tests(root)
    if not mcp_tests:
        raise RuntimeError(
            'no MCP Node tests found under {}'.format(Path(root) / MCP_DIR_RELATIVE)
        )
    steps = [
        (
            'repository hygiene',
            [python_executable, 'scripts/check_repository_hygiene.py'],
        ),
        (
            'supabase migrations',
            [python_executable, 'scripts/check_supabase_migrations.py'],
        ),
        (
            'version sync',
            [python_executable, 'scripts/check_version_sync.py'],
        ),
        (
            'MCP skill bundle',
            [python_executable, 'scripts/sync_mcp_skills.py', '--check'],
        ),
        (
            'Python tooling tests',
            [
                python_executable,
                '-m',
                'unittest',
                'discover',
                '-s',
                'scripts',
                '-p',
                'test_*.py',
            ],
        ),
        ('Node MCP tests', [node, '--test', *mcp_tests]),
        (
            'Dart formatting',
            [
                dart,
                'format',
                '--output=none',
                '--set-exit-if-changed',
                *DART_FORMAT_PATHS,
            ],
        ),
        ('Dart analyzer', [flutter, 'analyze', '--no-pub']),
        (
            'static Dart guardrails',
            [dart, 'run', 'tool/check_dart_guardrails.dart'],
        ),
        (
            'guardrail self-tests',
            [flutter, 'test', '--no-pub', 'test/tool/dart_guardrails_test.dart'],
        ),
    ]
    if full:
        full_tests = [flutter, 'test', '--no-pub']
        if concurrency is not None:
            full_tests.append('--concurrency={}'.format(concurrency))
        steps.append(('full Flutter tests', full_tests))
    return steps


def main(argv=None):
    parser = argparse.ArgumentParser(
        description='Run Pacta checks without shell-specific syntax.',
    )
    parser.add_argument(
        '--concurrency',
        type=int,
        metavar='N',
        help='cap concurrent Flutter test processes (passed to flutter test)',
    )
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument(
        '--fast',
        action='store_true',
        help='static and fast checks only (default)',
    )
    mode.add_argument(
        '--full',
        action='store_true',
        help='also run the complete flutter test suite',
    )
    mode.add_argument(
        '--mcp-tests-only',
        action='store_true',
        help='run only the auto-discovered Node MCP contract tests',
    )
    arguments = parser.parse_args(argv)
    if arguments.concurrency is not None and arguments.concurrency < 1:
        parser.error('--concurrency must be a positive integer')

    started = time.monotonic()
    if arguments.mcp_tests_only:
        node = find_tool('node')
        if node is None:
            return 2
        mcp_tests = discover_node_mcp_tests(ROOT)
        if not mcp_tests:
            print(
                'check_all: no MCP Node tests found under {}'.format(
                    ROOT / MCP_DIR_RELATIVE
                ),
                file=sys.stderr,
            )
            return 2
        print('Pacta checks: mcp-tests-only ({} suite(s))'.format(len(mcp_tests)))
        code = run('Node MCP tests', [node, '--test', *mcp_tests])
        if code != 0:
            return code
        elapsed = time.monotonic() - started
        print('\nAll checks passed in {:.1f}s'.format(elapsed))
        return 0

    print('Pacta checks: {}'.format('full' if arguments.full else 'fast'))

    node = find_tool('node')
    dart = find_tool('dart')
    flutter = find_tool('flutter')
    if node is None or dart is None or flutter is None:
        return 2
    pub = ensure_flutter_dependencies(flutter)
    if pub != 0:
        return pub

    steps = build_steps(
        full=arguments.full,
        python_executable=sys.executable,
        node=node,
        dart=dart,
        flutter=flutter,
        concurrency=arguments.concurrency,
    )

    for title, command in steps:
        code = run(title, command)
        if code != 0:
            return code

    elapsed = time.monotonic() - started
    print('\nAll checks passed in {:.1f}s'.format(elapsed))
    return 0


if __name__ == '__main__':
    sys.exit(main())
