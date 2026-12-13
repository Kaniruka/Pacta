import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pacta/main.dart';
import 'package:pacta/src/profile/about_pacta_page.dart';
import 'package:pacta/src/update/update_controller.dart';
import 'package:pacta/src/update/update_http_client.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fake_auth_repository.dart';
import '../support/plan_navigation.dart';

/// MiSans 官方许可 PDF 的完整地址，独立抄自 `assets/fonts/README.md`。
const _misansLicenseUrl =
    'https://hyperos.mi.com/font-download/MiSans%E5%AD%97%E4%BD%93'
    '%E7%9F%A5%E8%AF%86%E4%BA%A7%E6%9D%83%E8%AE%B8%E5%8F%AF'
    '%E5%8D%8F%E8%AE%AE.pdf';

const _misansSubtitle = '界面与正文统一使用 MiSans；版权归小米所有，按官方许可使用。';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('关于页展示版本、理论出处与字体／许可入口', (tester) async {
    // 关于页现在多了更新分组：用更高的视口让整页一次性参与布局，断言
    // 不依赖懒加载的滚动位置。
    await tester.binding.setSurfaceSize(const Size(800, 1600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        theme: pactaTheme(Brightness.light),
        home: const AboutPactaPage(),
      ),
    );
    await tester.pumpAndSettle();

    // 版本胶囊与 pubspec 同源：单一常量同时喂给版本胶囊与许可页。
    expect(find.text('v0.7.0+9'), findsOneWidget);
    expect(find.byKey(const ValueKey('about-version-pill')), findsOneWidget);
    // 品牌卡渲染正式应用图标，不再使用旧的锚点图标。
    final brandMark = tester.widget<Image>(
      find.byKey(const ValueKey('about-brand-mark')),
    );
    expect(brandMark.image, isA<AssetImage>());
    expect(
      (brandMark.image as AssetImage).assetName,
      'assets/branding/pacta-icon.png',
    );
    expect(find.byIcon(Icons.anchor_rounded), findsNothing);
    expect(find.text('Pacta'), findsOneWidget);
    // v0.7 在关于页预留法务入口：条款与许可分组内先放占位入口。
    expect(find.text('条款与许可'), findsOneWidget);
    expect(find.text('用户协议'), findsOneWidget);
    expect(find.text('隐私政策'), findsOneWidget);
    expect(find.text('理论出处'), findsOneWidget);
    expect(find.text('知乎问题 19888447'), findsOneWidget);
    expect(find.text('开源许可'), findsOneWidget);
    expect(find.text('项目与字体'), findsOneWidget);
    // 知乎行只保留人类可读的短副标题，长 URL 不再铺在页面上。
    expect(find.text(pactaTheorySourceUrl), findsNothing);
    // GitHub 项目地址仍完整可见。
    expect(find.text('GitHub 项目主页'), findsOneWidget);
    expect(find.text(pactaGithubRepoUrl), findsOneWidget);
    expect(find.text('小米 MiSans 字体'), findsOneWidget);
    expect(find.text(_misansSubtitle), findsOneWidget);
    expect(find.byKey(const ValueKey('about-license-entry')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('点击出处行打开链接弹层，完整 URL 通过打开链接跳转', (tester) async {
    final launchedUris = <Uri>[];

    await tester.pumpWidget(
      MaterialApp(
        theme: pactaTheme(Brightness.light),
        home: AboutPactaPage(
          launchExternalUrl: (uri) async {
            launchedUris.add(uri);
            return true;
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('about-theory-source-entry')));
    await tester.pumpAndSettle();

    expect(find.byType(AlertDialog), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text('知乎问题 19888447'),
      ),
      findsOneWidget,
    );
    expect(find.text(pactaTheorySourceUrl), findsOneWidget);
    expect(
      tester
          .widget<SelectableText>(
            find.byKey(const ValueKey('about-theory-link-url')),
          )
          .data,
      pactaTheorySourceUrl,
    );

    await tester.tap(find.text('打开链接'));
    await tester.pumpAndSettle();

    expect(launchedUris, [Uri.parse(pactaTheorySourceUrl)]);
    expect(find.byType(AlertDialog), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('链接弹层打开失败时沿用外部启动器失败提示', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: pactaTheme(Brightness.light),
        home: AboutPactaPage(launchExternalUrl: (_) async => false),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('about-theory-source-entry')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('打开链接'));
    await tester.pumpAndSettle();

    expect(find.text('无法打开浏览器，请检查系统默认浏览器设置'), findsOneWidget);
    expect(find.byType(AlertDialog), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('复制链接写入系统剪贴板并给出轻量反馈', (tester) async {
    String? copiedText;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'Clipboard.setData') {
            copiedText = (call.arguments as Map)['text'] as String;
          }
          return null;
        });
    addTearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null);
    });

    await tester.pumpWidget(
      MaterialApp(
        theme: pactaTheme(Brightness.light),
        home: const AboutPactaPage(),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('about-theory-source-entry')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('复制链接'));
    await tester.pumpAndSettle();

    expect(copiedText, pactaTheorySourceUrl);
    expect(find.text('链接已复制'), findsOneWidget);
    expect(find.byType(AlertDialog), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('GitHub 项目主页行保持完整 URL 与直接打开外部浏览器', (tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 1600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final launchedUris = <Uri>[];
    var shouldSucceed = true;

    await tester.pumpWidget(
      MaterialApp(
        theme: pactaTheme(Brightness.light),
        home: AboutPactaPage(
          launchExternalUrl: (uri) async {
            launchedUris.add(uri);
            return shouldSucceed;
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text(pactaGithubRepoUrl), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('about-github-repo-entry')));
    await tester.pumpAndSettle();
    expect(launchedUris, [Uri.parse(pactaGithubRepoUrl)]);
    expect(find.byType(AlertDialog), findsNothing);

    shouldSucceed = false;
    await tester.tap(find.byKey(const ValueKey('about-github-repo-entry')));
    await tester.pumpAndSettle();
    expect(find.text('无法打开浏览器，请检查系统默认浏览器设置'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('点击字体行打开 MiSans 官方许可弹层并打开 PDF', (tester) async {
    final launchedUris = <Uri>[];

    await tester.pumpWidget(
      MaterialApp(
        theme: pactaTheme(Brightness.light),
        home: AboutPactaPage(
          launchExternalUrl: (uri) async {
            launchedUris.add(uri);
            return true;
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    final fontEntry = find.byKey(const ValueKey('about-misans-license-entry'));
    await tester.scrollUntilVisible(
      fontEntry,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(fontEntry);
    await tester.pumpAndSettle();

    expect(find.byType(AlertDialog), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text('MiSans 字体许可'),
      ),
      findsOneWidget,
    );
    expect(find.text(_misansLicenseUrl), findsOneWidget);
    expect(
      tester
          .widget<SelectableText>(
            find.byKey(const ValueKey('about-misans-license-url')),
          )
          .data,
      _misansLicenseUrl,
    );

    await tester.tap(find.text('打开链接'));
    await tester.pumpAndSettle();

    expect(launchedUris, [Uri.parse(_misansLicenseUrl)]);
    expect(tester.takeException(), isNull);
  });

  testWidgets('360dp 下字体副标题与许可弹层链接完整不截断', (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(
      MaterialApp(
        theme: pactaTheme(Brightness.light),
        home: const AboutPactaPage(),
      ),
    );
    await tester.pumpAndSettle();

    final theoryParagraph = tester.renderObject<RenderParagraph>(
      find.text('知乎问题 19888447'),
    );
    expect(theoryParagraph.didExceedMaxLines, isFalse);

    final fontEntry = find.byKey(const ValueKey('about-misans-license-entry'));
    await tester.scrollUntilVisible(
      fontEntry,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();

    final fontSubtitle = find.text(_misansSubtitle);
    expect(fontSubtitle, findsOneWidget);
    expect(
      tester.renderObject<RenderParagraph>(fontSubtitle).didExceedMaxLines,
      isFalse,
    );

    await tester.tap(fontEntry);
    await tester.pumpAndSettle();

    expect(find.text(_misansLicenseUrl), findsOneWidget);
    final selectable = tester.widget<SelectableText>(
      find.byKey(const ValueKey('about-misans-license-url')),
    );
    expect(selectable.data, _misansLicenseUrl);
    expect(selectable.maxLines, isNull);
    expect(tester.takeException(), isNull);
  });

  testWidgets('开源许可入口打开 LicensePage', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: pactaTheme(Brightness.light),
        home: const AboutPactaPage(),
      ),
    );
    await tester.pumpAndSettle();

    final licenseEntry = find.byKey(const ValueKey('about-license-entry'));
    await tester.ensureVisible(licenseEntry);
    await tester.pumpAndSettle();
    await tester.tap(licenseEntry);
    // LicensePage 加载许可时一直有一枚进度指示器，pumpAndSettle 永远等不到
    // 静止，因此只推进路由动画。
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    expect(find.byType(LicensePage), findsOneWidget);
    final page = tester.widget<LicensePage>(find.byType(LicensePage));
    expect(page.applicationName, 'Pacta');
    expect(page.applicationVersion, '0.7.0+9');
    expect(tester.takeException(), isNull);
  });

  testWidgets('法务占位入口明确说明文档未就绪而不编造条款', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: pactaTheme(Brightness.light),
        home: const AboutPactaPage(),
      ),
    );
    await tester.pumpAndSettle();

    for (final entry in [
      ('about-terms-entry', '用户协议'),
      ('about-privacy-entry', '隐私政策'),
    ]) {
      await tester.tap(find.byKey(ValueKey(entry.$1)));
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsOneWidget);
      expect(find.text('这份文档还在准备中，发布后会在这里直接查看。'), findsOneWidget);
      await tester.tap(find.text('知道了'));
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('我的页不再常驻退出登录，改为关于 Pacta 入口', (tester) async {
    tester.view.physicalSize = const Size(800, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    await tester.pumpWidget(
      PactaApp(authRepository: FakeAuthRepository()..signedInUser = 'about-me'),
    );
    await tester.pumpAndSettle();
    await openProfile(tester);
    await tester.pumpAndSettle();

    expect(find.byType(MyPage), findsOneWidget);
    expect(find.text('退出登录'), findsNothing);

    final entry = find.byKey(const ValueKey('my-about-entry'));
    await tester.scrollUntilVisible(
      entry,
      200,
      scrollable: find
          .descendant(
            of: find.byType(MyPage),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.pumpAndSettle();

    await tester.tap(entry);
    await tester.pumpAndSettle();

    expect(find.byType(AboutPactaPage), findsOneWidget);
    expect(find.text('v$pactaAppVersion'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('手动检查发现新版时顶部品牌卡实时亮出有新版徽标', (tester) async {
    final controller = UpdateController(
      currentVersion: '0.7.0+9',
      platformKey: 'android-arm64',
      localSnapshotSchemaVersion: 7,
      client: GitHubReleaseClient(
        http: _StaticReleaseHttp(
          jsonEncode([
            {
              'tag_name': 'v0.7.1',
              'name': 'Pacta v0.7.1',
              'body': '修复若干问题',
              'draft': false,
              'prerelease': true,
              'assets': <Object?>[],
            },
          ]),
        ),
      ),
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      MaterialApp(
        theme: pactaTheme(Brightness.light),
        home: AboutPactaPage(updateController: controller),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('about-new-version-badge')), findsNothing);

    await tester.runAsync(() => controller.check(manual: true));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('about-new-version-badge')),
      findsOneWidget,
    );
  });
}

class _StaticReleaseHttp implements UpdateHttpClient {
  const _StaticReleaseHttp(this._body);

  final String _body;

  @override
  Future<UpdateHttpResponse> get(
    Uri url, {
    Map<String, String>? headers,
  }) async => UpdateHttpResponse(statusCode: 200, body: _body);
}
