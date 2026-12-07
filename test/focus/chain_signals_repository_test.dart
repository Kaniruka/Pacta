import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pacta/src/auth/user_lifecycle.dart';
import 'package:pacta/src/focus/chain_signals_repository.dart';
import 'package:pacta/src/tasks/task_database.dart';

void main() {
  test('suspended users can read signals but cannot change them', () async {
    final database = PactaDatabase(NativeDatabase.memory());
    try {
      final repository = ChainSignalsRepository(
        database: database,
        userId: 'a',
        lifecycleAccess: _SuspendedAccess(),
      );
      expect((await repository.get()).focusMarker, isEmpty);
      await expectLater(
        repository.save(const ChainSignalTexts(focusMarker: '坐下')),
        throwsA(isA<UserOperationsSuspendedException>()),
      );
      expect((await repository.get()).focusMarker, isEmpty);
    } finally {
      await database.close();
    }
  });

  test(
    'persists independently for each user across reopening the database',
    () async {
      final directory = Directory.systemTemp.createTempSync('pacta-signals-');
      final file = File('${directory.path}/signals.sqlite');
      var database = PactaDatabase(NativeDatabase(file));
      try {
        final own = ChainSignalsRepository(database: database, userId: 'a');
        final other = ChainSignalsRepository(database: database, userId: 'b');
        expect((await own.get()).appointmentTriggerSignal, isEmpty);
        await own.save(
          const ChainSignalTexts(
            appointmentTriggerSignal: ' 戴耳机 ',
            focusMarker: '坐下',
          ),
        );
        expect((await other.get()).focusMarker, isEmpty);
        await other.save(const ChainSignalTexts(focusMarker: '关门'));
        await database.close();
        database = PactaDatabase(NativeDatabase(file));
        final restored = await ChainSignalsRepository(
          database: database,
          userId: 'a',
        ).get();
        expect(restored.appointmentTriggerSignal, '戴耳机');
        expect(restored.focusMarker, '坐下');
        expect(
          (await ChainSignalsRepository(
            database: database,
            userId: 'b',
          ).get()).focusMarker,
          '关门',
        );
      } finally {
        await database.close();
        directory.deleteSync(recursive: true);
      }
    },
  );

  test('one shared marker is stored in both marker fields and leaves records alone', () async {
    final database = PactaDatabase(NativeDatabase.memory());
    try {
      final repository = ChainSignalsRepository(
        database: database,
        userId: 'a',
      );
      await database.customStatement(
        "INSERT INTO focus_chain_records VALUES ('a', 'regular', 3, 4, 1)",
      );

      await repository.save(const ChainSignalTexts(focusMarker: ' 坐下 '));

      final row = await database.select(database.chainSignals).getSingle();
      expect(row.eliteFocusMarker, '坐下');
      expect(row.regularFocusMarker, '坐下');
      expect((await repository.get()).focusMarker, '坐下');
      final record = await database
          .select(database.focusChainRecords)
          .getSingle();
      expect(record.currentConsecutive, 3);
      expect(record.bestConsecutive, 4);
    } finally {
      await database.close();
    }
  });
}

class _SuspendedAccess implements UserLifecycleAccess {
  @override
  Future<bool> isSuspended() async => true;

  @override
  Future<void> requireActive() async =>
      throw const UserOperationsSuspendedException();
}
