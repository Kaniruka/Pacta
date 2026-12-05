<div align="center">

# Pacta

**把每天过成一条可回看的承诺链：任务、专注、国策与日程落在同一条时间线上。**

[![Flutter checks](https://github.com/Kaniruka/Pacta/actions/workflows/flutter-checks.yml/badge.svg?branch=master)](https://github.com/Kaniruka/Pacta/actions/workflows/flutter-checks.yml)
[![Release](https://github.com/Kaniruka/Pacta/actions/workflows/release.yml/badge.svg)](https://github.com/Kaniruka/Pacta/actions/workflows/release.yml)
[![version](https://img.shields.io/badge/version-0.6.1%2B8-blue)](pubspec.yaml)
[![license](https://img.shields.io/badge/license-GPL--3.0-blue)](LICENSE)

[简体中文](README.md) · [English](README.en.md)

</div>

Flutter 编写的自我调节应用，支持 Android 与 Windows。本地用 Drift/SQLite 保存全部状态，登录后经 Supabase Auth、PostgreSQL 与 RLS 在设备间同步，数据按用户隔离。

## 核心模块

| 模块 | 源码 | 作用 |
| --- | --- | --- |
| 看板 | `lib/src/board` | 今日承诺、国策提示与专注入口 |
| 专注链 | `lib/src/focus` | 计时、链路历史、时钟跳变核对 |
| 国策树 | `lib/src/national_focus` | 国策卡、检查点与提醒 |
| 计划 | `lib/src/plan`、`lib/src/schedules` | 目标、任务与日程安排 |
| 我的 | `lib/src/profile`、`lib/src/sync` | 账号、同步状态、Cloud Snapshot 历史 |

## 快速开始

需要 Flutter 3.47.2 / Dart 3.13.2、Python 3 与 JDK 17；Windows 构建需 Visual Studio 的 C++ 桌面组件，Android 构建需 Android SDK。先跑 `flutter doctor -v`。

```powershell
git clone https://github.com/Kaniruka/Pacta.git
cd Pacta
Copy-Item .env.example .env          # 填 SUPABASE_URL 与 SUPABASE_PUBLISHABLE_KEY
python scripts/fetch_misans.py       # 首次：从小米官方拉取并校验 MiSans 字体
python scripts/pacta_build.py run -d windows
```

`scripts/pacta_build.py` 是唯一推荐的运行与构建入口：它只把 `SUPABASE_URL`、`SUPABASE_PUBLISHABLE_KEY` 写进临时 JSON（构建结束即删除）再交给 `--dart-define-from-file`，原始 `.env` 永不进入 Flutter 命令行。

| 命令 | 作用 |
| --- | --- |
| `python scripts/pacta_build.py` | 交互式两级菜单（也可显式传 `interactive` 或 `-i`）：运行调试 / 构建与打包 / 签名与发布凭据 / Supabase 云端配额与用量 |
| `  run -d windows` | 桌面调试；`-d android` 自动取第一台 Android 设备，或 `-d <device-id>` |
| `python scripts/pacta_build.py run -d emulator-5554 --profile` | 指定设备与构建模式（`--debug`/`--profile`/`--release`） |
| `python scripts/pacta_build.py build --target apk --release --split-per-abi` | 分 ABI 的 APK |
| `python scripts/pacta_build.py build --target apk --release --target-platform android-arm64` | 仅 arm64-v8a 的 APK（现代手机，体积最小） |
| `python scripts/pacta_build.py build --target appbundle --release` | Google Play AAB |
| `python scripts/pacta_build.py build --target windows --release` | Windows Release（自动打包便携包 `build/Pacta-windows-x64-release.zip` 与安装程序 `build/Pacta-windows-x64-setup.exe`） |
| `python scripts/pacta_build.py build --target all --release --require-release-signing` | 全平台，缺正式签名即失败 |
| `python scripts/pacta_build.py build --target apk --dry-run` | 只打印脱敏执行计划，不执行任何命令 |
| `python scripts/pacta_build.py init-keystore` | 生成本机 Android Release 签名，并同步导出 GitHub Secrets 清单 |
| `python scripts/pacta_build.py github-secrets` | 一键汇总 `.env` 与签名文件，输出 `build/github-actions-secrets.txt`（缺签名会自动生成；追加 `--apply` 可经 `gh secret set` 一键写入 GitHub 仓库） |
| `python scripts/pacta_build.py supabase-usage` | 汇总 Supabase 免费额度、数据库与逐用户存储占用（`--view users` 明细、`--top N` 只看前 N 位、`--mask-email` 脱敏、`--json` 机器可读、`--dry-run` 只打印计划） |

白名单之外的键（`SUPABASE_SECRET_KEY`、`SUPABASE_SERVICE_ROLE_KEY`、`SUPABASE_ACCESS_TOKEN`、`TEST_*`、`ANDROID_KEYSTORE_*`）一律不注入、不写入临时文件、不出现在日志里；构建缺少两个客户端键时给出中文报错并以退出码 `2` 结束。

`supabase-usage`（别名 `usage` / `quota`）是唯一读取 `SUPABASE_ACCESS_TOKEN` 与 `SUPABASE_SECRET_KEY` / `SUPABASE_SERVICE_ROLE_KEY` 的命令：有 access token 时走 Management API 精确模式（数据库总量、索引 / TOAST / 系统开销、Storage、30 天 MAU 与逐用户明细），只有 secret key 时走 Service API 估算模式（仅客户端数据行，Storage 与系统开销需 access token）。这些凭据只在本机进程内使用，不写入临时 defines、不传给 Flutter、不出现在 stdout / `--json` / 报错里。

## Android Release 签名

```powershell
python scripts/pacta_build.py github-secrets
# 或已登录 gh CLI 时直接一键推送到当前 GitHub 仓库：
python scripts/pacta_build.py github-secrets --apply
```

脚本会自动检查（缺失时自动生成）两个被 `.gitignore` 忽略的签名文件：`android/app/upload-keystore.jks` 与 `android/key.properties`（`storeFile=upload-keystore.jks`、自动生成的 24 位随机密码，其中 `storePassword` 与 `keyPassword` 默认相同、`keyAlias=pacta-upload`），并将 6 个 GitHub Actions Secrets 完整汇总写入 `build/github-actions-secrets.txt`（同样被 `.gitignore` 忽略），直接打开该文件即可复制全部键值，无需手动找文件或转换 Base64。

`android/app/build.gradle.kts` 的取值顺序是 `android/key.properties` → 环境变量 `ANDROID_KEYSTORE_PATH` / `ANDROID_KEYSTORE_PASSWORD` / `ANDROID_KEY_ALIAS` / `ANDROID_KEY_PASSWORD`。信息齐全才创建 `signingConfigs.release`；本地缺签名时回退 debug 签名并给出明显告警，加 `--require-release-signing`（或 `-PrequireReleaseSigning=true`）则在 Gradle 配置期直接失败。

### GitHub Secrets

`build/github-actions-secrets.txt` 已按 `KEY=VALUE` 列出以下 6 项（或通过 `--apply` 直接写入仓库）：

| Secret | 内容 |
| --- | --- |
| `SUPABASE_URL` | Supabase 项目 URL（取自 `.env`） |
| `SUPABASE_PUBLISHABLE_KEY` | publishable key（取自 `.env`） |
| `ANDROID_KEYSTORE_BASE64` | `android/app/upload-keystore.jks` 的 Base64 编码（脚本已自动转换） |
| `ANDROID_KEYSTORE_PASSWORD` | `android/key.properties` 的 `storePassword` |
| `ANDROID_KEY_ALIAS` | `android/key.properties` 的 `keyAlias`（默认 `pacta-upload`） |
| `ANDROID_KEY_PASSWORD` | `android/key.properties` 的 `keyPassword`（默认与 `storePassword` 相同） |

`release.yml` 在 Tag 构建时缺任一签名 Secret 会显式失败；手动 `workflow_dispatch` 缺签名时跳过 Android 任务并说明原因，Windows 产物（`.zip` 便携包与 `setup.exe` 安装程序）照常构建。

## 自行部署 Supabase

1. 新建 Supabase 项目，Auth 开启 Email 登录、关闭 **Confirm email**；注册资格由数据库白名单控制，应用不发验证邮件也不做自助找回。
2. 从项目 Connect 页取得 Project URL 与 publishable key，填入本机 `.env`。
3. 推送数据库迁移：

   ```powershell
   pnpm install --frozen-lockfile
   pnpm exec supabase login
   pnpm exec supabase link --project-ref <project-ref>
   pnpm exec supabase db push
   ```

4. `python scripts/pacta_admin.py` 创建第一个账号并发放注册资格。该工具只用 `SUPABASE_SECRET_KEY`（项目主 CLI 权限），**绝不进入客户端**。
5. 用普通用户验收注册、登录与数据隔离；权限与 RLS 探针位于 `supabase/tests/`。

细节见 [Supabase 说明](supabase/README.md) 与 [Supabase CLI 流程](https://supabase.com/docs/guides/local-development/cli-workflows)。

## 版本与 Tag

- 唯一真源是 `pubspec.yaml` 的 `version: MAJOR.MINOR.PATCH+BUILD`，`windows/runner/Runner.rc` 的 `#else` 回退宏同步。
- `MAJOR` 不兼容变更；`MINOR` 新增或重构一级目的地、结构版本升级；`PATCH` 修复与体验收敛；`+BUILD` 单调递增，永不随进位归零。
- 只在 `master` 发布节点打 `vMAJOR.MINOR.PATCH` Annotated Tag。`release.yml` 校验 Tag 与 `pubspec.yaml` 一致（仅忽略 `+BUILD`），不一致即失败。
- `0.x` 为测试阶段：接口与数据格式仍会变动，`v0.*` 的 GitHub Release 一律标记为 prerelease。

## 提交前检查

```powershell
flutter analyze
flutter test
python scripts/check_repository_hygiene.py
python -m unittest discover -s scripts -p "test_*.py"
```

## 许可

[GPL-3.0](LICENSE)。MiSans 字体按小米官方授权分发，说明见 [assets/fonts/README.md](assets/fonts/README.md)。
