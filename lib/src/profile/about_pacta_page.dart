import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../theme/pacta_fonts.dart';
import '../theme/pacta_icon_sizes.dart';
import '../theme/pacta_spacing.dart';
import '../ui/pacta_circle_icon_button.dart';
import '../ui/pacta_expressive_loading_indicator.dart';
import '../ui/pacta_grouped_list.dart';
import '../update/update_controller.dart';
import '../update/update_sheets.dart';

/// 应用版本号：与 `pubspec.yaml` 的 `version:` 保持同一个值。
///
/// 仓库没有引入 `package_info_plus`，客户端也不从平台通道读取版本；这里只有
/// 一个常量，改版本时与 `pubspec.yaml` 一起改，界面不再各写一套。
const String pactaAppVersion = '0.7.0+9';

/// 方法论出处：用户提供的知乎原回答。
const String pactaTheorySourceUrl =
    'https://www.zhihu.com/question/19888447/answer/1930799480401293785';

/// MiSans 官方许可 PDF：字体说明行与许可弹层共用同一个地址。
const String pactaMisansLicenseUrl =
    'https://hyperos.mi.com/font-download/MiSans%E5%AD%97%E4%BD%93'
    '%E7%9F%A5%E8%AF%86%E4%BA%A7%E6%9D%83%E8%AE%B8%E5%8F%AF'
    '%E5%8D%8F%E8%AE%AE.pdf';

/// 开源仓库主页。
const String pactaGithubRepoUrl = 'https://github.com/Kaniruka/Pacta';

/// 外部链接打开器签名；默认交给系统外部浏览器，测试可注入替身。
typedef PactaExternalUrlLauncher = Future<bool> Function(Uri uri);

Future<bool> _defaultLaunchExternalUrl(Uri uri) =>
    launchUrl(uri, mode: LaunchMode.externalApplication);

/// 链接弹层里用户选中的动作。
enum _PactaLinkAction { copy, open }

/// 《关于 Pacta》：版本、方法论出处与字体／开源许可。
///
/// 只做三件事：报出当前版本、把理论出处与项目主页摆出来（出处经链接弹层
/// 打开或复制，项目主页点击直达）、给出字体与开源许可入口。页面没有设置项，
/// 也没有次级动作，因此全是静态内容：品牌卡 + 两个 [PactaSectionHeader] 分组。
class AboutPactaPage extends StatelessWidget {
  const AboutPactaPage({
    super.key,
    this.launchExternalUrl = _defaultLaunchExternalUrl,
    this.updateController,
  });

  final PactaExternalUrlLauncher launchExternalUrl;

  /// 自更新入口；宿主未注入时页面仍展示入口，只是无法联网检查。
  final UpdateController? updateController;

  Future<void> _openLink(BuildContext context, String url) async {
    var launched = false;
    try {
      launched = await launchExternalUrl(Uri.parse(url));
    } catch (_) {
      launched = false;
    }
    if (launched || !context.mounted) return;
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      const SnackBar(content: Text('无法打开浏览器，请检查系统默认浏览器设置')),
    );
  }

  Future<void> _copyLink(BuildContext context, String url) async {
    await Clipboard.setData(ClipboardData(text: url));
    if (!context.mounted) return;
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(const SnackBar(content: Text('链接已复制')));
  }

  /// 协议占位：文档尚未发布时明确说明，不编造任何条款内容。
  Future<void> _showUnavailableDocument(
    BuildContext context,
    String title,
  ) async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        key: ValueKey('about-$title-placeholder'),
        title: Text(title),
        content: const Text('这份文档还在准备中，发布后会在这里直接查看。'),
        actions: [
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('知道了'),
          ),
        ],
      ),
    );
  }

  /// 长 URL 不铺在行里：弹层先展示可复制的完整地址，再让用户选择复制或打开。
  Future<void> _showLinkSheet(
    BuildContext context, {
    required String title,
    required String url,
    required Key urlKey,
  }) async {
    final action = await showDialog<_PactaLinkAction>(
      context: context,
      builder: (_) => _PactaLinkDialog(title: title, url: url, urlKey: urlKey),
    );
    if (action == null || !context.mounted) return;
    switch (action) {
      case _PactaLinkAction.copy:
        await _copyLink(context, url);
      case _PactaLinkAction.open:
        await _openLink(context, url);
    }
  }

  /// 手动检查更新：界面立刻反馈检查结果，发现新版直接展开更新说明。
  Future<void> _checkForUpdates(
    BuildContext context,
    UpdateController controller,
  ) async {
    await controller.check(manual: true);
    if (!context.mounted) return;
    switch (controller.checkPhase) {
      case UpdateCheckPhase.updateAvailable:
        await showUpdatePromptSheet(context, controller);
      case UpdateCheckPhase.upToDate:
        _showMessage(context, '已经是最新版本');
      case UpdateCheckPhase.failed:
        _showMessage(context, controller.checkError ?? '暂时无法检查更新，请稍后再试。');
      case UpdateCheckPhase.checking:
      case UpdateCheckPhase.idle:
        break;
    }
  }

  void _showMessage(BuildContext context, String message) {
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        leading: const PactaBackButton(),
        title: const Text('关于 Pacta'),
      ),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: ListView(
            padding: PactaSpacing.pageInsets(context, top: PactaSpacing.lg),
            children: [
              _brandCard(context),
              ..._updateSection(context),
              PactaSectionHeader(title: '条款与许可'),
              PactaGroupedList(
                children: [
                  // T09 落正式文本；v0.7 只预留入口：正式文本尚未就绪，
                  // 点开明确说明即可，不在这里写任何法务措辞。
                  PactaSettingsTile(
                    tileKey: const ValueKey('about-terms-entry'),
                    leadingIcon: Icons.description_outlined,
                    title: '用户协议',
                    onTap: () => _showUnavailableDocument(context, '用户协议'),
                  ),
                  PactaSettingsTile(
                    tileKey: const ValueKey('about-privacy-entry'),
                    leadingIcon: Icons.privacy_tip_outlined,
                    title: '隐私政策',
                    onTap: () => _showUnavailableDocument(context, '隐私政策'),
                  ),
                  PactaSettingsTile(
                    tileKey: const ValueKey('about-theory-source-entry'),
                    leadingIcon: Icons.menu_book_outlined,
                    title: '理论出处',
                    subtitle: '知乎问题 19888447',
                    trailing: Icon(
                      Icons.open_in_new_outlined,
                      size: PactaIconSizes.compact,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                    onTap: () => _showLinkSheet(
                      context,
                      title: '知乎问题 19888447',
                      url: pactaTheorySourceUrl,
                      urlKey: const ValueKey('about-theory-link-url'),
                    ),
                  ),
                  PactaSettingsTile(
                    tileKey: const ValueKey('about-license-entry'),
                    leadingIcon: Icons.article_outlined,
                    title: '开源许可',
                    subtitle: 'Flutter 与各依赖包的许可全文',
                    onTap: () => showLicensePage(
                      context: context,
                      applicationName: 'Pacta',
                      applicationVersion: pactaAppVersion,
                    ),
                  ),
                ],
              ),
              PactaSectionHeader(title: '项目与字体'),
              PactaGroupedList(
                children: [
                  PactaSettingsTile(
                    tileKey: const ValueKey('about-github-repo-entry'),
                    leadingIcon: Icons.code_outlined,
                    title: 'GitHub 项目主页',
                    subtitle: pactaGithubRepoUrl,
                    trailing: Icon(
                      Icons.open_in_new_outlined,
                      size: PactaIconSizes.compact,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                    onTap: () => _openLink(context, pactaGithubRepoUrl),
                  ),
                  PactaSettingsTile(
                    tileKey: const ValueKey('about-misans-license-entry'),
                    leadingIcon: Icons.text_fields_outlined,
                    title: '小米 MiSans 字体',
                    subtitle: '界面与正文统一使用 MiSans；版权归小米所有，按官方许可使用。',
                    // 许可说明是完整句子而非元信息：允许它在窄屏与大字号下
                    // 自然换行，不靠省略号收尾。
                    subtitleMaxLines: 5,
                    trailing: Icon(
                      Icons.open_in_new_outlined,
                      size: PactaIconSizes.compact,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                    onTap: () => _showLinkSheet(
                      context,
                      title: 'MiSans 字体许可',
                      url: pactaMisansLicenseUrl,
                      urlKey: const ValueKey('about-misans-license-url'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// 更新分组：检查更新、更新日志与下载源常驻在这里。
  List<Widget> _updateSection(BuildContext context) {
    final controller = updateController;
    if (controller == null) {
      return [
        PactaSectionHeader(title: '更新'),
        PactaGroupedList(
          children: [
            PactaSettingsTile(
              tileKey: const ValueKey('about-check-update-entry'),
              leadingIcon: Icons.system_update_outlined,
              title: '检查更新',
              subtitle: '当前版本 v$pactaAppVersion',
              onTap: () => _showMessage(context, '暂时无法检查更新，请稍后再试。'),
            ),
            PactaSettingsTile(
              tileKey: const ValueKey('about-changelog-entry'),
              leadingIcon: Icons.newspaper_outlined,
              title: '更新日志',
              subtitle: '最近一版的更新内容',
              onTap: () => _showMessage(context, '暂时无法查看更新日志。'),
            ),
          ],
        ),
      ];
    }
    return [
      ListenableBuilder(
        listenable: controller,
        builder: (context, _) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            PactaSectionHeader(title: '更新'),
            PactaGroupedList(
              children: [
                PactaSettingsTile(
                  tileKey: const ValueKey('about-check-update-entry'),
                  leadingIcon: Icons.system_update_outlined,
                  title: '检查更新',
                  subtitle: _checkSubtitle(controller),
                  trailing: controller.checkPhase == UpdateCheckPhase.checking
                      ? const PactaInlineLoadingIndicator()
                      : null,
                  onTap: controller.checkPhase == UpdateCheckPhase.checking
                      ? null
                      : () => _checkForUpdates(context, controller),
                ),
                PactaSettingsTile(
                  tileKey: const ValueKey('about-changelog-entry'),
                  leadingIcon: Icons.newspaper_outlined,
                  title: '更新日志',
                  subtitle: controller.updateAvailable
                      ? '看看 ${controller.candidate!.versionLabel} 有哪些变化'
                      : '最近一版的更新内容',
                  onTap: () => showChangelogSheet(context, controller),
                ),
                PactaSettingsTile(
                  tileKey: const ValueKey('about-mirror-entry'),
                  leadingIcon: Icons.cloud_queue_outlined,
                  title: '下载源',
                  subtitle: 'GitHub 直连或加速镜像，网络不畅时可切换',
                  onTap: () => showUpdateMirrorSheet(context, controller),
                ),
              ],
            ),
          ],
        ),
      ),
    ];
  }

  String? _checkSubtitle(UpdateController controller) {
    switch (controller.checkPhase) {
      case UpdateCheckPhase.checking:
        return null;
      case UpdateCheckPhase.updateAvailable:
        return '有新版本 ${controller.candidate!.versionLabel}';
      case UpdateCheckPhase.upToDate:
        return '已经是最新版本';
      case UpdateCheckPhase.failed:
        return '暂时无法检查，点击重试';
      case UpdateCheckPhase.idle:
        return '当前版本 v$pactaAppVersion';
    }
  }

  /// 品牌卡：应用图标 + 应用名 + 版本胶囊，三者一条阅读线。
  Widget _brandCard(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(PactaSpacing.lg),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Image.asset(
                'assets/branding/pacta-icon.png',
                key: const ValueKey('about-brand-mark'),
                width: 56,
                height: 56,
                fit: BoxFit.cover,
                semanticLabel: 'Pacta 图标',
              ),
            ),
            const SizedBox(width: PactaSpacing.lg),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('Pacta', style: theme.textTheme.headlineSmall),
                  const SizedBox(height: PactaSpacing.xxs),
                  Text(
                    '聚焦与自我调节的记录工具',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: PactaSpacing.md),
            Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                _versionPill(context),
                if (updateController != null)
                  ListenableBuilder(
                    listenable: updateController!,
                    builder: (context, _) {
                      if (!updateController!.updateAvailable) {
                        return const SizedBox.shrink();
                      }
                      return Padding(
                        padding: const EdgeInsets.only(top: PactaSpacing.xxs),
                        child: Text(
                          '有新版',
                          key: const ValueKey('about-new-version-badge'),
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: colors.primary,
                            fontWeight: PactaFonts.medium,
                          ),
                        ),
                      );
                    },
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  /// 版本胶囊：一眼可读的 `v0.7.0+9`，与开源许可页显示的版本同一个常量。
  Widget _versionPill(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Container(
      key: const ValueKey('about-version-pill'),
      padding: const EdgeInsets.symmetric(
        horizontal: PactaSpacing.md,
        vertical: PactaSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: colors.primaryContainer,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        'v$pactaAppVersion',
        style: theme.textTheme.labelLarge?.copyWith(
          color: colors.onPrimaryContainer,
          fontWeight: PactaFonts.medium,
        ),
      ),
    );
  }
}

/// 轻量链接弹层：完整 URL 可选中，动作只有「复制链接」与「打开链接」。
class _PactaLinkDialog extends StatelessWidget {
  const _PactaLinkDialog({
    required this.title,
    required this.url,
    required this.urlKey,
  });

  final String title;
  final String url;
  final Key urlKey;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return AlertDialog(
      title: Text(title),
      content: Container(
        padding: const EdgeInsets.all(PactaSpacing.md),
        decoration: BoxDecoration(
          color: colors.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(PactaSpacing.md),
          border: Border.all(color: colors.outlineVariant),
        ),
        child: SelectableText(
          url,
          key: urlKey,
          style: theme.textTheme.bodyMedium,
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(_PactaLinkAction.copy),
          child: const Text('复制链接'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(_PactaLinkAction.open),
          child: const Text('打开链接'),
        ),
      ],
    );
  }
}
