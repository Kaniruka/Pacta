#!/usr/bin/env python3
"""Cross-shell Android AVD launch, APK install, and screenshot CLI for Pacta.

Works identically from Windows PowerShell 5.1, Git Bash, and POSIX shells
without shell-specific quoting or `&&` chaining.

Toolchain resolution:
    Loads `ANDROID_HOME`, `ANDROID_SDK_ROOT`, and `ANDROID_AVD_HOME` from the
    process environment, overlaid by non-empty values in the repo `.env`
    (matching `scripts/pacta_build.py`). Non-toolchain keys (`SUPABASE_*`,
    `TEST_*`, etc.) are never forwarded or printed.

Hard user-data protection:
    Never invokes `-wipe-data`, `-no-snapshot-load`, `pm clear`, or
    `adb uninstall`. APK installation only ever uses `adb install -r`.

Usage (repository root):
    python scripts/pacta_avd.py status
    python scripts/pacta_avd.py ensure
    python scripts/pacta_avd.py install --build --launch-app
    python scripts/pacta_avd.py launch
    python scripts/pacta_avd.py screenshot --out .scratch/avd-smoke/smoke.png

Exit codes:
    0  success
    1  runtime failure (boot timeout, build/install/capture failure)
    2  usage, configuration, or safety refusal (missing SDK, overwrite refused,
       unsafe path, or destructive flag rejected)
"""

from __future__ import annotations

import argparse
import dataclasses
import datetime
import json
import os
from pathlib import Path
import re
import subprocess
import sys
import time
from typing import Callable, Mapping, Optional, Sequence, TextIO

_SCRIPTS_DIR = Path(__file__).resolve().parent
if str(_SCRIPTS_DIR) not in sys.path:
    sys.path.insert(0, str(_SCRIPTS_DIR))

import pacta_build  # noqa: E402

REPO = _SCRIPTS_DIR.parent

EXIT_OK = 0
EXIT_FAILED = 1
EXIT_USAGE_OR_CONFIG = 2

DEFAULT_ENV_FILE = pacta_build.DEFAULT_ENV_FILE
DEFAULT_AVD = 'PactaFocusPilot20261112'
DEFAULT_APP_ID = 'com.rukani.pacta'
DEFAULT_ACTIVITY = 'com.rukani.pacta/.MainActivity'
DEFAULT_APK_PATH = Path('build') / 'app' / 'outputs' / 'flutter-apk' / 'app-debug.apk'
DEFAULT_SCREENSHOT_DIR = Path('.scratch') / 'avd-captures'
DEFAULT_BOOT_TIMEOUT_SECONDS = 180.0
DEFAULT_POLL_INTERVAL_SECONDS = 2.0

PNG_MAGIC = b'\x89PNG\r\n\x1a\n'

TOOLCHAIN_ENV_KEYS = pacta_build.TOOLCHAIN_ENV_KEYS

FORBIDDEN_EMULATOR_ARGS = frozenset(
    {
        '-wipe-data',
        '--wipe-data',
        '-no-snapshot-load',
        '--no-snapshot-load',
        '-no-snapshot',
        '--no-snapshot',
    }
)

FORBIDDEN_CLI_FLAGS = FORBIDDEN_EMULATOR_ARGS | frozenset(
    {
        '--uninstall',
        '-uninstall',
        '--clear-data',
        '-clear-data',
    }
)

_SAFE_LABEL_RE = re.compile(r'[^a-z0-9]+')
_PM_CLEAR_RE = re.compile(r'(^|\s)pm\s+clear(\s|$)', re.IGNORECASE)


class AvdError(Exception):
    """A user-facing error carrying the process exit code."""

    def __init__(self, message: str, exit_code: int = EXIT_FAILED) -> None:
        super().__init__(message)
        self.exit_code = exit_code


@dataclasses.dataclass(frozen=True)
class CommandResult:
    """Outcome of one external command."""

    returncode: int
    stdout: str = ''
    stderr: str = ''
    stdout_bytes: bytes = b''


@dataclasses.dataclass(frozen=True)
class AndroidDevice:
    """One entry reported by `adb devices -l`."""

    serial: str
    state: str
    details: str = ''

    @property
    def is_emulator(self) -> bool:
        return self.serial.startswith('emulator-')

    @property
    def is_online(self) -> bool:
        return self.state == 'device'


@dataclasses.dataclass(frozen=True)
class Toolchain:
    """Resolved Android SDK paths and sanitized child-process environment."""

    android_home: Path
    android_sdk_root: Path
    android_avd_home: Optional[Path]
    adb: Path
    emulator: Path
    env: Mapping[str, str]


def assert_safe_command(command: Sequence[str]) -> None:
    """Reject destructive emulator or adb commands to protect AVD user data."""
    tokens = [str(part) for part in command]
    if not tokens:
        return
    lowered = [token.lower() for token in tokens]
    for token in lowered[1:]:
        flag_name = token.split('=', 1)[0]
        if flag_name in FORBIDDEN_EMULATOR_ARGS:
            raise AvdError(
                'Refused destructive flag {!r}: preserving AVD user data is mandatory.'.format(
                    token
                ),
                EXIT_USAGE_OR_CONFIG,
            )

    executable = Path(tokens[0]).name.lower()
    if executable in ('adb', 'adb.exe'):
        subcommand_index = 1
        while subcommand_index < len(lowered):
            token = lowered[subcommand_index]
            if token in ('-s', '-t', '-h', '-p', '-l') and subcommand_index + 1 < len(lowered):
                subcommand_index += 2
                continue
            if token.startswith('-'):
                subcommand_index += 1
                continue
            break
        if subcommand_index < len(lowered):
            subcommand = lowered[subcommand_index]
            if subcommand == 'uninstall':
                raise AvdError(
                    'Refused `adb uninstall`: preserving app user data is mandatory.',
                    EXIT_USAGE_OR_CONFIG,
                )
            if subcommand == 'shell':
                shell_args = lowered[subcommand_index + 1 :]
                joined = ' '.join(shell_args)
                if _PM_CLEAR_RE.search(joined):
                    raise AvdError(
                        'Refused `adb shell pm clear`: preserving app user data is mandatory.',
                        EXIT_USAGE_OR_CONFIG,
                    )


def reject_destructive_argv(argv: Sequence[str]) -> None:
    """Fail fast if a caller attempts to pass destructive flags to the CLI."""
    for token in argv:
        normalized = str(token).strip().lower().split('=', 1)[0]
        if normalized in FORBIDDEN_CLI_FLAGS:
            raise AvdError(
                'Refused destructive option {!r}: AVD user data must be preserved '
                '(never wipe data, uninstall, or clear app storage).'.format(token),
                EXIT_USAGE_OR_CONFIG,
            )


class AvdRunner:
    """Executes foreground commands and detached emulator launches."""

    def run(
        self,
        command: Sequence[str],
        *,
        cwd: Optional[Path] = None,
        env: Optional[Mapping[str, str]] = None,
        capture: bool = True,
        binary: bool = False,
        timeout: Optional[float] = None,
    ) -> CommandResult:
        raise NotImplementedError

    def spawn_detached(
        self,
        command: Sequence[str],
        *,
        cwd: Optional[Path] = None,
        env: Optional[Mapping[str, str]] = None,
    ) -> int:
        raise NotImplementedError


class SubprocessAvdRunner(AvdRunner):
    """Real subprocess runner for CLI execution."""

    def run(
        self,
        command: Sequence[str],
        *,
        cwd: Optional[Path] = None,
        env: Optional[Mapping[str, str]] = None,
        capture: bool = True,
        binary: bool = False,
        timeout: Optional[float] = None,
    ) -> CommandResult:
        assert_safe_command(command)
        try:
            if binary:
                completed = subprocess.run(
                    list(command),
                    cwd=str(cwd) if cwd is not None else None,
                    env=None if env is None else dict(env),
                    stdout=subprocess.PIPE,
                    stderr=subprocess.PIPE,
                    check=False,
                    timeout=timeout,
                )
                return CommandResult(
                    returncode=completed.returncode,
                    stdout='',
                    stderr=(completed.stderr or b'').decode('utf-8', errors='replace'),
                    stdout_bytes=completed.stdout or b'',
                )
            completed = subprocess.run(
                list(command),
                cwd=str(cwd) if cwd is not None else None,
                env=None if env is None else dict(env),
                text=True,
                encoding='utf-8',
                errors='replace',
                stdout=subprocess.PIPE if capture else None,
                stderr=subprocess.PIPE if capture else None,
                check=False,
                timeout=timeout,
            )
            return CommandResult(
                returncode=completed.returncode,
                stdout=completed.stdout or '',
                stderr=completed.stderr or '',
                stdout_bytes=b'',
            )
        except OSError as error:
            raise AvdError(
                'Failed to execute {}: {}'.format(command[0], error),
                EXIT_FAILED,
            ) from error
        except subprocess.TimeoutExpired as error:
            raise AvdError(
                'Command timed out after {}s: {}'.format(
                    timeout, subprocess.list2cmdline(list(command))
                ),
                EXIT_FAILED,
            ) from error

    def spawn_detached(
        self,
        command: Sequence[str],
        *,
        cwd: Optional[Path] = None,
        env: Optional[Mapping[str, str]] = None,
    ) -> int:
        assert_safe_command(command)
        kwargs: dict = {
            'cwd': str(cwd) if cwd is not None else None,
            'env': None if env is None else dict(env),
            'stdin': subprocess.DEVNULL,
            'stdout': subprocess.DEVNULL,
            'stderr': subprocess.DEVNULL,
            'close_fds': True,
        }
        if sys.platform == 'win32':
            detached = getattr(subprocess, 'DETACHED_PROCESS', 0x00000008)
            new_group = getattr(subprocess, 'CREATE_NEW_PROCESS_GROUP', 0x00000200)
            breakaway = getattr(subprocess, 'CREATE_BREAKAWAY_FROM_JOB', 0x01000000)
            base_flags = detached | new_group
            try:
                process = subprocess.Popen(
                    list(command),
                    creationflags=base_flags | breakaway,
                    **kwargs,
                )
                return int(process.pid)
            except PermissionError:
                kwargs['creationflags'] = base_flags
            except OSError as error:
                raise AvdError(
                    'Failed to launch emulator {}: {}'.format(command[0], error),
                    EXIT_FAILED,
                ) from error
        else:
            kwargs['start_new_session'] = True
        try:
            process = subprocess.Popen(list(command), **kwargs)
        except OSError as error:
            raise AvdError(
                'Failed to launch emulator {}: {}'.format(command[0], error),
                EXIT_FAILED,
            ) from error
        return int(process.pid)


@dataclasses.dataclass(frozen=True)
class Context:
    """Injected runtime dependencies for offline testing."""

    repo: Path
    runner: AvdRunner
    environ: Mapping[str, str]
    out: TextIO
    err: TextIO
    is_windows: bool
    sleep_fn: Callable[[float], None] = time.sleep
    monotonic_fn: Callable[[], float] = time.monotonic
    now_fn: Callable[[], datetime.datetime] = datetime.datetime.now


def _env_file_path(env_file_arg: Optional[str], repo: Path) -> Path:
    path = Path(env_file_arg or DEFAULT_ENV_FILE)
    if not path.is_absolute():
        path = repo / path
    return path


def _pick_binary(directory: Path, stem: str, *, is_windows: bool) -> Optional[Path]:
    candidates = (stem + '.exe', stem) if is_windows else (stem, stem + '.exe')
    for name in candidates:
        candidate = directory / name
        if candidate.is_file():
            return candidate
    return None


def resolve_toolchain(
    environ: Mapping[str, str],
    file_values: Mapping[str, str],
    *,
    is_windows: bool,
) -> Toolchain:
    """Resolve Android SDK paths from process env overlaid by `.env` toolchain keys."""
    merged = pacta_build.resolve_toolchain_env(environ, file_values)

    file_home = (file_values.get('ANDROID_HOME') or '').strip()
    file_sdk_root = (file_values.get('ANDROID_SDK_ROOT') or '').strip()
    if file_home and not file_sdk_root:
        merged['ANDROID_SDK_ROOT'] = file_home
    elif file_sdk_root and not file_home:
        merged['ANDROID_HOME'] = file_sdk_root

    android_home_str = (merged.get('ANDROID_HOME') or '').strip()
    android_sdk_root_str = (merged.get('ANDROID_SDK_ROOT') or '').strip()
    if android_home_str and not android_sdk_root_str:
        android_sdk_root_str = android_home_str
        merged['ANDROID_SDK_ROOT'] = android_sdk_root_str
    elif android_sdk_root_str and not android_home_str:
        android_home_str = android_sdk_root_str
        merged['ANDROID_HOME'] = android_home_str

    if not android_home_str:
        raise AvdError(
            'Android SDK path not configured: set ANDROID_HOME or ANDROID_SDK_ROOT '
            'in the environment or repo `.env`.',
            EXIT_USAGE_OR_CONFIG,
        )

    sdk_root = Path(android_home_str)
    adb = _pick_binary(sdk_root / 'platform-tools', 'adb', is_windows=is_windows)
    if adb is None:
        raise AvdError(
            'Could not find adb under {}. Check ANDROID_HOME / ANDROID_SDK_ROOT.'.format(
                sdk_root / 'platform-tools'
            ),
            EXIT_USAGE_OR_CONFIG,
        )

    emulator = _pick_binary(sdk_root / 'emulator', 'emulator', is_windows=is_windows)
    if emulator is None:
        raise AvdError(
            'Could not find emulator under {}. Check ANDROID_HOME / ANDROID_SDK_ROOT.'.format(
                sdk_root / 'emulator'
            ),
            EXIT_USAGE_OR_CONFIG,
        )

    avd_home_str = (merged.get('ANDROID_AVD_HOME') or '').strip()
    avd_home = Path(avd_home_str) if avd_home_str else None
    if avd_home is not None:
        merged['ANDROID_AVD_HOME'] = str(avd_home)

    return Toolchain(
        android_home=sdk_root,
        android_sdk_root=Path(android_sdk_root_str),
        android_avd_home=avd_home,
        adb=adb,
        emulator=emulator,
        env=merged,
    )


def parse_adb_devices(output: str) -> list[AndroidDevice]:
    """Parse `adb devices -l` stdout into structured device entries."""
    devices: list[AndroidDevice] = []
    for raw_line in output.splitlines():
        line = raw_line.strip()
        if not line:
            continue
        if line.startswith('List of devices attached'):
            continue
        if line.startswith('* '):
            continue
        parts = line.split()
        if len(parts) < 2:
            continue
        serial = parts[0]
        state = parts[1]
        details = ' '.join(parts[2:])
        devices.append(AndroidDevice(serial=serial, state=state, details=details))
    return devices


def list_devices(toolchain: Toolchain, context: Context) -> list[AndroidDevice]:
    result = context.runner.run(
        [str(toolchain.adb), 'devices', '-l'],
        cwd=context.repo,
        env=toolchain.env,
        capture=True,
    )
    if result.returncode != 0:
        detail = (result.stderr or result.stdout).strip() or 'exit {}'.format(result.returncode)
        raise AvdError('`adb devices -l` failed: {}'.format(detail), EXIT_FAILED)
    return parse_adb_devices(result.stdout)


def is_boot_completed(toolchain: Toolchain, context: Context, serial: str) -> bool:
    result = context.runner.run(
        [str(toolchain.adb), '-s', serial, 'shell', 'getprop', 'sys.boot_completed'],
        cwd=context.repo,
        env=toolchain.env,
        capture=True,
    )
    if result.returncode != 0:
        return False
    return result.stdout.strip() == '1'


def _select_device(
    devices: Sequence[AndroidDevice], *, preferred_serial: Optional[str]
) -> Optional[AndroidDevice]:
    if preferred_serial:
        for device in devices:
            if device.serial == preferred_serial:
                return device
        return None
    emulators = [device for device in devices if device.is_emulator]
    for device in emulators:
        if device.is_online:
            return device
    return emulators[0] if emulators else None


def ensure_emulator_ready(
    toolchain: Toolchain,
    context: Context,
    *,
    avd_name: str,
    preferred_serial: Optional[str] = None,
    timeout: float = DEFAULT_BOOT_TIMEOUT_SECONDS,
    poll_interval: float = DEFAULT_POLL_INTERVAL_SECONDS,
) -> str:
    """Return the serial of a booted emulator, launching the AVD detached if needed."""
    if timeout <= 0:
        raise AvdError('--timeout must be positive.', EXIT_USAGE_OR_CONFIG)
    if poll_interval <= 0:
        raise AvdError('--poll-interval must be positive.', EXIT_USAGE_OR_CONFIG)

    devices = list_devices(toolchain, context)
    selected = _select_device(devices, preferred_serial=preferred_serial)

    if selected is not None and selected.is_online and is_boot_completed(
        toolchain, context, selected.serial
    ):
        return selected.serial

    if selected is None:
        if preferred_serial and not preferred_serial.startswith('emulator-'):
            raise AvdError(
                'Requested device {!r} is not connected.'.format(preferred_serial),
                EXIT_FAILED,
            )
        pid = context.runner.spawn_detached(
            [str(toolchain.emulator), '-avd', avd_name],
            cwd=context.repo,
            env=toolchain.env,
        )
        print(
            '[pacta-avd] Launched AVD {!r} in background (pid={}); waiting for boot...'.format(
                avd_name, pid
            ),
            file=context.err,
            flush=True,
        )
    else:
        print(
            '[pacta-avd] Waiting for running emulator {} (state={}) to finish booting...'.format(
                selected.serial, selected.state
            ),
            file=context.err,
            flush=True,
        )

    deadline = context.monotonic_fn() + timeout
    while True:
        now = context.monotonic_fn()
        if now >= deadline:
            raise AvdError(
                'Timed out after {:.0f}s waiting for AVD {!r} to finish booting.'.format(
                    timeout, avd_name
                ),
                EXIT_FAILED,
            )
        context.sleep_fn(min(poll_interval, max(0.0, deadline - now)))
        devices = list_devices(toolchain, context)
        selected = _select_device(devices, preferred_serial=preferred_serial)
        if selected is not None and selected.is_online and is_boot_completed(
            toolchain, context, selected.serial
        ):
            return selected.serial


def launch_app(
    toolchain: Toolchain,
    context: Context,
    *,
    serial: str,
    activity: str = DEFAULT_ACTIVITY,
    app_id: str = DEFAULT_APP_ID,
) -> None:
    """Launch Pacta's main activity on the target device without touching app data."""
    if activity:
        command = [str(toolchain.adb), '-s', serial, 'shell', 'am', 'start', '-n', activity]
    else:
        command = [
            str(toolchain.adb),
            '-s',
            serial,
            'shell',
            'monkey',
            '-p',
            app_id,
            '-c',
            'android.intent.category.LAUNCHER',
            '1',
        ]
    result = context.runner.run(
        command,
        cwd=context.repo,
        env=toolchain.env,
        capture=True,
    )
    if result.returncode != 0:
        detail = (result.stderr or result.stdout).strip() or 'exit {}'.format(result.returncode)
        raise AvdError('Failed to launch app on {}: {}'.format(serial, detail), EXIT_FAILED)


def sanitize_label(label: str) -> str:
    cleaned = _SAFE_LABEL_RE.sub('-', label.strip().lower()).strip('-')
    return cleaned or 'screen'


def _is_relative_to(path: Path, root: Path) -> bool:
    try:
        path.relative_to(root)
        return True
    except ValueError:
        return False


def resolve_screenshot_path(
    out_arg: Optional[str],
    *,
    label: str,
    repo: Path,
    now_fn: Callable[[], datetime.datetime],
) -> Path:
    """Resolve and validate screenshot output path.

    Every screenshot must stay strictly inside `<repo>/.scratch/` so captures
    never pollute tracked source directories or escape the workspace. Existing
    files are never overwritten.
    """
    repo_resolved = repo.resolve()
    scratch_root = (repo_resolved / '.scratch').resolve()

    if out_arg:
        raw = Path(out_arg)
        candidate = raw if raw.is_absolute() else (repo_resolved / raw)
        resolved = candidate.resolve()
        if not _is_relative_to(resolved, scratch_root) or resolved == scratch_root:
            raise AvdError(
                'Refused screenshot path {!r}: screenshots must stay strictly '
                'under `.scratch/`.'.format(out_arg),
                EXIT_USAGE_OR_CONFIG,
            )
    else:
        timestamp = now_fn().strftime('%Y%m%d-%H%M%S')
        filename = '{}-{}.png'.format(timestamp, sanitize_label(label))
        resolved = (repo_resolved / DEFAULT_SCREENSHOT_DIR / filename).resolve()

    if resolved.exists():
        raise AvdError(
            'Refused to overwrite existing screenshot: {}'.format(resolved),
            EXIT_USAGE_OR_CONFIG,
        )
    return resolved


# ---------------------------------------------------------------------------
# Subcommand handlers
# ---------------------------------------------------------------------------


def handle_status(arguments, toolchain: Toolchain, context: Context) -> int:
    devices = list_devices(toolchain, context)
    emulators = [device for device in devices if device.is_emulator]

    if arguments.json:
        payload = {
            'android_home': str(toolchain.android_home),
            'android_sdk_root': str(toolchain.android_sdk_root),
            'android_avd_home': (
                str(toolchain.android_avd_home) if toolchain.android_avd_home else None
            ),
            'adb': str(toolchain.adb),
            'emulator': str(toolchain.emulator),
            'avd': arguments.avd,
            'emulators': [
                {'serial': d.serial, 'state': d.state, 'details': d.details} for d in emulators
            ],
            'all_devices': [
                {'serial': d.serial, 'state': d.state, 'details': d.details} for d in devices
            ],
        }
        print(json.dumps(payload, ensure_ascii=False, indent=2), file=context.out)
        return EXIT_OK

    print('ANDROID_HOME: {}'.format(toolchain.android_home), file=context.out)
    print('ANDROID_SDK_ROOT: {}'.format(toolchain.android_sdk_root), file=context.out)
    print(
        'ANDROID_AVD_HOME: {}'.format(
            toolchain.android_avd_home if toolchain.android_avd_home else '<unset>'
        ),
        file=context.out,
    )
    print('adb: {}'.format(toolchain.adb), file=context.out)
    print('emulator: {}'.format(toolchain.emulator), file=context.out)
    print('avd: {}'.format(arguments.avd), file=context.out)
    if not emulators:
        print('emulators: none', file=context.out)
    else:
        print('emulators:', file=context.out)
        for device in emulators:
            suffix = ' ({})'.format(device.details) if device.details else ''
            print('  {} [{}]{}'.format(device.serial, device.state, suffix), file=context.out)
    return EXIT_OK


def _ensure_from_args(arguments, toolchain: Toolchain, context: Context) -> str:
    return ensure_emulator_ready(
        toolchain,
        context,
        avd_name=arguments.avd,
        preferred_serial=arguments.serial,
        timeout=arguments.timeout,
        poll_interval=arguments.poll_interval,
    )


def handle_ensure(arguments, toolchain: Toolchain, context: Context) -> int:
    serial = _ensure_from_args(arguments, toolchain, context)
    print(serial, file=context.out)
    return EXIT_OK


def handle_launch(arguments, toolchain: Toolchain, context: Context) -> int:
    serial = _ensure_from_args(arguments, toolchain, context)
    launch_app(
        toolchain,
        context,
        serial=serial,
        activity=arguments.activity,
        app_id=arguments.app_id,
    )
    print(
        'Launched {} on {}'.format(arguments.activity or arguments.app_id, serial),
        file=context.out,
    )
    return EXIT_OK


def handle_install(arguments, toolchain: Toolchain, context: Context) -> int:
    apk_path = Path(arguments.apk) if arguments.apk else (context.repo / DEFAULT_APK_PATH)
    if not apk_path.is_absolute():
        apk_path = context.repo / apk_path

    if arguments.build:
        env_file = _env_file_path(arguments.env_file, context.repo)
        build_command = [
            sys.executable,
            str(context.repo / 'scripts' / 'pacta_build.py'),
            'build',
            '--target',
            'apk',
            '--debug',
            '--env-file',
            str(env_file),
        ]
        build_result = context.runner.run(
            build_command,
            cwd=context.repo,
            env=toolchain.env,
            capture=False,
        )
        if build_result.returncode != 0:
            detail = build_result.stderr.strip() or 'exit {}'.format(build_result.returncode)
            raise AvdError('Debug APK build failed: {}'.format(detail), EXIT_FAILED)

    if not apk_path.is_file():
        raise AvdError(
            'APK not found at {}. Pass `--build` to build the debug APK first, '
            'or specify `--apk <path>`.'.format(apk_path),
            EXIT_USAGE_OR_CONFIG,
        )

    serial = _ensure_from_args(arguments, toolchain, context)

    install_result = context.runner.run(
        [str(toolchain.adb), '-s', serial, 'install', '-r', str(apk_path)],
        cwd=context.repo,
        env=toolchain.env,
        capture=True,
    )
    if install_result.returncode != 0:
        detail = (install_result.stderr or install_result.stdout).strip() or 'exit {}'.format(
            install_result.returncode
        )
        raise AvdError(
            '`adb -s {} install -r` failed: {}'.format(serial, detail),
            EXIT_FAILED,
        )

    if arguments.launch_app:
        launch_app(
            toolchain,
            context,
            serial=serial,
            activity=arguments.activity,
            app_id=arguments.app_id,
        )

    print('Installed {} on {}'.format(apk_path, serial), file=context.out)
    return EXIT_OK


def handle_screenshot(arguments, toolchain: Toolchain, context: Context) -> int:
    target = resolve_screenshot_path(
        arguments.out,
        label=arguments.label,
        repo=context.repo,
        now_fn=context.now_fn,
    )

    serial = _ensure_from_args(arguments, toolchain, context)

    if arguments.launch_app:
        launch_app(
            toolchain,
            context,
            serial=serial,
            activity=arguments.activity,
            app_id=arguments.app_id,
        )
        if arguments.delay > 0:
            context.sleep_fn(arguments.delay)

    capture_result = context.runner.run(
        [str(toolchain.adb), '-s', serial, 'exec-out', 'screencap', '-p'],
        cwd=context.repo,
        env=toolchain.env,
        capture=True,
        binary=True,
    )
    if capture_result.returncode != 0:
        detail = capture_result.stderr.strip() or 'exit {}'.format(capture_result.returncode)
        raise AvdError('`adb screencap` failed on {}: {}'.format(serial, detail), EXIT_FAILED)

    png_bytes = capture_result.stdout_bytes
    if len(png_bytes) <= len(PNG_MAGIC) or not png_bytes.startswith(PNG_MAGIC):
        raise AvdError(
            'Captured screenshot from {} is empty or not a valid PNG ({} bytes).'.format(
                serial, len(png_bytes)
            ),
            EXIT_FAILED,
        )

    target.parent.mkdir(parents=True, exist_ok=True)
    try:
        with open(target, 'xb') as handle:
            handle.write(png_bytes)
    except FileExistsError as error:
        raise AvdError(
            'Refused to overwrite existing screenshot: {}'.format(target),
            EXIT_USAGE_OR_CONFIG,
        ) from error
    except OSError as error:
        raise AvdError(
            'Failed to write screenshot {}: {}'.format(target, error),
            EXIT_FAILED,
        ) from error

    print(str(target), file=context.out)
    return EXIT_OK


# ---------------------------------------------------------------------------
# CLI parser and entrypoint
# ---------------------------------------------------------------------------


def _add_common_args(parser: argparse.ArgumentParser, *, with_boot: bool = False) -> None:
    parser.add_argument(
        '--env-file',
        default=DEFAULT_ENV_FILE,
        metavar='PATH',
        help='dotenv file for Android toolchain overrides (default: %s)' % DEFAULT_ENV_FILE,
    )
    parser.add_argument(
        '--avd',
        default=DEFAULT_AVD,
        metavar='NAME',
        help='AVD name to launch when no emulator is running (default: %s)' % DEFAULT_AVD,
    )
    if with_boot:
        parser.add_argument(
            '--serial',
            default=None,
            metavar='SERIAL',
            help='target emulator/device serial (e.g. emulator-5554)',
        )
        parser.add_argument(
            '--timeout',
            type=float,
            default=DEFAULT_BOOT_TIMEOUT_SECONDS,
            metavar='SECONDS',
            help='boot wait timeout in seconds (default: %.0f)' % DEFAULT_BOOT_TIMEOUT_SECONDS,
        )
        parser.add_argument(
            '--poll-interval',
            type=float,
            default=DEFAULT_POLL_INTERVAL_SECONDS,
            metavar='SECONDS',
            help='boot poll interval in seconds (default: %.1f)' % DEFAULT_POLL_INTERVAL_SECONDS,
        )


def _add_app_args(parser: argparse.ArgumentParser) -> None:
    parser.add_argument(
        '--app-id',
        default=DEFAULT_APP_ID,
        metavar='PACKAGE',
        help='Android application ID (default: %s)' % DEFAULT_APP_ID,
    )
    parser.add_argument(
        '--activity',
        default=DEFAULT_ACTIVITY,
        metavar='COMPONENT',
        help='Android activity component to launch (default: %s)' % DEFAULT_ACTIVITY,
    )


def build_parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(
        prog='pacta_avd.py',
        description='Cross-shell Android AVD launch, install, and screenshot helper for Pacta.',
    )
    subparsers = parser.add_subparsers(dest='command', metavar='COMMAND')

    status_parser = subparsers.add_parser(
        'status',
        help='print resolved Android toolchain paths, AVD name, and running emulators',
    )
    _add_common_args(status_parser, with_boot=False)
    status_parser.add_argument(
        '--json',
        action='store_true',
        default=False,
        help='output status as UTF-8 JSON (no secrets)',
    )

    ensure_parser = subparsers.add_parser(
        'ensure',
        aliases=['start'],
        help='ensure the AVD is running and booted, then print its serial',
    )
    _add_common_args(ensure_parser, with_boot=True)

    launch_parser = subparsers.add_parser(
        'launch',
        help='ensure the AVD is ready and launch Pacta',
    )
    _add_common_args(launch_parser, with_boot=True)
    _add_app_args(launch_parser)

    install_parser = subparsers.add_parser(
        'install',
        help='install the debug APK with `adb install -r` (preserving app data)',
    )
    _add_common_args(install_parser, with_boot=True)
    _add_app_args(install_parser)
    install_parser.add_argument(
        '--build',
        action='store_true',
        default=False,
        help='build debug APK via `scripts/pacta_build.py build --target apk --debug` first',
    )
    install_parser.add_argument(
        '--apk',
        default=None,
        metavar='PATH',
        help='APK file path (default: %s)' % DEFAULT_APK_PATH.as_posix(),
    )
    install_parser.add_argument(
        '--launch-app',
        action='store_true',
        default=False,
        help='launch Pacta immediately after installing',
    )

    shot_parser = subparsers.add_parser(
        'screenshot',
        help='capture a verified PNG screenshot from the AVD without overwriting existing files',
    )
    _add_common_args(shot_parser, with_boot=True)
    _add_app_args(shot_parser)
    shot_parser.add_argument(
        '--out',
        default=None,
        metavar='PATH',
        help=(
            'output PNG path (default: .scratch/avd-captures/<timestamp>-<label>.png; '
            'repo paths must stay under .scratch/)'
        ),
    )
    shot_parser.add_argument(
        '--label',
        default='screen',
        metavar='NAME',
        help='label appended to default screenshot filename (default: screen)',
    )
    shot_parser.add_argument(
        '--launch-app',
        action='store_true',
        default=False,
        help='launch Pacta before capturing the screenshot',
    )
    shot_parser.add_argument(
        '--delay',
        type=float,
        default=0.0,
        metavar='SECONDS',
        help='seconds to wait after `--launch-app` before capturing (default: 0)',
    )

    return parser


HANDLERS = {
    'status': handle_status,
    'ensure': handle_ensure,
    'start': handle_ensure,
    'launch': handle_launch,
    'install': handle_install,
    'screenshot': handle_screenshot,
}


def main(
    argv: Optional[Sequence[str]] = None,
    *,
    repo: Optional[Path] = None,
    runner: Optional[AvdRunner] = None,
    environ: Optional[Mapping[str, str]] = None,
    out: Optional[TextIO] = None,
    err: Optional[TextIO] = None,
    is_windows: Optional[bool] = None,
    sleep_fn: Optional[Callable[[float], None]] = None,
    monotonic_fn: Optional[Callable[[], float]] = None,
    now_fn: Optional[Callable[[], datetime.datetime]] = None,
) -> int:
    out = sys.stdout if out is None else out
    err = sys.stderr if err is None else err
    argument_list = list(sys.argv[1:] if argv is None else argv)

    try:
        reject_destructive_argv(argument_list)
    except AvdError as error:
        print('[pacta-avd] ' + str(error), file=err)
        return error.exit_code

    parser = build_parser()
    try:
        arguments = parser.parse_args(argument_list)
    except SystemExit as exc:
        return int(exc.code) if isinstance(exc.code, int) else EXIT_USAGE_OR_CONFIG

    if arguments.command is None:
        parser.print_help(file=err)
        return EXIT_USAGE_OR_CONFIG

    context = Context(
        repo=Path(repo) if repo is not None else REPO,
        runner=runner if runner is not None else SubprocessAvdRunner(),
        environ=dict(os.environ) if environ is None else environ,
        out=out,
        err=err,
        is_windows=(sys.platform == 'win32') if is_windows is None else is_windows,
        sleep_fn=time.sleep if sleep_fn is None else sleep_fn,
        monotonic_fn=time.monotonic if monotonic_fn is None else monotonic_fn,
        now_fn=datetime.datetime.now if now_fn is None else now_fn,
    )

    try:
        env_file = _env_file_path(arguments.env_file, context.repo)
        try:
            file_values = pacta_build.read_env_file(env_file)
        except pacta_build.BuildError as error:
            raise AvdError(str(error), EXIT_USAGE_OR_CONFIG) from error
        toolchain = resolve_toolchain(
            context.environ,
            file_values,
            is_windows=context.is_windows,
        )
        return HANDLERS[arguments.command](arguments, toolchain, context)
    except AvdError as error:
        print('[pacta-avd] ' + str(error), file=err)
        return error.exit_code
    except KeyboardInterrupt:
        print('[pacta-avd] Interrupted.', file=err)
        return EXIT_FAILED


if __name__ == '__main__':
    sys.exit(main())
