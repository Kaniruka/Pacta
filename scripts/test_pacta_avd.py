"""Offline unit tests for scripts/pacta_avd.py.

Every test exercises the CLI / public entrypoint seam with a temporary repo,
fake Android SDK binaries, a temporary `.env`, and a stubbed runner/clock.
No test starts a real emulator or talks to a real device.
"""

import datetime
import io
import json
from pathlib import Path
import sys
import tempfile
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parent))

import pacta_avd as subject  # noqa: E402

VALID_PNG = (
    b'\x89PNG\r\n\x1a\n'
    b'\x00\x00\x00\rIHDR\x00\x00\x00\x01\x00\x00\x00\x01\x08\x02\x00\x00\x00'
    b'\x90wS\xde\x00\x00\x00\x0cIDATx\x9cc\xf8\x0f\x00\x00\x01\x01\x00\x05'
    b'\x18\xd8N\x00\x00\x00\x00IEND\xaeB`\x82'
)


def make_fake_sdk(root: Path, *, windows: bool = True) -> tuple[Path, Path, Path]:
    sdk = root / 'Program Data' / 'AndroidSdk'
    adb_name = 'adb.exe' if windows else 'adb'
    emu_name = 'emulator.exe' if windows else 'emulator'
    adb = sdk / 'platform-tools' / adb_name
    emu = sdk / 'emulator' / emu_name
    adb.parent.mkdir(parents=True, exist_ok=True)
    emu.parent.mkdir(parents=True, exist_ok=True)
    adb.write_text('stub', encoding='utf-8')
    emu.write_text('stub', encoding='utf-8')
    avd_home = root / 'AndroidAvd'
    avd_home.mkdir(parents=True, exist_ok=True)
    return sdk, adb, avd_home


class FakeClock:
    def __init__(self, start: float = 100.0) -> None:
        self.now = start
        self.sleeps: list[float] = []

    def monotonic(self) -> float:
        return self.now

    def sleep(self, seconds: float) -> None:
        self.sleeps.append(seconds)
        self.now += seconds


class FakeRunner(subject.AvdRunner):
    """Records executed and detached commands while enforcing safety guards."""

    def __init__(self, *, handler=None) -> None:
        self.commands: list[list[str]] = []
        self.detached: list[list[str]] = []
        self.environments: list[dict[str, str]] = []
        self.detached_environments: list[dict[str, str]] = []
        self.binary_flags: list[bool] = []
        self._handler = handler

    def run(
        self,
        command,
        *,
        cwd=None,
        env=None,
        capture=True,
        binary=False,
        timeout=None,
    ):
        subject.assert_safe_command(command)
        cmd = list(command)
        self.commands.append(cmd)
        self.environments.append(dict(env or {}))
        self.binary_flags.append(bool(binary))
        if self._handler is not None:
            result = self._handler(cmd, binary=binary, cwd=cwd, env=env)
            if result is not None:
                return result
        return subject.CommandResult(returncode=0, stdout='', stderr='', stdout_bytes=b'')

    def spawn_detached(self, command, *, cwd=None, env=None) -> int:
        subject.assert_safe_command(command)
        cmd = list(command)
        self.detached.append(cmd)
        self.detached_environments.append(dict(env or {}))
        return 4242


class ToolchainAndStatusTests(unittest.TestCase):
    def test_status_resolves_dotenv_and_never_leaks_secrets(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            repo = root / 'repo'
            repo.mkdir()
            sdk, adb, avd_home = make_fake_sdk(root, windows=True)
            (repo / '.env').write_text(
                f"ANDROID_HOME='{sdk}'\n"
                f'ANDROID_AVD_HOME={avd_home}\n'
                'SUPABASE_URL=https://demo.supabase.co\n'
                'SUPABASE_PUBLISHABLE_KEY=sb_publishable_demo_key\n'
                'SUPABASE_SECRET_KEY=sb_secret_NEVER_PRINT_THIS\n'
                'SUPABASE_ACCESS_TOKEN=sbp_NEVER_PRINT_TOKEN\n'
                'TEST_USER_PASSWORD=super_secret_password_999\n',
                encoding='utf-8',
            )

            def handle(cmd, **_kwargs):
                if cmd[-2:] == ['devices', '-l']:
                    return subject.CommandResult(
                        0,
                        stdout=(
                            'List of devices attached\n'
                            'emulator-5554          device product:sdk model:emu transport_id:1\n'
                        ),
                    )
                return subject.CommandResult(0)

            runner = FakeRunner(handler=handle)
            out, err = io.StringIO(), io.StringIO()
            code = subject.main(
                ['status'],
                repo=repo,
                runner=runner,
                environ={'PATH': ''},
                out=out,
                err=err,
                is_windows=True,
            )

            self.assertEqual(subject.EXIT_OK, code, err.getvalue())
            output = out.getvalue()
            combined = output + err.getvalue()
            self.assertIn(str(adb), output)
            self.assertIn(str(avd_home), output)
            self.assertIn(subject.DEFAULT_AVD, output)
            self.assertIn('emulator-5554', output)
            for secret in (
                'sb_secret_NEVER_PRINT_THIS',
                'sbp_NEVER_PRINT_TOKEN',
                'super_secret_password_999',
                'sb_publishable_demo_key',
                'SUPABASE_SECRET_KEY',
                'SUPABASE_ACCESS_TOKEN',
                'TEST_USER_PASSWORD',
            ):
                self.assertNotIn(secret, combined)
            # Child process env receives toolchain keys, not .env secrets.
            child_env = runner.environments[0]
            self.assertEqual(str(sdk), child_env['ANDROID_HOME'])
            self.assertEqual(str(sdk), child_env['ANDROID_SDK_ROOT'])
            self.assertEqual(str(avd_home), child_env['ANDROID_AVD_HOME'])
            self.assertNotIn('SUPABASE_SECRET_KEY', child_env)
            self.assertNotIn('SUPABASE_ACCESS_TOKEN', child_env)
            self.assertNotIn('TEST_USER_PASSWORD', child_env)

    def test_dotenv_overrides_stale_process_env(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            repo = root / 'repo'
            repo.mkdir()
            sdk, adb, avd_home = make_fake_sdk(root, windows=True)
            (repo / '.env').write_text(
                f'ANDROID_HOME={sdk}\nANDROID_AVD_HOME={avd_home}\n',
                encoding='utf-8',
            )
            runner = FakeRunner(
                handler=lambda cmd, **_: subject.CommandResult(
                    0, stdout='List of devices attached\n'
                )
            )
            out, err = io.StringIO(), io.StringIO()
            code = subject.main(
                ['status', '--json'],
                repo=repo,
                runner=runner,
                environ={
                    'ANDROID_HOME': r'C:\Broken\Junction\Android\Sdk',
                    'ANDROID_SDK_ROOT': r'C:\Broken\Junction\Android\Sdk',
                },
                out=out,
                err=err,
                is_windows=True,
            )
            self.assertEqual(subject.EXIT_OK, code, err.getvalue())
            payload = json.loads(out.getvalue())
            self.assertEqual(str(adb), payload['adb'])
            self.assertEqual(str(sdk), payload['android_home'])
            self.assertEqual(str(sdk), payload['android_sdk_root'])
            self.assertEqual([], payload['emulators'])

    def test_falls_back_to_process_env_when_dotenv_absent(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            repo = root / 'repo'
            repo.mkdir()
            sdk, adb, avd_home = make_fake_sdk(root, windows=False)
            runner = FakeRunner(
                handler=lambda cmd, **_: subject.CommandResult(
                    0, stdout='List of devices attached\n'
                )
            )
            out, err = io.StringIO(), io.StringIO()
            code = subject.main(
                ['status'],
                repo=repo,
                runner=runner,
                environ={
                    'ANDROID_SDK_ROOT': str(sdk),
                    'ANDROID_AVD_HOME': str(avd_home),
                },
                out=out,
                err=err,
                is_windows=False,
            )
            self.assertEqual(subject.EXIT_OK, code, err.getvalue())
            self.assertIn(str(adb), out.getvalue())

    def test_missing_android_sdk_exits_2(self):
        with tempfile.TemporaryDirectory() as tmp:
            repo = Path(tmp) / 'repo'
            repo.mkdir()
            runner = FakeRunner()
            out, err = io.StringIO(), io.StringIO()
            code = subject.main(
                ['status'],
                repo=repo,
                runner=runner,
                environ={},
                out=out,
                err=err,
                is_windows=True,
            )
            self.assertEqual(subject.EXIT_USAGE_OR_CONFIG, code)
            self.assertEqual([], runner.commands)


class UserDataProtectionTests(unittest.TestCase):
    def test_rejects_destructive_cli_flags(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            repo = root / 'repo'
            repo.mkdir()
            sdk, _, avd_home = make_fake_sdk(root, windows=True)
            env = {'ANDROID_HOME': str(sdk), 'ANDROID_AVD_HOME': str(avd_home)}
            for bad_argv in (
                ['ensure', '-wipe-data'],
                ['ensure', '--wipe-data'],
                ['start', '-no-snapshot-load'],
                ['start', '--no-snapshot-load'],
                ['install', '--uninstall'],
                ['install', '--clear-data'],
            ):
                runner = FakeRunner()
                out, err = io.StringIO(), io.StringIO()
                code = subject.main(
                    bad_argv,
                    repo=repo,
                    runner=runner,
                    environ=env,
                    out=out,
                    err=err,
                    is_windows=True,
                )
                self.assertEqual(subject.EXIT_USAGE_OR_CONFIG, code, bad_argv)
                self.assertEqual([], runner.commands)
                self.assertEqual([], runner.detached)

    def test_assert_safe_command_blocks_destructive_operations(self):
        dangerous_commands = (
            ['emulator.exe', '-avd', 'PactaFocusPilot20261112', '-wipe-data'],
            ['emulator', '-avd', 'PactaFocusPilot20261112', '-no-snapshot-load'],
            ['adb.exe', '-s', 'emulator-5554', 'uninstall', 'com.rukani.pacta'],
            ['adb', 'uninstall', 'com.rukani.pacta'],
            ['adb', '-s', 'emulator-5554', 'shell', 'pm', 'clear', 'com.rukani.pacta'],
            ['adb', '-s', 'emulator-5554', 'shell', 'pm clear com.rukani.pacta'],
        )
        for command in dangerous_commands:
            with self.assertRaises(subject.AvdError) as ctx:
                subject.assert_safe_command(command)
            self.assertEqual(subject.EXIT_USAGE_OR_CONFIG, ctx.exception.exit_code)


class EnsureSubcommandTests(unittest.TestCase):
    def test_reuses_already_booted_emulator_without_spawning(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            repo = root / 'repo'
            repo.mkdir()
            sdk, _, avd_home = make_fake_sdk(root, windows=True)

            def handle(cmd, **_kwargs):
                if cmd[-2:] == ['devices', '-l']:
                    return subject.CommandResult(
                        0,
                        stdout='List of devices attached\nemulator-5554 device product:sdk\n',
                    )
                if 'sys.boot_completed' in cmd:
                    return subject.CommandResult(0, stdout='1\n')
                return subject.CommandResult(0)

            runner = FakeRunner(handler=handle)
            clock = FakeClock()
            out, err = io.StringIO(), io.StringIO()
            code = subject.main(
                ['ensure'],
                repo=repo,
                runner=runner,
                environ={'ANDROID_HOME': str(sdk), 'ANDROID_AVD_HOME': str(avd_home)},
                out=out,
                err=err,
                is_windows=True,
                sleep_fn=clock.sleep,
                monotonic_fn=clock.monotonic,
            )
            self.assertEqual(subject.EXIT_OK, code, err.getvalue())
            self.assertEqual('emulator-5554\n', out.getvalue())
            self.assertEqual([], runner.detached)
            self.assertEqual([], clock.sleeps)

    def test_cold_boot_spawns_detached_and_polls_until_ready(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            repo = root / 'repo'
            repo.mkdir()
            sdk, _, avd_home = make_fake_sdk(root, windows=True)
            (repo / '.env').write_text(
                f'ANDROID_HOME={sdk}\n'
                f'ANDROID_AVD_HOME={avd_home}\n'
                'SUPABASE_SECRET_KEY=must_not_reach_emulator\n',
                encoding='utf-8',
            )

            device_polls = [
                'List of devices attached\n',
                'List of devices attached\nemulator-5554 offline\n',
                'List of devices attached\nemulator-5554 device product:sdk\n',
                'List of devices attached\nemulator-5554 device product:sdk\n',
            ]
            boot_polls = ['', '1\n']

            def handle(cmd, **_kwargs):
                if cmd[-2:] == ['devices', '-l']:
                    text = device_polls.pop(0) if device_polls else 'List of devices attached\nemulator-5554 device\n'
                    return subject.CommandResult(0, stdout=text)
                if 'sys.boot_completed' in cmd:
                    text = boot_polls.pop(0) if boot_polls else '1\n'
                    return subject.CommandResult(0, stdout=text)
                return subject.CommandResult(0)

            runner = FakeRunner(handler=handle)
            clock = FakeClock()
            out, err = io.StringIO(), io.StringIO()
            code = subject.main(
                ['start', '--avd', 'CustomAvd', '--timeout', '60', '--poll-interval', '2'],
                repo=repo,
                runner=runner,
                environ={},
                out=out,
                err=err,
                is_windows=True,
                sleep_fn=clock.sleep,
                monotonic_fn=clock.monotonic,
            )
            self.assertEqual(subject.EXIT_OK, code, err.getvalue())
            self.assertEqual('emulator-5554\n', out.getvalue())
            self.assertEqual(1, len(runner.detached))
            spawned_cmd = runner.detached[0]
            self.assertIn('-avd', spawned_cmd)
            self.assertIn('CustomAvd', spawned_cmd)
            self.assertNotIn('-wipe-data', spawned_cmd)
            self.assertNotIn('-no-snapshot-load', spawned_cmd)
            spawned_env = runner.detached_environments[0]
            self.assertEqual(str(sdk), spawned_env['ANDROID_HOME'])
            self.assertEqual(str(sdk), spawned_env['ANDROID_SDK_ROOT'])
            self.assertEqual(str(avd_home), spawned_env['ANDROID_AVD_HOME'])
            self.assertNotIn('SUPABASE_SECRET_KEY', spawned_env)
            self.assertGreaterEqual(len(clock.sleeps), 2)

    def test_ensure_timeout_fails_cleanly(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            repo = root / 'repo'
            repo.mkdir()
            sdk, _, avd_home = make_fake_sdk(root, windows=True)

            def handle(cmd, **_kwargs):
                if cmd[-2:] == ['devices', '-l']:
                    return subject.CommandResult(0, stdout='List of devices attached\n')
                return subject.CommandResult(0)

            runner = FakeRunner(handler=handle)
            clock = FakeClock()
            out, err = io.StringIO(), io.StringIO()
            code = subject.main(
                ['ensure', '--timeout', '5', '--poll-interval', '2'],
                repo=repo,
                runner=runner,
                environ={'ANDROID_HOME': str(sdk), 'ANDROID_AVD_HOME': str(avd_home)},
                out=out,
                err=err,
                is_windows=True,
                sleep_fn=clock.sleep,
                monotonic_fn=clock.monotonic,
            )
            self.assertEqual(subject.EXIT_FAILED, code)
            self.assertEqual('', out.getvalue())
            self.assertIn('timed out', err.getvalue().lower())


class InstallAndLaunchTests(unittest.TestCase):
    def test_install_build_invokes_pacta_build_and_adb_install_r(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            repo = root / 'repo'
            repo.mkdir()
            sdk, _, avd_home = make_fake_sdk(root, windows=True)
            apk = repo / subject.DEFAULT_APK_PATH

            def handle(cmd, **_kwargs):
                if any('pacta_build.py' in part for part in cmd):
                    apk.parent.mkdir(parents=True, exist_ok=True)
                    apk.write_bytes(b'PK\x03\x04fakeapk')
                    return subject.CommandResult(0, stdout='built\n')
                if cmd[-2:] == ['devices', '-l']:
                    return subject.CommandResult(
                        0, stdout='List of devices attached\nemulator-5554 device\n'
                    )
                if 'sys.boot_completed' in cmd:
                    return subject.CommandResult(0, stdout='1\n')
                if 'install' in cmd:
                    return subject.CommandResult(0, stdout='Success\n')
                return subject.CommandResult(0)

            runner = FakeRunner(handler=handle)
            out, err = io.StringIO(), io.StringIO()
            code = subject.main(
                ['install', '--build', '--launch-app'],
                repo=repo,
                runner=runner,
                environ={'ANDROID_HOME': str(sdk), 'ANDROID_AVD_HOME': str(avd_home)},
                out=out,
                err=err,
                is_windows=True,
            )
            self.assertEqual(subject.EXIT_OK, code, err.getvalue())
            build_cmds = [c for c in runner.commands if any('pacta_build.py' in p for p in c)]
            self.assertEqual(1, len(build_cmds))
            self.assertIn('build', build_cmds[0])
            self.assertIn('--target', build_cmds[0])
            self.assertIn('apk', build_cmds[0])
            self.assertIn('--debug', build_cmds[0])

            install_cmds = [c for c in runner.commands if 'install' in c]
            self.assertEqual(1, len(install_cmds))
            self.assertEqual(['-s', 'emulator-5554', 'install', '-r', str(apk)], install_cmds[0][1:])

            launch_cmds = [c for c in runner.commands if 'am' in c and 'start' in c]
            self.assertEqual(1, len(launch_cmds))
            self.assertIn(subject.DEFAULT_ACTIVITY, launch_cmds[0])

            for c in runner.commands:
                self.assertNotIn('uninstall', c)
                self.assertNotIn('-wipe-data', c)

    def test_install_missing_apk_without_build_fails_with_exit_2(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            repo = root / 'repo'
            repo.mkdir()
            sdk, _, avd_home = make_fake_sdk(root, windows=True)
            runner = FakeRunner()
            out, err = io.StringIO(), io.StringIO()
            code = subject.main(
                ['install'],
                repo=repo,
                runner=runner,
                environ={'ANDROID_HOME': str(sdk), 'ANDROID_AVD_HOME': str(avd_home)},
                out=out,
                err=err,
                is_windows=True,
            )
            self.assertEqual(subject.EXIT_USAGE_OR_CONFIG, code)
            self.assertEqual([], runner.commands)

    def test_install_build_failure_aborts_before_adb_install(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            repo = root / 'repo'
            repo.mkdir()
            sdk, _, avd_home = make_fake_sdk(root, windows=True)

            def handle(cmd, **_kwargs):
                if any('pacta_build.py' in part for part in cmd):
                    return subject.CommandResult(1, stderr='gradle failed')
                return subject.CommandResult(0)

            runner = FakeRunner(handler=handle)
            out, err = io.StringIO(), io.StringIO()
            code = subject.main(
                ['install', '--build'],
                repo=repo,
                runner=runner,
                environ={'ANDROID_HOME': str(sdk), 'ANDROID_AVD_HOME': str(avd_home)},
                out=out,
                err=err,
                is_windows=True,
            )
            self.assertEqual(subject.EXIT_FAILED, code)
            self.assertFalse(any('install' in c for c in runner.commands))

    def test_launch_subcommand_starts_pacta_activity(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            repo = root / 'repo'
            repo.mkdir()
            sdk, _, avd_home = make_fake_sdk(root, windows=True)

            def handle(cmd, **_kwargs):
                if cmd[-2:] == ['devices', '-l']:
                    return subject.CommandResult(
                        0, stdout='List of devices attached\nemulator-5554 device\n'
                    )
                if 'sys.boot_completed' in cmd:
                    return subject.CommandResult(0, stdout='1\n')
                return subject.CommandResult(0, stdout='Starting: Intent\n')

            runner = FakeRunner(handler=handle)
            out, err = io.StringIO(), io.StringIO()
            code = subject.main(
                ['launch'],
                repo=repo,
                runner=runner,
                environ={'ANDROID_HOME': str(sdk), 'ANDROID_AVD_HOME': str(avd_home)},
                out=out,
                err=err,
                is_windows=True,
            )
            self.assertEqual(subject.EXIT_OK, code, err.getvalue())
            launch_cmds = [c for c in runner.commands if 'am' in c and 'start' in c]
            self.assertEqual(1, len(launch_cmds))
            self.assertEqual(
                ['-s', 'emulator-5554', 'shell', 'am', 'start', '-n', subject.DEFAULT_ACTIVITY],
                launch_cmds[0][1:],
            )


class ScreenshotSubcommandTests(unittest.TestCase):
    def _ready_handler(self, png_bytes: bytes, rc: int = 0):
        def handle(cmd, binary=False, **_kwargs):
            if cmd[-2:] == ['devices', '-l']:
                return subject.CommandResult(
                    0, stdout='List of devices attached\nemulator-5554 device\n'
                )
            if 'sys.boot_completed' in cmd:
                return subject.CommandResult(0, stdout='1\n')
            if 'screencap' in cmd:
                self.assertTrue(binary, 'screencap must capture raw binary stdout')
                return subject.CommandResult(rc, stdout_bytes=png_bytes, stderr='' if rc == 0 else 'capture error')
            return subject.CommandResult(0)

        return handle

    def test_screenshot_writes_valid_png_and_creates_parents(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            repo = root / 'repo'
            repo.mkdir()
            sdk, _, avd_home = make_fake_sdk(root, windows=True)
            runner = FakeRunner(handler=self._ready_handler(VALID_PNG))
            out, err = io.StringIO(), io.StringIO()

            code = subject.main(
                ['screenshot', '--out', '.scratch/avd-smoke/nested/shot.png'],
                repo=repo,
                runner=runner,
                environ={'ANDROID_HOME': str(sdk), 'ANDROID_AVD_HOME': str(avd_home)},
                out=out,
                err=err,
                is_windows=True,
            )
            self.assertEqual(subject.EXIT_OK, code, err.getvalue())
            target = repo / '.scratch' / 'avd-smoke' / 'nested' / 'shot.png'
            self.assertTrue(target.is_file())
            self.assertEqual(VALID_PNG, target.read_bytes())
            printed = out.getvalue()
            self.assertTrue(printed.endswith('\n'))
            self.assertTrue(target.samefile(printed.strip()))

    def test_screenshot_default_path_uses_timestamp_and_label(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            repo = root / 'repo'
            repo.mkdir()
            sdk, _, avd_home = make_fake_sdk(root, windows=True)
            runner = FakeRunner(handler=self._ready_handler(VALID_PNG))
            out, err = io.StringIO(), io.StringIO()
            fixed_now = lambda: datetime.datetime(2026, 12, 6, 21, 30, 45)

            code = subject.main(
                ['screenshot', '--label', 'Board Screen!'],
                repo=repo,
                runner=runner,
                environ={'ANDROID_HOME': str(sdk), 'ANDROID_AVD_HOME': str(avd_home)},
                out=out,
                err=err,
                is_windows=True,
                now_fn=fixed_now,
            )
            self.assertEqual(subject.EXIT_OK, code, err.getvalue())
            expected = repo / '.scratch' / 'avd-captures' / '20261206-213045-board-screen.png'
            self.assertTrue(expected.is_file())
            self.assertEqual(VALID_PNG, expected.read_bytes())

    def test_screenshot_with_launch_app_starts_app_before_screencap(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            repo = root / 'repo'
            repo.mkdir()
            sdk, _, avd_home = make_fake_sdk(root, windows=True)
            runner = FakeRunner(handler=self._ready_handler(VALID_PNG))
            clock = FakeClock()
            out, err = io.StringIO(), io.StringIO()

            code = subject.main(
                [
                    'screenshot',
                    '--launch-app',
                    '--delay',
                    '1.5',
                    '--out',
                    '.scratch/avd-captures/launched.png',
                ],
                repo=repo,
                runner=runner,
                environ={'ANDROID_HOME': str(sdk), 'ANDROID_AVD_HOME': str(avd_home)},
                out=out,
                err=err,
                is_windows=True,
                sleep_fn=clock.sleep,
                monotonic_fn=clock.monotonic,
            )
            self.assertEqual(subject.EXIT_OK, code, err.getvalue())
            am_index = next(i for i, c in enumerate(runner.commands) if 'am' in c)
            cap_index = next(i for i, c in enumerate(runner.commands) if 'screencap' in c)
            self.assertLess(am_index, cap_index)
            self.assertEqual([1.5], clock.sleeps)

    def test_screenshot_refuses_to_overwrite_existing_file(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            repo = root / 'repo'
            target = repo / '.scratch' / 'avd-captures' / 'existing.png'
            target.parent.mkdir(parents=True, exist_ok=True)
            target.write_bytes(b'original-evidence')
            sdk, _, avd_home = make_fake_sdk(root, windows=True)
            runner = FakeRunner(handler=self._ready_handler(VALID_PNG))
            out, err = io.StringIO(), io.StringIO()

            code = subject.main(
                ['screenshot', '--out', '.scratch/avd-captures/existing.png'],
                repo=repo,
                runner=runner,
                environ={'ANDROID_HOME': str(sdk), 'ANDROID_AVD_HOME': str(avd_home)},
                out=out,
                err=err,
                is_windows=True,
            )
            self.assertEqual(subject.EXIT_USAGE_OR_CONFIG, code)
            self.assertEqual(b'original-evidence', target.read_bytes())
            self.assertFalse(any('screencap' in c for c in runner.commands))

    def test_screenshot_rejects_tracked_repo_and_traversal_paths(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            repo = root / 'repo'
            repo.mkdir()
            sdk, _, avd_home = make_fake_sdk(root, windows=True)
            for bad_out in (
                'lib/leak.png',
                '.scratch/../lib/escape.png',
                'root.png',
                '../escape.png',
                str(root / 'outside.png'),
            ):
                runner = FakeRunner(handler=self._ready_handler(VALID_PNG))
                out, err = io.StringIO(), io.StringIO()
                code = subject.main(
                    ['screenshot', '--out', bad_out],
                    repo=repo,
                    runner=runner,
                    environ={'ANDROID_HOME': str(sdk), 'ANDROID_AVD_HOME': str(avd_home)},
                    out=out,
                    err=err,
                    is_windows=True,
                )
                self.assertEqual(subject.EXIT_USAGE_OR_CONFIG, code, bad_out)
                self.assertEqual([], runner.commands)

    def test_screenshot_rejects_empty_and_non_png_payloads(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            repo = root / 'repo'
            repo.mkdir()
            sdk, _, avd_home = make_fake_sdk(root, windows=True)
            for idx, bad_bytes in enumerate((b'', b'not a png payload\n', b'\x89PNG\r\n\x1a\n')):
                rel = f'.scratch/avd-captures/bad-{idx}.png'
                runner = FakeRunner(handler=self._ready_handler(bad_bytes))
                out, err = io.StringIO(), io.StringIO()
                code = subject.main(
                    ['screenshot', '--out', rel],
                    repo=repo,
                    runner=runner,
                    environ={'ANDROID_HOME': str(sdk), 'ANDROID_AVD_HOME': str(avd_home)},
                    out=out,
                    err=err,
                    is_windows=True,
                )
                self.assertEqual(subject.EXIT_FAILED, code)
                self.assertFalse((repo / rel).exists())


if __name__ == '__main__':
    unittest.main()
