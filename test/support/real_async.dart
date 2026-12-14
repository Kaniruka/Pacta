import 'package:flutter_test/flutter_test.dart';

/// 让真实 isolate / 文件 I/O 完成后，再按正常节奏 pump 到稳定。
///
/// 同步预览阶段会把整库指纹计算放进后台 isolate；`pumpAndSettle` 只推进
/// 假时钟，不会等真实 isolate 返回。需要跨过该阶段的 widget 测试先调用本
/// 助手，再断言后续弹层或状态。
Future<void> settleAfterRealAsync(WidgetTester tester) async {
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 50)),
  );
  await tester.pumpAndSettle();
}
