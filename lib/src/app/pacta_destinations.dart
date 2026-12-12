import 'package:flutter/material.dart';

/// 一级目的地：固定顺序 `计划 / 践行 / 数据 / 我的`。
///
/// 践行内部的国策树与专注链只是二级视图，不再各自占用一枚底栏入口；
/// 数据承接原看板的只读分析面。
enum PactaDestination {
  plan,
  practice,
  data,
  my;

  String get label => switch (this) {
    PactaDestination.plan => '计划',
    PactaDestination.practice => '践行',
    PactaDestination.data => '数据',
    PactaDestination.my => '我的',
  };

  IconData get icon => switch (this) {
    PactaDestination.plan => Icons.event_note_outlined,
    PactaDestination.practice => Icons.bolt_outlined,
    PactaDestination.data => Icons.bar_chart_outlined,
    PactaDestination.my => Icons.person_outline,
  };

  IconData get selectedIcon => switch (this) {
    PactaDestination.plan => Icons.event_note,
    PactaDestination.practice => Icons.bolt,
    PactaDestination.data => Icons.bar_chart,
    PactaDestination.my => Icons.person,
  };

  /// 可作为默认启动页的目的地：我的只承载账号与设置，不作为启动页。
  bool get canStart => this != PactaDestination.my;
}

/// 底栏与侧栏共用的固定目的地顺序。
const List<PactaDestination> pactaDestinations = [
  PactaDestination.plan,
  PactaDestination.practice,
  PactaDestination.data,
  PactaDestination.my,
];

/// 默认启动页可选项，顺序与底栏一致。
const List<PactaDestination> pactaStartupChoices = [
  PactaDestination.plan,
  PactaDestination.practice,
  PactaDestination.data,
];
