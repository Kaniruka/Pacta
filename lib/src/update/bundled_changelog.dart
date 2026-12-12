import 'app_version.dart';

/// 随包内置的简明更新说明。
///
/// 在线时优先使用 GitHub Release 正文；断网、被限流或镜像都不可用时退回这里，
/// 保证「更新日志」总有一份可读内容，而不是空白或报错。
class BundledChangelog {
  const BundledChangelog({required this.version, required this.sections});

  final AppVersion version;

  /// 每节一个小标题 + 若干条要点，按展示顺序排列。
  final List<ChangelogSection> sections;

  /// 与未发布版本对应的人话更新内容（随包发布时要与版本号一起更新）。
  ///
  /// 不写任何内部代号或技术机制：只描述用户能感知的变化。
  static const BundledChangelog current = BundledChangelog(
    version: AppVersion(0, 7, 0),
    sections: <ChangelogSection>[
      ChangelogSection(
        title: '计划',
        bullets: <String>['日历里可以直接记一句随手记，可选情绪、事件或灵感标签。'],
      ),
      ChangelogSection(
        title: '践行',
        bullets: <String>['国策树改为全屏画布，单指即可平移。', '专注链从页顶开始，不再贴着底栏。'],
      ),
      ChangelogSection(
        title: '数据',
        bullets: <String>['新增独立的数据页，汇总专注、国策与趋势。', '热力图可以标出当天新点亮的国策。'],
      ),
      ChangelogSection(
        title: '我的',
        bullets: <String>[
          '页面按数据、AI 与设备重新分组，个人记忆提升为一级入口。',
          '应用图标换成正式版本，开屏不再闪两层。',
        ],
      ),
    ],
  );

  /// 拼成纯文本正文，供回退时展示。
  String get plainText {
    final buffer = StringBuffer();
    for (final section in sections) {
      buffer.writeln(section.title);
      for (final bullet in section.bullets) {
        buffer.writeln('• $bullet');
      }
    }
    return buffer.toString().trimRight();
  }
}

class ChangelogSection {
  const ChangelogSection({required this.title, required this.bullets});

  final String title;
  final List<String> bullets;
}
