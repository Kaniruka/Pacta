import 'package:flutter_test/flutter_test.dart';
import 'package:pacta/src/notifications/notification_activation_router.dart';
import 'package:pacta/src/notifications/notification_delivery.dart';

void main() {
  test('点击下载完成通知只请求安装，不进入专注或日程路由', () async {
    final router = NotificationActivationRouter();
    addTearDown(router.dispose);
    var updates = 0;
    final focus = <String>[];
    final schedule = <Object>[];
    final updateSub = router.updateReadyRequests.listen((_) => updates++);
    final focusSub = router.openFlowRequests.listen(focus.add);
    final scheduleSub = router.openScheduleRequests.listen(schedule.add);
    addTearDown(updateSub.cancel);
    addTearDown(focusSub.cancel);
    addTearDown(scheduleSub.cancel);

    router.route(
      const NotificationActivation(
        id: 2301,
        payload: NotificationActivationRouter.updateReadyPayload,
      ),
    );
    await Future<void>.delayed(Duration.zero);

    expect(updates, 1);
    expect(focus, isEmpty);
    expect(schedule, isEmpty);
    expect(router.takePendingOpenRequest(), isNull);
  });

  test('普通通知负载仍进入专注路由', () async {
    final router = NotificationActivationRouter();
    addTearDown(router.dispose);
    var updates = 0;
    final focus = <String>[];
    final updateSub = router.updateReadyRequests.listen((_) => updates++);
    final focusSub = router.openFlowRequests.listen(focus.add);
    addTearDown(updateSub.cancel);
    addTearDown(focusSub.cancel);

    router.route(
      const NotificationActivation(id: 2200, payload: 'session:abc'),
    );
    await Future<void>.delayed(Duration.zero);

    expect(updates, 0);
    expect(focus, ['session:abc']);
  });
}
