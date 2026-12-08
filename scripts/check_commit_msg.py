#!/usr/bin/env python3
"""Reject AI attribution trailers in commit messages.

Git passes the proposed message file to the `commit-msg` hook; `--range`
applies the same rule to commits that already exist, so CI can catch a
message that was created before the local hook was installed.

Exit codes
  0  no AI attribution lines
  1  attribution lines found
  2  the message file or git range could not be read
"""

import argparse
from pathlib import Path
import re
import subprocess
import sys

EXIT_CLEAN = 0
EXIT_VIOLATIONS = 1
EXIT_READ_ERROR = 2

# One rule per pattern; the first match on a line is reported and scanning
# stops for that line so a co-author trailer is not counted twice.
ATTRIBUTION_RULES = (
    (
        re.compile(
            r'^\s*Co-Authored-By\s*:\s*.*(?:Claude|Anthropic|Codex|OpenAI|Gemini|Copilot|DeepSeek|Cursor|Antigravity|Windsurf|Aider)',
            re.IGNORECASE,
        ),
        'AI co-author trailer',
    ),
    (
        re.compile(
            r'Generated (?:with|by)\s+\[?(?:Claude(?:\s+Code)?|Codex|Gemini|Copilot|DeepSeek|Cursor|Antigravity|AI\b)',
            re.IGNORECASE,
        ),
        'AI generated-with attribution',
    ),
    (
        re.compile(
            r'^\s*Co-Authored-By\s*:\s*.*noreply@(?:anthropic|openai)\.com',
            re.IGNORECASE,
        ),
        'AI vendor co-author address',
    ),
)


class GitError(Exception):
    """The git range could not be read."""


def attribution_lines(text):
    """Return (line number, line, rule) for every AI attribution line."""
    found = []
    for number, line in enumerate(text.splitlines(), start=1):
        stripped = line.strip()
        # Comment lines are the template's placeholders, not the final message.
        if not stripped or stripped.startswith('#'):
            continue
        for pattern, rule in ATTRIBUTION_RULES:
            if pattern.search(line):
                found.append((number, stripped, rule))
                break
    return found


def read_message_file(path):
    """Return the message text or None when the file cannot be read."""
    try:
        return Path(path).read_text(encoding='utf-8', errors='replace')
    except OSError as error:
        print('commit message: cannot read {}: {}'.format(path, error), file=sys.stderr)
        return None


def git_output(repo, *arguments):
    """Return git stdout, or raise GitError with the first stderr line."""
    try:
        completed = subprocess.run(
            ['git', '-C', str(repo), *arguments],
            stdout=subprocess.PIPE,
            stderr=subprocess.PIPE,
            check=False,
        )
    except OSError as error:
        raise GitError('cannot run git ({})'.format(error)) from error
    if completed.returncode != 0:
        detail = completed.stderr.decode('utf-8', 'replace').strip()
        raise GitError(detail or 'git exited with {}'.format(completed.returncode))
    return completed.stdout.decode('utf-8', 'replace')


def check_message_file(path):
    text = read_message_file(path)
    if text is None:
        return EXIT_READ_ERROR
    found = attribution_lines(text)
    if not found:
        print('commit message: OK')
        return EXIT_CLEAN
    print(
        'commit message: {} AI attribution line(s) found:'.format(len(found)),
        file=sys.stderr,
    )
    for number, line, rule in found:
        print('  {}:{}  {}  ({})'.format(path, number, line, rule), file=sys.stderr)
    print(
        'Remove the trailer; commits carry no AI co-author or generation attribution.',
        file=sys.stderr,
    )
    return EXIT_VIOLATIONS


def check_range(repo, revision_range):
    try:
        revisions = git_output(repo, 'rev-list', '--no-merges', revision_range).split()
        found = []
        for revision in revisions:
            message = git_output(repo, 'log', '-1', '--format=%B', revision)
            for number, line, rule in attribution_lines(message):
                found.append((revision, number, line, rule))
    except GitError as error:
        print(
            'commit message: cannot read range {} in {}: {}'.format(
                revision_range, repo, error
            ),
            file=sys.stderr,
        )
        return EXIT_READ_ERROR

    if not found:
        print(
            'commit messages: OK ({} commit(s) checked)'.format(len(revisions))
        )
        return EXIT_CLEAN
    print(
        'commit messages: {} AI attribution line(s) found:'.format(len(found)),
        file=sys.stderr,
    )
    for revision, number, line, rule in found:
        print(
            '  {}:{}  {}  ({})'.format(revision, number, line, rule),
            file=sys.stderr,
        )
    print(
        'Remove or rewrite the trailer before pushing.',
        file=sys.stderr,
    )
    return EXIT_VIOLATIONS


def main(argv=None):
    parser = argparse.ArgumentParser(
        description='Reject AI co-author and generation attribution in commit messages.',
    )
    parser.add_argument(
        'message_file',
        nargs='?',
        help='commit message file passed by the git commit-msg hook',
    )
    parser.add_argument(
        '--range',
        dest='revision_range',
        help='git revision range to inspect instead of a message file',
    )
    parser.add_argument(
        '--repo',
        default='.',
        help='repository used with --range (default: current directory)',
    )
    arguments = parser.parse_args(argv)

    if bool(arguments.message_file) == bool(arguments.revision_range):
        print(
            'commit message: pass exactly one message file or --range.',
            file=sys.stderr,
        )
        return EXIT_READ_ERROR
    if arguments.revision_range:
        return check_range(arguments.repo, arguments.revision_range)
    return check_message_file(arguments.message_file)


if __name__ == '__main__':
    sys.exit(main())
