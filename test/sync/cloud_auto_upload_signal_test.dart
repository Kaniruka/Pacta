import 'package:flutter_test/flutter_test.dart';
import 'package:pacta/src/sync/cloud_auto_upload_signal.dart';

void main() {
  test('信号总线把每个通道原样转给当前目标', () {
    final bus = CloudAutoUploadSignalBus();
    final seen = <CloudAutoUploadScope>[];
    bus.bind(seen.add);

    bus.notify(CloudAutoUploadScope.planScheduleNotes);
    bus.notify(CloudAutoUploadScope.focusAppointmentSettlement);
    bus.notify(CloudAutoUploadScope.nationalFocus);

    expect(seen, [
      CloudAutoUploadScope.planScheduleNotes,
      CloudAutoUploadScope.focusAppointmentSettlement,
      CloudAutoUploadScope.nationalFocus,
    ]);
  });

  test('没有目标时信号安全丢弃', () {
    final bus = CloudAutoUploadSignalBus();
    bus.notify(CloudAutoUploadScope.nationalFocus);
    expect(bus.hasTarget, isFalse);
  });

  test('旧协调器解绑不会摘掉后绑定的新目标', () {
    final bus = CloudAutoUploadSignalBus();
    void oldTarget(CloudAutoUploadScope _) {}
    void newTarget(CloudAutoUploadScope _) {}
    bus.bind(oldTarget);
    bus.bind(newTarget);

    bus.unbind(oldTarget);
    expect(bus.hasTarget, isTrue);

    final seen = <CloudAutoUploadScope>[];
    bus.bind(seen.add);
    bus.unbind(newTarget);
    bus.notify(CloudAutoUploadScope.planScheduleNotes);
    expect(seen, [CloudAutoUploadScope.planScheduleNotes]);
  });
}
