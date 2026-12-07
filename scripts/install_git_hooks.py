#!/usr/bin/env python3
"""Install the tracked git hooks into a repository's hooks directory.

`.git/hooks/` is machine-local and never tracked, so the hook scripts live in
`scripts/hooks/` and the hygiene checker stays in `scripts/`. This installer
copies them verbatim, keeping the commit-msg guard, the pre-commit guard and
`check_repository_hygiene.py` in sync with the tracked sources.

Exit codes
  0  hooks installed or already up to date
  2  the repository or a tracked hook source could not be read
"""

import argparse
import os
from pathlib import Path
import subprocess
import sys

SHELL_HOOKS = (
    ('scripts/hooks/pre-commit', 'pre-commit'),
    ('scripts/hooks/commit-msg', 'commit-msg'),
)
CHECKERS = (
    ('scripts/check_repository_hygiene.py', 'check_repository_hygiene.py'),
    ('scripts/check_commit_msg.py', 'check_commit_msg.py'),
)


def git_output(repo, *arguments):
    """Return git stdout for a successful command, or None."""
    try:
        completed = subprocess.run(
            ['git', '-C', str(repo), *arguments],
            stdout=subprocess.PIPE,
            stderr=subprocess.PIPE,
            check=False,
        )
    except OSError:
        return None
    if completed.returncode != 0:
        return None
    output = completed.stdout.decode('utf-8', 'replace').strip()
    return output or None


def hooks_directory(repo):
    """Return the hook directory git will use, honoring core.hooksPath."""
    absolute = git_output(
        repo, 'rev-parse', '--path-format=absolute', '--git-path', 'hooks'
    )
    if absolute is not None:
        return Path(absolute)
    relative = git_output(repo, 'rev-parse', '--git-path', 'hooks')
    if relative is None:
        return None
    return (repo / relative).resolve()


def install(source, target, normalize_shell_lf=False):
    """Copy source to target when their bytes differ; return 'installed' or 'current'."""
    payload = source.read_bytes()
    if normalize_shell_lf:
        payload = payload.replace(b'\r\n', b'\n').replace(b'\r', b'\n')
    if target.is_file() and target.read_bytes() == payload:
        return 'current'
    target.parent.mkdir(parents=True, exist_ok=True)
    temporary = target.with_name(target.name + '.install.tmp')
    temporary.write_bytes(payload)
    os.replace(temporary, target)
    try:
        os.chmod(target, 0o755)
    except OSError:
        pass
    return 'installed'


def main(argv=None):
    parser = argparse.ArgumentParser(
        description='Install the tracked Pacta git hooks into a repository.',
    )
    parser.add_argument(
        '--repo',
        default=None,
        help='target repository (default: the repository containing this script)',
    )
    arguments = parser.parse_args(argv)

    source_root = Path(__file__).resolve().parents[1]
    target_repo = (
        Path(arguments.repo).resolve()
        if arguments.repo
        else source_root
    )
    if not (target_repo / '.git').exists():
        print(
            'install hooks: not a git repository: {}'.format(target_repo),
            file=sys.stderr,
        )
        return 2

    hooks_dir = hooks_directory(target_repo)
    if hooks_dir is None:
        print(
            'install hooks: cannot resolve the hooks directory of {}'.format(
                target_repo
            ),
            file=sys.stderr,
        )
        return 2

    installed = 0
    current = 0
    for relative_source, name in SHELL_HOOKS:
        source = source_root / relative_source
        if not source.is_file():
            print(
                'install hooks: missing tracked hook template: {}'.format(source),
                file=sys.stderr,
            )
            return 2
        result = install(source, hooks_dir / name, normalize_shell_lf=True)
        if result == 'installed':
            installed += 1
            print('installed {} -> {}'.format(relative_source, hooks_dir / name))
        else:
            current += 1
            print('up to date {} -> {}'.format(relative_source, hooks_dir / name))

    for relative_checker, checker_name in CHECKERS:
        checker_source = source_root / relative_checker
        if not checker_source.is_file():
            print(
                'install hooks: missing tracked checker: {}'.format(checker_source),
                file=sys.stderr,
            )
            return 2
        result = install(checker_source, hooks_dir / checker_name)
        if result == 'installed':
            installed += 1
            print(
                'installed {} -> {}'.format(
                    relative_checker, hooks_dir / checker_name
                )
            )
        else:
            current += 1
            print(
                'up to date {} -> {}'.format(
                    relative_checker, hooks_dir / checker_name
                )
            )

    print(
        'install hooks: {} installed, {} already current (hooks dir: {})'.format(
            installed, current, hooks_dir
        )
    )
    return 0


if __name__ == '__main__':
    sys.exit(main())
