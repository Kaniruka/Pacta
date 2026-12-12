import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pacta/src/tasks/task_database.dart';
import 'package:pacta/src/tasks/task_models.dart';
import 'package:pacta/src/tasks/task_repository.dart';

/// T03：任务创建后分类双向锁定，目标默认分类仍可编辑。
void main() {
  late PactaDatabase database;
  late LocalTaskRepository repository;
  final now = DateTime.utc(2026, 12, 13, 8);

  setUp(() {
    database = PactaDatabase(NativeDatabase.memory());
    repository = LocalTaskRepository(
      database: database,
      userId: 'lock-user',
      now: () => now,
    );
  });

  tearDown(() async {
    await repository.dispose();
    await database.close();
  });

  Future<Task> seedTask(
    TaskClassification classification, {
    String title = '锁定任务',
  }) async {
    final goal = await repository.createGoal(
      GoalDraft(title: '$title 目标', classification: classification),
    );
    return repository.createTask(
      goal.id,
      TaskDraft(title: title, classification: classification),
    );
  }

  test('精锐改普通与普通改精锐都被仓储拒绝', () async {
    final elite = await seedTask(TaskClassification.elite, title: '精锐任务');
    final regular = await seedTask(TaskClassification.regular, title: '普通任务');

    await expectLater(
      repository.updateTask(
        elite.id,
        const TaskDraft(
          title: '精锐任务',
          classification: TaskClassification.regular,
        ),
      ),
      throwsStateError,
    );
    await expectLater(
      repository.updateTask(
        regular.id,
        const TaskDraft(
          title: '普通任务',
          classification: TaskClassification.elite,
        ),
      ),
      throwsStateError,
    );

    final goals = await repository.getGoals();
    final tasks = {
      for (final goal in goals)
        for (final task in goal.tasks) task.id: task.classification,
    };
    expect(tasks[elite.id], TaskClassification.elite, reason: '精锐任务分类保持不变');
    expect(tasks[regular.id], TaskClassification.regular, reason: '普通任务分类保持不变');
  });

  test('被拒绝的分类变更不落库，随后同分类编辑仍可修改其它字段', () async {
    final task = await seedTask(TaskClassification.regular, title: '改写前');

    await expectLater(
      repository.updateTask(
        task.id,
        const TaskDraft(
          title: '不应落库',
          classification: TaskClassification.elite,
        ),
      ),
      throwsStateError,
    );
    final unchanged = (await repository.getGoals()).single.tasks.single;
    expect(unchanged.title, '改写前', reason: '拒绝的草稿整条不落库');

    final edited = await repository.updateTask(
      task.id,
      const TaskDraft(
        title: '改写后',
        classification: TaskClassification.regular,
        estimatedMinutes: 30,
      ),
    );
    expect(edited.title, '改写后');
    expect(edited.classification, TaskClassification.regular);
    expect(edited.estimatedMinutes, 30);
  });

  test('编辑草稿不带分类时沿用原分类，不会被目标默认值改写', () async {
    final goal = await repository.createGoal(
      const GoalDraft(
        title: '默认分类目标',
        classification: TaskClassification.elite,
      ),
    );
    final task = await repository.createTask(
      goal.id,
      const TaskDraft(title: '沿用分类', classification: null),
    );
    expect(task.classification, TaskClassification.elite);

    await repository.updateGoal(
      goal.id,
      const GoalDraft(
        title: '默认分类目标',
        classification: TaskClassification.regular,
      ),
    );
    final edited = await repository.updateTask(
      task.id,
      const TaskDraft(title: '沿用分类后', classification: null),
    );
    expect(
      edited.classification,
      TaskClassification.elite,
      reason: '目标默认值只作用于新任务',
    );
  });

  test('目标默认分类可双向编辑，只影响之后新建的任务', () async {
    final goal = await repository.createGoal(
      const GoalDraft(title: '默认值', classification: TaskClassification.regular),
    );
    final before = await repository.createTask(
      goal.id,
      const TaskDraft(title: '既有任务', classification: null),
    );
    expect(before.classification, TaskClassification.regular);

    await repository.updateGoal(
      goal.id,
      const GoalDraft(title: '默认值', classification: TaskClassification.elite),
    );
    final eliteAfter = await repository.createTask(
      goal.id,
      const TaskDraft(title: '之后的任务', classification: null),
    );
    expect(eliteAfter.classification, TaskClassification.elite);
    final revised = (await repository.getGoals()).single;
    expect(
      revised.tasks.firstWhere((task) => task.id == before.id).classification,
      TaskClassification.regular,
      reason: '既有任务不随目标默认分类改变',
    );

    await repository.updateGoal(
      goal.id,
      const GoalDraft(title: '默认值', classification: TaskClassification.regular),
    );
    final regularAfter = await repository.createTask(
      goal.id,
      const TaskDraft(title: '再之后的任务', classification: null),
    );
    expect(regularAfter.classification, TaskClassification.regular);
  });
}
