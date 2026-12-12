// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'task_database.dart';

// ignore_for_file: type=lint
class $LocalGoalsTable extends LocalGoals
    with TableInfo<$LocalGoalsTable, LocalGoal> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $LocalGoalsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _userIdMeta = const VerificationMeta('userId');
  @override
  late final GeneratedColumn<String> userId = GeneratedColumn<String>(
    'user_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _titleMeta = const VerificationMeta('title');
  @override
  late final GeneratedColumn<String> title = GeneratedColumn<String>(
    'title',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _descriptionMeta = const VerificationMeta(
    'description',
  );
  @override
  late final GeneratedColumn<String> description = GeneratedColumn<String>(
    'description',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _classificationMeta = const VerificationMeta(
    'classification',
  );
  @override
  late final GeneratedColumn<String> classification = GeneratedColumn<String>(
    'classification',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _deletedAtMeta = const VerificationMeta(
    'deletedAt',
  );
  @override
  late final GeneratedColumn<DateTime> deletedAt = GeneratedColumn<DateTime>(
    'deleted_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _isPinnedMeta = const VerificationMeta(
    'isPinned',
  );
  @override
  late final GeneratedColumn<bool> isPinned = GeneratedColumn<bool>(
    'is_pinned',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_pinned" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _sortOrderMeta = const VerificationMeta(
    'sortOrder',
  );
  @override
  late final GeneratedColumn<int> sortOrder = GeneratedColumn<int>(
    'sort_order',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    userId,
    id,
    title,
    description,
    classification,
    createdAt,
    updatedAt,
    deletedAt,
    isPinned,
    sortOrder,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'local_goals';
  @override
  VerificationContext validateIntegrity(
    Insertable<LocalGoal> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('user_id')) {
      context.handle(
        _userIdMeta,
        userId.isAcceptableOrUnknown(data['user_id']!, _userIdMeta),
      );
    } else if (isInserting) {
      context.missing(_userIdMeta);
    }
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('title')) {
      context.handle(
        _titleMeta,
        title.isAcceptableOrUnknown(data['title']!, _titleMeta),
      );
    } else if (isInserting) {
      context.missing(_titleMeta);
    }
    if (data.containsKey('description')) {
      context.handle(
        _descriptionMeta,
        description.isAcceptableOrUnknown(
          data['description']!,
          _descriptionMeta,
        ),
      );
    }
    if (data.containsKey('classification')) {
      context.handle(
        _classificationMeta,
        classification.isAcceptableOrUnknown(
          data['classification']!,
          _classificationMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_classificationMeta);
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    if (data.containsKey('deleted_at')) {
      context.handle(
        _deletedAtMeta,
        deletedAt.isAcceptableOrUnknown(data['deleted_at']!, _deletedAtMeta),
      );
    }
    if (data.containsKey('is_pinned')) {
      context.handle(
        _isPinnedMeta,
        isPinned.isAcceptableOrUnknown(data['is_pinned']!, _isPinnedMeta),
      );
    }
    if (data.containsKey('sort_order')) {
      context.handle(
        _sortOrderMeta,
        sortOrder.isAcceptableOrUnknown(data['sort_order']!, _sortOrderMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {userId, id};
  @override
  LocalGoal map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return LocalGoal(
      userId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}user_id'],
      )!,
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      title: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}title'],
      )!,
      description: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}description'],
      )!,
      classification: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}classification'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
      deletedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}deleted_at'],
      ),
      isPinned: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_pinned'],
      )!,
      sortOrder: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}sort_order'],
      ),
    );
  }

  @override
  $LocalGoalsTable createAlias(String alias) {
    return $LocalGoalsTable(attachedDatabase, alias);
  }
}

class LocalGoal extends DataClass implements Insertable<LocalGoal> {
  final String userId;
  final String id;
  final String title;
  final String description;
  final String classification;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;

  /// 35：账号级置顶标记与手动排序位（仅业务快照携带，旧逐实体同步不写）。
  final bool isPinned;
  final int? sortOrder;
  const LocalGoal({
    required this.userId,
    required this.id,
    required this.title,
    required this.description,
    required this.classification,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
    required this.isPinned,
    this.sortOrder,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['user_id'] = Variable<String>(userId);
    map['id'] = Variable<String>(id);
    map['title'] = Variable<String>(title);
    map['description'] = Variable<String>(description);
    map['classification'] = Variable<String>(classification);
    map['created_at'] = Variable<DateTime>(createdAt);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    if (!nullToAbsent || deletedAt != null) {
      map['deleted_at'] = Variable<DateTime>(deletedAt);
    }
    map['is_pinned'] = Variable<bool>(isPinned);
    if (!nullToAbsent || sortOrder != null) {
      map['sort_order'] = Variable<int>(sortOrder);
    }
    return map;
  }

  LocalGoalsCompanion toCompanion(bool nullToAbsent) {
    return LocalGoalsCompanion(
      userId: Value(userId),
      id: Value(id),
      title: Value(title),
      description: Value(description),
      classification: Value(classification),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
      deletedAt: deletedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(deletedAt),
      isPinned: Value(isPinned),
      sortOrder: sortOrder == null && nullToAbsent
          ? const Value.absent()
          : Value(sortOrder),
    );
  }

  factory LocalGoal.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return LocalGoal(
      userId: serializer.fromJson<String>(json['userId']),
      id: serializer.fromJson<String>(json['id']),
      title: serializer.fromJson<String>(json['title']),
      description: serializer.fromJson<String>(json['description']),
      classification: serializer.fromJson<String>(json['classification']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
      deletedAt: serializer.fromJson<DateTime?>(json['deletedAt']),
      isPinned: serializer.fromJson<bool>(json['isPinned']),
      sortOrder: serializer.fromJson<int?>(json['sortOrder']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'userId': serializer.toJson<String>(userId),
      'id': serializer.toJson<String>(id),
      'title': serializer.toJson<String>(title),
      'description': serializer.toJson<String>(description),
      'classification': serializer.toJson<String>(classification),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
      'deletedAt': serializer.toJson<DateTime?>(deletedAt),
      'isPinned': serializer.toJson<bool>(isPinned),
      'sortOrder': serializer.toJson<int?>(sortOrder),
    };
  }

  LocalGoal copyWith({
    String? userId,
    String? id,
    String? title,
    String? description,
    String? classification,
    DateTime? createdAt,
    DateTime? updatedAt,
    Value<DateTime?> deletedAt = const Value.absent(),
    bool? isPinned,
    Value<int?> sortOrder = const Value.absent(),
  }) => LocalGoal(
    userId: userId ?? this.userId,
    id: id ?? this.id,
    title: title ?? this.title,
    description: description ?? this.description,
    classification: classification ?? this.classification,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
    deletedAt: deletedAt.present ? deletedAt.value : this.deletedAt,
    isPinned: isPinned ?? this.isPinned,
    sortOrder: sortOrder.present ? sortOrder.value : this.sortOrder,
  );
  LocalGoal copyWithCompanion(LocalGoalsCompanion data) {
    return LocalGoal(
      userId: data.userId.present ? data.userId.value : this.userId,
      id: data.id.present ? data.id.value : this.id,
      title: data.title.present ? data.title.value : this.title,
      description: data.description.present
          ? data.description.value
          : this.description,
      classification: data.classification.present
          ? data.classification.value
          : this.classification,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      deletedAt: data.deletedAt.present ? data.deletedAt.value : this.deletedAt,
      isPinned: data.isPinned.present ? data.isPinned.value : this.isPinned,
      sortOrder: data.sortOrder.present ? data.sortOrder.value : this.sortOrder,
    );
  }

  @override
  String toString() {
    return (StringBuffer('LocalGoal(')
          ..write('userId: $userId, ')
          ..write('id: $id, ')
          ..write('title: $title, ')
          ..write('description: $description, ')
          ..write('classification: $classification, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('isPinned: $isPinned, ')
          ..write('sortOrder: $sortOrder')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    userId,
    id,
    title,
    description,
    classification,
    createdAt,
    updatedAt,
    deletedAt,
    isPinned,
    sortOrder,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is LocalGoal &&
          other.userId == this.userId &&
          other.id == this.id &&
          other.title == this.title &&
          other.description == this.description &&
          other.classification == this.classification &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt &&
          other.deletedAt == this.deletedAt &&
          other.isPinned == this.isPinned &&
          other.sortOrder == this.sortOrder);
}

class LocalGoalsCompanion extends UpdateCompanion<LocalGoal> {
  final Value<String> userId;
  final Value<String> id;
  final Value<String> title;
  final Value<String> description;
  final Value<String> classification;
  final Value<DateTime> createdAt;
  final Value<DateTime> updatedAt;
  final Value<DateTime?> deletedAt;
  final Value<bool> isPinned;
  final Value<int?> sortOrder;
  final Value<int> rowid;
  const LocalGoalsCompanion({
    this.userId = const Value.absent(),
    this.id = const Value.absent(),
    this.title = const Value.absent(),
    this.description = const Value.absent(),
    this.classification = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.deletedAt = const Value.absent(),
    this.isPinned = const Value.absent(),
    this.sortOrder = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  LocalGoalsCompanion.insert({
    required String userId,
    required String id,
    required String title,
    this.description = const Value.absent(),
    required String classification,
    required DateTime createdAt,
    required DateTime updatedAt,
    this.deletedAt = const Value.absent(),
    this.isPinned = const Value.absent(),
    this.sortOrder = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : userId = Value(userId),
       id = Value(id),
       title = Value(title),
       classification = Value(classification),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt);
  static Insertable<LocalGoal> custom({
    Expression<String>? userId,
    Expression<String>? id,
    Expression<String>? title,
    Expression<String>? description,
    Expression<String>? classification,
    Expression<DateTime>? createdAt,
    Expression<DateTime>? updatedAt,
    Expression<DateTime>? deletedAt,
    Expression<bool>? isPinned,
    Expression<int>? sortOrder,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (userId != null) 'user_id': userId,
      if (id != null) 'id': id,
      if (title != null) 'title': title,
      if (description != null) 'description': description,
      if (classification != null) 'classification': classification,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (deletedAt != null) 'deleted_at': deletedAt,
      if (isPinned != null) 'is_pinned': isPinned,
      if (sortOrder != null) 'sort_order': sortOrder,
      if (rowid != null) 'rowid': rowid,
    });
  }

  LocalGoalsCompanion copyWith({
    Value<String>? userId,
    Value<String>? id,
    Value<String>? title,
    Value<String>? description,
    Value<String>? classification,
    Value<DateTime>? createdAt,
    Value<DateTime>? updatedAt,
    Value<DateTime?>? deletedAt,
    Value<bool>? isPinned,
    Value<int?>? sortOrder,
    Value<int>? rowid,
  }) {
    return LocalGoalsCompanion(
      userId: userId ?? this.userId,
      id: id ?? this.id,
      title: title ?? this.title,
      description: description ?? this.description,
      classification: classification ?? this.classification,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      deletedAt: deletedAt ?? this.deletedAt,
      isPinned: isPinned ?? this.isPinned,
      sortOrder: sortOrder ?? this.sortOrder,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (userId.present) {
      map['user_id'] = Variable<String>(userId.value);
    }
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (description.present) {
      map['description'] = Variable<String>(description.value);
    }
    if (classification.present) {
      map['classification'] = Variable<String>(classification.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (deletedAt.present) {
      map['deleted_at'] = Variable<DateTime>(deletedAt.value);
    }
    if (isPinned.present) {
      map['is_pinned'] = Variable<bool>(isPinned.value);
    }
    if (sortOrder.present) {
      map['sort_order'] = Variable<int>(sortOrder.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('LocalGoalsCompanion(')
          ..write('userId: $userId, ')
          ..write('id: $id, ')
          ..write('title: $title, ')
          ..write('description: $description, ')
          ..write('classification: $classification, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('isPinned: $isPinned, ')
          ..write('sortOrder: $sortOrder, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $LocalTasksTable extends LocalTasks
    with TableInfo<$LocalTasksTable, LocalTask> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $LocalTasksTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _userIdMeta = const VerificationMeta('userId');
  @override
  late final GeneratedColumn<String> userId = GeneratedColumn<String>(
    'user_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _goalIdMeta = const VerificationMeta('goalId');
  @override
  late final GeneratedColumn<String> goalId = GeneratedColumn<String>(
    'goal_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _titleMeta = const VerificationMeta('title');
  @override
  late final GeneratedColumn<String> title = GeneratedColumn<String>(
    'title',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _descriptionMeta = const VerificationMeta(
    'description',
  );
  @override
  late final GeneratedColumn<String> description = GeneratedColumn<String>(
    'description',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _classificationMeta = const VerificationMeta(
    'classification',
  );
  @override
  late final GeneratedColumn<String> classification = GeneratedColumn<String>(
    'classification',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _estimatedMinutesMeta = const VerificationMeta(
    'estimatedMinutes',
  );
  @override
  late final GeneratedColumn<int> estimatedMinutes = GeneratedColumn<int>(
    'estimated_minutes',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _deadlineMeta = const VerificationMeta(
    'deadline',
  );
  @override
  late final GeneratedColumn<DateTime> deadline = GeneratedColumn<DateTime>(
    'deadline',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _isCompleteMeta = const VerificationMeta(
    'isComplete',
  );
  @override
  late final GeneratedColumn<bool> isComplete = GeneratedColumn<bool>(
    'is_complete',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_complete" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _focusProgressSecondsMeta =
      const VerificationMeta('focusProgressSeconds');
  @override
  late final GeneratedColumn<int> focusProgressSeconds = GeneratedColumn<int>(
    'focus_progress_seconds',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _deletedAtMeta = const VerificationMeta(
    'deletedAt',
  );
  @override
  late final GeneratedColumn<DateTime> deletedAt = GeneratedColumn<DateTime>(
    'deleted_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    userId,
    id,
    goalId,
    title,
    description,
    classification,
    estimatedMinutes,
    deadline,
    isComplete,
    focusProgressSeconds,
    createdAt,
    updatedAt,
    deletedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'local_tasks';
  @override
  VerificationContext validateIntegrity(
    Insertable<LocalTask> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('user_id')) {
      context.handle(
        _userIdMeta,
        userId.isAcceptableOrUnknown(data['user_id']!, _userIdMeta),
      );
    } else if (isInserting) {
      context.missing(_userIdMeta);
    }
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('goal_id')) {
      context.handle(
        _goalIdMeta,
        goalId.isAcceptableOrUnknown(data['goal_id']!, _goalIdMeta),
      );
    } else if (isInserting) {
      context.missing(_goalIdMeta);
    }
    if (data.containsKey('title')) {
      context.handle(
        _titleMeta,
        title.isAcceptableOrUnknown(data['title']!, _titleMeta),
      );
    } else if (isInserting) {
      context.missing(_titleMeta);
    }
    if (data.containsKey('description')) {
      context.handle(
        _descriptionMeta,
        description.isAcceptableOrUnknown(
          data['description']!,
          _descriptionMeta,
        ),
      );
    }
    if (data.containsKey('classification')) {
      context.handle(
        _classificationMeta,
        classification.isAcceptableOrUnknown(
          data['classification']!,
          _classificationMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_classificationMeta);
    }
    if (data.containsKey('estimated_minutes')) {
      context.handle(
        _estimatedMinutesMeta,
        estimatedMinutes.isAcceptableOrUnknown(
          data['estimated_minutes']!,
          _estimatedMinutesMeta,
        ),
      );
    }
    if (data.containsKey('deadline')) {
      context.handle(
        _deadlineMeta,
        deadline.isAcceptableOrUnknown(data['deadline']!, _deadlineMeta),
      );
    }
    if (data.containsKey('is_complete')) {
      context.handle(
        _isCompleteMeta,
        isComplete.isAcceptableOrUnknown(data['is_complete']!, _isCompleteMeta),
      );
    }
    if (data.containsKey('focus_progress_seconds')) {
      context.handle(
        _focusProgressSecondsMeta,
        focusProgressSeconds.isAcceptableOrUnknown(
          data['focus_progress_seconds']!,
          _focusProgressSecondsMeta,
        ),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    if (data.containsKey('deleted_at')) {
      context.handle(
        _deletedAtMeta,
        deletedAt.isAcceptableOrUnknown(data['deleted_at']!, _deletedAtMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {userId, id};
  @override
  LocalTask map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return LocalTask(
      userId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}user_id'],
      )!,
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      goalId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}goal_id'],
      )!,
      title: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}title'],
      )!,
      description: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}description'],
      )!,
      classification: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}classification'],
      )!,
      estimatedMinutes: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}estimated_minutes'],
      ),
      deadline: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}deadline'],
      ),
      isComplete: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_complete'],
      )!,
      focusProgressSeconds: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}focus_progress_seconds'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
      deletedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}deleted_at'],
      ),
    );
  }

  @override
  $LocalTasksTable createAlias(String alias) {
    return $LocalTasksTable(attachedDatabase, alias);
  }
}

class LocalTask extends DataClass implements Insertable<LocalTask> {
  final String userId;
  final String id;
  final String goalId;
  final String title;
  final String description;
  final String classification;
  final int? estimatedMinutes;
  final DateTime? deadline;
  final bool isComplete;
  final int focusProgressSeconds;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;
  const LocalTask({
    required this.userId,
    required this.id,
    required this.goalId,
    required this.title,
    required this.description,
    required this.classification,
    this.estimatedMinutes,
    this.deadline,
    required this.isComplete,
    required this.focusProgressSeconds,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['user_id'] = Variable<String>(userId);
    map['id'] = Variable<String>(id);
    map['goal_id'] = Variable<String>(goalId);
    map['title'] = Variable<String>(title);
    map['description'] = Variable<String>(description);
    map['classification'] = Variable<String>(classification);
    if (!nullToAbsent || estimatedMinutes != null) {
      map['estimated_minutes'] = Variable<int>(estimatedMinutes);
    }
    if (!nullToAbsent || deadline != null) {
      map['deadline'] = Variable<DateTime>(deadline);
    }
    map['is_complete'] = Variable<bool>(isComplete);
    map['focus_progress_seconds'] = Variable<int>(focusProgressSeconds);
    map['created_at'] = Variable<DateTime>(createdAt);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    if (!nullToAbsent || deletedAt != null) {
      map['deleted_at'] = Variable<DateTime>(deletedAt);
    }
    return map;
  }

  LocalTasksCompanion toCompanion(bool nullToAbsent) {
    return LocalTasksCompanion(
      userId: Value(userId),
      id: Value(id),
      goalId: Value(goalId),
      title: Value(title),
      description: Value(description),
      classification: Value(classification),
      estimatedMinutes: estimatedMinutes == null && nullToAbsent
          ? const Value.absent()
          : Value(estimatedMinutes),
      deadline: deadline == null && nullToAbsent
          ? const Value.absent()
          : Value(deadline),
      isComplete: Value(isComplete),
      focusProgressSeconds: Value(focusProgressSeconds),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
      deletedAt: deletedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(deletedAt),
    );
  }

  factory LocalTask.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return LocalTask(
      userId: serializer.fromJson<String>(json['userId']),
      id: serializer.fromJson<String>(json['id']),
      goalId: serializer.fromJson<String>(json['goalId']),
      title: serializer.fromJson<String>(json['title']),
      description: serializer.fromJson<String>(json['description']),
      classification: serializer.fromJson<String>(json['classification']),
      estimatedMinutes: serializer.fromJson<int?>(json['estimatedMinutes']),
      deadline: serializer.fromJson<DateTime?>(json['deadline']),
      isComplete: serializer.fromJson<bool>(json['isComplete']),
      focusProgressSeconds: serializer.fromJson<int>(
        json['focusProgressSeconds'],
      ),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
      deletedAt: serializer.fromJson<DateTime?>(json['deletedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'userId': serializer.toJson<String>(userId),
      'id': serializer.toJson<String>(id),
      'goalId': serializer.toJson<String>(goalId),
      'title': serializer.toJson<String>(title),
      'description': serializer.toJson<String>(description),
      'classification': serializer.toJson<String>(classification),
      'estimatedMinutes': serializer.toJson<int?>(estimatedMinutes),
      'deadline': serializer.toJson<DateTime?>(deadline),
      'isComplete': serializer.toJson<bool>(isComplete),
      'focusProgressSeconds': serializer.toJson<int>(focusProgressSeconds),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
      'deletedAt': serializer.toJson<DateTime?>(deletedAt),
    };
  }

  LocalTask copyWith({
    String? userId,
    String? id,
    String? goalId,
    String? title,
    String? description,
    String? classification,
    Value<int?> estimatedMinutes = const Value.absent(),
    Value<DateTime?> deadline = const Value.absent(),
    bool? isComplete,
    int? focusProgressSeconds,
    DateTime? createdAt,
    DateTime? updatedAt,
    Value<DateTime?> deletedAt = const Value.absent(),
  }) => LocalTask(
    userId: userId ?? this.userId,
    id: id ?? this.id,
    goalId: goalId ?? this.goalId,
    title: title ?? this.title,
    description: description ?? this.description,
    classification: classification ?? this.classification,
    estimatedMinutes: estimatedMinutes.present
        ? estimatedMinutes.value
        : this.estimatedMinutes,
    deadline: deadline.present ? deadline.value : this.deadline,
    isComplete: isComplete ?? this.isComplete,
    focusProgressSeconds: focusProgressSeconds ?? this.focusProgressSeconds,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
    deletedAt: deletedAt.present ? deletedAt.value : this.deletedAt,
  );
  LocalTask copyWithCompanion(LocalTasksCompanion data) {
    return LocalTask(
      userId: data.userId.present ? data.userId.value : this.userId,
      id: data.id.present ? data.id.value : this.id,
      goalId: data.goalId.present ? data.goalId.value : this.goalId,
      title: data.title.present ? data.title.value : this.title,
      description: data.description.present
          ? data.description.value
          : this.description,
      classification: data.classification.present
          ? data.classification.value
          : this.classification,
      estimatedMinutes: data.estimatedMinutes.present
          ? data.estimatedMinutes.value
          : this.estimatedMinutes,
      deadline: data.deadline.present ? data.deadline.value : this.deadline,
      isComplete: data.isComplete.present
          ? data.isComplete.value
          : this.isComplete,
      focusProgressSeconds: data.focusProgressSeconds.present
          ? data.focusProgressSeconds.value
          : this.focusProgressSeconds,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      deletedAt: data.deletedAt.present ? data.deletedAt.value : this.deletedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('LocalTask(')
          ..write('userId: $userId, ')
          ..write('id: $id, ')
          ..write('goalId: $goalId, ')
          ..write('title: $title, ')
          ..write('description: $description, ')
          ..write('classification: $classification, ')
          ..write('estimatedMinutes: $estimatedMinutes, ')
          ..write('deadline: $deadline, ')
          ..write('isComplete: $isComplete, ')
          ..write('focusProgressSeconds: $focusProgressSeconds, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('deletedAt: $deletedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    userId,
    id,
    goalId,
    title,
    description,
    classification,
    estimatedMinutes,
    deadline,
    isComplete,
    focusProgressSeconds,
    createdAt,
    updatedAt,
    deletedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is LocalTask &&
          other.userId == this.userId &&
          other.id == this.id &&
          other.goalId == this.goalId &&
          other.title == this.title &&
          other.description == this.description &&
          other.classification == this.classification &&
          other.estimatedMinutes == this.estimatedMinutes &&
          other.deadline == this.deadline &&
          other.isComplete == this.isComplete &&
          other.focusProgressSeconds == this.focusProgressSeconds &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt &&
          other.deletedAt == this.deletedAt);
}

class LocalTasksCompanion extends UpdateCompanion<LocalTask> {
  final Value<String> userId;
  final Value<String> id;
  final Value<String> goalId;
  final Value<String> title;
  final Value<String> description;
  final Value<String> classification;
  final Value<int?> estimatedMinutes;
  final Value<DateTime?> deadline;
  final Value<bool> isComplete;
  final Value<int> focusProgressSeconds;
  final Value<DateTime> createdAt;
  final Value<DateTime> updatedAt;
  final Value<DateTime?> deletedAt;
  final Value<int> rowid;
  const LocalTasksCompanion({
    this.userId = const Value.absent(),
    this.id = const Value.absent(),
    this.goalId = const Value.absent(),
    this.title = const Value.absent(),
    this.description = const Value.absent(),
    this.classification = const Value.absent(),
    this.estimatedMinutes = const Value.absent(),
    this.deadline = const Value.absent(),
    this.isComplete = const Value.absent(),
    this.focusProgressSeconds = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.deletedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  LocalTasksCompanion.insert({
    required String userId,
    required String id,
    required String goalId,
    required String title,
    this.description = const Value.absent(),
    required String classification,
    this.estimatedMinutes = const Value.absent(),
    this.deadline = const Value.absent(),
    this.isComplete = const Value.absent(),
    this.focusProgressSeconds = const Value.absent(),
    required DateTime createdAt,
    required DateTime updatedAt,
    this.deletedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : userId = Value(userId),
       id = Value(id),
       goalId = Value(goalId),
       title = Value(title),
       classification = Value(classification),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt);
  static Insertable<LocalTask> custom({
    Expression<String>? userId,
    Expression<String>? id,
    Expression<String>? goalId,
    Expression<String>? title,
    Expression<String>? description,
    Expression<String>? classification,
    Expression<int>? estimatedMinutes,
    Expression<DateTime>? deadline,
    Expression<bool>? isComplete,
    Expression<int>? focusProgressSeconds,
    Expression<DateTime>? createdAt,
    Expression<DateTime>? updatedAt,
    Expression<DateTime>? deletedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (userId != null) 'user_id': userId,
      if (id != null) 'id': id,
      if (goalId != null) 'goal_id': goalId,
      if (title != null) 'title': title,
      if (description != null) 'description': description,
      if (classification != null) 'classification': classification,
      if (estimatedMinutes != null) 'estimated_minutes': estimatedMinutes,
      if (deadline != null) 'deadline': deadline,
      if (isComplete != null) 'is_complete': isComplete,
      if (focusProgressSeconds != null)
        'focus_progress_seconds': focusProgressSeconds,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (deletedAt != null) 'deleted_at': deletedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  LocalTasksCompanion copyWith({
    Value<String>? userId,
    Value<String>? id,
    Value<String>? goalId,
    Value<String>? title,
    Value<String>? description,
    Value<String>? classification,
    Value<int?>? estimatedMinutes,
    Value<DateTime?>? deadline,
    Value<bool>? isComplete,
    Value<int>? focusProgressSeconds,
    Value<DateTime>? createdAt,
    Value<DateTime>? updatedAt,
    Value<DateTime?>? deletedAt,
    Value<int>? rowid,
  }) {
    return LocalTasksCompanion(
      userId: userId ?? this.userId,
      id: id ?? this.id,
      goalId: goalId ?? this.goalId,
      title: title ?? this.title,
      description: description ?? this.description,
      classification: classification ?? this.classification,
      estimatedMinutes: estimatedMinutes ?? this.estimatedMinutes,
      deadline: deadline ?? this.deadline,
      isComplete: isComplete ?? this.isComplete,
      focusProgressSeconds: focusProgressSeconds ?? this.focusProgressSeconds,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      deletedAt: deletedAt ?? this.deletedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (userId.present) {
      map['user_id'] = Variable<String>(userId.value);
    }
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (goalId.present) {
      map['goal_id'] = Variable<String>(goalId.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (description.present) {
      map['description'] = Variable<String>(description.value);
    }
    if (classification.present) {
      map['classification'] = Variable<String>(classification.value);
    }
    if (estimatedMinutes.present) {
      map['estimated_minutes'] = Variable<int>(estimatedMinutes.value);
    }
    if (deadline.present) {
      map['deadline'] = Variable<DateTime>(deadline.value);
    }
    if (isComplete.present) {
      map['is_complete'] = Variable<bool>(isComplete.value);
    }
    if (focusProgressSeconds.present) {
      map['focus_progress_seconds'] = Variable<int>(focusProgressSeconds.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (deletedAt.present) {
      map['deleted_at'] = Variable<DateTime>(deletedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('LocalTasksCompanion(')
          ..write('userId: $userId, ')
          ..write('id: $id, ')
          ..write('goalId: $goalId, ')
          ..write('title: $title, ')
          ..write('description: $description, ')
          ..write('classification: $classification, ')
          ..write('estimatedMinutes: $estimatedMinutes, ')
          ..write('deadline: $deadline, ')
          ..write('isComplete: $isComplete, ')
          ..write('focusProgressSeconds: $focusProgressSeconds, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $LocalNationalFocusCardsTable extends LocalNationalFocusCards
    with TableInfo<$LocalNationalFocusCardsTable, LocalNationalFocusCard> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $LocalNationalFocusCardsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _userIdMeta = const VerificationMeta('userId');
  @override
  late final GeneratedColumn<String> userId = GeneratedColumn<String>(
    'user_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _triggerConditionMeta = const VerificationMeta(
    'triggerCondition',
  );
  @override
  late final GeneratedColumn<String> triggerCondition = GeneratedColumn<String>(
    'trigger_condition',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _actionMeta = const VerificationMeta('action');
  @override
  late final GeneratedColumn<String> action = GeneratedColumn<String>(
    'action',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _scopeMeta = const VerificationMeta('scope');
  @override
  late final GeneratedColumn<String> scope = GeneratedColumn<String>(
    'scope',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _exceptionNotesMeta = const VerificationMeta(
    'exceptionNotes',
  );
  @override
  late final GeneratedColumn<String> exceptionNotes = GeneratedColumn<String>(
    'exception_notes',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _isInTreeMeta = const VerificationMeta(
    'isInTree',
  );
  @override
  late final GeneratedColumn<bool> isInTree = GeneratedColumn<bool>(
    'is_in_tree',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_in_tree" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _parentIdMeta = const VerificationMeta(
    'parentId',
  );
  @override
  late final GeneratedColumn<String> parentId = GeneratedColumn<String>(
    'parent_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _stateMeta = const VerificationMeta('state');
  @override
  late final GeneratedColumn<String> state = GeneratedColumn<String>(
    'state',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('extinguished'),
  );
  static const VerificationMeta _successfulDaysMeta = const VerificationMeta(
    'successfulDays',
  );
  @override
  late final GeneratedColumn<int> successfulDays = GeneratedColumn<int>(
    'successful_days',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _currentConsecutiveDaysMeta =
      const VerificationMeta('currentConsecutiveDays');
  @override
  late final GeneratedColumn<int> currentConsecutiveDays = GeneratedColumn<int>(
    'current_consecutive_days',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _bestConsecutiveDaysMeta =
      const VerificationMeta('bestConsecutiveDays');
  @override
  late final GeneratedColumn<int> bestConsecutiveDays = GeneratedColumn<int>(
    'best_consecutive_days',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _maintenanceCycleStartedMeta =
      const VerificationMeta('maintenanceCycleStarted');
  @override
  late final GeneratedColumn<bool> maintenanceCycleStarted =
      GeneratedColumn<bool>(
        'maintenance_cycle_started',
        aliasedName,
        false,
        type: DriftSqlType.bool,
        requiredDuringInsert: false,
        defaultConstraints: GeneratedColumn.constraintIsAlways(
          'CHECK ("maintenance_cycle_started" IN (0, 1))',
        ),
        defaultValue: const Constant(false),
      );
  static const VerificationMeta _failureReasonMeta = const VerificationMeta(
    'failureReason',
  );
  @override
  late final GeneratedColumn<String> failureReason = GeneratedColumn<String>(
    'failure_reason',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _cascadeSourceCardIdMeta =
      const VerificationMeta('cascadeSourceCardId');
  @override
  late final GeneratedColumn<String> cascadeSourceCardId =
      GeneratedColumn<String>(
        'cascade_source_card_id',
        aliasedName,
        true,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _cascadePriorStateMeta = const VerificationMeta(
    'cascadePriorState',
  );
  @override
  late final GeneratedColumn<String> cascadePriorState =
      GeneratedColumn<String>(
        'cascade_prior_state',
        aliasedName,
        true,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _groupIdMeta = const VerificationMeta(
    'groupId',
  );
  @override
  late final GeneratedColumn<String> groupId = GeneratedColumn<String>(
    'group_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _parentGroupIdMeta = const VerificationMeta(
    'parentGroupId',
  );
  @override
  late final GeneratedColumn<String> parentGroupId = GeneratedColumn<String>(
    'parent_group_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _cascadeSourceGroupIdMeta =
      const VerificationMeta('cascadeSourceGroupId');
  @override
  late final GeneratedColumn<String> cascadeSourceGroupId =
      GeneratedColumn<String>(
        'cascade_source_group_id',
        aliasedName,
        true,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _reviewDispositionMeta = const VerificationMeta(
    'reviewDisposition',
  );
  @override
  late final GeneratedColumn<String> reviewDisposition =
      GeneratedColumn<String>(
        'review_disposition',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
        defaultValue: const Constant('accepted'),
      );
  static const VerificationMeta _activeStrengtheningLevelMeta =
      const VerificationMeta('activeStrengtheningLevel');
  @override
  late final GeneratedColumn<int> activeStrengtheningLevel =
      GeneratedColumn<int>(
        'active_strengthening_level',
        aliasedName,
        true,
        type: DriftSqlType.int,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _iconKeyMeta = const VerificationMeta(
    'iconKey',
  );
  @override
  late final GeneratedColumn<String> iconKey = GeneratedColumn<String>(
    'icon_key',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _deletedAtMeta = const VerificationMeta(
    'deletedAt',
  );
  @override
  late final GeneratedColumn<DateTime> deletedAt = GeneratedColumn<DateTime>(
    'deleted_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    userId,
    id,
    name,
    triggerCondition,
    action,
    scope,
    exceptionNotes,
    isInTree,
    parentId,
    state,
    successfulDays,
    currentConsecutiveDays,
    bestConsecutiveDays,
    maintenanceCycleStarted,
    failureReason,
    cascadeSourceCardId,
    cascadePriorState,
    groupId,
    parentGroupId,
    cascadeSourceGroupId,
    reviewDisposition,
    activeStrengtheningLevel,
    iconKey,
    createdAt,
    updatedAt,
    deletedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'local_national_focus_cards';
  @override
  VerificationContext validateIntegrity(
    Insertable<LocalNationalFocusCard> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('user_id')) {
      context.handle(
        _userIdMeta,
        userId.isAcceptableOrUnknown(data['user_id']!, _userIdMeta),
      );
    } else if (isInserting) {
      context.missing(_userIdMeta);
    }
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('trigger_condition')) {
      context.handle(
        _triggerConditionMeta,
        triggerCondition.isAcceptableOrUnknown(
          data['trigger_condition']!,
          _triggerConditionMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_triggerConditionMeta);
    }
    if (data.containsKey('action')) {
      context.handle(
        _actionMeta,
        action.isAcceptableOrUnknown(data['action']!, _actionMeta),
      );
    } else if (isInserting) {
      context.missing(_actionMeta);
    }
    if (data.containsKey('scope')) {
      context.handle(
        _scopeMeta,
        scope.isAcceptableOrUnknown(data['scope']!, _scopeMeta),
      );
    }
    if (data.containsKey('exception_notes')) {
      context.handle(
        _exceptionNotesMeta,
        exceptionNotes.isAcceptableOrUnknown(
          data['exception_notes']!,
          _exceptionNotesMeta,
        ),
      );
    }
    if (data.containsKey('is_in_tree')) {
      context.handle(
        _isInTreeMeta,
        isInTree.isAcceptableOrUnknown(data['is_in_tree']!, _isInTreeMeta),
      );
    }
    if (data.containsKey('parent_id')) {
      context.handle(
        _parentIdMeta,
        parentId.isAcceptableOrUnknown(data['parent_id']!, _parentIdMeta),
      );
    }
    if (data.containsKey('state')) {
      context.handle(
        _stateMeta,
        state.isAcceptableOrUnknown(data['state']!, _stateMeta),
      );
    }
    if (data.containsKey('successful_days')) {
      context.handle(
        _successfulDaysMeta,
        successfulDays.isAcceptableOrUnknown(
          data['successful_days']!,
          _successfulDaysMeta,
        ),
      );
    }
    if (data.containsKey('current_consecutive_days')) {
      context.handle(
        _currentConsecutiveDaysMeta,
        currentConsecutiveDays.isAcceptableOrUnknown(
          data['current_consecutive_days']!,
          _currentConsecutiveDaysMeta,
        ),
      );
    }
    if (data.containsKey('best_consecutive_days')) {
      context.handle(
        _bestConsecutiveDaysMeta,
        bestConsecutiveDays.isAcceptableOrUnknown(
          data['best_consecutive_days']!,
          _bestConsecutiveDaysMeta,
        ),
      );
    }
    if (data.containsKey('maintenance_cycle_started')) {
      context.handle(
        _maintenanceCycleStartedMeta,
        maintenanceCycleStarted.isAcceptableOrUnknown(
          data['maintenance_cycle_started']!,
          _maintenanceCycleStartedMeta,
        ),
      );
    }
    if (data.containsKey('failure_reason')) {
      context.handle(
        _failureReasonMeta,
        failureReason.isAcceptableOrUnknown(
          data['failure_reason']!,
          _failureReasonMeta,
        ),
      );
    }
    if (data.containsKey('cascade_source_card_id')) {
      context.handle(
        _cascadeSourceCardIdMeta,
        cascadeSourceCardId.isAcceptableOrUnknown(
          data['cascade_source_card_id']!,
          _cascadeSourceCardIdMeta,
        ),
      );
    }
    if (data.containsKey('cascade_prior_state')) {
      context.handle(
        _cascadePriorStateMeta,
        cascadePriorState.isAcceptableOrUnknown(
          data['cascade_prior_state']!,
          _cascadePriorStateMeta,
        ),
      );
    }
    if (data.containsKey('group_id')) {
      context.handle(
        _groupIdMeta,
        groupId.isAcceptableOrUnknown(data['group_id']!, _groupIdMeta),
      );
    }
    if (data.containsKey('parent_group_id')) {
      context.handle(
        _parentGroupIdMeta,
        parentGroupId.isAcceptableOrUnknown(
          data['parent_group_id']!,
          _parentGroupIdMeta,
        ),
      );
    }
    if (data.containsKey('cascade_source_group_id')) {
      context.handle(
        _cascadeSourceGroupIdMeta,
        cascadeSourceGroupId.isAcceptableOrUnknown(
          data['cascade_source_group_id']!,
          _cascadeSourceGroupIdMeta,
        ),
      );
    }
    if (data.containsKey('review_disposition')) {
      context.handle(
        _reviewDispositionMeta,
        reviewDisposition.isAcceptableOrUnknown(
          data['review_disposition']!,
          _reviewDispositionMeta,
        ),
      );
    }
    if (data.containsKey('active_strengthening_level')) {
      context.handle(
        _activeStrengtheningLevelMeta,
        activeStrengtheningLevel.isAcceptableOrUnknown(
          data['active_strengthening_level']!,
          _activeStrengtheningLevelMeta,
        ),
      );
    }
    if (data.containsKey('icon_key')) {
      context.handle(
        _iconKeyMeta,
        iconKey.isAcceptableOrUnknown(data['icon_key']!, _iconKeyMeta),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    if (data.containsKey('deleted_at')) {
      context.handle(
        _deletedAtMeta,
        deletedAt.isAcceptableOrUnknown(data['deleted_at']!, _deletedAtMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {userId, id};
  @override
  LocalNationalFocusCard map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return LocalNationalFocusCard(
      userId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}user_id'],
      )!,
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      triggerCondition: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}trigger_condition'],
      )!,
      action: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}action'],
      )!,
      scope: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}scope'],
      ),
      exceptionNotes: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}exception_notes'],
      ),
      isInTree: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_in_tree'],
      )!,
      parentId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}parent_id'],
      ),
      state: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}state'],
      )!,
      successfulDays: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}successful_days'],
      )!,
      currentConsecutiveDays: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}current_consecutive_days'],
      )!,
      bestConsecutiveDays: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}best_consecutive_days'],
      )!,
      maintenanceCycleStarted: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}maintenance_cycle_started'],
      )!,
      failureReason: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}failure_reason'],
      ),
      cascadeSourceCardId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}cascade_source_card_id'],
      ),
      cascadePriorState: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}cascade_prior_state'],
      ),
      groupId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}group_id'],
      ),
      parentGroupId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}parent_group_id'],
      ),
      cascadeSourceGroupId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}cascade_source_group_id'],
      ),
      reviewDisposition: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}review_disposition'],
      )!,
      activeStrengtheningLevel: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}active_strengthening_level'],
      ),
      iconKey: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}icon_key'],
      ),
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
      deletedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}deleted_at'],
      ),
    );
  }

  @override
  $LocalNationalFocusCardsTable createAlias(String alias) {
    return $LocalNationalFocusCardsTable(attachedDatabase, alias);
  }
}

class LocalNationalFocusCard extends DataClass
    implements Insertable<LocalNationalFocusCard> {
  final String userId;
  final String id;
  final String name;
  final String triggerCondition;
  final String action;
  final String? scope;
  final String? exceptionNotes;
  final bool isInTree;
  final String? parentId;
  final String state;
  final int successfulDays;
  final int currentConsecutiveDays;
  final int bestConsecutiveDays;
  final bool maintenanceCycleStarted;
  final String? failureReason;
  final String? cascadeSourceCardId;
  final String? cascadePriorState;

  /// 41：所属国策组。非空表示这张卡是组内成员（单层原子节点：此时
  /// `parentId` 与 `parentGroupId` 必须为空，成员不再拥有私有子节点）。
  final String? groupId;

  /// 41：父节点是国策组时的组标识；与 `parentId` 互斥。
  final String? parentGroupId;

  /// 41：因上游国策组容错失败而连带熄灭时的组归因；与
  /// `cascadeSourceCardId` 互斥，界面据此显示「受国策组「XX」连带熄灭」。
  final String? cascadeSourceGroupId;
  final String reviewDisposition;
  final int? activeStrengtheningLevel;

  /// 卡片自定义图标键（`lucide:book` 等四套前缀键）；空值按默认灯泡呈现。
  /// 40 起随 Cloud Snapshot v4 的 `icon_key` 跨端同步。
  final String? iconKey;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;
  const LocalNationalFocusCard({
    required this.userId,
    required this.id,
    required this.name,
    required this.triggerCondition,
    required this.action,
    this.scope,
    this.exceptionNotes,
    required this.isInTree,
    this.parentId,
    required this.state,
    required this.successfulDays,
    required this.currentConsecutiveDays,
    required this.bestConsecutiveDays,
    required this.maintenanceCycleStarted,
    this.failureReason,
    this.cascadeSourceCardId,
    this.cascadePriorState,
    this.groupId,
    this.parentGroupId,
    this.cascadeSourceGroupId,
    required this.reviewDisposition,
    this.activeStrengtheningLevel,
    this.iconKey,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['user_id'] = Variable<String>(userId);
    map['id'] = Variable<String>(id);
    map['name'] = Variable<String>(name);
    map['trigger_condition'] = Variable<String>(triggerCondition);
    map['action'] = Variable<String>(action);
    if (!nullToAbsent || scope != null) {
      map['scope'] = Variable<String>(scope);
    }
    if (!nullToAbsent || exceptionNotes != null) {
      map['exception_notes'] = Variable<String>(exceptionNotes);
    }
    map['is_in_tree'] = Variable<bool>(isInTree);
    if (!nullToAbsent || parentId != null) {
      map['parent_id'] = Variable<String>(parentId);
    }
    map['state'] = Variable<String>(state);
    map['successful_days'] = Variable<int>(successfulDays);
    map['current_consecutive_days'] = Variable<int>(currentConsecutiveDays);
    map['best_consecutive_days'] = Variable<int>(bestConsecutiveDays);
    map['maintenance_cycle_started'] = Variable<bool>(maintenanceCycleStarted);
    if (!nullToAbsent || failureReason != null) {
      map['failure_reason'] = Variable<String>(failureReason);
    }
    if (!nullToAbsent || cascadeSourceCardId != null) {
      map['cascade_source_card_id'] = Variable<String>(cascadeSourceCardId);
    }
    if (!nullToAbsent || cascadePriorState != null) {
      map['cascade_prior_state'] = Variable<String>(cascadePriorState);
    }
    if (!nullToAbsent || groupId != null) {
      map['group_id'] = Variable<String>(groupId);
    }
    if (!nullToAbsent || parentGroupId != null) {
      map['parent_group_id'] = Variable<String>(parentGroupId);
    }
    if (!nullToAbsent || cascadeSourceGroupId != null) {
      map['cascade_source_group_id'] = Variable<String>(cascadeSourceGroupId);
    }
    map['review_disposition'] = Variable<String>(reviewDisposition);
    if (!nullToAbsent || activeStrengtheningLevel != null) {
      map['active_strengthening_level'] = Variable<int>(
        activeStrengtheningLevel,
      );
    }
    if (!nullToAbsent || iconKey != null) {
      map['icon_key'] = Variable<String>(iconKey);
    }
    map['created_at'] = Variable<DateTime>(createdAt);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    if (!nullToAbsent || deletedAt != null) {
      map['deleted_at'] = Variable<DateTime>(deletedAt);
    }
    return map;
  }

  LocalNationalFocusCardsCompanion toCompanion(bool nullToAbsent) {
    return LocalNationalFocusCardsCompanion(
      userId: Value(userId),
      id: Value(id),
      name: Value(name),
      triggerCondition: Value(triggerCondition),
      action: Value(action),
      scope: scope == null && nullToAbsent
          ? const Value.absent()
          : Value(scope),
      exceptionNotes: exceptionNotes == null && nullToAbsent
          ? const Value.absent()
          : Value(exceptionNotes),
      isInTree: Value(isInTree),
      parentId: parentId == null && nullToAbsent
          ? const Value.absent()
          : Value(parentId),
      state: Value(state),
      successfulDays: Value(successfulDays),
      currentConsecutiveDays: Value(currentConsecutiveDays),
      bestConsecutiveDays: Value(bestConsecutiveDays),
      maintenanceCycleStarted: Value(maintenanceCycleStarted),
      failureReason: failureReason == null && nullToAbsent
          ? const Value.absent()
          : Value(failureReason),
      cascadeSourceCardId: cascadeSourceCardId == null && nullToAbsent
          ? const Value.absent()
          : Value(cascadeSourceCardId),
      cascadePriorState: cascadePriorState == null && nullToAbsent
          ? const Value.absent()
          : Value(cascadePriorState),
      groupId: groupId == null && nullToAbsent
          ? const Value.absent()
          : Value(groupId),
      parentGroupId: parentGroupId == null && nullToAbsent
          ? const Value.absent()
          : Value(parentGroupId),
      cascadeSourceGroupId: cascadeSourceGroupId == null && nullToAbsent
          ? const Value.absent()
          : Value(cascadeSourceGroupId),
      reviewDisposition: Value(reviewDisposition),
      activeStrengtheningLevel: activeStrengtheningLevel == null && nullToAbsent
          ? const Value.absent()
          : Value(activeStrengtheningLevel),
      iconKey: iconKey == null && nullToAbsent
          ? const Value.absent()
          : Value(iconKey),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
      deletedAt: deletedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(deletedAt),
    );
  }

  factory LocalNationalFocusCard.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return LocalNationalFocusCard(
      userId: serializer.fromJson<String>(json['userId']),
      id: serializer.fromJson<String>(json['id']),
      name: serializer.fromJson<String>(json['name']),
      triggerCondition: serializer.fromJson<String>(json['triggerCondition']),
      action: serializer.fromJson<String>(json['action']),
      scope: serializer.fromJson<String?>(json['scope']),
      exceptionNotes: serializer.fromJson<String?>(json['exceptionNotes']),
      isInTree: serializer.fromJson<bool>(json['isInTree']),
      parentId: serializer.fromJson<String?>(json['parentId']),
      state: serializer.fromJson<String>(json['state']),
      successfulDays: serializer.fromJson<int>(json['successfulDays']),
      currentConsecutiveDays: serializer.fromJson<int>(
        json['currentConsecutiveDays'],
      ),
      bestConsecutiveDays: serializer.fromJson<int>(
        json['bestConsecutiveDays'],
      ),
      maintenanceCycleStarted: serializer.fromJson<bool>(
        json['maintenanceCycleStarted'],
      ),
      failureReason: serializer.fromJson<String?>(json['failureReason']),
      cascadeSourceCardId: serializer.fromJson<String?>(
        json['cascadeSourceCardId'],
      ),
      cascadePriorState: serializer.fromJson<String?>(
        json['cascadePriorState'],
      ),
      groupId: serializer.fromJson<String?>(json['groupId']),
      parentGroupId: serializer.fromJson<String?>(json['parentGroupId']),
      cascadeSourceGroupId: serializer.fromJson<String?>(
        json['cascadeSourceGroupId'],
      ),
      reviewDisposition: serializer.fromJson<String>(json['reviewDisposition']),
      activeStrengtheningLevel: serializer.fromJson<int?>(
        json['activeStrengtheningLevel'],
      ),
      iconKey: serializer.fromJson<String?>(json['iconKey']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
      deletedAt: serializer.fromJson<DateTime?>(json['deletedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'userId': serializer.toJson<String>(userId),
      'id': serializer.toJson<String>(id),
      'name': serializer.toJson<String>(name),
      'triggerCondition': serializer.toJson<String>(triggerCondition),
      'action': serializer.toJson<String>(action),
      'scope': serializer.toJson<String?>(scope),
      'exceptionNotes': serializer.toJson<String?>(exceptionNotes),
      'isInTree': serializer.toJson<bool>(isInTree),
      'parentId': serializer.toJson<String?>(parentId),
      'state': serializer.toJson<String>(state),
      'successfulDays': serializer.toJson<int>(successfulDays),
      'currentConsecutiveDays': serializer.toJson<int>(currentConsecutiveDays),
      'bestConsecutiveDays': serializer.toJson<int>(bestConsecutiveDays),
      'maintenanceCycleStarted': serializer.toJson<bool>(
        maintenanceCycleStarted,
      ),
      'failureReason': serializer.toJson<String?>(failureReason),
      'cascadeSourceCardId': serializer.toJson<String?>(cascadeSourceCardId),
      'cascadePriorState': serializer.toJson<String?>(cascadePriorState),
      'groupId': serializer.toJson<String?>(groupId),
      'parentGroupId': serializer.toJson<String?>(parentGroupId),
      'cascadeSourceGroupId': serializer.toJson<String?>(cascadeSourceGroupId),
      'reviewDisposition': serializer.toJson<String>(reviewDisposition),
      'activeStrengtheningLevel': serializer.toJson<int?>(
        activeStrengtheningLevel,
      ),
      'iconKey': serializer.toJson<String?>(iconKey),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
      'deletedAt': serializer.toJson<DateTime?>(deletedAt),
    };
  }

  LocalNationalFocusCard copyWith({
    String? userId,
    String? id,
    String? name,
    String? triggerCondition,
    String? action,
    Value<String?> scope = const Value.absent(),
    Value<String?> exceptionNotes = const Value.absent(),
    bool? isInTree,
    Value<String?> parentId = const Value.absent(),
    String? state,
    int? successfulDays,
    int? currentConsecutiveDays,
    int? bestConsecutiveDays,
    bool? maintenanceCycleStarted,
    Value<String?> failureReason = const Value.absent(),
    Value<String?> cascadeSourceCardId = const Value.absent(),
    Value<String?> cascadePriorState = const Value.absent(),
    Value<String?> groupId = const Value.absent(),
    Value<String?> parentGroupId = const Value.absent(),
    Value<String?> cascadeSourceGroupId = const Value.absent(),
    String? reviewDisposition,
    Value<int?> activeStrengtheningLevel = const Value.absent(),
    Value<String?> iconKey = const Value.absent(),
    DateTime? createdAt,
    DateTime? updatedAt,
    Value<DateTime?> deletedAt = const Value.absent(),
  }) => LocalNationalFocusCard(
    userId: userId ?? this.userId,
    id: id ?? this.id,
    name: name ?? this.name,
    triggerCondition: triggerCondition ?? this.triggerCondition,
    action: action ?? this.action,
    scope: scope.present ? scope.value : this.scope,
    exceptionNotes: exceptionNotes.present
        ? exceptionNotes.value
        : this.exceptionNotes,
    isInTree: isInTree ?? this.isInTree,
    parentId: parentId.present ? parentId.value : this.parentId,
    state: state ?? this.state,
    successfulDays: successfulDays ?? this.successfulDays,
    currentConsecutiveDays:
        currentConsecutiveDays ?? this.currentConsecutiveDays,
    bestConsecutiveDays: bestConsecutiveDays ?? this.bestConsecutiveDays,
    maintenanceCycleStarted:
        maintenanceCycleStarted ?? this.maintenanceCycleStarted,
    failureReason: failureReason.present
        ? failureReason.value
        : this.failureReason,
    cascadeSourceCardId: cascadeSourceCardId.present
        ? cascadeSourceCardId.value
        : this.cascadeSourceCardId,
    cascadePriorState: cascadePriorState.present
        ? cascadePriorState.value
        : this.cascadePriorState,
    groupId: groupId.present ? groupId.value : this.groupId,
    parentGroupId: parentGroupId.present
        ? parentGroupId.value
        : this.parentGroupId,
    cascadeSourceGroupId: cascadeSourceGroupId.present
        ? cascadeSourceGroupId.value
        : this.cascadeSourceGroupId,
    reviewDisposition: reviewDisposition ?? this.reviewDisposition,
    activeStrengtheningLevel: activeStrengtheningLevel.present
        ? activeStrengtheningLevel.value
        : this.activeStrengtheningLevel,
    iconKey: iconKey.present ? iconKey.value : this.iconKey,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
    deletedAt: deletedAt.present ? deletedAt.value : this.deletedAt,
  );
  LocalNationalFocusCard copyWithCompanion(
    LocalNationalFocusCardsCompanion data,
  ) {
    return LocalNationalFocusCard(
      userId: data.userId.present ? data.userId.value : this.userId,
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
      triggerCondition: data.triggerCondition.present
          ? data.triggerCondition.value
          : this.triggerCondition,
      action: data.action.present ? data.action.value : this.action,
      scope: data.scope.present ? data.scope.value : this.scope,
      exceptionNotes: data.exceptionNotes.present
          ? data.exceptionNotes.value
          : this.exceptionNotes,
      isInTree: data.isInTree.present ? data.isInTree.value : this.isInTree,
      parentId: data.parentId.present ? data.parentId.value : this.parentId,
      state: data.state.present ? data.state.value : this.state,
      successfulDays: data.successfulDays.present
          ? data.successfulDays.value
          : this.successfulDays,
      currentConsecutiveDays: data.currentConsecutiveDays.present
          ? data.currentConsecutiveDays.value
          : this.currentConsecutiveDays,
      bestConsecutiveDays: data.bestConsecutiveDays.present
          ? data.bestConsecutiveDays.value
          : this.bestConsecutiveDays,
      maintenanceCycleStarted: data.maintenanceCycleStarted.present
          ? data.maintenanceCycleStarted.value
          : this.maintenanceCycleStarted,
      failureReason: data.failureReason.present
          ? data.failureReason.value
          : this.failureReason,
      cascadeSourceCardId: data.cascadeSourceCardId.present
          ? data.cascadeSourceCardId.value
          : this.cascadeSourceCardId,
      cascadePriorState: data.cascadePriorState.present
          ? data.cascadePriorState.value
          : this.cascadePriorState,
      groupId: data.groupId.present ? data.groupId.value : this.groupId,
      parentGroupId: data.parentGroupId.present
          ? data.parentGroupId.value
          : this.parentGroupId,
      cascadeSourceGroupId: data.cascadeSourceGroupId.present
          ? data.cascadeSourceGroupId.value
          : this.cascadeSourceGroupId,
      reviewDisposition: data.reviewDisposition.present
          ? data.reviewDisposition.value
          : this.reviewDisposition,
      activeStrengtheningLevel: data.activeStrengtheningLevel.present
          ? data.activeStrengtheningLevel.value
          : this.activeStrengtheningLevel,
      iconKey: data.iconKey.present ? data.iconKey.value : this.iconKey,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      deletedAt: data.deletedAt.present ? data.deletedAt.value : this.deletedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('LocalNationalFocusCard(')
          ..write('userId: $userId, ')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('triggerCondition: $triggerCondition, ')
          ..write('action: $action, ')
          ..write('scope: $scope, ')
          ..write('exceptionNotes: $exceptionNotes, ')
          ..write('isInTree: $isInTree, ')
          ..write('parentId: $parentId, ')
          ..write('state: $state, ')
          ..write('successfulDays: $successfulDays, ')
          ..write('currentConsecutiveDays: $currentConsecutiveDays, ')
          ..write('bestConsecutiveDays: $bestConsecutiveDays, ')
          ..write('maintenanceCycleStarted: $maintenanceCycleStarted, ')
          ..write('failureReason: $failureReason, ')
          ..write('cascadeSourceCardId: $cascadeSourceCardId, ')
          ..write('cascadePriorState: $cascadePriorState, ')
          ..write('groupId: $groupId, ')
          ..write('parentGroupId: $parentGroupId, ')
          ..write('cascadeSourceGroupId: $cascadeSourceGroupId, ')
          ..write('reviewDisposition: $reviewDisposition, ')
          ..write('activeStrengtheningLevel: $activeStrengtheningLevel, ')
          ..write('iconKey: $iconKey, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('deletedAt: $deletedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hashAll([
    userId,
    id,
    name,
    triggerCondition,
    action,
    scope,
    exceptionNotes,
    isInTree,
    parentId,
    state,
    successfulDays,
    currentConsecutiveDays,
    bestConsecutiveDays,
    maintenanceCycleStarted,
    failureReason,
    cascadeSourceCardId,
    cascadePriorState,
    groupId,
    parentGroupId,
    cascadeSourceGroupId,
    reviewDisposition,
    activeStrengtheningLevel,
    iconKey,
    createdAt,
    updatedAt,
    deletedAt,
  ]);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is LocalNationalFocusCard &&
          other.userId == this.userId &&
          other.id == this.id &&
          other.name == this.name &&
          other.triggerCondition == this.triggerCondition &&
          other.action == this.action &&
          other.scope == this.scope &&
          other.exceptionNotes == this.exceptionNotes &&
          other.isInTree == this.isInTree &&
          other.parentId == this.parentId &&
          other.state == this.state &&
          other.successfulDays == this.successfulDays &&
          other.currentConsecutiveDays == this.currentConsecutiveDays &&
          other.bestConsecutiveDays == this.bestConsecutiveDays &&
          other.maintenanceCycleStarted == this.maintenanceCycleStarted &&
          other.failureReason == this.failureReason &&
          other.cascadeSourceCardId == this.cascadeSourceCardId &&
          other.cascadePriorState == this.cascadePriorState &&
          other.groupId == this.groupId &&
          other.parentGroupId == this.parentGroupId &&
          other.cascadeSourceGroupId == this.cascadeSourceGroupId &&
          other.reviewDisposition == this.reviewDisposition &&
          other.activeStrengtheningLevel == this.activeStrengtheningLevel &&
          other.iconKey == this.iconKey &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt &&
          other.deletedAt == this.deletedAt);
}

class LocalNationalFocusCardsCompanion
    extends UpdateCompanion<LocalNationalFocusCard> {
  final Value<String> userId;
  final Value<String> id;
  final Value<String> name;
  final Value<String> triggerCondition;
  final Value<String> action;
  final Value<String?> scope;
  final Value<String?> exceptionNotes;
  final Value<bool> isInTree;
  final Value<String?> parentId;
  final Value<String> state;
  final Value<int> successfulDays;
  final Value<int> currentConsecutiveDays;
  final Value<int> bestConsecutiveDays;
  final Value<bool> maintenanceCycleStarted;
  final Value<String?> failureReason;
  final Value<String?> cascadeSourceCardId;
  final Value<String?> cascadePriorState;
  final Value<String?> groupId;
  final Value<String?> parentGroupId;
  final Value<String?> cascadeSourceGroupId;
  final Value<String> reviewDisposition;
  final Value<int?> activeStrengtheningLevel;
  final Value<String?> iconKey;
  final Value<DateTime> createdAt;
  final Value<DateTime> updatedAt;
  final Value<DateTime?> deletedAt;
  final Value<int> rowid;
  const LocalNationalFocusCardsCompanion({
    this.userId = const Value.absent(),
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.triggerCondition = const Value.absent(),
    this.action = const Value.absent(),
    this.scope = const Value.absent(),
    this.exceptionNotes = const Value.absent(),
    this.isInTree = const Value.absent(),
    this.parentId = const Value.absent(),
    this.state = const Value.absent(),
    this.successfulDays = const Value.absent(),
    this.currentConsecutiveDays = const Value.absent(),
    this.bestConsecutiveDays = const Value.absent(),
    this.maintenanceCycleStarted = const Value.absent(),
    this.failureReason = const Value.absent(),
    this.cascadeSourceCardId = const Value.absent(),
    this.cascadePriorState = const Value.absent(),
    this.groupId = const Value.absent(),
    this.parentGroupId = const Value.absent(),
    this.cascadeSourceGroupId = const Value.absent(),
    this.reviewDisposition = const Value.absent(),
    this.activeStrengtheningLevel = const Value.absent(),
    this.iconKey = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.deletedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  LocalNationalFocusCardsCompanion.insert({
    required String userId,
    required String id,
    required String name,
    required String triggerCondition,
    required String action,
    this.scope = const Value.absent(),
    this.exceptionNotes = const Value.absent(),
    this.isInTree = const Value.absent(),
    this.parentId = const Value.absent(),
    this.state = const Value.absent(),
    this.successfulDays = const Value.absent(),
    this.currentConsecutiveDays = const Value.absent(),
    this.bestConsecutiveDays = const Value.absent(),
    this.maintenanceCycleStarted = const Value.absent(),
    this.failureReason = const Value.absent(),
    this.cascadeSourceCardId = const Value.absent(),
    this.cascadePriorState = const Value.absent(),
    this.groupId = const Value.absent(),
    this.parentGroupId = const Value.absent(),
    this.cascadeSourceGroupId = const Value.absent(),
    this.reviewDisposition = const Value.absent(),
    this.activeStrengtheningLevel = const Value.absent(),
    this.iconKey = const Value.absent(),
    required DateTime createdAt,
    required DateTime updatedAt,
    this.deletedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : userId = Value(userId),
       id = Value(id),
       name = Value(name),
       triggerCondition = Value(triggerCondition),
       action = Value(action),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt);
  static Insertable<LocalNationalFocusCard> custom({
    Expression<String>? userId,
    Expression<String>? id,
    Expression<String>? name,
    Expression<String>? triggerCondition,
    Expression<String>? action,
    Expression<String>? scope,
    Expression<String>? exceptionNotes,
    Expression<bool>? isInTree,
    Expression<String>? parentId,
    Expression<String>? state,
    Expression<int>? successfulDays,
    Expression<int>? currentConsecutiveDays,
    Expression<int>? bestConsecutiveDays,
    Expression<bool>? maintenanceCycleStarted,
    Expression<String>? failureReason,
    Expression<String>? cascadeSourceCardId,
    Expression<String>? cascadePriorState,
    Expression<String>? groupId,
    Expression<String>? parentGroupId,
    Expression<String>? cascadeSourceGroupId,
    Expression<String>? reviewDisposition,
    Expression<int>? activeStrengtheningLevel,
    Expression<String>? iconKey,
    Expression<DateTime>? createdAt,
    Expression<DateTime>? updatedAt,
    Expression<DateTime>? deletedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (userId != null) 'user_id': userId,
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (triggerCondition != null) 'trigger_condition': triggerCondition,
      if (action != null) 'action': action,
      if (scope != null) 'scope': scope,
      if (exceptionNotes != null) 'exception_notes': exceptionNotes,
      if (isInTree != null) 'is_in_tree': isInTree,
      if (parentId != null) 'parent_id': parentId,
      if (state != null) 'state': state,
      if (successfulDays != null) 'successful_days': successfulDays,
      if (currentConsecutiveDays != null)
        'current_consecutive_days': currentConsecutiveDays,
      if (bestConsecutiveDays != null)
        'best_consecutive_days': bestConsecutiveDays,
      if (maintenanceCycleStarted != null)
        'maintenance_cycle_started': maintenanceCycleStarted,
      if (failureReason != null) 'failure_reason': failureReason,
      if (cascadeSourceCardId != null)
        'cascade_source_card_id': cascadeSourceCardId,
      if (cascadePriorState != null) 'cascade_prior_state': cascadePriorState,
      if (groupId != null) 'group_id': groupId,
      if (parentGroupId != null) 'parent_group_id': parentGroupId,
      if (cascadeSourceGroupId != null)
        'cascade_source_group_id': cascadeSourceGroupId,
      if (reviewDisposition != null) 'review_disposition': reviewDisposition,
      if (activeStrengtheningLevel != null)
        'active_strengthening_level': activeStrengtheningLevel,
      if (iconKey != null) 'icon_key': iconKey,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (deletedAt != null) 'deleted_at': deletedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  LocalNationalFocusCardsCompanion copyWith({
    Value<String>? userId,
    Value<String>? id,
    Value<String>? name,
    Value<String>? triggerCondition,
    Value<String>? action,
    Value<String?>? scope,
    Value<String?>? exceptionNotes,
    Value<bool>? isInTree,
    Value<String?>? parentId,
    Value<String>? state,
    Value<int>? successfulDays,
    Value<int>? currentConsecutiveDays,
    Value<int>? bestConsecutiveDays,
    Value<bool>? maintenanceCycleStarted,
    Value<String?>? failureReason,
    Value<String?>? cascadeSourceCardId,
    Value<String?>? cascadePriorState,
    Value<String?>? groupId,
    Value<String?>? parentGroupId,
    Value<String?>? cascadeSourceGroupId,
    Value<String>? reviewDisposition,
    Value<int?>? activeStrengtheningLevel,
    Value<String?>? iconKey,
    Value<DateTime>? createdAt,
    Value<DateTime>? updatedAt,
    Value<DateTime?>? deletedAt,
    Value<int>? rowid,
  }) {
    return LocalNationalFocusCardsCompanion(
      userId: userId ?? this.userId,
      id: id ?? this.id,
      name: name ?? this.name,
      triggerCondition: triggerCondition ?? this.triggerCondition,
      action: action ?? this.action,
      scope: scope ?? this.scope,
      exceptionNotes: exceptionNotes ?? this.exceptionNotes,
      isInTree: isInTree ?? this.isInTree,
      parentId: parentId ?? this.parentId,
      state: state ?? this.state,
      successfulDays: successfulDays ?? this.successfulDays,
      currentConsecutiveDays:
          currentConsecutiveDays ?? this.currentConsecutiveDays,
      bestConsecutiveDays: bestConsecutiveDays ?? this.bestConsecutiveDays,
      maintenanceCycleStarted:
          maintenanceCycleStarted ?? this.maintenanceCycleStarted,
      failureReason: failureReason ?? this.failureReason,
      cascadeSourceCardId: cascadeSourceCardId ?? this.cascadeSourceCardId,
      cascadePriorState: cascadePriorState ?? this.cascadePriorState,
      groupId: groupId ?? this.groupId,
      parentGroupId: parentGroupId ?? this.parentGroupId,
      cascadeSourceGroupId: cascadeSourceGroupId ?? this.cascadeSourceGroupId,
      reviewDisposition: reviewDisposition ?? this.reviewDisposition,
      activeStrengtheningLevel:
          activeStrengtheningLevel ?? this.activeStrengtheningLevel,
      iconKey: iconKey ?? this.iconKey,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      deletedAt: deletedAt ?? this.deletedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (userId.present) {
      map['user_id'] = Variable<String>(userId.value);
    }
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (triggerCondition.present) {
      map['trigger_condition'] = Variable<String>(triggerCondition.value);
    }
    if (action.present) {
      map['action'] = Variable<String>(action.value);
    }
    if (scope.present) {
      map['scope'] = Variable<String>(scope.value);
    }
    if (exceptionNotes.present) {
      map['exception_notes'] = Variable<String>(exceptionNotes.value);
    }
    if (isInTree.present) {
      map['is_in_tree'] = Variable<bool>(isInTree.value);
    }
    if (parentId.present) {
      map['parent_id'] = Variable<String>(parentId.value);
    }
    if (state.present) {
      map['state'] = Variable<String>(state.value);
    }
    if (successfulDays.present) {
      map['successful_days'] = Variable<int>(successfulDays.value);
    }
    if (currentConsecutiveDays.present) {
      map['current_consecutive_days'] = Variable<int>(
        currentConsecutiveDays.value,
      );
    }
    if (bestConsecutiveDays.present) {
      map['best_consecutive_days'] = Variable<int>(bestConsecutiveDays.value);
    }
    if (maintenanceCycleStarted.present) {
      map['maintenance_cycle_started'] = Variable<bool>(
        maintenanceCycleStarted.value,
      );
    }
    if (failureReason.present) {
      map['failure_reason'] = Variable<String>(failureReason.value);
    }
    if (cascadeSourceCardId.present) {
      map['cascade_source_card_id'] = Variable<String>(
        cascadeSourceCardId.value,
      );
    }
    if (cascadePriorState.present) {
      map['cascade_prior_state'] = Variable<String>(cascadePriorState.value);
    }
    if (groupId.present) {
      map['group_id'] = Variable<String>(groupId.value);
    }
    if (parentGroupId.present) {
      map['parent_group_id'] = Variable<String>(parentGroupId.value);
    }
    if (cascadeSourceGroupId.present) {
      map['cascade_source_group_id'] = Variable<String>(
        cascadeSourceGroupId.value,
      );
    }
    if (reviewDisposition.present) {
      map['review_disposition'] = Variable<String>(reviewDisposition.value);
    }
    if (activeStrengtheningLevel.present) {
      map['active_strengthening_level'] = Variable<int>(
        activeStrengtheningLevel.value,
      );
    }
    if (iconKey.present) {
      map['icon_key'] = Variable<String>(iconKey.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (deletedAt.present) {
      map['deleted_at'] = Variable<DateTime>(deletedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('LocalNationalFocusCardsCompanion(')
          ..write('userId: $userId, ')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('triggerCondition: $triggerCondition, ')
          ..write('action: $action, ')
          ..write('scope: $scope, ')
          ..write('exceptionNotes: $exceptionNotes, ')
          ..write('isInTree: $isInTree, ')
          ..write('parentId: $parentId, ')
          ..write('state: $state, ')
          ..write('successfulDays: $successfulDays, ')
          ..write('currentConsecutiveDays: $currentConsecutiveDays, ')
          ..write('bestConsecutiveDays: $bestConsecutiveDays, ')
          ..write('maintenanceCycleStarted: $maintenanceCycleStarted, ')
          ..write('failureReason: $failureReason, ')
          ..write('cascadeSourceCardId: $cascadeSourceCardId, ')
          ..write('cascadePriorState: $cascadePriorState, ')
          ..write('groupId: $groupId, ')
          ..write('parentGroupId: $parentGroupId, ')
          ..write('cascadeSourceGroupId: $cascadeSourceGroupId, ')
          ..write('reviewDisposition: $reviewDisposition, ')
          ..write('activeStrengtheningLevel: $activeStrengtheningLevel, ')
          ..write('iconKey: $iconKey, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $LocalNationalFocusGroupsTable extends LocalNationalFocusGroups
    with TableInfo<$LocalNationalFocusGroupsTable, LocalNationalFocusGroup> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $LocalNationalFocusGroupsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _userIdMeta = const VerificationMeta('userId');
  @override
  late final GeneratedColumn<String> userId = GeneratedColumn<String>(
    'user_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _iconKeyMeta = const VerificationMeta(
    'iconKey',
  );
  @override
  late final GeneratedColumn<String> iconKey = GeneratedColumn<String>(
    'icon_key',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _parentCardIdMeta = const VerificationMeta(
    'parentCardId',
  );
  @override
  late final GeneratedColumn<String> parentCardId = GeneratedColumn<String>(
    'parent_card_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _parentGroupIdMeta = const VerificationMeta(
    'parentGroupId',
  );
  @override
  late final GeneratedColumn<String> parentGroupId = GeneratedColumn<String>(
    'parent_group_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _allowedFailuresMeta = const VerificationMeta(
    'allowedFailures',
  );
  @override
  late final GeneratedColumn<int> allowedFailures = GeneratedColumn<int>(
    'allowed_failures',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(1),
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    userId,
    id,
    name,
    iconKey,
    parentCardId,
    parentGroupId,
    allowedFailures,
    createdAt,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'local_national_focus_groups';
  @override
  VerificationContext validateIntegrity(
    Insertable<LocalNationalFocusGroup> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('user_id')) {
      context.handle(
        _userIdMeta,
        userId.isAcceptableOrUnknown(data['user_id']!, _userIdMeta),
      );
    } else if (isInserting) {
      context.missing(_userIdMeta);
    }
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('icon_key')) {
      context.handle(
        _iconKeyMeta,
        iconKey.isAcceptableOrUnknown(data['icon_key']!, _iconKeyMeta),
      );
    }
    if (data.containsKey('parent_card_id')) {
      context.handle(
        _parentCardIdMeta,
        parentCardId.isAcceptableOrUnknown(
          data['parent_card_id']!,
          _parentCardIdMeta,
        ),
      );
    }
    if (data.containsKey('parent_group_id')) {
      context.handle(
        _parentGroupIdMeta,
        parentGroupId.isAcceptableOrUnknown(
          data['parent_group_id']!,
          _parentGroupIdMeta,
        ),
      );
    }
    if (data.containsKey('allowed_failures')) {
      context.handle(
        _allowedFailuresMeta,
        allowedFailures.isAcceptableOrUnknown(
          data['allowed_failures']!,
          _allowedFailuresMeta,
        ),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {userId, id};
  @override
  LocalNationalFocusGroup map(
    Map<String, dynamic> data, {
    String? tablePrefix,
  }) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return LocalNationalFocusGroup(
      userId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}user_id'],
      )!,
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      iconKey: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}icon_key'],
      ),
      parentCardId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}parent_card_id'],
      ),
      parentGroupId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}parent_group_id'],
      ),
      allowedFailures: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}allowed_failures'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $LocalNationalFocusGroupsTable createAlias(String alias) {
    return $LocalNationalFocusGroupsTable(attachedDatabase, alias);
  }
}

class LocalNationalFocusGroup extends DataClass
    implements Insertable<LocalNationalFocusGroup> {
  final String userId;
  final String id;
  final String name;
  final String? iconKey;

  /// 组挂在卡片下时的父卡；与 [parentGroupId] 互斥，空值表示顶层。
  final String? parentCardId;

  /// 组挂在另一个组下时的父组；与 [parentCardId] 互斥。
  final String? parentGroupId;

  /// 容错项数：成员总数 M 上最多允许 [allowedFailures] 项熄灭。
  /// 取值范围 `0..max(0, M - 1)`，成员减少时自动收敛。
  final int allowedFailures;
  final DateTime createdAt;
  final DateTime updatedAt;
  const LocalNationalFocusGroup({
    required this.userId,
    required this.id,
    required this.name,
    this.iconKey,
    this.parentCardId,
    this.parentGroupId,
    required this.allowedFailures,
    required this.createdAt,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['user_id'] = Variable<String>(userId);
    map['id'] = Variable<String>(id);
    map['name'] = Variable<String>(name);
    if (!nullToAbsent || iconKey != null) {
      map['icon_key'] = Variable<String>(iconKey);
    }
    if (!nullToAbsent || parentCardId != null) {
      map['parent_card_id'] = Variable<String>(parentCardId);
    }
    if (!nullToAbsent || parentGroupId != null) {
      map['parent_group_id'] = Variable<String>(parentGroupId);
    }
    map['allowed_failures'] = Variable<int>(allowedFailures);
    map['created_at'] = Variable<DateTime>(createdAt);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    return map;
  }

  LocalNationalFocusGroupsCompanion toCompanion(bool nullToAbsent) {
    return LocalNationalFocusGroupsCompanion(
      userId: Value(userId),
      id: Value(id),
      name: Value(name),
      iconKey: iconKey == null && nullToAbsent
          ? const Value.absent()
          : Value(iconKey),
      parentCardId: parentCardId == null && nullToAbsent
          ? const Value.absent()
          : Value(parentCardId),
      parentGroupId: parentGroupId == null && nullToAbsent
          ? const Value.absent()
          : Value(parentGroupId),
      allowedFailures: Value(allowedFailures),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
    );
  }

  factory LocalNationalFocusGroup.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return LocalNationalFocusGroup(
      userId: serializer.fromJson<String>(json['userId']),
      id: serializer.fromJson<String>(json['id']),
      name: serializer.fromJson<String>(json['name']),
      iconKey: serializer.fromJson<String?>(json['iconKey']),
      parentCardId: serializer.fromJson<String?>(json['parentCardId']),
      parentGroupId: serializer.fromJson<String?>(json['parentGroupId']),
      allowedFailures: serializer.fromJson<int>(json['allowedFailures']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'userId': serializer.toJson<String>(userId),
      'id': serializer.toJson<String>(id),
      'name': serializer.toJson<String>(name),
      'iconKey': serializer.toJson<String?>(iconKey),
      'parentCardId': serializer.toJson<String?>(parentCardId),
      'parentGroupId': serializer.toJson<String?>(parentGroupId),
      'allowedFailures': serializer.toJson<int>(allowedFailures),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
    };
  }

  LocalNationalFocusGroup copyWith({
    String? userId,
    String? id,
    String? name,
    Value<String?> iconKey = const Value.absent(),
    Value<String?> parentCardId = const Value.absent(),
    Value<String?> parentGroupId = const Value.absent(),
    int? allowedFailures,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) => LocalNationalFocusGroup(
    userId: userId ?? this.userId,
    id: id ?? this.id,
    name: name ?? this.name,
    iconKey: iconKey.present ? iconKey.value : this.iconKey,
    parentCardId: parentCardId.present ? parentCardId.value : this.parentCardId,
    parentGroupId: parentGroupId.present
        ? parentGroupId.value
        : this.parentGroupId,
    allowedFailures: allowedFailures ?? this.allowedFailures,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  LocalNationalFocusGroup copyWithCompanion(
    LocalNationalFocusGroupsCompanion data,
  ) {
    return LocalNationalFocusGroup(
      userId: data.userId.present ? data.userId.value : this.userId,
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
      iconKey: data.iconKey.present ? data.iconKey.value : this.iconKey,
      parentCardId: data.parentCardId.present
          ? data.parentCardId.value
          : this.parentCardId,
      parentGroupId: data.parentGroupId.present
          ? data.parentGroupId.value
          : this.parentGroupId,
      allowedFailures: data.allowedFailures.present
          ? data.allowedFailures.value
          : this.allowedFailures,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('LocalNationalFocusGroup(')
          ..write('userId: $userId, ')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('iconKey: $iconKey, ')
          ..write('parentCardId: $parentCardId, ')
          ..write('parentGroupId: $parentGroupId, ')
          ..write('allowedFailures: $allowedFailures, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    userId,
    id,
    name,
    iconKey,
    parentCardId,
    parentGroupId,
    allowedFailures,
    createdAt,
    updatedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is LocalNationalFocusGroup &&
          other.userId == this.userId &&
          other.id == this.id &&
          other.name == this.name &&
          other.iconKey == this.iconKey &&
          other.parentCardId == this.parentCardId &&
          other.parentGroupId == this.parentGroupId &&
          other.allowedFailures == this.allowedFailures &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt);
}

class LocalNationalFocusGroupsCompanion
    extends UpdateCompanion<LocalNationalFocusGroup> {
  final Value<String> userId;
  final Value<String> id;
  final Value<String> name;
  final Value<String?> iconKey;
  final Value<String?> parentCardId;
  final Value<String?> parentGroupId;
  final Value<int> allowedFailures;
  final Value<DateTime> createdAt;
  final Value<DateTime> updatedAt;
  final Value<int> rowid;
  const LocalNationalFocusGroupsCompanion({
    this.userId = const Value.absent(),
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.iconKey = const Value.absent(),
    this.parentCardId = const Value.absent(),
    this.parentGroupId = const Value.absent(),
    this.allowedFailures = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  LocalNationalFocusGroupsCompanion.insert({
    required String userId,
    required String id,
    required String name,
    this.iconKey = const Value.absent(),
    this.parentCardId = const Value.absent(),
    this.parentGroupId = const Value.absent(),
    this.allowedFailures = const Value.absent(),
    required DateTime createdAt,
    required DateTime updatedAt,
    this.rowid = const Value.absent(),
  }) : userId = Value(userId),
       id = Value(id),
       name = Value(name),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt);
  static Insertable<LocalNationalFocusGroup> custom({
    Expression<String>? userId,
    Expression<String>? id,
    Expression<String>? name,
    Expression<String>? iconKey,
    Expression<String>? parentCardId,
    Expression<String>? parentGroupId,
    Expression<int>? allowedFailures,
    Expression<DateTime>? createdAt,
    Expression<DateTime>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (userId != null) 'user_id': userId,
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (iconKey != null) 'icon_key': iconKey,
      if (parentCardId != null) 'parent_card_id': parentCardId,
      if (parentGroupId != null) 'parent_group_id': parentGroupId,
      if (allowedFailures != null) 'allowed_failures': allowedFailures,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  LocalNationalFocusGroupsCompanion copyWith({
    Value<String>? userId,
    Value<String>? id,
    Value<String>? name,
    Value<String?>? iconKey,
    Value<String?>? parentCardId,
    Value<String?>? parentGroupId,
    Value<int>? allowedFailures,
    Value<DateTime>? createdAt,
    Value<DateTime>? updatedAt,
    Value<int>? rowid,
  }) {
    return LocalNationalFocusGroupsCompanion(
      userId: userId ?? this.userId,
      id: id ?? this.id,
      name: name ?? this.name,
      iconKey: iconKey ?? this.iconKey,
      parentCardId: parentCardId ?? this.parentCardId,
      parentGroupId: parentGroupId ?? this.parentGroupId,
      allowedFailures: allowedFailures ?? this.allowedFailures,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (userId.present) {
      map['user_id'] = Variable<String>(userId.value);
    }
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (iconKey.present) {
      map['icon_key'] = Variable<String>(iconKey.value);
    }
    if (parentCardId.present) {
      map['parent_card_id'] = Variable<String>(parentCardId.value);
    }
    if (parentGroupId.present) {
      map['parent_group_id'] = Variable<String>(parentGroupId.value);
    }
    if (allowedFailures.present) {
      map['allowed_failures'] = Variable<int>(allowedFailures.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('LocalNationalFocusGroupsCompanion(')
          ..write('userId: $userId, ')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('iconKey: $iconKey, ')
          ..write('parentCardId: $parentCardId, ')
          ..write('parentGroupId: $parentGroupId, ')
          ..write('allowedFailures: $allowedFailures, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $LocalNationalFocusStrengtheningLevelsTable
    extends LocalNationalFocusStrengtheningLevels
    with
        TableInfo<
          $LocalNationalFocusStrengtheningLevelsTable,
          LocalNationalFocusStrengtheningLevel
        > {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $LocalNationalFocusStrengtheningLevelsTable(
    this.attachedDatabase, [
    this._alias,
  ]);
  static const VerificationMeta _userIdMeta = const VerificationMeta('userId');
  @override
  late final GeneratedColumn<String> userId = GeneratedColumn<String>(
    'user_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _cardIdMeta = const VerificationMeta('cardId');
  @override
  late final GeneratedColumn<String> cardId = GeneratedColumn<String>(
    'card_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _levelNumberMeta = const VerificationMeta(
    'levelNumber',
  );
  @override
  late final GeneratedColumn<int> levelNumber = GeneratedColumn<int>(
    'level_number',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _triggerConditionOverrideMeta =
      const VerificationMeta('triggerConditionOverride');
  @override
  late final GeneratedColumn<String> triggerConditionOverride =
      GeneratedColumn<String>(
        'trigger_condition_override',
        aliasedName,
        true,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _actionOverrideMeta = const VerificationMeta(
    'actionOverride',
  );
  @override
  late final GeneratedColumn<String> actionOverride = GeneratedColumn<String>(
    'action_override',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    userId,
    cardId,
    levelNumber,
    triggerConditionOverride,
    actionOverride,
    createdAt,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'local_national_focus_strengthening_levels';
  @override
  VerificationContext validateIntegrity(
    Insertable<LocalNationalFocusStrengtheningLevel> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('user_id')) {
      context.handle(
        _userIdMeta,
        userId.isAcceptableOrUnknown(data['user_id']!, _userIdMeta),
      );
    } else if (isInserting) {
      context.missing(_userIdMeta);
    }
    if (data.containsKey('card_id')) {
      context.handle(
        _cardIdMeta,
        cardId.isAcceptableOrUnknown(data['card_id']!, _cardIdMeta),
      );
    } else if (isInserting) {
      context.missing(_cardIdMeta);
    }
    if (data.containsKey('level_number')) {
      context.handle(
        _levelNumberMeta,
        levelNumber.isAcceptableOrUnknown(
          data['level_number']!,
          _levelNumberMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_levelNumberMeta);
    }
    if (data.containsKey('trigger_condition_override')) {
      context.handle(
        _triggerConditionOverrideMeta,
        triggerConditionOverride.isAcceptableOrUnknown(
          data['trigger_condition_override']!,
          _triggerConditionOverrideMeta,
        ),
      );
    }
    if (data.containsKey('action_override')) {
      context.handle(
        _actionOverrideMeta,
        actionOverride.isAcceptableOrUnknown(
          data['action_override']!,
          _actionOverrideMeta,
        ),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {userId, cardId, levelNumber};
  @override
  LocalNationalFocusStrengtheningLevel map(
    Map<String, dynamic> data, {
    String? tablePrefix,
  }) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return LocalNationalFocusStrengtheningLevel(
      userId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}user_id'],
      )!,
      cardId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}card_id'],
      )!,
      levelNumber: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}level_number'],
      )!,
      triggerConditionOverride: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}trigger_condition_override'],
      ),
      actionOverride: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}action_override'],
      ),
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $LocalNationalFocusStrengtheningLevelsTable createAlias(String alias) {
    return $LocalNationalFocusStrengtheningLevelsTable(attachedDatabase, alias);
  }
}

class LocalNationalFocusStrengtheningLevel extends DataClass
    implements Insertable<LocalNationalFocusStrengtheningLevel> {
  final String userId;
  final String cardId;
  final int levelNumber;
  final String? triggerConditionOverride;
  final String? actionOverride;
  final DateTime createdAt;
  final DateTime updatedAt;
  const LocalNationalFocusStrengtheningLevel({
    required this.userId,
    required this.cardId,
    required this.levelNumber,
    this.triggerConditionOverride,
    this.actionOverride,
    required this.createdAt,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['user_id'] = Variable<String>(userId);
    map['card_id'] = Variable<String>(cardId);
    map['level_number'] = Variable<int>(levelNumber);
    if (!nullToAbsent || triggerConditionOverride != null) {
      map['trigger_condition_override'] = Variable<String>(
        triggerConditionOverride,
      );
    }
    if (!nullToAbsent || actionOverride != null) {
      map['action_override'] = Variable<String>(actionOverride);
    }
    map['created_at'] = Variable<DateTime>(createdAt);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    return map;
  }

  LocalNationalFocusStrengtheningLevelsCompanion toCompanion(
    bool nullToAbsent,
  ) {
    return LocalNationalFocusStrengtheningLevelsCompanion(
      userId: Value(userId),
      cardId: Value(cardId),
      levelNumber: Value(levelNumber),
      triggerConditionOverride: triggerConditionOverride == null && nullToAbsent
          ? const Value.absent()
          : Value(triggerConditionOverride),
      actionOverride: actionOverride == null && nullToAbsent
          ? const Value.absent()
          : Value(actionOverride),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
    );
  }

  factory LocalNationalFocusStrengtheningLevel.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return LocalNationalFocusStrengtheningLevel(
      userId: serializer.fromJson<String>(json['userId']),
      cardId: serializer.fromJson<String>(json['cardId']),
      levelNumber: serializer.fromJson<int>(json['levelNumber']),
      triggerConditionOverride: serializer.fromJson<String?>(
        json['triggerConditionOverride'],
      ),
      actionOverride: serializer.fromJson<String?>(json['actionOverride']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'userId': serializer.toJson<String>(userId),
      'cardId': serializer.toJson<String>(cardId),
      'levelNumber': serializer.toJson<int>(levelNumber),
      'triggerConditionOverride': serializer.toJson<String?>(
        triggerConditionOverride,
      ),
      'actionOverride': serializer.toJson<String?>(actionOverride),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
    };
  }

  LocalNationalFocusStrengtheningLevel copyWith({
    String? userId,
    String? cardId,
    int? levelNumber,
    Value<String?> triggerConditionOverride = const Value.absent(),
    Value<String?> actionOverride = const Value.absent(),
    DateTime? createdAt,
    DateTime? updatedAt,
  }) => LocalNationalFocusStrengtheningLevel(
    userId: userId ?? this.userId,
    cardId: cardId ?? this.cardId,
    levelNumber: levelNumber ?? this.levelNumber,
    triggerConditionOverride: triggerConditionOverride.present
        ? triggerConditionOverride.value
        : this.triggerConditionOverride,
    actionOverride: actionOverride.present
        ? actionOverride.value
        : this.actionOverride,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  LocalNationalFocusStrengtheningLevel copyWithCompanion(
    LocalNationalFocusStrengtheningLevelsCompanion data,
  ) {
    return LocalNationalFocusStrengtheningLevel(
      userId: data.userId.present ? data.userId.value : this.userId,
      cardId: data.cardId.present ? data.cardId.value : this.cardId,
      levelNumber: data.levelNumber.present
          ? data.levelNumber.value
          : this.levelNumber,
      triggerConditionOverride: data.triggerConditionOverride.present
          ? data.triggerConditionOverride.value
          : this.triggerConditionOverride,
      actionOverride: data.actionOverride.present
          ? data.actionOverride.value
          : this.actionOverride,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('LocalNationalFocusStrengtheningLevel(')
          ..write('userId: $userId, ')
          ..write('cardId: $cardId, ')
          ..write('levelNumber: $levelNumber, ')
          ..write('triggerConditionOverride: $triggerConditionOverride, ')
          ..write('actionOverride: $actionOverride, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    userId,
    cardId,
    levelNumber,
    triggerConditionOverride,
    actionOverride,
    createdAt,
    updatedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is LocalNationalFocusStrengtheningLevel &&
          other.userId == this.userId &&
          other.cardId == this.cardId &&
          other.levelNumber == this.levelNumber &&
          other.triggerConditionOverride == this.triggerConditionOverride &&
          other.actionOverride == this.actionOverride &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt);
}

class LocalNationalFocusStrengtheningLevelsCompanion
    extends UpdateCompanion<LocalNationalFocusStrengtheningLevel> {
  final Value<String> userId;
  final Value<String> cardId;
  final Value<int> levelNumber;
  final Value<String?> triggerConditionOverride;
  final Value<String?> actionOverride;
  final Value<DateTime> createdAt;
  final Value<DateTime> updatedAt;
  final Value<int> rowid;
  const LocalNationalFocusStrengtheningLevelsCompanion({
    this.userId = const Value.absent(),
    this.cardId = const Value.absent(),
    this.levelNumber = const Value.absent(),
    this.triggerConditionOverride = const Value.absent(),
    this.actionOverride = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  LocalNationalFocusStrengtheningLevelsCompanion.insert({
    required String userId,
    required String cardId,
    required int levelNumber,
    this.triggerConditionOverride = const Value.absent(),
    this.actionOverride = const Value.absent(),
    required DateTime createdAt,
    required DateTime updatedAt,
    this.rowid = const Value.absent(),
  }) : userId = Value(userId),
       cardId = Value(cardId),
       levelNumber = Value(levelNumber),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt);
  static Insertable<LocalNationalFocusStrengtheningLevel> custom({
    Expression<String>? userId,
    Expression<String>? cardId,
    Expression<int>? levelNumber,
    Expression<String>? triggerConditionOverride,
    Expression<String>? actionOverride,
    Expression<DateTime>? createdAt,
    Expression<DateTime>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (userId != null) 'user_id': userId,
      if (cardId != null) 'card_id': cardId,
      if (levelNumber != null) 'level_number': levelNumber,
      if (triggerConditionOverride != null)
        'trigger_condition_override': triggerConditionOverride,
      if (actionOverride != null) 'action_override': actionOverride,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  LocalNationalFocusStrengtheningLevelsCompanion copyWith({
    Value<String>? userId,
    Value<String>? cardId,
    Value<int>? levelNumber,
    Value<String?>? triggerConditionOverride,
    Value<String?>? actionOverride,
    Value<DateTime>? createdAt,
    Value<DateTime>? updatedAt,
    Value<int>? rowid,
  }) {
    return LocalNationalFocusStrengtheningLevelsCompanion(
      userId: userId ?? this.userId,
      cardId: cardId ?? this.cardId,
      levelNumber: levelNumber ?? this.levelNumber,
      triggerConditionOverride:
          triggerConditionOverride ?? this.triggerConditionOverride,
      actionOverride: actionOverride ?? this.actionOverride,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (userId.present) {
      map['user_id'] = Variable<String>(userId.value);
    }
    if (cardId.present) {
      map['card_id'] = Variable<String>(cardId.value);
    }
    if (levelNumber.present) {
      map['level_number'] = Variable<int>(levelNumber.value);
    }
    if (triggerConditionOverride.present) {
      map['trigger_condition_override'] = Variable<String>(
        triggerConditionOverride.value,
      );
    }
    if (actionOverride.present) {
      map['action_override'] = Variable<String>(actionOverride.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('LocalNationalFocusStrengtheningLevelsCompanion(')
          ..write('userId: $userId, ')
          ..write('cardId: $cardId, ')
          ..write('levelNumber: $levelNumber, ')
          ..write('triggerConditionOverride: $triggerConditionOverride, ')
          ..write('actionOverride: $actionOverride, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $LocalNationalFocusMaintenanceTable extends LocalNationalFocusMaintenance
    with
        TableInfo<
          $LocalNationalFocusMaintenanceTable,
          LocalNationalFocusMaintenanceData
        > {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $LocalNationalFocusMaintenanceTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _userIdMeta = const VerificationMeta('userId');
  @override
  late final GeneratedColumn<String> userId = GeneratedColumn<String>(
    'user_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _lastSettledCheckpointAtMeta =
      const VerificationMeta('lastSettledCheckpointAt');
  @override
  late final GeneratedColumn<DateTime> lastSettledCheckpointAt =
      GeneratedColumn<DateTime>(
        'last_settled_checkpoint_at',
        aliasedName,
        false,
        type: DriftSqlType.dateTime,
        requiredDuringInsert: true,
      );
  @override
  List<GeneratedColumn> get $columns => [userId, lastSettledCheckpointAt];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'local_national_focus_maintenance';
  @override
  VerificationContext validateIntegrity(
    Insertable<LocalNationalFocusMaintenanceData> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('user_id')) {
      context.handle(
        _userIdMeta,
        userId.isAcceptableOrUnknown(data['user_id']!, _userIdMeta),
      );
    } else if (isInserting) {
      context.missing(_userIdMeta);
    }
    if (data.containsKey('last_settled_checkpoint_at')) {
      context.handle(
        _lastSettledCheckpointAtMeta,
        lastSettledCheckpointAt.isAcceptableOrUnknown(
          data['last_settled_checkpoint_at']!,
          _lastSettledCheckpointAtMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_lastSettledCheckpointAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {userId};
  @override
  LocalNationalFocusMaintenanceData map(
    Map<String, dynamic> data, {
    String? tablePrefix,
  }) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return LocalNationalFocusMaintenanceData(
      userId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}user_id'],
      )!,
      lastSettledCheckpointAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}last_settled_checkpoint_at'],
      )!,
    );
  }

  @override
  $LocalNationalFocusMaintenanceTable createAlias(String alias) {
    return $LocalNationalFocusMaintenanceTable(attachedDatabase, alias);
  }
}

class LocalNationalFocusMaintenanceData extends DataClass
    implements Insertable<LocalNationalFocusMaintenanceData> {
  final String userId;
  final DateTime lastSettledCheckpointAt;
  const LocalNationalFocusMaintenanceData({
    required this.userId,
    required this.lastSettledCheckpointAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['user_id'] = Variable<String>(userId);
    map['last_settled_checkpoint_at'] = Variable<DateTime>(
      lastSettledCheckpointAt,
    );
    return map;
  }

  LocalNationalFocusMaintenanceCompanion toCompanion(bool nullToAbsent) {
    return LocalNationalFocusMaintenanceCompanion(
      userId: Value(userId),
      lastSettledCheckpointAt: Value(lastSettledCheckpointAt),
    );
  }

  factory LocalNationalFocusMaintenanceData.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return LocalNationalFocusMaintenanceData(
      userId: serializer.fromJson<String>(json['userId']),
      lastSettledCheckpointAt: serializer.fromJson<DateTime>(
        json['lastSettledCheckpointAt'],
      ),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'userId': serializer.toJson<String>(userId),
      'lastSettledCheckpointAt': serializer.toJson<DateTime>(
        lastSettledCheckpointAt,
      ),
    };
  }

  LocalNationalFocusMaintenanceData copyWith({
    String? userId,
    DateTime? lastSettledCheckpointAt,
  }) => LocalNationalFocusMaintenanceData(
    userId: userId ?? this.userId,
    lastSettledCheckpointAt:
        lastSettledCheckpointAt ?? this.lastSettledCheckpointAt,
  );
  LocalNationalFocusMaintenanceData copyWithCompanion(
    LocalNationalFocusMaintenanceCompanion data,
  ) {
    return LocalNationalFocusMaintenanceData(
      userId: data.userId.present ? data.userId.value : this.userId,
      lastSettledCheckpointAt: data.lastSettledCheckpointAt.present
          ? data.lastSettledCheckpointAt.value
          : this.lastSettledCheckpointAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('LocalNationalFocusMaintenanceData(')
          ..write('userId: $userId, ')
          ..write('lastSettledCheckpointAt: $lastSettledCheckpointAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(userId, lastSettledCheckpointAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is LocalNationalFocusMaintenanceData &&
          other.userId == this.userId &&
          other.lastSettledCheckpointAt == this.lastSettledCheckpointAt);
}

class LocalNationalFocusMaintenanceCompanion
    extends UpdateCompanion<LocalNationalFocusMaintenanceData> {
  final Value<String> userId;
  final Value<DateTime> lastSettledCheckpointAt;
  final Value<int> rowid;
  const LocalNationalFocusMaintenanceCompanion({
    this.userId = const Value.absent(),
    this.lastSettledCheckpointAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  LocalNationalFocusMaintenanceCompanion.insert({
    required String userId,
    required DateTime lastSettledCheckpointAt,
    this.rowid = const Value.absent(),
  }) : userId = Value(userId),
       lastSettledCheckpointAt = Value(lastSettledCheckpointAt);
  static Insertable<LocalNationalFocusMaintenanceData> custom({
    Expression<String>? userId,
    Expression<DateTime>? lastSettledCheckpointAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (userId != null) 'user_id': userId,
      if (lastSettledCheckpointAt != null)
        'last_settled_checkpoint_at': lastSettledCheckpointAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  LocalNationalFocusMaintenanceCompanion copyWith({
    Value<String>? userId,
    Value<DateTime>? lastSettledCheckpointAt,
    Value<int>? rowid,
  }) {
    return LocalNationalFocusMaintenanceCompanion(
      userId: userId ?? this.userId,
      lastSettledCheckpointAt:
          lastSettledCheckpointAt ?? this.lastSettledCheckpointAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (userId.present) {
      map['user_id'] = Variable<String>(userId.value);
    }
    if (lastSettledCheckpointAt.present) {
      map['last_settled_checkpoint_at'] = Variable<DateTime>(
        lastSettledCheckpointAt.value,
      );
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('LocalNationalFocusMaintenanceCompanion(')
          ..write('userId: $userId, ')
          ..write('lastSettledCheckpointAt: $lastSettledCheckpointAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $LocalNationalFocusFailuresTable extends LocalNationalFocusFailures
    with
        TableInfo<$LocalNationalFocusFailuresTable, LocalNationalFocusFailure> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $LocalNationalFocusFailuresTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _userIdMeta = const VerificationMeta('userId');
  @override
  late final GeneratedColumn<String> userId = GeneratedColumn<String>(
    'user_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _batchIdMeta = const VerificationMeta(
    'batchId',
  );
  @override
  late final GeneratedColumn<String> batchId = GeneratedColumn<String>(
    'batch_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _cardIdMeta = const VerificationMeta('cardId');
  @override
  late final GeneratedColumn<String> cardId = GeneratedColumn<String>(
    'card_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _checkpointAtMeta = const VerificationMeta(
    'checkpointAt',
  );
  @override
  late final GeneratedColumn<DateTime> checkpointAt = GeneratedColumn<DateTime>(
    'checkpoint_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _causeMeta = const VerificationMeta('cause');
  @override
  late final GeneratedColumn<String> cause = GeneratedColumn<String>(
    'cause',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _failureReasonMeta = const VerificationMeta(
    'failureReason',
  );
  @override
  late final GeneratedColumn<String> failureReason = GeneratedColumn<String>(
    'failure_reason',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _sharedExplanationMeta = const VerificationMeta(
    'sharedExplanation',
  );
  @override
  late final GeneratedColumn<String> sharedExplanation =
      GeneratedColumn<String>(
        'shared_explanation',
        aliasedName,
        true,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _treeSnapshotMeta = const VerificationMeta(
    'treeSnapshot',
  );
  @override
  late final GeneratedColumn<String> treeSnapshot = GeneratedColumn<String>(
    'tree_snapshot',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _reviewDispositionMeta = const VerificationMeta(
    'reviewDisposition',
  );
  @override
  late final GeneratedColumn<String> reviewDisposition =
      GeneratedColumn<String>(
        'review_disposition',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
        defaultValue: const Constant('accepted'),
      );
  static const VerificationMeta _reviewedAtMeta = const VerificationMeta(
    'reviewedAt',
  );
  @override
  late final GeneratedColumn<DateTime> reviewedAt = GeneratedColumn<DateTime>(
    'reviewed_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    userId,
    id,
    batchId,
    cardId,
    checkpointAt,
    cause,
    failureReason,
    sharedExplanation,
    treeSnapshot,
    reviewDisposition,
    reviewedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'local_national_focus_failures';
  @override
  VerificationContext validateIntegrity(
    Insertable<LocalNationalFocusFailure> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('user_id')) {
      context.handle(
        _userIdMeta,
        userId.isAcceptableOrUnknown(data['user_id']!, _userIdMeta),
      );
    } else if (isInserting) {
      context.missing(_userIdMeta);
    }
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('batch_id')) {
      context.handle(
        _batchIdMeta,
        batchId.isAcceptableOrUnknown(data['batch_id']!, _batchIdMeta),
      );
    } else if (isInserting) {
      context.missing(_batchIdMeta);
    }
    if (data.containsKey('card_id')) {
      context.handle(
        _cardIdMeta,
        cardId.isAcceptableOrUnknown(data['card_id']!, _cardIdMeta),
      );
    } else if (isInserting) {
      context.missing(_cardIdMeta);
    }
    if (data.containsKey('checkpoint_at')) {
      context.handle(
        _checkpointAtMeta,
        checkpointAt.isAcceptableOrUnknown(
          data['checkpoint_at']!,
          _checkpointAtMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_checkpointAtMeta);
    }
    if (data.containsKey('cause')) {
      context.handle(
        _causeMeta,
        cause.isAcceptableOrUnknown(data['cause']!, _causeMeta),
      );
    } else if (isInserting) {
      context.missing(_causeMeta);
    }
    if (data.containsKey('failure_reason')) {
      context.handle(
        _failureReasonMeta,
        failureReason.isAcceptableOrUnknown(
          data['failure_reason']!,
          _failureReasonMeta,
        ),
      );
    }
    if (data.containsKey('shared_explanation')) {
      context.handle(
        _sharedExplanationMeta,
        sharedExplanation.isAcceptableOrUnknown(
          data['shared_explanation']!,
          _sharedExplanationMeta,
        ),
      );
    }
    if (data.containsKey('tree_snapshot')) {
      context.handle(
        _treeSnapshotMeta,
        treeSnapshot.isAcceptableOrUnknown(
          data['tree_snapshot']!,
          _treeSnapshotMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_treeSnapshotMeta);
    }
    if (data.containsKey('review_disposition')) {
      context.handle(
        _reviewDispositionMeta,
        reviewDisposition.isAcceptableOrUnknown(
          data['review_disposition']!,
          _reviewDispositionMeta,
        ),
      );
    }
    if (data.containsKey('reviewed_at')) {
      context.handle(
        _reviewedAtMeta,
        reviewedAt.isAcceptableOrUnknown(data['reviewed_at']!, _reviewedAtMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {userId, id};
  @override
  LocalNationalFocusFailure map(
    Map<String, dynamic> data, {
    String? tablePrefix,
  }) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return LocalNationalFocusFailure(
      userId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}user_id'],
      )!,
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      batchId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}batch_id'],
      )!,
      cardId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}card_id'],
      )!,
      checkpointAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}checkpoint_at'],
      )!,
      cause: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}cause'],
      )!,
      failureReason: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}failure_reason'],
      ),
      sharedExplanation: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}shared_explanation'],
      ),
      treeSnapshot: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}tree_snapshot'],
      )!,
      reviewDisposition: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}review_disposition'],
      )!,
      reviewedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}reviewed_at'],
      ),
    );
  }

  @override
  $LocalNationalFocusFailuresTable createAlias(String alias) {
    return $LocalNationalFocusFailuresTable(attachedDatabase, alias);
  }
}

class LocalNationalFocusFailure extends DataClass
    implements Insertable<LocalNationalFocusFailure> {
  final String userId;
  final String id;
  final String batchId;
  final String cardId;
  final DateTime checkpointAt;
  final String cause;
  final String? failureReason;
  final String? sharedExplanation;
  final String treeSnapshot;
  final String reviewDisposition;

  /// 回顾标记（ticket 11）。非空即已回顾；与 reviewDisposition 的
  /// 裁定语义分开存储，任何一侧变化都不改写另一侧。
  final DateTime? reviewedAt;
  const LocalNationalFocusFailure({
    required this.userId,
    required this.id,
    required this.batchId,
    required this.cardId,
    required this.checkpointAt,
    required this.cause,
    this.failureReason,
    this.sharedExplanation,
    required this.treeSnapshot,
    required this.reviewDisposition,
    this.reviewedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['user_id'] = Variable<String>(userId);
    map['id'] = Variable<String>(id);
    map['batch_id'] = Variable<String>(batchId);
    map['card_id'] = Variable<String>(cardId);
    map['checkpoint_at'] = Variable<DateTime>(checkpointAt);
    map['cause'] = Variable<String>(cause);
    if (!nullToAbsent || failureReason != null) {
      map['failure_reason'] = Variable<String>(failureReason);
    }
    if (!nullToAbsent || sharedExplanation != null) {
      map['shared_explanation'] = Variable<String>(sharedExplanation);
    }
    map['tree_snapshot'] = Variable<String>(treeSnapshot);
    map['review_disposition'] = Variable<String>(reviewDisposition);
    if (!nullToAbsent || reviewedAt != null) {
      map['reviewed_at'] = Variable<DateTime>(reviewedAt);
    }
    return map;
  }

  LocalNationalFocusFailuresCompanion toCompanion(bool nullToAbsent) {
    return LocalNationalFocusFailuresCompanion(
      userId: Value(userId),
      id: Value(id),
      batchId: Value(batchId),
      cardId: Value(cardId),
      checkpointAt: Value(checkpointAt),
      cause: Value(cause),
      failureReason: failureReason == null && nullToAbsent
          ? const Value.absent()
          : Value(failureReason),
      sharedExplanation: sharedExplanation == null && nullToAbsent
          ? const Value.absent()
          : Value(sharedExplanation),
      treeSnapshot: Value(treeSnapshot),
      reviewDisposition: Value(reviewDisposition),
      reviewedAt: reviewedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(reviewedAt),
    );
  }

  factory LocalNationalFocusFailure.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return LocalNationalFocusFailure(
      userId: serializer.fromJson<String>(json['userId']),
      id: serializer.fromJson<String>(json['id']),
      batchId: serializer.fromJson<String>(json['batchId']),
      cardId: serializer.fromJson<String>(json['cardId']),
      checkpointAt: serializer.fromJson<DateTime>(json['checkpointAt']),
      cause: serializer.fromJson<String>(json['cause']),
      failureReason: serializer.fromJson<String?>(json['failureReason']),
      sharedExplanation: serializer.fromJson<String?>(
        json['sharedExplanation'],
      ),
      treeSnapshot: serializer.fromJson<String>(json['treeSnapshot']),
      reviewDisposition: serializer.fromJson<String>(json['reviewDisposition']),
      reviewedAt: serializer.fromJson<DateTime?>(json['reviewedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'userId': serializer.toJson<String>(userId),
      'id': serializer.toJson<String>(id),
      'batchId': serializer.toJson<String>(batchId),
      'cardId': serializer.toJson<String>(cardId),
      'checkpointAt': serializer.toJson<DateTime>(checkpointAt),
      'cause': serializer.toJson<String>(cause),
      'failureReason': serializer.toJson<String?>(failureReason),
      'sharedExplanation': serializer.toJson<String?>(sharedExplanation),
      'treeSnapshot': serializer.toJson<String>(treeSnapshot),
      'reviewDisposition': serializer.toJson<String>(reviewDisposition),
      'reviewedAt': serializer.toJson<DateTime?>(reviewedAt),
    };
  }

  LocalNationalFocusFailure copyWith({
    String? userId,
    String? id,
    String? batchId,
    String? cardId,
    DateTime? checkpointAt,
    String? cause,
    Value<String?> failureReason = const Value.absent(),
    Value<String?> sharedExplanation = const Value.absent(),
    String? treeSnapshot,
    String? reviewDisposition,
    Value<DateTime?> reviewedAt = const Value.absent(),
  }) => LocalNationalFocusFailure(
    userId: userId ?? this.userId,
    id: id ?? this.id,
    batchId: batchId ?? this.batchId,
    cardId: cardId ?? this.cardId,
    checkpointAt: checkpointAt ?? this.checkpointAt,
    cause: cause ?? this.cause,
    failureReason: failureReason.present
        ? failureReason.value
        : this.failureReason,
    sharedExplanation: sharedExplanation.present
        ? sharedExplanation.value
        : this.sharedExplanation,
    treeSnapshot: treeSnapshot ?? this.treeSnapshot,
    reviewDisposition: reviewDisposition ?? this.reviewDisposition,
    reviewedAt: reviewedAt.present ? reviewedAt.value : this.reviewedAt,
  );
  LocalNationalFocusFailure copyWithCompanion(
    LocalNationalFocusFailuresCompanion data,
  ) {
    return LocalNationalFocusFailure(
      userId: data.userId.present ? data.userId.value : this.userId,
      id: data.id.present ? data.id.value : this.id,
      batchId: data.batchId.present ? data.batchId.value : this.batchId,
      cardId: data.cardId.present ? data.cardId.value : this.cardId,
      checkpointAt: data.checkpointAt.present
          ? data.checkpointAt.value
          : this.checkpointAt,
      cause: data.cause.present ? data.cause.value : this.cause,
      failureReason: data.failureReason.present
          ? data.failureReason.value
          : this.failureReason,
      sharedExplanation: data.sharedExplanation.present
          ? data.sharedExplanation.value
          : this.sharedExplanation,
      treeSnapshot: data.treeSnapshot.present
          ? data.treeSnapshot.value
          : this.treeSnapshot,
      reviewDisposition: data.reviewDisposition.present
          ? data.reviewDisposition.value
          : this.reviewDisposition,
      reviewedAt: data.reviewedAt.present
          ? data.reviewedAt.value
          : this.reviewedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('LocalNationalFocusFailure(')
          ..write('userId: $userId, ')
          ..write('id: $id, ')
          ..write('batchId: $batchId, ')
          ..write('cardId: $cardId, ')
          ..write('checkpointAt: $checkpointAt, ')
          ..write('cause: $cause, ')
          ..write('failureReason: $failureReason, ')
          ..write('sharedExplanation: $sharedExplanation, ')
          ..write('treeSnapshot: $treeSnapshot, ')
          ..write('reviewDisposition: $reviewDisposition, ')
          ..write('reviewedAt: $reviewedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    userId,
    id,
    batchId,
    cardId,
    checkpointAt,
    cause,
    failureReason,
    sharedExplanation,
    treeSnapshot,
    reviewDisposition,
    reviewedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is LocalNationalFocusFailure &&
          other.userId == this.userId &&
          other.id == this.id &&
          other.batchId == this.batchId &&
          other.cardId == this.cardId &&
          other.checkpointAt == this.checkpointAt &&
          other.cause == this.cause &&
          other.failureReason == this.failureReason &&
          other.sharedExplanation == this.sharedExplanation &&
          other.treeSnapshot == this.treeSnapshot &&
          other.reviewDisposition == this.reviewDisposition &&
          other.reviewedAt == this.reviewedAt);
}

class LocalNationalFocusFailuresCompanion
    extends UpdateCompanion<LocalNationalFocusFailure> {
  final Value<String> userId;
  final Value<String> id;
  final Value<String> batchId;
  final Value<String> cardId;
  final Value<DateTime> checkpointAt;
  final Value<String> cause;
  final Value<String?> failureReason;
  final Value<String?> sharedExplanation;
  final Value<String> treeSnapshot;
  final Value<String> reviewDisposition;
  final Value<DateTime?> reviewedAt;
  final Value<int> rowid;
  const LocalNationalFocusFailuresCompanion({
    this.userId = const Value.absent(),
    this.id = const Value.absent(),
    this.batchId = const Value.absent(),
    this.cardId = const Value.absent(),
    this.checkpointAt = const Value.absent(),
    this.cause = const Value.absent(),
    this.failureReason = const Value.absent(),
    this.sharedExplanation = const Value.absent(),
    this.treeSnapshot = const Value.absent(),
    this.reviewDisposition = const Value.absent(),
    this.reviewedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  LocalNationalFocusFailuresCompanion.insert({
    required String userId,
    required String id,
    required String batchId,
    required String cardId,
    required DateTime checkpointAt,
    required String cause,
    this.failureReason = const Value.absent(),
    this.sharedExplanation = const Value.absent(),
    required String treeSnapshot,
    this.reviewDisposition = const Value.absent(),
    this.reviewedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : userId = Value(userId),
       id = Value(id),
       batchId = Value(batchId),
       cardId = Value(cardId),
       checkpointAt = Value(checkpointAt),
       cause = Value(cause),
       treeSnapshot = Value(treeSnapshot);
  static Insertable<LocalNationalFocusFailure> custom({
    Expression<String>? userId,
    Expression<String>? id,
    Expression<String>? batchId,
    Expression<String>? cardId,
    Expression<DateTime>? checkpointAt,
    Expression<String>? cause,
    Expression<String>? failureReason,
    Expression<String>? sharedExplanation,
    Expression<String>? treeSnapshot,
    Expression<String>? reviewDisposition,
    Expression<DateTime>? reviewedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (userId != null) 'user_id': userId,
      if (id != null) 'id': id,
      if (batchId != null) 'batch_id': batchId,
      if (cardId != null) 'card_id': cardId,
      if (checkpointAt != null) 'checkpoint_at': checkpointAt,
      if (cause != null) 'cause': cause,
      if (failureReason != null) 'failure_reason': failureReason,
      if (sharedExplanation != null) 'shared_explanation': sharedExplanation,
      if (treeSnapshot != null) 'tree_snapshot': treeSnapshot,
      if (reviewDisposition != null) 'review_disposition': reviewDisposition,
      if (reviewedAt != null) 'reviewed_at': reviewedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  LocalNationalFocusFailuresCompanion copyWith({
    Value<String>? userId,
    Value<String>? id,
    Value<String>? batchId,
    Value<String>? cardId,
    Value<DateTime>? checkpointAt,
    Value<String>? cause,
    Value<String?>? failureReason,
    Value<String?>? sharedExplanation,
    Value<String>? treeSnapshot,
    Value<String>? reviewDisposition,
    Value<DateTime?>? reviewedAt,
    Value<int>? rowid,
  }) {
    return LocalNationalFocusFailuresCompanion(
      userId: userId ?? this.userId,
      id: id ?? this.id,
      batchId: batchId ?? this.batchId,
      cardId: cardId ?? this.cardId,
      checkpointAt: checkpointAt ?? this.checkpointAt,
      cause: cause ?? this.cause,
      failureReason: failureReason ?? this.failureReason,
      sharedExplanation: sharedExplanation ?? this.sharedExplanation,
      treeSnapshot: treeSnapshot ?? this.treeSnapshot,
      reviewDisposition: reviewDisposition ?? this.reviewDisposition,
      reviewedAt: reviewedAt ?? this.reviewedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (userId.present) {
      map['user_id'] = Variable<String>(userId.value);
    }
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (batchId.present) {
      map['batch_id'] = Variable<String>(batchId.value);
    }
    if (cardId.present) {
      map['card_id'] = Variable<String>(cardId.value);
    }
    if (checkpointAt.present) {
      map['checkpoint_at'] = Variable<DateTime>(checkpointAt.value);
    }
    if (cause.present) {
      map['cause'] = Variable<String>(cause.value);
    }
    if (failureReason.present) {
      map['failure_reason'] = Variable<String>(failureReason.value);
    }
    if (sharedExplanation.present) {
      map['shared_explanation'] = Variable<String>(sharedExplanation.value);
    }
    if (treeSnapshot.present) {
      map['tree_snapshot'] = Variable<String>(treeSnapshot.value);
    }
    if (reviewDisposition.present) {
      map['review_disposition'] = Variable<String>(reviewDisposition.value);
    }
    if (reviewedAt.present) {
      map['reviewed_at'] = Variable<DateTime>(reviewedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('LocalNationalFocusFailuresCompanion(')
          ..write('userId: $userId, ')
          ..write('id: $id, ')
          ..write('batchId: $batchId, ')
          ..write('cardId: $cardId, ')
          ..write('checkpointAt: $checkpointAt, ')
          ..write('cause: $cause, ')
          ..write('failureReason: $failureReason, ')
          ..write('sharedExplanation: $sharedExplanation, ')
          ..write('treeSnapshot: $treeSnapshot, ')
          ..write('reviewDisposition: $reviewDisposition, ')
          ..write('reviewedAt: $reviewedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $LocalNationalFocusCardEditsTable extends LocalNationalFocusCardEdits
    with
        TableInfo<
          $LocalNationalFocusCardEditsTable,
          LocalNationalFocusCardEdit
        > {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $LocalNationalFocusCardEditsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _userIdMeta = const VerificationMeta('userId');
  @override
  late final GeneratedColumn<String> userId = GeneratedColumn<String>(
    'user_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _cardIdMeta = const VerificationMeta('cardId');
  @override
  late final GeneratedColumn<String> cardId = GeneratedColumn<String>(
    'card_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _editedAtMeta = const VerificationMeta(
    'editedAt',
  );
  @override
  late final GeneratedColumn<DateTime> editedAt = GeneratedColumn<DateTime>(
    'edited_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sourceMeta = const VerificationMeta('source');
  @override
  late final GeneratedColumn<String> source = GeneratedColumn<String>(
    'source',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _operationMeta = const VerificationMeta(
    'operation',
  );
  @override
  late final GeneratedColumn<String> operation = GeneratedColumn<String>(
    'operation',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _actionMeta = const VerificationMeta('action');
  @override
  late final GeneratedColumn<String> action = GeneratedColumn<String>(
    'action',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _exceptionNotesMeta = const VerificationMeta(
    'exceptionNotes',
  );
  @override
  late final GeneratedColumn<String> exceptionNotes = GeneratedColumn<String>(
    'exception_notes',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _activeStrengtheningLevelMeta =
      const VerificationMeta('activeStrengtheningLevel');
  @override
  late final GeneratedColumn<int> activeStrengtheningLevel =
      GeneratedColumn<int>(
        'active_strengthening_level',
        aliasedName,
        true,
        type: DriftSqlType.int,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _strengtheningLevelsJsonMeta =
      const VerificationMeta('strengtheningLevelsJson');
  @override
  late final GeneratedColumn<String> strengtheningLevelsJson =
      GeneratedColumn<String>(
        'strengthening_levels_json',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
        defaultValue: const Constant('[]'),
      );
  static const VerificationMeta _changedFieldsJsonMeta = const VerificationMeta(
    'changedFieldsJson',
  );
  @override
  late final GeneratedColumn<String> changedFieldsJson =
      GeneratedColumn<String>(
        'changed_fields_json',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
        defaultValue: const Constant('[]'),
      );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    userId,
    cardId,
    editedAt,
    source,
    operation,
    name,
    action,
    exceptionNotes,
    activeStrengtheningLevel,
    strengtheningLevelsJson,
    changedFieldsJson,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'local_national_focus_card_edits';
  @override
  VerificationContext validateIntegrity(
    Insertable<LocalNationalFocusCardEdit> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('user_id')) {
      context.handle(
        _userIdMeta,
        userId.isAcceptableOrUnknown(data['user_id']!, _userIdMeta),
      );
    } else if (isInserting) {
      context.missing(_userIdMeta);
    }
    if (data.containsKey('card_id')) {
      context.handle(
        _cardIdMeta,
        cardId.isAcceptableOrUnknown(data['card_id']!, _cardIdMeta),
      );
    } else if (isInserting) {
      context.missing(_cardIdMeta);
    }
    if (data.containsKey('edited_at')) {
      context.handle(
        _editedAtMeta,
        editedAt.isAcceptableOrUnknown(data['edited_at']!, _editedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_editedAtMeta);
    }
    if (data.containsKey('source')) {
      context.handle(
        _sourceMeta,
        source.isAcceptableOrUnknown(data['source']!, _sourceMeta),
      );
    } else if (isInserting) {
      context.missing(_sourceMeta);
    }
    if (data.containsKey('operation')) {
      context.handle(
        _operationMeta,
        operation.isAcceptableOrUnknown(data['operation']!, _operationMeta),
      );
    } else if (isInserting) {
      context.missing(_operationMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('action')) {
      context.handle(
        _actionMeta,
        action.isAcceptableOrUnknown(data['action']!, _actionMeta),
      );
    } else if (isInserting) {
      context.missing(_actionMeta);
    }
    if (data.containsKey('exception_notes')) {
      context.handle(
        _exceptionNotesMeta,
        exceptionNotes.isAcceptableOrUnknown(
          data['exception_notes']!,
          _exceptionNotesMeta,
        ),
      );
    }
    if (data.containsKey('active_strengthening_level')) {
      context.handle(
        _activeStrengtheningLevelMeta,
        activeStrengtheningLevel.isAcceptableOrUnknown(
          data['active_strengthening_level']!,
          _activeStrengtheningLevelMeta,
        ),
      );
    }
    if (data.containsKey('strengthening_levels_json')) {
      context.handle(
        _strengtheningLevelsJsonMeta,
        strengtheningLevelsJson.isAcceptableOrUnknown(
          data['strengthening_levels_json']!,
          _strengtheningLevelsJsonMeta,
        ),
      );
    }
    if (data.containsKey('changed_fields_json')) {
      context.handle(
        _changedFieldsJsonMeta,
        changedFieldsJson.isAcceptableOrUnknown(
          data['changed_fields_json']!,
          _changedFieldsJsonMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  LocalNationalFocusCardEdit map(
    Map<String, dynamic> data, {
    String? tablePrefix,
  }) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return LocalNationalFocusCardEdit(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      userId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}user_id'],
      )!,
      cardId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}card_id'],
      )!,
      editedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}edited_at'],
      )!,
      source: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}source'],
      )!,
      operation: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}operation'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      action: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}action'],
      )!,
      exceptionNotes: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}exception_notes'],
      ),
      activeStrengtheningLevel: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}active_strengthening_level'],
      ),
      strengtheningLevelsJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}strengthening_levels_json'],
      )!,
      changedFieldsJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}changed_fields_json'],
      )!,
    );
  }

  @override
  $LocalNationalFocusCardEditsTable createAlias(String alias) {
    return $LocalNationalFocusCardEditsTable(attachedDatabase, alias);
  }
}

class LocalNationalFocusCardEdit extends DataClass
    implements Insertable<LocalNationalFocusCardEdit> {
  final String id;
  final String userId;
  final String cardId;
  final DateTime editedAt;

  /// 写入来源：`app`（本机界面）或 `mcp`（MCP 工具调用）。
  final String source;

  /// 触发这次写入的操作名，如 `create_card` / `mcp_update_card`。
  final String operation;
  final String name;
  final String action;
  final String? exceptionNotes;
  final int? activeStrengtheningLevel;

  /// 写入当时的强化等级内容与本次改动的字段集合，均为 JSON 数组文本。
  final String strengtheningLevelsJson;
  final String changedFieldsJson;
  const LocalNationalFocusCardEdit({
    required this.id,
    required this.userId,
    required this.cardId,
    required this.editedAt,
    required this.source,
    required this.operation,
    required this.name,
    required this.action,
    this.exceptionNotes,
    this.activeStrengtheningLevel,
    required this.strengtheningLevelsJson,
    required this.changedFieldsJson,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['user_id'] = Variable<String>(userId);
    map['card_id'] = Variable<String>(cardId);
    map['edited_at'] = Variable<DateTime>(editedAt);
    map['source'] = Variable<String>(source);
    map['operation'] = Variable<String>(operation);
    map['name'] = Variable<String>(name);
    map['action'] = Variable<String>(action);
    if (!nullToAbsent || exceptionNotes != null) {
      map['exception_notes'] = Variable<String>(exceptionNotes);
    }
    if (!nullToAbsent || activeStrengtheningLevel != null) {
      map['active_strengthening_level'] = Variable<int>(
        activeStrengtheningLevel,
      );
    }
    map['strengthening_levels_json'] = Variable<String>(
      strengtheningLevelsJson,
    );
    map['changed_fields_json'] = Variable<String>(changedFieldsJson);
    return map;
  }

  LocalNationalFocusCardEditsCompanion toCompanion(bool nullToAbsent) {
    return LocalNationalFocusCardEditsCompanion(
      id: Value(id),
      userId: Value(userId),
      cardId: Value(cardId),
      editedAt: Value(editedAt),
      source: Value(source),
      operation: Value(operation),
      name: Value(name),
      action: Value(action),
      exceptionNotes: exceptionNotes == null && nullToAbsent
          ? const Value.absent()
          : Value(exceptionNotes),
      activeStrengtheningLevel: activeStrengtheningLevel == null && nullToAbsent
          ? const Value.absent()
          : Value(activeStrengtheningLevel),
      strengtheningLevelsJson: Value(strengtheningLevelsJson),
      changedFieldsJson: Value(changedFieldsJson),
    );
  }

  factory LocalNationalFocusCardEdit.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return LocalNationalFocusCardEdit(
      id: serializer.fromJson<String>(json['id']),
      userId: serializer.fromJson<String>(json['userId']),
      cardId: serializer.fromJson<String>(json['cardId']),
      editedAt: serializer.fromJson<DateTime>(json['editedAt']),
      source: serializer.fromJson<String>(json['source']),
      operation: serializer.fromJson<String>(json['operation']),
      name: serializer.fromJson<String>(json['name']),
      action: serializer.fromJson<String>(json['action']),
      exceptionNotes: serializer.fromJson<String?>(json['exceptionNotes']),
      activeStrengtheningLevel: serializer.fromJson<int?>(
        json['activeStrengtheningLevel'],
      ),
      strengtheningLevelsJson: serializer.fromJson<String>(
        json['strengtheningLevelsJson'],
      ),
      changedFieldsJson: serializer.fromJson<String>(json['changedFieldsJson']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'userId': serializer.toJson<String>(userId),
      'cardId': serializer.toJson<String>(cardId),
      'editedAt': serializer.toJson<DateTime>(editedAt),
      'source': serializer.toJson<String>(source),
      'operation': serializer.toJson<String>(operation),
      'name': serializer.toJson<String>(name),
      'action': serializer.toJson<String>(action),
      'exceptionNotes': serializer.toJson<String?>(exceptionNotes),
      'activeStrengtheningLevel': serializer.toJson<int?>(
        activeStrengtheningLevel,
      ),
      'strengtheningLevelsJson': serializer.toJson<String>(
        strengtheningLevelsJson,
      ),
      'changedFieldsJson': serializer.toJson<String>(changedFieldsJson),
    };
  }

  LocalNationalFocusCardEdit copyWith({
    String? id,
    String? userId,
    String? cardId,
    DateTime? editedAt,
    String? source,
    String? operation,
    String? name,
    String? action,
    Value<String?> exceptionNotes = const Value.absent(),
    Value<int?> activeStrengtheningLevel = const Value.absent(),
    String? strengtheningLevelsJson,
    String? changedFieldsJson,
  }) => LocalNationalFocusCardEdit(
    id: id ?? this.id,
    userId: userId ?? this.userId,
    cardId: cardId ?? this.cardId,
    editedAt: editedAt ?? this.editedAt,
    source: source ?? this.source,
    operation: operation ?? this.operation,
    name: name ?? this.name,
    action: action ?? this.action,
    exceptionNotes: exceptionNotes.present
        ? exceptionNotes.value
        : this.exceptionNotes,
    activeStrengtheningLevel: activeStrengtheningLevel.present
        ? activeStrengtheningLevel.value
        : this.activeStrengtheningLevel,
    strengtheningLevelsJson:
        strengtheningLevelsJson ?? this.strengtheningLevelsJson,
    changedFieldsJson: changedFieldsJson ?? this.changedFieldsJson,
  );
  LocalNationalFocusCardEdit copyWithCompanion(
    LocalNationalFocusCardEditsCompanion data,
  ) {
    return LocalNationalFocusCardEdit(
      id: data.id.present ? data.id.value : this.id,
      userId: data.userId.present ? data.userId.value : this.userId,
      cardId: data.cardId.present ? data.cardId.value : this.cardId,
      editedAt: data.editedAt.present ? data.editedAt.value : this.editedAt,
      source: data.source.present ? data.source.value : this.source,
      operation: data.operation.present ? data.operation.value : this.operation,
      name: data.name.present ? data.name.value : this.name,
      action: data.action.present ? data.action.value : this.action,
      exceptionNotes: data.exceptionNotes.present
          ? data.exceptionNotes.value
          : this.exceptionNotes,
      activeStrengtheningLevel: data.activeStrengtheningLevel.present
          ? data.activeStrengtheningLevel.value
          : this.activeStrengtheningLevel,
      strengtheningLevelsJson: data.strengtheningLevelsJson.present
          ? data.strengtheningLevelsJson.value
          : this.strengtheningLevelsJson,
      changedFieldsJson: data.changedFieldsJson.present
          ? data.changedFieldsJson.value
          : this.changedFieldsJson,
    );
  }

  @override
  String toString() {
    return (StringBuffer('LocalNationalFocusCardEdit(')
          ..write('id: $id, ')
          ..write('userId: $userId, ')
          ..write('cardId: $cardId, ')
          ..write('editedAt: $editedAt, ')
          ..write('source: $source, ')
          ..write('operation: $operation, ')
          ..write('name: $name, ')
          ..write('action: $action, ')
          ..write('exceptionNotes: $exceptionNotes, ')
          ..write('activeStrengtheningLevel: $activeStrengtheningLevel, ')
          ..write('strengtheningLevelsJson: $strengtheningLevelsJson, ')
          ..write('changedFieldsJson: $changedFieldsJson')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    userId,
    cardId,
    editedAt,
    source,
    operation,
    name,
    action,
    exceptionNotes,
    activeStrengtheningLevel,
    strengtheningLevelsJson,
    changedFieldsJson,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is LocalNationalFocusCardEdit &&
          other.id == this.id &&
          other.userId == this.userId &&
          other.cardId == this.cardId &&
          other.editedAt == this.editedAt &&
          other.source == this.source &&
          other.operation == this.operation &&
          other.name == this.name &&
          other.action == this.action &&
          other.exceptionNotes == this.exceptionNotes &&
          other.activeStrengtheningLevel == this.activeStrengtheningLevel &&
          other.strengtheningLevelsJson == this.strengtheningLevelsJson &&
          other.changedFieldsJson == this.changedFieldsJson);
}

class LocalNationalFocusCardEditsCompanion
    extends UpdateCompanion<LocalNationalFocusCardEdit> {
  final Value<String> id;
  final Value<String> userId;
  final Value<String> cardId;
  final Value<DateTime> editedAt;
  final Value<String> source;
  final Value<String> operation;
  final Value<String> name;
  final Value<String> action;
  final Value<String?> exceptionNotes;
  final Value<int?> activeStrengtheningLevel;
  final Value<String> strengtheningLevelsJson;
  final Value<String> changedFieldsJson;
  final Value<int> rowid;
  const LocalNationalFocusCardEditsCompanion({
    this.id = const Value.absent(),
    this.userId = const Value.absent(),
    this.cardId = const Value.absent(),
    this.editedAt = const Value.absent(),
    this.source = const Value.absent(),
    this.operation = const Value.absent(),
    this.name = const Value.absent(),
    this.action = const Value.absent(),
    this.exceptionNotes = const Value.absent(),
    this.activeStrengtheningLevel = const Value.absent(),
    this.strengtheningLevelsJson = const Value.absent(),
    this.changedFieldsJson = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  LocalNationalFocusCardEditsCompanion.insert({
    required String id,
    required String userId,
    required String cardId,
    required DateTime editedAt,
    required String source,
    required String operation,
    required String name,
    required String action,
    this.exceptionNotes = const Value.absent(),
    this.activeStrengtheningLevel = const Value.absent(),
    this.strengtheningLevelsJson = const Value.absent(),
    this.changedFieldsJson = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       userId = Value(userId),
       cardId = Value(cardId),
       editedAt = Value(editedAt),
       source = Value(source),
       operation = Value(operation),
       name = Value(name),
       action = Value(action);
  static Insertable<LocalNationalFocusCardEdit> custom({
    Expression<String>? id,
    Expression<String>? userId,
    Expression<String>? cardId,
    Expression<DateTime>? editedAt,
    Expression<String>? source,
    Expression<String>? operation,
    Expression<String>? name,
    Expression<String>? action,
    Expression<String>? exceptionNotes,
    Expression<int>? activeStrengtheningLevel,
    Expression<String>? strengtheningLevelsJson,
    Expression<String>? changedFieldsJson,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (userId != null) 'user_id': userId,
      if (cardId != null) 'card_id': cardId,
      if (editedAt != null) 'edited_at': editedAt,
      if (source != null) 'source': source,
      if (operation != null) 'operation': operation,
      if (name != null) 'name': name,
      if (action != null) 'action': action,
      if (exceptionNotes != null) 'exception_notes': exceptionNotes,
      if (activeStrengtheningLevel != null)
        'active_strengthening_level': activeStrengtheningLevel,
      if (strengtheningLevelsJson != null)
        'strengthening_levels_json': strengtheningLevelsJson,
      if (changedFieldsJson != null) 'changed_fields_json': changedFieldsJson,
      if (rowid != null) 'rowid': rowid,
    });
  }

  LocalNationalFocusCardEditsCompanion copyWith({
    Value<String>? id,
    Value<String>? userId,
    Value<String>? cardId,
    Value<DateTime>? editedAt,
    Value<String>? source,
    Value<String>? operation,
    Value<String>? name,
    Value<String>? action,
    Value<String?>? exceptionNotes,
    Value<int?>? activeStrengtheningLevel,
    Value<String>? strengtheningLevelsJson,
    Value<String>? changedFieldsJson,
    Value<int>? rowid,
  }) {
    return LocalNationalFocusCardEditsCompanion(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      cardId: cardId ?? this.cardId,
      editedAt: editedAt ?? this.editedAt,
      source: source ?? this.source,
      operation: operation ?? this.operation,
      name: name ?? this.name,
      action: action ?? this.action,
      exceptionNotes: exceptionNotes ?? this.exceptionNotes,
      activeStrengtheningLevel:
          activeStrengtheningLevel ?? this.activeStrengtheningLevel,
      strengtheningLevelsJson:
          strengtheningLevelsJson ?? this.strengtheningLevelsJson,
      changedFieldsJson: changedFieldsJson ?? this.changedFieldsJson,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (userId.present) {
      map['user_id'] = Variable<String>(userId.value);
    }
    if (cardId.present) {
      map['card_id'] = Variable<String>(cardId.value);
    }
    if (editedAt.present) {
      map['edited_at'] = Variable<DateTime>(editedAt.value);
    }
    if (source.present) {
      map['source'] = Variable<String>(source.value);
    }
    if (operation.present) {
      map['operation'] = Variable<String>(operation.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (action.present) {
      map['action'] = Variable<String>(action.value);
    }
    if (exceptionNotes.present) {
      map['exception_notes'] = Variable<String>(exceptionNotes.value);
    }
    if (activeStrengtheningLevel.present) {
      map['active_strengthening_level'] = Variable<int>(
        activeStrengtheningLevel.value,
      );
    }
    if (strengtheningLevelsJson.present) {
      map['strengthening_levels_json'] = Variable<String>(
        strengtheningLevelsJson.value,
      );
    }
    if (changedFieldsJson.present) {
      map['changed_fields_json'] = Variable<String>(changedFieldsJson.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('LocalNationalFocusCardEditsCompanion(')
          ..write('id: $id, ')
          ..write('userId: $userId, ')
          ..write('cardId: $cardId, ')
          ..write('editedAt: $editedAt, ')
          ..write('source: $source, ')
          ..write('operation: $operation, ')
          ..write('name: $name, ')
          ..write('action: $action, ')
          ..write('exceptionNotes: $exceptionNotes, ')
          ..write('activeStrengtheningLevel: $activeStrengtheningLevel, ')
          ..write('strengtheningLevelsJson: $strengtheningLevelsJson, ')
          ..write('changedFieldsJson: $changedFieldsJson, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $TaskSyncEntriesTable extends TaskSyncEntries
    with TableInfo<$TaskSyncEntriesTable, TaskSyncEntry> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $TaskSyncEntriesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _userIdMeta = const VerificationMeta('userId');
  @override
  late final GeneratedColumn<String> userId = GeneratedColumn<String>(
    'user_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _entityTypeMeta = const VerificationMeta(
    'entityType',
  );
  @override
  late final GeneratedColumn<String> entityType = GeneratedColumn<String>(
    'entity_type',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _entityIdMeta = const VerificationMeta(
    'entityId',
  );
  @override
  late final GeneratedColumn<String> entityId = GeneratedColumn<String>(
    'entity_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    userId,
    entityType,
    entityId,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'task_sync_entries';
  @override
  VerificationContext validateIntegrity(
    Insertable<TaskSyncEntry> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('user_id')) {
      context.handle(
        _userIdMeta,
        userId.isAcceptableOrUnknown(data['user_id']!, _userIdMeta),
      );
    } else if (isInserting) {
      context.missing(_userIdMeta);
    }
    if (data.containsKey('entity_type')) {
      context.handle(
        _entityTypeMeta,
        entityType.isAcceptableOrUnknown(data['entity_type']!, _entityTypeMeta),
      );
    } else if (isInserting) {
      context.missing(_entityTypeMeta);
    }
    if (data.containsKey('entity_id')) {
      context.handle(
        _entityIdMeta,
        entityId.isAcceptableOrUnknown(data['entity_id']!, _entityIdMeta),
      );
    } else if (isInserting) {
      context.missing(_entityIdMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {userId, entityType, entityId};
  @override
  TaskSyncEntry map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return TaskSyncEntry(
      userId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}user_id'],
      )!,
      entityType: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}entity_type'],
      )!,
      entityId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}entity_id'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $TaskSyncEntriesTable createAlias(String alias) {
    return $TaskSyncEntriesTable(attachedDatabase, alias);
  }
}

class TaskSyncEntry extends DataClass implements Insertable<TaskSyncEntry> {
  final String userId;
  final String entityType;
  final String entityId;
  final DateTime updatedAt;
  const TaskSyncEntry({
    required this.userId,
    required this.entityType,
    required this.entityId,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['user_id'] = Variable<String>(userId);
    map['entity_type'] = Variable<String>(entityType);
    map['entity_id'] = Variable<String>(entityId);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    return map;
  }

  TaskSyncEntriesCompanion toCompanion(bool nullToAbsent) {
    return TaskSyncEntriesCompanion(
      userId: Value(userId),
      entityType: Value(entityType),
      entityId: Value(entityId),
      updatedAt: Value(updatedAt),
    );
  }

  factory TaskSyncEntry.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return TaskSyncEntry(
      userId: serializer.fromJson<String>(json['userId']),
      entityType: serializer.fromJson<String>(json['entityType']),
      entityId: serializer.fromJson<String>(json['entityId']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'userId': serializer.toJson<String>(userId),
      'entityType': serializer.toJson<String>(entityType),
      'entityId': serializer.toJson<String>(entityId),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
    };
  }

  TaskSyncEntry copyWith({
    String? userId,
    String? entityType,
    String? entityId,
    DateTime? updatedAt,
  }) => TaskSyncEntry(
    userId: userId ?? this.userId,
    entityType: entityType ?? this.entityType,
    entityId: entityId ?? this.entityId,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  TaskSyncEntry copyWithCompanion(TaskSyncEntriesCompanion data) {
    return TaskSyncEntry(
      userId: data.userId.present ? data.userId.value : this.userId,
      entityType: data.entityType.present
          ? data.entityType.value
          : this.entityType,
      entityId: data.entityId.present ? data.entityId.value : this.entityId,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('TaskSyncEntry(')
          ..write('userId: $userId, ')
          ..write('entityType: $entityType, ')
          ..write('entityId: $entityId, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(userId, entityType, entityId, updatedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is TaskSyncEntry &&
          other.userId == this.userId &&
          other.entityType == this.entityType &&
          other.entityId == this.entityId &&
          other.updatedAt == this.updatedAt);
}

class TaskSyncEntriesCompanion extends UpdateCompanion<TaskSyncEntry> {
  final Value<String> userId;
  final Value<String> entityType;
  final Value<String> entityId;
  final Value<DateTime> updatedAt;
  final Value<int> rowid;
  const TaskSyncEntriesCompanion({
    this.userId = const Value.absent(),
    this.entityType = const Value.absent(),
    this.entityId = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  TaskSyncEntriesCompanion.insert({
    required String userId,
    required String entityType,
    required String entityId,
    required DateTime updatedAt,
    this.rowid = const Value.absent(),
  }) : userId = Value(userId),
       entityType = Value(entityType),
       entityId = Value(entityId),
       updatedAt = Value(updatedAt);
  static Insertable<TaskSyncEntry> custom({
    Expression<String>? userId,
    Expression<String>? entityType,
    Expression<String>? entityId,
    Expression<DateTime>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (userId != null) 'user_id': userId,
      if (entityType != null) 'entity_type': entityType,
      if (entityId != null) 'entity_id': entityId,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  TaskSyncEntriesCompanion copyWith({
    Value<String>? userId,
    Value<String>? entityType,
    Value<String>? entityId,
    Value<DateTime>? updatedAt,
    Value<int>? rowid,
  }) {
    return TaskSyncEntriesCompanion(
      userId: userId ?? this.userId,
      entityType: entityType ?? this.entityType,
      entityId: entityId ?? this.entityId,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (userId.present) {
      map['user_id'] = Variable<String>(userId.value);
    }
    if (entityType.present) {
      map['entity_type'] = Variable<String>(entityType.value);
    }
    if (entityId.present) {
      map['entity_id'] = Variable<String>(entityId.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('TaskSyncEntriesCompanion(')
          ..write('userId: $userId, ')
          ..write('entityType: $entityType, ')
          ..write('entityId: $entityId, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $FocusSessionsTable extends FocusSessions
    with TableInfo<$FocusSessionsTable, FocusSession> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $FocusSessionsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _userIdMeta = const VerificationMeta('userId');
  @override
  late final GeneratedColumn<String> userId = GeneratedColumn<String>(
    'user_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _appointmentIdMeta = const VerificationMeta(
    'appointmentId',
  );
  @override
  late final GeneratedColumn<String> appointmentId = GeneratedColumn<String>(
    'appointment_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _taskIdMeta = const VerificationMeta('taskId');
  @override
  late final GeneratedColumn<String> taskId = GeneratedColumn<String>(
    'task_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _modeMeta = const VerificationMeta('mode');
  @override
  late final GeneratedColumn<String> mode = GeneratedColumn<String>(
    'mode',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _durationSecondsMeta = const VerificationMeta(
    'durationSeconds',
  );
  @override
  late final GeneratedColumn<int> durationSeconds = GeneratedColumn<int>(
    'duration_seconds',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _startedAtMeta = const VerificationMeta(
    'startedAt',
  );
  @override
  late final GeneratedColumn<DateTime> startedAt = GeneratedColumn<DateTime>(
    'started_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _endsAtMeta = const VerificationMeta('endsAt');
  @override
  late final GeneratedColumn<DateTime> endsAt = GeneratedColumn<DateTime>(
    'ends_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _statusMeta = const VerificationMeta('status');
  @override
  late final GeneratedColumn<String> status = GeneratedColumn<String>(
    'status',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _completedAtMeta = const VerificationMeta(
    'completedAt',
  );
  @override
  late final GeneratedColumn<DateTime> completedAt = GeneratedColumn<DateTime>(
    'completed_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _effectiveSecondsMeta = const VerificationMeta(
    'effectiveSeconds',
  );
  @override
  late final GeneratedColumn<int> effectiveSeconds = GeneratedColumn<int>(
    'effective_seconds',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _completionTypeMeta = const VerificationMeta(
    'completionType',
  );
  @override
  late final GeneratedColumn<String> completionType = GeneratedColumn<String>(
    'completion_type',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('countdown'),
  );
  static const VerificationMeta _completionRuleTextMeta =
      const VerificationMeta('completionRuleText');
  @override
  late final GeneratedColumn<String> completionRuleText =
      GeneratedColumn<String>(
        'completion_rule_text',
        aliasedName,
        true,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _pausedAtMeta = const VerificationMeta(
    'pausedAt',
  );
  @override
  late final GeneratedColumn<DateTime> pausedAt = GeneratedColumn<DateTime>(
    'paused_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _pausedSecondsMeta = const VerificationMeta(
    'pausedSeconds',
  );
  @override
  late final GeneratedColumn<int> pausedSeconds = GeneratedColumn<int>(
    'paused_seconds',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _pauseRuleTextMeta = const VerificationMeta(
    'pauseRuleText',
  );
  @override
  late final GeneratedColumn<String> pauseRuleText = GeneratedColumn<String>(
    'pause_rule_text',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _failureReasonMeta = const VerificationMeta(
    'failureReason',
  );
  @override
  late final GeneratedColumn<String> failureReason = GeneratedColumn<String>(
    'failure_reason',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _effectiveIntervalsMeta =
      const VerificationMeta('effectiveIntervals');
  @override
  late final GeneratedColumn<String> effectiveIntervals =
      GeneratedColumn<String>(
        'effective_intervals',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
        defaultValue: const Constant('[]'),
      );
  static const VerificationMeta _reviewDispositionMeta = const VerificationMeta(
    'reviewDisposition',
  );
  @override
  late final GeneratedColumn<String> reviewDisposition =
      GeneratedColumn<String>(
        'review_disposition',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
        defaultValue: const Constant('accepted'),
      );
  static const VerificationMeta _reviewDispositionUpdatedAtMeta =
      const VerificationMeta('reviewDispositionUpdatedAt');
  @override
  late final GeneratedColumn<DateTime> reviewDispositionUpdatedAt =
      GeneratedColumn<DateTime>(
        'review_disposition_updated_at',
        aliasedName,
        true,
        type: DriftSqlType.dateTime,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _configurationBasisSourceIdMeta =
      const VerificationMeta('configurationBasisSourceId');
  @override
  late final GeneratedColumn<String> configurationBasisSourceId =
      GeneratedColumn<String>(
        'configuration_basis_source_id',
        aliasedName,
        true,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _outcomeBasisSourceIdMeta =
      const VerificationMeta('outcomeBasisSourceId');
  @override
  late final GeneratedColumn<String> outcomeBasisSourceId =
      GeneratedColumn<String>(
        'outcome_basis_source_id',
        aliasedName,
        true,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
      );
  @override
  List<GeneratedColumn> get $columns => [
    userId,
    id,
    appointmentId,
    taskId,
    mode,
    durationSeconds,
    startedAt,
    endsAt,
    status,
    completedAt,
    effectiveSeconds,
    completionType,
    completionRuleText,
    pausedAt,
    pausedSeconds,
    pauseRuleText,
    failureReason,
    effectiveIntervals,
    reviewDisposition,
    reviewDispositionUpdatedAt,
    configurationBasisSourceId,
    outcomeBasisSourceId,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'focus_sessions';
  @override
  VerificationContext validateIntegrity(
    Insertable<FocusSession> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('user_id')) {
      context.handle(
        _userIdMeta,
        userId.isAcceptableOrUnknown(data['user_id']!, _userIdMeta),
      );
    } else if (isInserting) {
      context.missing(_userIdMeta);
    }
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('appointment_id')) {
      context.handle(
        _appointmentIdMeta,
        appointmentId.isAcceptableOrUnknown(
          data['appointment_id']!,
          _appointmentIdMeta,
        ),
      );
    }
    if (data.containsKey('task_id')) {
      context.handle(
        _taskIdMeta,
        taskId.isAcceptableOrUnknown(data['task_id']!, _taskIdMeta),
      );
    } else if (isInserting) {
      context.missing(_taskIdMeta);
    }
    if (data.containsKey('mode')) {
      context.handle(
        _modeMeta,
        mode.isAcceptableOrUnknown(data['mode']!, _modeMeta),
      );
    } else if (isInserting) {
      context.missing(_modeMeta);
    }
    if (data.containsKey('duration_seconds')) {
      context.handle(
        _durationSecondsMeta,
        durationSeconds.isAcceptableOrUnknown(
          data['duration_seconds']!,
          _durationSecondsMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_durationSecondsMeta);
    }
    if (data.containsKey('started_at')) {
      context.handle(
        _startedAtMeta,
        startedAt.isAcceptableOrUnknown(data['started_at']!, _startedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_startedAtMeta);
    }
    if (data.containsKey('ends_at')) {
      context.handle(
        _endsAtMeta,
        endsAt.isAcceptableOrUnknown(data['ends_at']!, _endsAtMeta),
      );
    } else if (isInserting) {
      context.missing(_endsAtMeta);
    }
    if (data.containsKey('status')) {
      context.handle(
        _statusMeta,
        status.isAcceptableOrUnknown(data['status']!, _statusMeta),
      );
    } else if (isInserting) {
      context.missing(_statusMeta);
    }
    if (data.containsKey('completed_at')) {
      context.handle(
        _completedAtMeta,
        completedAt.isAcceptableOrUnknown(
          data['completed_at']!,
          _completedAtMeta,
        ),
      );
    }
    if (data.containsKey('effective_seconds')) {
      context.handle(
        _effectiveSecondsMeta,
        effectiveSeconds.isAcceptableOrUnknown(
          data['effective_seconds']!,
          _effectiveSecondsMeta,
        ),
      );
    }
    if (data.containsKey('completion_type')) {
      context.handle(
        _completionTypeMeta,
        completionType.isAcceptableOrUnknown(
          data['completion_type']!,
          _completionTypeMeta,
        ),
      );
    }
    if (data.containsKey('completion_rule_text')) {
      context.handle(
        _completionRuleTextMeta,
        completionRuleText.isAcceptableOrUnknown(
          data['completion_rule_text']!,
          _completionRuleTextMeta,
        ),
      );
    }
    if (data.containsKey('paused_at')) {
      context.handle(
        _pausedAtMeta,
        pausedAt.isAcceptableOrUnknown(data['paused_at']!, _pausedAtMeta),
      );
    }
    if (data.containsKey('paused_seconds')) {
      context.handle(
        _pausedSecondsMeta,
        pausedSeconds.isAcceptableOrUnknown(
          data['paused_seconds']!,
          _pausedSecondsMeta,
        ),
      );
    }
    if (data.containsKey('pause_rule_text')) {
      context.handle(
        _pauseRuleTextMeta,
        pauseRuleText.isAcceptableOrUnknown(
          data['pause_rule_text']!,
          _pauseRuleTextMeta,
        ),
      );
    }
    if (data.containsKey('failure_reason')) {
      context.handle(
        _failureReasonMeta,
        failureReason.isAcceptableOrUnknown(
          data['failure_reason']!,
          _failureReasonMeta,
        ),
      );
    }
    if (data.containsKey('effective_intervals')) {
      context.handle(
        _effectiveIntervalsMeta,
        effectiveIntervals.isAcceptableOrUnknown(
          data['effective_intervals']!,
          _effectiveIntervalsMeta,
        ),
      );
    }
    if (data.containsKey('review_disposition')) {
      context.handle(
        _reviewDispositionMeta,
        reviewDisposition.isAcceptableOrUnknown(
          data['review_disposition']!,
          _reviewDispositionMeta,
        ),
      );
    }
    if (data.containsKey('review_disposition_updated_at')) {
      context.handle(
        _reviewDispositionUpdatedAtMeta,
        reviewDispositionUpdatedAt.isAcceptableOrUnknown(
          data['review_disposition_updated_at']!,
          _reviewDispositionUpdatedAtMeta,
        ),
      );
    }
    if (data.containsKey('configuration_basis_source_id')) {
      context.handle(
        _configurationBasisSourceIdMeta,
        configurationBasisSourceId.isAcceptableOrUnknown(
          data['configuration_basis_source_id']!,
          _configurationBasisSourceIdMeta,
        ),
      );
    }
    if (data.containsKey('outcome_basis_source_id')) {
      context.handle(
        _outcomeBasisSourceIdMeta,
        outcomeBasisSourceId.isAcceptableOrUnknown(
          data['outcome_basis_source_id']!,
          _outcomeBasisSourceIdMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {userId, id};
  @override
  FocusSession map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return FocusSession(
      userId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}user_id'],
      )!,
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      appointmentId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}appointment_id'],
      ),
      taskId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}task_id'],
      )!,
      mode: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}mode'],
      )!,
      durationSeconds: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}duration_seconds'],
      )!,
      startedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}started_at'],
      )!,
      endsAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}ends_at'],
      )!,
      status: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}status'],
      )!,
      completedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}completed_at'],
      ),
      effectiveSeconds: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}effective_seconds'],
      )!,
      completionType: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}completion_type'],
      )!,
      completionRuleText: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}completion_rule_text'],
      ),
      pausedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}paused_at'],
      ),
      pausedSeconds: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}paused_seconds'],
      )!,
      pauseRuleText: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}pause_rule_text'],
      ),
      failureReason: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}failure_reason'],
      ),
      effectiveIntervals: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}effective_intervals'],
      )!,
      reviewDisposition: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}review_disposition'],
      )!,
      reviewDispositionUpdatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}review_disposition_updated_at'],
      ),
      configurationBasisSourceId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}configuration_basis_source_id'],
      ),
      outcomeBasisSourceId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}outcome_basis_source_id'],
      ),
    );
  }

  @override
  $FocusSessionsTable createAlias(String alias) {
    return $FocusSessionsTable(attachedDatabase, alias);
  }
}

class FocusSession extends DataClass implements Insertable<FocusSession> {
  final String userId;
  final String id;
  final String? appointmentId;
  final String taskId;
  final String mode;
  final int durationSeconds;
  final DateTime startedAt;
  final DateTime endsAt;
  final String status;
  final DateTime? completedAt;
  final int effectiveSeconds;
  final String completionType;
  final String? completionRuleText;
  final DateTime? pausedAt;
  final int pausedSeconds;
  final String? pauseRuleText;
  final String? failureReason;
  final String effectiveIntervals;
  final String reviewDisposition;
  final DateTime? reviewDispositionUpdatedAt;
  final String? configurationBasisSourceId;
  final String? outcomeBasisSourceId;
  const FocusSession({
    required this.userId,
    required this.id,
    this.appointmentId,
    required this.taskId,
    required this.mode,
    required this.durationSeconds,
    required this.startedAt,
    required this.endsAt,
    required this.status,
    this.completedAt,
    required this.effectiveSeconds,
    required this.completionType,
    this.completionRuleText,
    this.pausedAt,
    required this.pausedSeconds,
    this.pauseRuleText,
    this.failureReason,
    required this.effectiveIntervals,
    required this.reviewDisposition,
    this.reviewDispositionUpdatedAt,
    this.configurationBasisSourceId,
    this.outcomeBasisSourceId,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['user_id'] = Variable<String>(userId);
    map['id'] = Variable<String>(id);
    if (!nullToAbsent || appointmentId != null) {
      map['appointment_id'] = Variable<String>(appointmentId);
    }
    map['task_id'] = Variable<String>(taskId);
    map['mode'] = Variable<String>(mode);
    map['duration_seconds'] = Variable<int>(durationSeconds);
    map['started_at'] = Variable<DateTime>(startedAt);
    map['ends_at'] = Variable<DateTime>(endsAt);
    map['status'] = Variable<String>(status);
    if (!nullToAbsent || completedAt != null) {
      map['completed_at'] = Variable<DateTime>(completedAt);
    }
    map['effective_seconds'] = Variable<int>(effectiveSeconds);
    map['completion_type'] = Variable<String>(completionType);
    if (!nullToAbsent || completionRuleText != null) {
      map['completion_rule_text'] = Variable<String>(completionRuleText);
    }
    if (!nullToAbsent || pausedAt != null) {
      map['paused_at'] = Variable<DateTime>(pausedAt);
    }
    map['paused_seconds'] = Variable<int>(pausedSeconds);
    if (!nullToAbsent || pauseRuleText != null) {
      map['pause_rule_text'] = Variable<String>(pauseRuleText);
    }
    if (!nullToAbsent || failureReason != null) {
      map['failure_reason'] = Variable<String>(failureReason);
    }
    map['effective_intervals'] = Variable<String>(effectiveIntervals);
    map['review_disposition'] = Variable<String>(reviewDisposition);
    if (!nullToAbsent || reviewDispositionUpdatedAt != null) {
      map['review_disposition_updated_at'] = Variable<DateTime>(
        reviewDispositionUpdatedAt,
      );
    }
    if (!nullToAbsent || configurationBasisSourceId != null) {
      map['configuration_basis_source_id'] = Variable<String>(
        configurationBasisSourceId,
      );
    }
    if (!nullToAbsent || outcomeBasisSourceId != null) {
      map['outcome_basis_source_id'] = Variable<String>(outcomeBasisSourceId);
    }
    return map;
  }

  FocusSessionsCompanion toCompanion(bool nullToAbsent) {
    return FocusSessionsCompanion(
      userId: Value(userId),
      id: Value(id),
      appointmentId: appointmentId == null && nullToAbsent
          ? const Value.absent()
          : Value(appointmentId),
      taskId: Value(taskId),
      mode: Value(mode),
      durationSeconds: Value(durationSeconds),
      startedAt: Value(startedAt),
      endsAt: Value(endsAt),
      status: Value(status),
      completedAt: completedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(completedAt),
      effectiveSeconds: Value(effectiveSeconds),
      completionType: Value(completionType),
      completionRuleText: completionRuleText == null && nullToAbsent
          ? const Value.absent()
          : Value(completionRuleText),
      pausedAt: pausedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(pausedAt),
      pausedSeconds: Value(pausedSeconds),
      pauseRuleText: pauseRuleText == null && nullToAbsent
          ? const Value.absent()
          : Value(pauseRuleText),
      failureReason: failureReason == null && nullToAbsent
          ? const Value.absent()
          : Value(failureReason),
      effectiveIntervals: Value(effectiveIntervals),
      reviewDisposition: Value(reviewDisposition),
      reviewDispositionUpdatedAt:
          reviewDispositionUpdatedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(reviewDispositionUpdatedAt),
      configurationBasisSourceId:
          configurationBasisSourceId == null && nullToAbsent
          ? const Value.absent()
          : Value(configurationBasisSourceId),
      outcomeBasisSourceId: outcomeBasisSourceId == null && nullToAbsent
          ? const Value.absent()
          : Value(outcomeBasisSourceId),
    );
  }

  factory FocusSession.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return FocusSession(
      userId: serializer.fromJson<String>(json['userId']),
      id: serializer.fromJson<String>(json['id']),
      appointmentId: serializer.fromJson<String?>(json['appointmentId']),
      taskId: serializer.fromJson<String>(json['taskId']),
      mode: serializer.fromJson<String>(json['mode']),
      durationSeconds: serializer.fromJson<int>(json['durationSeconds']),
      startedAt: serializer.fromJson<DateTime>(json['startedAt']),
      endsAt: serializer.fromJson<DateTime>(json['endsAt']),
      status: serializer.fromJson<String>(json['status']),
      completedAt: serializer.fromJson<DateTime?>(json['completedAt']),
      effectiveSeconds: serializer.fromJson<int>(json['effectiveSeconds']),
      completionType: serializer.fromJson<String>(json['completionType']),
      completionRuleText: serializer.fromJson<String?>(
        json['completionRuleText'],
      ),
      pausedAt: serializer.fromJson<DateTime?>(json['pausedAt']),
      pausedSeconds: serializer.fromJson<int>(json['pausedSeconds']),
      pauseRuleText: serializer.fromJson<String?>(json['pauseRuleText']),
      failureReason: serializer.fromJson<String?>(json['failureReason']),
      effectiveIntervals: serializer.fromJson<String>(
        json['effectiveIntervals'],
      ),
      reviewDisposition: serializer.fromJson<String>(json['reviewDisposition']),
      reviewDispositionUpdatedAt: serializer.fromJson<DateTime?>(
        json['reviewDispositionUpdatedAt'],
      ),
      configurationBasisSourceId: serializer.fromJson<String?>(
        json['configurationBasisSourceId'],
      ),
      outcomeBasisSourceId: serializer.fromJson<String?>(
        json['outcomeBasisSourceId'],
      ),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'userId': serializer.toJson<String>(userId),
      'id': serializer.toJson<String>(id),
      'appointmentId': serializer.toJson<String?>(appointmentId),
      'taskId': serializer.toJson<String>(taskId),
      'mode': serializer.toJson<String>(mode),
      'durationSeconds': serializer.toJson<int>(durationSeconds),
      'startedAt': serializer.toJson<DateTime>(startedAt),
      'endsAt': serializer.toJson<DateTime>(endsAt),
      'status': serializer.toJson<String>(status),
      'completedAt': serializer.toJson<DateTime?>(completedAt),
      'effectiveSeconds': serializer.toJson<int>(effectiveSeconds),
      'completionType': serializer.toJson<String>(completionType),
      'completionRuleText': serializer.toJson<String?>(completionRuleText),
      'pausedAt': serializer.toJson<DateTime?>(pausedAt),
      'pausedSeconds': serializer.toJson<int>(pausedSeconds),
      'pauseRuleText': serializer.toJson<String?>(pauseRuleText),
      'failureReason': serializer.toJson<String?>(failureReason),
      'effectiveIntervals': serializer.toJson<String>(effectiveIntervals),
      'reviewDisposition': serializer.toJson<String>(reviewDisposition),
      'reviewDispositionUpdatedAt': serializer.toJson<DateTime?>(
        reviewDispositionUpdatedAt,
      ),
      'configurationBasisSourceId': serializer.toJson<String?>(
        configurationBasisSourceId,
      ),
      'outcomeBasisSourceId': serializer.toJson<String?>(outcomeBasisSourceId),
    };
  }

  FocusSession copyWith({
    String? userId,
    String? id,
    Value<String?> appointmentId = const Value.absent(),
    String? taskId,
    String? mode,
    int? durationSeconds,
    DateTime? startedAt,
    DateTime? endsAt,
    String? status,
    Value<DateTime?> completedAt = const Value.absent(),
    int? effectiveSeconds,
    String? completionType,
    Value<String?> completionRuleText = const Value.absent(),
    Value<DateTime?> pausedAt = const Value.absent(),
    int? pausedSeconds,
    Value<String?> pauseRuleText = const Value.absent(),
    Value<String?> failureReason = const Value.absent(),
    String? effectiveIntervals,
    String? reviewDisposition,
    Value<DateTime?> reviewDispositionUpdatedAt = const Value.absent(),
    Value<String?> configurationBasisSourceId = const Value.absent(),
    Value<String?> outcomeBasisSourceId = const Value.absent(),
  }) => FocusSession(
    userId: userId ?? this.userId,
    id: id ?? this.id,
    appointmentId: appointmentId.present
        ? appointmentId.value
        : this.appointmentId,
    taskId: taskId ?? this.taskId,
    mode: mode ?? this.mode,
    durationSeconds: durationSeconds ?? this.durationSeconds,
    startedAt: startedAt ?? this.startedAt,
    endsAt: endsAt ?? this.endsAt,
    status: status ?? this.status,
    completedAt: completedAt.present ? completedAt.value : this.completedAt,
    effectiveSeconds: effectiveSeconds ?? this.effectiveSeconds,
    completionType: completionType ?? this.completionType,
    completionRuleText: completionRuleText.present
        ? completionRuleText.value
        : this.completionRuleText,
    pausedAt: pausedAt.present ? pausedAt.value : this.pausedAt,
    pausedSeconds: pausedSeconds ?? this.pausedSeconds,
    pauseRuleText: pauseRuleText.present
        ? pauseRuleText.value
        : this.pauseRuleText,
    failureReason: failureReason.present
        ? failureReason.value
        : this.failureReason,
    effectiveIntervals: effectiveIntervals ?? this.effectiveIntervals,
    reviewDisposition: reviewDisposition ?? this.reviewDisposition,
    reviewDispositionUpdatedAt: reviewDispositionUpdatedAt.present
        ? reviewDispositionUpdatedAt.value
        : this.reviewDispositionUpdatedAt,
    configurationBasisSourceId: configurationBasisSourceId.present
        ? configurationBasisSourceId.value
        : this.configurationBasisSourceId,
    outcomeBasisSourceId: outcomeBasisSourceId.present
        ? outcomeBasisSourceId.value
        : this.outcomeBasisSourceId,
  );
  FocusSession copyWithCompanion(FocusSessionsCompanion data) {
    return FocusSession(
      userId: data.userId.present ? data.userId.value : this.userId,
      id: data.id.present ? data.id.value : this.id,
      appointmentId: data.appointmentId.present
          ? data.appointmentId.value
          : this.appointmentId,
      taskId: data.taskId.present ? data.taskId.value : this.taskId,
      mode: data.mode.present ? data.mode.value : this.mode,
      durationSeconds: data.durationSeconds.present
          ? data.durationSeconds.value
          : this.durationSeconds,
      startedAt: data.startedAt.present ? data.startedAt.value : this.startedAt,
      endsAt: data.endsAt.present ? data.endsAt.value : this.endsAt,
      status: data.status.present ? data.status.value : this.status,
      completedAt: data.completedAt.present
          ? data.completedAt.value
          : this.completedAt,
      effectiveSeconds: data.effectiveSeconds.present
          ? data.effectiveSeconds.value
          : this.effectiveSeconds,
      completionType: data.completionType.present
          ? data.completionType.value
          : this.completionType,
      completionRuleText: data.completionRuleText.present
          ? data.completionRuleText.value
          : this.completionRuleText,
      pausedAt: data.pausedAt.present ? data.pausedAt.value : this.pausedAt,
      pausedSeconds: data.pausedSeconds.present
          ? data.pausedSeconds.value
          : this.pausedSeconds,
      pauseRuleText: data.pauseRuleText.present
          ? data.pauseRuleText.value
          : this.pauseRuleText,
      failureReason: data.failureReason.present
          ? data.failureReason.value
          : this.failureReason,
      effectiveIntervals: data.effectiveIntervals.present
          ? data.effectiveIntervals.value
          : this.effectiveIntervals,
      reviewDisposition: data.reviewDisposition.present
          ? data.reviewDisposition.value
          : this.reviewDisposition,
      reviewDispositionUpdatedAt: data.reviewDispositionUpdatedAt.present
          ? data.reviewDispositionUpdatedAt.value
          : this.reviewDispositionUpdatedAt,
      configurationBasisSourceId: data.configurationBasisSourceId.present
          ? data.configurationBasisSourceId.value
          : this.configurationBasisSourceId,
      outcomeBasisSourceId: data.outcomeBasisSourceId.present
          ? data.outcomeBasisSourceId.value
          : this.outcomeBasisSourceId,
    );
  }

  @override
  String toString() {
    return (StringBuffer('FocusSession(')
          ..write('userId: $userId, ')
          ..write('id: $id, ')
          ..write('appointmentId: $appointmentId, ')
          ..write('taskId: $taskId, ')
          ..write('mode: $mode, ')
          ..write('durationSeconds: $durationSeconds, ')
          ..write('startedAt: $startedAt, ')
          ..write('endsAt: $endsAt, ')
          ..write('status: $status, ')
          ..write('completedAt: $completedAt, ')
          ..write('effectiveSeconds: $effectiveSeconds, ')
          ..write('completionType: $completionType, ')
          ..write('completionRuleText: $completionRuleText, ')
          ..write('pausedAt: $pausedAt, ')
          ..write('pausedSeconds: $pausedSeconds, ')
          ..write('pauseRuleText: $pauseRuleText, ')
          ..write('failureReason: $failureReason, ')
          ..write('effectiveIntervals: $effectiveIntervals, ')
          ..write('reviewDisposition: $reviewDisposition, ')
          ..write('reviewDispositionUpdatedAt: $reviewDispositionUpdatedAt, ')
          ..write('configurationBasisSourceId: $configurationBasisSourceId, ')
          ..write('outcomeBasisSourceId: $outcomeBasisSourceId')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hashAll([
    userId,
    id,
    appointmentId,
    taskId,
    mode,
    durationSeconds,
    startedAt,
    endsAt,
    status,
    completedAt,
    effectiveSeconds,
    completionType,
    completionRuleText,
    pausedAt,
    pausedSeconds,
    pauseRuleText,
    failureReason,
    effectiveIntervals,
    reviewDisposition,
    reviewDispositionUpdatedAt,
    configurationBasisSourceId,
    outcomeBasisSourceId,
  ]);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is FocusSession &&
          other.userId == this.userId &&
          other.id == this.id &&
          other.appointmentId == this.appointmentId &&
          other.taskId == this.taskId &&
          other.mode == this.mode &&
          other.durationSeconds == this.durationSeconds &&
          other.startedAt == this.startedAt &&
          other.endsAt == this.endsAt &&
          other.status == this.status &&
          other.completedAt == this.completedAt &&
          other.effectiveSeconds == this.effectiveSeconds &&
          other.completionType == this.completionType &&
          other.completionRuleText == this.completionRuleText &&
          other.pausedAt == this.pausedAt &&
          other.pausedSeconds == this.pausedSeconds &&
          other.pauseRuleText == this.pauseRuleText &&
          other.failureReason == this.failureReason &&
          other.effectiveIntervals == this.effectiveIntervals &&
          other.reviewDisposition == this.reviewDisposition &&
          other.reviewDispositionUpdatedAt == this.reviewDispositionUpdatedAt &&
          other.configurationBasisSourceId == this.configurationBasisSourceId &&
          other.outcomeBasisSourceId == this.outcomeBasisSourceId);
}

class FocusSessionsCompanion extends UpdateCompanion<FocusSession> {
  final Value<String> userId;
  final Value<String> id;
  final Value<String?> appointmentId;
  final Value<String> taskId;
  final Value<String> mode;
  final Value<int> durationSeconds;
  final Value<DateTime> startedAt;
  final Value<DateTime> endsAt;
  final Value<String> status;
  final Value<DateTime?> completedAt;
  final Value<int> effectiveSeconds;
  final Value<String> completionType;
  final Value<String?> completionRuleText;
  final Value<DateTime?> pausedAt;
  final Value<int> pausedSeconds;
  final Value<String?> pauseRuleText;
  final Value<String?> failureReason;
  final Value<String> effectiveIntervals;
  final Value<String> reviewDisposition;
  final Value<DateTime?> reviewDispositionUpdatedAt;
  final Value<String?> configurationBasisSourceId;
  final Value<String?> outcomeBasisSourceId;
  final Value<int> rowid;
  const FocusSessionsCompanion({
    this.userId = const Value.absent(),
    this.id = const Value.absent(),
    this.appointmentId = const Value.absent(),
    this.taskId = const Value.absent(),
    this.mode = const Value.absent(),
    this.durationSeconds = const Value.absent(),
    this.startedAt = const Value.absent(),
    this.endsAt = const Value.absent(),
    this.status = const Value.absent(),
    this.completedAt = const Value.absent(),
    this.effectiveSeconds = const Value.absent(),
    this.completionType = const Value.absent(),
    this.completionRuleText = const Value.absent(),
    this.pausedAt = const Value.absent(),
    this.pausedSeconds = const Value.absent(),
    this.pauseRuleText = const Value.absent(),
    this.failureReason = const Value.absent(),
    this.effectiveIntervals = const Value.absent(),
    this.reviewDisposition = const Value.absent(),
    this.reviewDispositionUpdatedAt = const Value.absent(),
    this.configurationBasisSourceId = const Value.absent(),
    this.outcomeBasisSourceId = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  FocusSessionsCompanion.insert({
    required String userId,
    required String id,
    this.appointmentId = const Value.absent(),
    required String taskId,
    required String mode,
    required int durationSeconds,
    required DateTime startedAt,
    required DateTime endsAt,
    required String status,
    this.completedAt = const Value.absent(),
    this.effectiveSeconds = const Value.absent(),
    this.completionType = const Value.absent(),
    this.completionRuleText = const Value.absent(),
    this.pausedAt = const Value.absent(),
    this.pausedSeconds = const Value.absent(),
    this.pauseRuleText = const Value.absent(),
    this.failureReason = const Value.absent(),
    this.effectiveIntervals = const Value.absent(),
    this.reviewDisposition = const Value.absent(),
    this.reviewDispositionUpdatedAt = const Value.absent(),
    this.configurationBasisSourceId = const Value.absent(),
    this.outcomeBasisSourceId = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : userId = Value(userId),
       id = Value(id),
       taskId = Value(taskId),
       mode = Value(mode),
       durationSeconds = Value(durationSeconds),
       startedAt = Value(startedAt),
       endsAt = Value(endsAt),
       status = Value(status);
  static Insertable<FocusSession> custom({
    Expression<String>? userId,
    Expression<String>? id,
    Expression<String>? appointmentId,
    Expression<String>? taskId,
    Expression<String>? mode,
    Expression<int>? durationSeconds,
    Expression<DateTime>? startedAt,
    Expression<DateTime>? endsAt,
    Expression<String>? status,
    Expression<DateTime>? completedAt,
    Expression<int>? effectiveSeconds,
    Expression<String>? completionType,
    Expression<String>? completionRuleText,
    Expression<DateTime>? pausedAt,
    Expression<int>? pausedSeconds,
    Expression<String>? pauseRuleText,
    Expression<String>? failureReason,
    Expression<String>? effectiveIntervals,
    Expression<String>? reviewDisposition,
    Expression<DateTime>? reviewDispositionUpdatedAt,
    Expression<String>? configurationBasisSourceId,
    Expression<String>? outcomeBasisSourceId,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (userId != null) 'user_id': userId,
      if (id != null) 'id': id,
      if (appointmentId != null) 'appointment_id': appointmentId,
      if (taskId != null) 'task_id': taskId,
      if (mode != null) 'mode': mode,
      if (durationSeconds != null) 'duration_seconds': durationSeconds,
      if (startedAt != null) 'started_at': startedAt,
      if (endsAt != null) 'ends_at': endsAt,
      if (status != null) 'status': status,
      if (completedAt != null) 'completed_at': completedAt,
      if (effectiveSeconds != null) 'effective_seconds': effectiveSeconds,
      if (completionType != null) 'completion_type': completionType,
      if (completionRuleText != null)
        'completion_rule_text': completionRuleText,
      if (pausedAt != null) 'paused_at': pausedAt,
      if (pausedSeconds != null) 'paused_seconds': pausedSeconds,
      if (pauseRuleText != null) 'pause_rule_text': pauseRuleText,
      if (failureReason != null) 'failure_reason': failureReason,
      if (effectiveIntervals != null) 'effective_intervals': effectiveIntervals,
      if (reviewDisposition != null) 'review_disposition': reviewDisposition,
      if (reviewDispositionUpdatedAt != null)
        'review_disposition_updated_at': reviewDispositionUpdatedAt,
      if (configurationBasisSourceId != null)
        'configuration_basis_source_id': configurationBasisSourceId,
      if (outcomeBasisSourceId != null)
        'outcome_basis_source_id': outcomeBasisSourceId,
      if (rowid != null) 'rowid': rowid,
    });
  }

  FocusSessionsCompanion copyWith({
    Value<String>? userId,
    Value<String>? id,
    Value<String?>? appointmentId,
    Value<String>? taskId,
    Value<String>? mode,
    Value<int>? durationSeconds,
    Value<DateTime>? startedAt,
    Value<DateTime>? endsAt,
    Value<String>? status,
    Value<DateTime?>? completedAt,
    Value<int>? effectiveSeconds,
    Value<String>? completionType,
    Value<String?>? completionRuleText,
    Value<DateTime?>? pausedAt,
    Value<int>? pausedSeconds,
    Value<String?>? pauseRuleText,
    Value<String?>? failureReason,
    Value<String>? effectiveIntervals,
    Value<String>? reviewDisposition,
    Value<DateTime?>? reviewDispositionUpdatedAt,
    Value<String?>? configurationBasisSourceId,
    Value<String?>? outcomeBasisSourceId,
    Value<int>? rowid,
  }) {
    return FocusSessionsCompanion(
      userId: userId ?? this.userId,
      id: id ?? this.id,
      appointmentId: appointmentId ?? this.appointmentId,
      taskId: taskId ?? this.taskId,
      mode: mode ?? this.mode,
      durationSeconds: durationSeconds ?? this.durationSeconds,
      startedAt: startedAt ?? this.startedAt,
      endsAt: endsAt ?? this.endsAt,
      status: status ?? this.status,
      completedAt: completedAt ?? this.completedAt,
      effectiveSeconds: effectiveSeconds ?? this.effectiveSeconds,
      completionType: completionType ?? this.completionType,
      completionRuleText: completionRuleText ?? this.completionRuleText,
      pausedAt: pausedAt ?? this.pausedAt,
      pausedSeconds: pausedSeconds ?? this.pausedSeconds,
      pauseRuleText: pauseRuleText ?? this.pauseRuleText,
      failureReason: failureReason ?? this.failureReason,
      effectiveIntervals: effectiveIntervals ?? this.effectiveIntervals,
      reviewDisposition: reviewDisposition ?? this.reviewDisposition,
      reviewDispositionUpdatedAt:
          reviewDispositionUpdatedAt ?? this.reviewDispositionUpdatedAt,
      configurationBasisSourceId:
          configurationBasisSourceId ?? this.configurationBasisSourceId,
      outcomeBasisSourceId: outcomeBasisSourceId ?? this.outcomeBasisSourceId,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (userId.present) {
      map['user_id'] = Variable<String>(userId.value);
    }
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (appointmentId.present) {
      map['appointment_id'] = Variable<String>(appointmentId.value);
    }
    if (taskId.present) {
      map['task_id'] = Variable<String>(taskId.value);
    }
    if (mode.present) {
      map['mode'] = Variable<String>(mode.value);
    }
    if (durationSeconds.present) {
      map['duration_seconds'] = Variable<int>(durationSeconds.value);
    }
    if (startedAt.present) {
      map['started_at'] = Variable<DateTime>(startedAt.value);
    }
    if (endsAt.present) {
      map['ends_at'] = Variable<DateTime>(endsAt.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (completedAt.present) {
      map['completed_at'] = Variable<DateTime>(completedAt.value);
    }
    if (effectiveSeconds.present) {
      map['effective_seconds'] = Variable<int>(effectiveSeconds.value);
    }
    if (completionType.present) {
      map['completion_type'] = Variable<String>(completionType.value);
    }
    if (completionRuleText.present) {
      map['completion_rule_text'] = Variable<String>(completionRuleText.value);
    }
    if (pausedAt.present) {
      map['paused_at'] = Variable<DateTime>(pausedAt.value);
    }
    if (pausedSeconds.present) {
      map['paused_seconds'] = Variable<int>(pausedSeconds.value);
    }
    if (pauseRuleText.present) {
      map['pause_rule_text'] = Variable<String>(pauseRuleText.value);
    }
    if (failureReason.present) {
      map['failure_reason'] = Variable<String>(failureReason.value);
    }
    if (effectiveIntervals.present) {
      map['effective_intervals'] = Variable<String>(effectiveIntervals.value);
    }
    if (reviewDisposition.present) {
      map['review_disposition'] = Variable<String>(reviewDisposition.value);
    }
    if (reviewDispositionUpdatedAt.present) {
      map['review_disposition_updated_at'] = Variable<DateTime>(
        reviewDispositionUpdatedAt.value,
      );
    }
    if (configurationBasisSourceId.present) {
      map['configuration_basis_source_id'] = Variable<String>(
        configurationBasisSourceId.value,
      );
    }
    if (outcomeBasisSourceId.present) {
      map['outcome_basis_source_id'] = Variable<String>(
        outcomeBasisSourceId.value,
      );
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('FocusSessionsCompanion(')
          ..write('userId: $userId, ')
          ..write('id: $id, ')
          ..write('appointmentId: $appointmentId, ')
          ..write('taskId: $taskId, ')
          ..write('mode: $mode, ')
          ..write('durationSeconds: $durationSeconds, ')
          ..write('startedAt: $startedAt, ')
          ..write('endsAt: $endsAt, ')
          ..write('status: $status, ')
          ..write('completedAt: $completedAt, ')
          ..write('effectiveSeconds: $effectiveSeconds, ')
          ..write('completionType: $completionType, ')
          ..write('completionRuleText: $completionRuleText, ')
          ..write('pausedAt: $pausedAt, ')
          ..write('pausedSeconds: $pausedSeconds, ')
          ..write('pauseRuleText: $pauseRuleText, ')
          ..write('failureReason: $failureReason, ')
          ..write('effectiveIntervals: $effectiveIntervals, ')
          ..write('reviewDisposition: $reviewDisposition, ')
          ..write('reviewDispositionUpdatedAt: $reviewDispositionUpdatedAt, ')
          ..write('configurationBasisSourceId: $configurationBasisSourceId, ')
          ..write('outcomeBasisSourceId: $outcomeBasisSourceId, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $FocusNodesTable extends FocusNodes
    with TableInfo<$FocusNodesTable, FocusNode> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $FocusNodesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _userIdMeta = const VerificationMeta('userId');
  @override
  late final GeneratedColumn<String> userId = GeneratedColumn<String>(
    'user_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sessionIdMeta = const VerificationMeta(
    'sessionId',
  );
  @override
  late final GeneratedColumn<String> sessionId = GeneratedColumn<String>(
    'session_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _taskIdMeta = const VerificationMeta('taskId');
  @override
  late final GeneratedColumn<String> taskId = GeneratedColumn<String>(
    'task_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _modeMeta = const VerificationMeta('mode');
  @override
  late final GeneratedColumn<String> mode = GeneratedColumn<String>(
    'mode',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _effectiveSecondsMeta = const VerificationMeta(
    'effectiveSeconds',
  );
  @override
  late final GeneratedColumn<int> effectiveSeconds = GeneratedColumn<int>(
    'effective_seconds',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _noteMeta = const VerificationMeta('note');
  @override
  late final GeneratedColumn<String> note = GeneratedColumn<String>(
    'note',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    userId,
    id,
    sessionId,
    taskId,
    mode,
    createdAt,
    effectiveSeconds,
    note,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'focus_nodes';
  @override
  VerificationContext validateIntegrity(
    Insertable<FocusNode> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('user_id')) {
      context.handle(
        _userIdMeta,
        userId.isAcceptableOrUnknown(data['user_id']!, _userIdMeta),
      );
    } else if (isInserting) {
      context.missing(_userIdMeta);
    }
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('session_id')) {
      context.handle(
        _sessionIdMeta,
        sessionId.isAcceptableOrUnknown(data['session_id']!, _sessionIdMeta),
      );
    } else if (isInserting) {
      context.missing(_sessionIdMeta);
    }
    if (data.containsKey('task_id')) {
      context.handle(
        _taskIdMeta,
        taskId.isAcceptableOrUnknown(data['task_id']!, _taskIdMeta),
      );
    } else if (isInserting) {
      context.missing(_taskIdMeta);
    }
    if (data.containsKey('mode')) {
      context.handle(
        _modeMeta,
        mode.isAcceptableOrUnknown(data['mode']!, _modeMeta),
      );
    } else if (isInserting) {
      context.missing(_modeMeta);
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('effective_seconds')) {
      context.handle(
        _effectiveSecondsMeta,
        effectiveSeconds.isAcceptableOrUnknown(
          data['effective_seconds']!,
          _effectiveSecondsMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_effectiveSecondsMeta);
    }
    if (data.containsKey('note')) {
      context.handle(
        _noteMeta,
        note.isAcceptableOrUnknown(data['note']!, _noteMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {userId, id};
  @override
  FocusNode map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return FocusNode(
      userId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}user_id'],
      )!,
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      sessionId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}session_id'],
      )!,
      taskId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}task_id'],
      )!,
      mode: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}mode'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
      effectiveSeconds: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}effective_seconds'],
      )!,
      note: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}note'],
      ),
    );
  }

  @override
  $FocusNodesTable createAlias(String alias) {
    return $FocusNodesTable(attachedDatabase, alias);
  }
}

class FocusNode extends DataClass implements Insertable<FocusNode> {
  final String userId;
  final String id;
  final String sessionId;
  final String taskId;
  final String mode;
  final DateTime createdAt;
  final int effectiveSeconds;
  final String? note;
  const FocusNode({
    required this.userId,
    required this.id,
    required this.sessionId,
    required this.taskId,
    required this.mode,
    required this.createdAt,
    required this.effectiveSeconds,
    this.note,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['user_id'] = Variable<String>(userId);
    map['id'] = Variable<String>(id);
    map['session_id'] = Variable<String>(sessionId);
    map['task_id'] = Variable<String>(taskId);
    map['mode'] = Variable<String>(mode);
    map['created_at'] = Variable<DateTime>(createdAt);
    map['effective_seconds'] = Variable<int>(effectiveSeconds);
    if (!nullToAbsent || note != null) {
      map['note'] = Variable<String>(note);
    }
    return map;
  }

  FocusNodesCompanion toCompanion(bool nullToAbsent) {
    return FocusNodesCompanion(
      userId: Value(userId),
      id: Value(id),
      sessionId: Value(sessionId),
      taskId: Value(taskId),
      mode: Value(mode),
      createdAt: Value(createdAt),
      effectiveSeconds: Value(effectiveSeconds),
      note: note == null && nullToAbsent ? const Value.absent() : Value(note),
    );
  }

  factory FocusNode.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return FocusNode(
      userId: serializer.fromJson<String>(json['userId']),
      id: serializer.fromJson<String>(json['id']),
      sessionId: serializer.fromJson<String>(json['sessionId']),
      taskId: serializer.fromJson<String>(json['taskId']),
      mode: serializer.fromJson<String>(json['mode']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      effectiveSeconds: serializer.fromJson<int>(json['effectiveSeconds']),
      note: serializer.fromJson<String?>(json['note']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'userId': serializer.toJson<String>(userId),
      'id': serializer.toJson<String>(id),
      'sessionId': serializer.toJson<String>(sessionId),
      'taskId': serializer.toJson<String>(taskId),
      'mode': serializer.toJson<String>(mode),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'effectiveSeconds': serializer.toJson<int>(effectiveSeconds),
      'note': serializer.toJson<String?>(note),
    };
  }

  FocusNode copyWith({
    String? userId,
    String? id,
    String? sessionId,
    String? taskId,
    String? mode,
    DateTime? createdAt,
    int? effectiveSeconds,
    Value<String?> note = const Value.absent(),
  }) => FocusNode(
    userId: userId ?? this.userId,
    id: id ?? this.id,
    sessionId: sessionId ?? this.sessionId,
    taskId: taskId ?? this.taskId,
    mode: mode ?? this.mode,
    createdAt: createdAt ?? this.createdAt,
    effectiveSeconds: effectiveSeconds ?? this.effectiveSeconds,
    note: note.present ? note.value : this.note,
  );
  FocusNode copyWithCompanion(FocusNodesCompanion data) {
    return FocusNode(
      userId: data.userId.present ? data.userId.value : this.userId,
      id: data.id.present ? data.id.value : this.id,
      sessionId: data.sessionId.present ? data.sessionId.value : this.sessionId,
      taskId: data.taskId.present ? data.taskId.value : this.taskId,
      mode: data.mode.present ? data.mode.value : this.mode,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      effectiveSeconds: data.effectiveSeconds.present
          ? data.effectiveSeconds.value
          : this.effectiveSeconds,
      note: data.note.present ? data.note.value : this.note,
    );
  }

  @override
  String toString() {
    return (StringBuffer('FocusNode(')
          ..write('userId: $userId, ')
          ..write('id: $id, ')
          ..write('sessionId: $sessionId, ')
          ..write('taskId: $taskId, ')
          ..write('mode: $mode, ')
          ..write('createdAt: $createdAt, ')
          ..write('effectiveSeconds: $effectiveSeconds, ')
          ..write('note: $note')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    userId,
    id,
    sessionId,
    taskId,
    mode,
    createdAt,
    effectiveSeconds,
    note,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is FocusNode &&
          other.userId == this.userId &&
          other.id == this.id &&
          other.sessionId == this.sessionId &&
          other.taskId == this.taskId &&
          other.mode == this.mode &&
          other.createdAt == this.createdAt &&
          other.effectiveSeconds == this.effectiveSeconds &&
          other.note == this.note);
}

class FocusNodesCompanion extends UpdateCompanion<FocusNode> {
  final Value<String> userId;
  final Value<String> id;
  final Value<String> sessionId;
  final Value<String> taskId;
  final Value<String> mode;
  final Value<DateTime> createdAt;
  final Value<int> effectiveSeconds;
  final Value<String?> note;
  final Value<int> rowid;
  const FocusNodesCompanion({
    this.userId = const Value.absent(),
    this.id = const Value.absent(),
    this.sessionId = const Value.absent(),
    this.taskId = const Value.absent(),
    this.mode = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.effectiveSeconds = const Value.absent(),
    this.note = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  FocusNodesCompanion.insert({
    required String userId,
    required String id,
    required String sessionId,
    required String taskId,
    required String mode,
    required DateTime createdAt,
    required int effectiveSeconds,
    this.note = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : userId = Value(userId),
       id = Value(id),
       sessionId = Value(sessionId),
       taskId = Value(taskId),
       mode = Value(mode),
       createdAt = Value(createdAt),
       effectiveSeconds = Value(effectiveSeconds);
  static Insertable<FocusNode> custom({
    Expression<String>? userId,
    Expression<String>? id,
    Expression<String>? sessionId,
    Expression<String>? taskId,
    Expression<String>? mode,
    Expression<DateTime>? createdAt,
    Expression<int>? effectiveSeconds,
    Expression<String>? note,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (userId != null) 'user_id': userId,
      if (id != null) 'id': id,
      if (sessionId != null) 'session_id': sessionId,
      if (taskId != null) 'task_id': taskId,
      if (mode != null) 'mode': mode,
      if (createdAt != null) 'created_at': createdAt,
      if (effectiveSeconds != null) 'effective_seconds': effectiveSeconds,
      if (note != null) 'note': note,
      if (rowid != null) 'rowid': rowid,
    });
  }

  FocusNodesCompanion copyWith({
    Value<String>? userId,
    Value<String>? id,
    Value<String>? sessionId,
    Value<String>? taskId,
    Value<String>? mode,
    Value<DateTime>? createdAt,
    Value<int>? effectiveSeconds,
    Value<String?>? note,
    Value<int>? rowid,
  }) {
    return FocusNodesCompanion(
      userId: userId ?? this.userId,
      id: id ?? this.id,
      sessionId: sessionId ?? this.sessionId,
      taskId: taskId ?? this.taskId,
      mode: mode ?? this.mode,
      createdAt: createdAt ?? this.createdAt,
      effectiveSeconds: effectiveSeconds ?? this.effectiveSeconds,
      note: note ?? this.note,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (userId.present) {
      map['user_id'] = Variable<String>(userId.value);
    }
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (sessionId.present) {
      map['session_id'] = Variable<String>(sessionId.value);
    }
    if (taskId.present) {
      map['task_id'] = Variable<String>(taskId.value);
    }
    if (mode.present) {
      map['mode'] = Variable<String>(mode.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (effectiveSeconds.present) {
      map['effective_seconds'] = Variable<int>(effectiveSeconds.value);
    }
    if (note.present) {
      map['note'] = Variable<String>(note.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('FocusNodesCompanion(')
          ..write('userId: $userId, ')
          ..write('id: $id, ')
          ..write('sessionId: $sessionId, ')
          ..write('taskId: $taskId, ')
          ..write('mode: $mode, ')
          ..write('createdAt: $createdAt, ')
          ..write('effectiveSeconds: $effectiveSeconds, ')
          ..write('note: $note, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $FocusChainRecordsTable extends FocusChainRecords
    with TableInfo<$FocusChainRecordsTable, FocusChainRecord> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $FocusChainRecordsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _userIdMeta = const VerificationMeta('userId');
  @override
  late final GeneratedColumn<String> userId = GeneratedColumn<String>(
    'user_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _modeMeta = const VerificationMeta('mode');
  @override
  late final GeneratedColumn<String> mode = GeneratedColumn<String>(
    'mode',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _currentConsecutiveMeta =
      const VerificationMeta('currentConsecutive');
  @override
  late final GeneratedColumn<int> currentConsecutive = GeneratedColumn<int>(
    'current_consecutive',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _bestConsecutiveMeta = const VerificationMeta(
    'bestConsecutive',
  );
  @override
  late final GeneratedColumn<int> bestConsecutive = GeneratedColumn<int>(
    'best_consecutive',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    userId,
    mode,
    currentConsecutive,
    bestConsecutive,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'focus_chain_records';
  @override
  VerificationContext validateIntegrity(
    Insertable<FocusChainRecord> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('user_id')) {
      context.handle(
        _userIdMeta,
        userId.isAcceptableOrUnknown(data['user_id']!, _userIdMeta),
      );
    } else if (isInserting) {
      context.missing(_userIdMeta);
    }
    if (data.containsKey('mode')) {
      context.handle(
        _modeMeta,
        mode.isAcceptableOrUnknown(data['mode']!, _modeMeta),
      );
    } else if (isInserting) {
      context.missing(_modeMeta);
    }
    if (data.containsKey('current_consecutive')) {
      context.handle(
        _currentConsecutiveMeta,
        currentConsecutive.isAcceptableOrUnknown(
          data['current_consecutive']!,
          _currentConsecutiveMeta,
        ),
      );
    }
    if (data.containsKey('best_consecutive')) {
      context.handle(
        _bestConsecutiveMeta,
        bestConsecutive.isAcceptableOrUnknown(
          data['best_consecutive']!,
          _bestConsecutiveMeta,
        ),
      );
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {userId, mode};
  @override
  FocusChainRecord map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return FocusChainRecord(
      userId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}user_id'],
      )!,
      mode: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}mode'],
      )!,
      currentConsecutive: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}current_consecutive'],
      )!,
      bestConsecutive: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}best_consecutive'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $FocusChainRecordsTable createAlias(String alias) {
    return $FocusChainRecordsTable(attachedDatabase, alias);
  }
}

class FocusChainRecord extends DataClass
    implements Insertable<FocusChainRecord> {
  final String userId;
  final String mode;
  final int currentConsecutive;
  final int bestConsecutive;
  final DateTime updatedAt;
  const FocusChainRecord({
    required this.userId,
    required this.mode,
    required this.currentConsecutive,
    required this.bestConsecutive,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['user_id'] = Variable<String>(userId);
    map['mode'] = Variable<String>(mode);
    map['current_consecutive'] = Variable<int>(currentConsecutive);
    map['best_consecutive'] = Variable<int>(bestConsecutive);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    return map;
  }

  FocusChainRecordsCompanion toCompanion(bool nullToAbsent) {
    return FocusChainRecordsCompanion(
      userId: Value(userId),
      mode: Value(mode),
      currentConsecutive: Value(currentConsecutive),
      bestConsecutive: Value(bestConsecutive),
      updatedAt: Value(updatedAt),
    );
  }

  factory FocusChainRecord.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return FocusChainRecord(
      userId: serializer.fromJson<String>(json['userId']),
      mode: serializer.fromJson<String>(json['mode']),
      currentConsecutive: serializer.fromJson<int>(json['currentConsecutive']),
      bestConsecutive: serializer.fromJson<int>(json['bestConsecutive']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'userId': serializer.toJson<String>(userId),
      'mode': serializer.toJson<String>(mode),
      'currentConsecutive': serializer.toJson<int>(currentConsecutive),
      'bestConsecutive': serializer.toJson<int>(bestConsecutive),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
    };
  }

  FocusChainRecord copyWith({
    String? userId,
    String? mode,
    int? currentConsecutive,
    int? bestConsecutive,
    DateTime? updatedAt,
  }) => FocusChainRecord(
    userId: userId ?? this.userId,
    mode: mode ?? this.mode,
    currentConsecutive: currentConsecutive ?? this.currentConsecutive,
    bestConsecutive: bestConsecutive ?? this.bestConsecutive,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  FocusChainRecord copyWithCompanion(FocusChainRecordsCompanion data) {
    return FocusChainRecord(
      userId: data.userId.present ? data.userId.value : this.userId,
      mode: data.mode.present ? data.mode.value : this.mode,
      currentConsecutive: data.currentConsecutive.present
          ? data.currentConsecutive.value
          : this.currentConsecutive,
      bestConsecutive: data.bestConsecutive.present
          ? data.bestConsecutive.value
          : this.bestConsecutive,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('FocusChainRecord(')
          ..write('userId: $userId, ')
          ..write('mode: $mode, ')
          ..write('currentConsecutive: $currentConsecutive, ')
          ..write('bestConsecutive: $bestConsecutive, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(userId, mode, currentConsecutive, bestConsecutive, updatedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is FocusChainRecord &&
          other.userId == this.userId &&
          other.mode == this.mode &&
          other.currentConsecutive == this.currentConsecutive &&
          other.bestConsecutive == this.bestConsecutive &&
          other.updatedAt == this.updatedAt);
}

class FocusChainRecordsCompanion extends UpdateCompanion<FocusChainRecord> {
  final Value<String> userId;
  final Value<String> mode;
  final Value<int> currentConsecutive;
  final Value<int> bestConsecutive;
  final Value<DateTime> updatedAt;
  final Value<int> rowid;
  const FocusChainRecordsCompanion({
    this.userId = const Value.absent(),
    this.mode = const Value.absent(),
    this.currentConsecutive = const Value.absent(),
    this.bestConsecutive = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  FocusChainRecordsCompanion.insert({
    required String userId,
    required String mode,
    this.currentConsecutive = const Value.absent(),
    this.bestConsecutive = const Value.absent(),
    required DateTime updatedAt,
    this.rowid = const Value.absent(),
  }) : userId = Value(userId),
       mode = Value(mode),
       updatedAt = Value(updatedAt);
  static Insertable<FocusChainRecord> custom({
    Expression<String>? userId,
    Expression<String>? mode,
    Expression<int>? currentConsecutive,
    Expression<int>? bestConsecutive,
    Expression<DateTime>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (userId != null) 'user_id': userId,
      if (mode != null) 'mode': mode,
      if (currentConsecutive != null) 'current_consecutive': currentConsecutive,
      if (bestConsecutive != null) 'best_consecutive': bestConsecutive,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  FocusChainRecordsCompanion copyWith({
    Value<String>? userId,
    Value<String>? mode,
    Value<int>? currentConsecutive,
    Value<int>? bestConsecutive,
    Value<DateTime>? updatedAt,
    Value<int>? rowid,
  }) {
    return FocusChainRecordsCompanion(
      userId: userId ?? this.userId,
      mode: mode ?? this.mode,
      currentConsecutive: currentConsecutive ?? this.currentConsecutive,
      bestConsecutive: bestConsecutive ?? this.bestConsecutive,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (userId.present) {
      map['user_id'] = Variable<String>(userId.value);
    }
    if (mode.present) {
      map['mode'] = Variable<String>(mode.value);
    }
    if (currentConsecutive.present) {
      map['current_consecutive'] = Variable<int>(currentConsecutive.value);
    }
    if (bestConsecutive.present) {
      map['best_consecutive'] = Variable<int>(bestConsecutive.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('FocusChainRecordsCompanion(')
          ..write('userId: $userId, ')
          ..write('mode: $mode, ')
          ..write('currentConsecutive: $currentConsecutive, ')
          ..write('bestConsecutive: $bestConsecutive, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $FocusPreferencesTable extends FocusPreferences
    with TableInfo<$FocusPreferencesTable, FocusPreference> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $FocusPreferencesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _userIdMeta = const VerificationMeta('userId');
  @override
  late final GeneratedColumn<String> userId = GeneratedColumn<String>(
    'user_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _lastModeMeta = const VerificationMeta(
    'lastMode',
  );
  @override
  late final GeneratedColumn<String> lastMode = GeneratedColumn<String>(
    'last_mode',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _displayTimeZoneIdMeta = const VerificationMeta(
    'displayTimeZoneId',
  );
  @override
  late final GeneratedColumn<String> displayTimeZoneId =
      GeneratedColumn<String>(
        'display_time_zone_id',
        aliasedName,
        true,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
      );
  @override
  List<GeneratedColumn> get $columns => [userId, lastMode, displayTimeZoneId];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'focus_preferences';
  @override
  VerificationContext validateIntegrity(
    Insertable<FocusPreference> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('user_id')) {
      context.handle(
        _userIdMeta,
        userId.isAcceptableOrUnknown(data['user_id']!, _userIdMeta),
      );
    } else if (isInserting) {
      context.missing(_userIdMeta);
    }
    if (data.containsKey('last_mode')) {
      context.handle(
        _lastModeMeta,
        lastMode.isAcceptableOrUnknown(data['last_mode']!, _lastModeMeta),
      );
    } else if (isInserting) {
      context.missing(_lastModeMeta);
    }
    if (data.containsKey('display_time_zone_id')) {
      context.handle(
        _displayTimeZoneIdMeta,
        displayTimeZoneId.isAcceptableOrUnknown(
          data['display_time_zone_id']!,
          _displayTimeZoneIdMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {userId};
  @override
  FocusPreference map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return FocusPreference(
      userId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}user_id'],
      )!,
      lastMode: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}last_mode'],
      )!,
      displayTimeZoneId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}display_time_zone_id'],
      ),
    );
  }

  @override
  $FocusPreferencesTable createAlias(String alias) {
    return $FocusPreferencesTable(attachedDatabase, alias);
  }
}

class FocusPreference extends DataClass implements Insertable<FocusPreference> {
  final String userId;
  final String lastMode;
  final String? displayTimeZoneId;
  const FocusPreference({
    required this.userId,
    required this.lastMode,
    this.displayTimeZoneId,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['user_id'] = Variable<String>(userId);
    map['last_mode'] = Variable<String>(lastMode);
    if (!nullToAbsent || displayTimeZoneId != null) {
      map['display_time_zone_id'] = Variable<String>(displayTimeZoneId);
    }
    return map;
  }

  FocusPreferencesCompanion toCompanion(bool nullToAbsent) {
    return FocusPreferencesCompanion(
      userId: Value(userId),
      lastMode: Value(lastMode),
      displayTimeZoneId: displayTimeZoneId == null && nullToAbsent
          ? const Value.absent()
          : Value(displayTimeZoneId),
    );
  }

  factory FocusPreference.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return FocusPreference(
      userId: serializer.fromJson<String>(json['userId']),
      lastMode: serializer.fromJson<String>(json['lastMode']),
      displayTimeZoneId: serializer.fromJson<String?>(
        json['displayTimeZoneId'],
      ),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'userId': serializer.toJson<String>(userId),
      'lastMode': serializer.toJson<String>(lastMode),
      'displayTimeZoneId': serializer.toJson<String?>(displayTimeZoneId),
    };
  }

  FocusPreference copyWith({
    String? userId,
    String? lastMode,
    Value<String?> displayTimeZoneId = const Value.absent(),
  }) => FocusPreference(
    userId: userId ?? this.userId,
    lastMode: lastMode ?? this.lastMode,
    displayTimeZoneId: displayTimeZoneId.present
        ? displayTimeZoneId.value
        : this.displayTimeZoneId,
  );
  FocusPreference copyWithCompanion(FocusPreferencesCompanion data) {
    return FocusPreference(
      userId: data.userId.present ? data.userId.value : this.userId,
      lastMode: data.lastMode.present ? data.lastMode.value : this.lastMode,
      displayTimeZoneId: data.displayTimeZoneId.present
          ? data.displayTimeZoneId.value
          : this.displayTimeZoneId,
    );
  }

  @override
  String toString() {
    return (StringBuffer('FocusPreference(')
          ..write('userId: $userId, ')
          ..write('lastMode: $lastMode, ')
          ..write('displayTimeZoneId: $displayTimeZoneId')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(userId, lastMode, displayTimeZoneId);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is FocusPreference &&
          other.userId == this.userId &&
          other.lastMode == this.lastMode &&
          other.displayTimeZoneId == this.displayTimeZoneId);
}

class FocusPreferencesCompanion extends UpdateCompanion<FocusPreference> {
  final Value<String> userId;
  final Value<String> lastMode;
  final Value<String?> displayTimeZoneId;
  final Value<int> rowid;
  const FocusPreferencesCompanion({
    this.userId = const Value.absent(),
    this.lastMode = const Value.absent(),
    this.displayTimeZoneId = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  FocusPreferencesCompanion.insert({
    required String userId,
    required String lastMode,
    this.displayTimeZoneId = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : userId = Value(userId),
       lastMode = Value(lastMode);
  static Insertable<FocusPreference> custom({
    Expression<String>? userId,
    Expression<String>? lastMode,
    Expression<String>? displayTimeZoneId,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (userId != null) 'user_id': userId,
      if (lastMode != null) 'last_mode': lastMode,
      if (displayTimeZoneId != null) 'display_time_zone_id': displayTimeZoneId,
      if (rowid != null) 'rowid': rowid,
    });
  }

  FocusPreferencesCompanion copyWith({
    Value<String>? userId,
    Value<String>? lastMode,
    Value<String?>? displayTimeZoneId,
    Value<int>? rowid,
  }) {
    return FocusPreferencesCompanion(
      userId: userId ?? this.userId,
      lastMode: lastMode ?? this.lastMode,
      displayTimeZoneId: displayTimeZoneId ?? this.displayTimeZoneId,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (userId.present) {
      map['user_id'] = Variable<String>(userId.value);
    }
    if (lastMode.present) {
      map['last_mode'] = Variable<String>(lastMode.value);
    }
    if (displayTimeZoneId.present) {
      map['display_time_zone_id'] = Variable<String>(displayTimeZoneId.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('FocusPreferencesCompanion(')
          ..write('userId: $userId, ')
          ..write('lastMode: $lastMode, ')
          ..write('displayTimeZoneId: $displayTimeZoneId, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $ChainSignalsTable extends ChainSignals
    with TableInfo<$ChainSignalsTable, ChainSignal> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ChainSignalsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _userIdMeta = const VerificationMeta('userId');
  @override
  late final GeneratedColumn<String> userId = GeneratedColumn<String>(
    'user_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _appointmentTriggerSignalMeta =
      const VerificationMeta('appointmentTriggerSignal');
  @override
  late final GeneratedColumn<String> appointmentTriggerSignal =
      GeneratedColumn<String>(
        'appointment_trigger_signal',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
        defaultValue: const Constant(''),
      );
  static const VerificationMeta _eliteFocusMarkerMeta = const VerificationMeta(
    'eliteFocusMarker',
  );
  @override
  late final GeneratedColumn<String> eliteFocusMarker = GeneratedColumn<String>(
    'elite_focus_marker',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _regularFocusMarkerMeta =
      const VerificationMeta('regularFocusMarker');
  @override
  late final GeneratedColumn<String> regularFocusMarker =
      GeneratedColumn<String>(
        'regular_focus_marker',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
        defaultValue: const Constant(''),
      );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    userId,
    appointmentTriggerSignal,
    eliteFocusMarker,
    regularFocusMarker,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'chain_signals';
  @override
  VerificationContext validateIntegrity(
    Insertable<ChainSignal> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('user_id')) {
      context.handle(
        _userIdMeta,
        userId.isAcceptableOrUnknown(data['user_id']!, _userIdMeta),
      );
    } else if (isInserting) {
      context.missing(_userIdMeta);
    }
    if (data.containsKey('appointment_trigger_signal')) {
      context.handle(
        _appointmentTriggerSignalMeta,
        appointmentTriggerSignal.isAcceptableOrUnknown(
          data['appointment_trigger_signal']!,
          _appointmentTriggerSignalMeta,
        ),
      );
    }
    if (data.containsKey('elite_focus_marker')) {
      context.handle(
        _eliteFocusMarkerMeta,
        eliteFocusMarker.isAcceptableOrUnknown(
          data['elite_focus_marker']!,
          _eliteFocusMarkerMeta,
        ),
      );
    }
    if (data.containsKey('regular_focus_marker')) {
      context.handle(
        _regularFocusMarkerMeta,
        regularFocusMarker.isAcceptableOrUnknown(
          data['regular_focus_marker']!,
          _regularFocusMarkerMeta,
        ),
      );
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {userId};
  @override
  ChainSignal map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ChainSignal(
      userId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}user_id'],
      )!,
      appointmentTriggerSignal: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}appointment_trigger_signal'],
      )!,
      eliteFocusMarker: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}elite_focus_marker'],
      )!,
      regularFocusMarker: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}regular_focus_marker'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $ChainSignalsTable createAlias(String alias) {
    return $ChainSignalsTable(attachedDatabase, alias);
  }
}

class ChainSignal extends DataClass implements Insertable<ChainSignal> {
  final String userId;
  final String appointmentTriggerSignal;
  final String eliteFocusMarker;
  final String regularFocusMarker;
  final DateTime updatedAt;
  const ChainSignal({
    required this.userId,
    required this.appointmentTriggerSignal,
    required this.eliteFocusMarker,
    required this.regularFocusMarker,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['user_id'] = Variable<String>(userId);
    map['appointment_trigger_signal'] = Variable<String>(
      appointmentTriggerSignal,
    );
    map['elite_focus_marker'] = Variable<String>(eliteFocusMarker);
    map['regular_focus_marker'] = Variable<String>(regularFocusMarker);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    return map;
  }

  ChainSignalsCompanion toCompanion(bool nullToAbsent) {
    return ChainSignalsCompanion(
      userId: Value(userId),
      appointmentTriggerSignal: Value(appointmentTriggerSignal),
      eliteFocusMarker: Value(eliteFocusMarker),
      regularFocusMarker: Value(regularFocusMarker),
      updatedAt: Value(updatedAt),
    );
  }

  factory ChainSignal.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ChainSignal(
      userId: serializer.fromJson<String>(json['userId']),
      appointmentTriggerSignal: serializer.fromJson<String>(
        json['appointmentTriggerSignal'],
      ),
      eliteFocusMarker: serializer.fromJson<String>(json['eliteFocusMarker']),
      regularFocusMarker: serializer.fromJson<String>(
        json['regularFocusMarker'],
      ),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'userId': serializer.toJson<String>(userId),
      'appointmentTriggerSignal': serializer.toJson<String>(
        appointmentTriggerSignal,
      ),
      'eliteFocusMarker': serializer.toJson<String>(eliteFocusMarker),
      'regularFocusMarker': serializer.toJson<String>(regularFocusMarker),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
    };
  }

  ChainSignal copyWith({
    String? userId,
    String? appointmentTriggerSignal,
    String? eliteFocusMarker,
    String? regularFocusMarker,
    DateTime? updatedAt,
  }) => ChainSignal(
    userId: userId ?? this.userId,
    appointmentTriggerSignal:
        appointmentTriggerSignal ?? this.appointmentTriggerSignal,
    eliteFocusMarker: eliteFocusMarker ?? this.eliteFocusMarker,
    regularFocusMarker: regularFocusMarker ?? this.regularFocusMarker,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  ChainSignal copyWithCompanion(ChainSignalsCompanion data) {
    return ChainSignal(
      userId: data.userId.present ? data.userId.value : this.userId,
      appointmentTriggerSignal: data.appointmentTriggerSignal.present
          ? data.appointmentTriggerSignal.value
          : this.appointmentTriggerSignal,
      eliteFocusMarker: data.eliteFocusMarker.present
          ? data.eliteFocusMarker.value
          : this.eliteFocusMarker,
      regularFocusMarker: data.regularFocusMarker.present
          ? data.regularFocusMarker.value
          : this.regularFocusMarker,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ChainSignal(')
          ..write('userId: $userId, ')
          ..write('appointmentTriggerSignal: $appointmentTriggerSignal, ')
          ..write('eliteFocusMarker: $eliteFocusMarker, ')
          ..write('regularFocusMarker: $regularFocusMarker, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    userId,
    appointmentTriggerSignal,
    eliteFocusMarker,
    regularFocusMarker,
    updatedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ChainSignal &&
          other.userId == this.userId &&
          other.appointmentTriggerSignal == this.appointmentTriggerSignal &&
          other.eliteFocusMarker == this.eliteFocusMarker &&
          other.regularFocusMarker == this.regularFocusMarker &&
          other.updatedAt == this.updatedAt);
}

class ChainSignalsCompanion extends UpdateCompanion<ChainSignal> {
  final Value<String> userId;
  final Value<String> appointmentTriggerSignal;
  final Value<String> eliteFocusMarker;
  final Value<String> regularFocusMarker;
  final Value<DateTime> updatedAt;
  final Value<int> rowid;
  const ChainSignalsCompanion({
    this.userId = const Value.absent(),
    this.appointmentTriggerSignal = const Value.absent(),
    this.eliteFocusMarker = const Value.absent(),
    this.regularFocusMarker = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ChainSignalsCompanion.insert({
    required String userId,
    this.appointmentTriggerSignal = const Value.absent(),
    this.eliteFocusMarker = const Value.absent(),
    this.regularFocusMarker = const Value.absent(),
    required DateTime updatedAt,
    this.rowid = const Value.absent(),
  }) : userId = Value(userId),
       updatedAt = Value(updatedAt);
  static Insertable<ChainSignal> custom({
    Expression<String>? userId,
    Expression<String>? appointmentTriggerSignal,
    Expression<String>? eliteFocusMarker,
    Expression<String>? regularFocusMarker,
    Expression<DateTime>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (userId != null) 'user_id': userId,
      if (appointmentTriggerSignal != null)
        'appointment_trigger_signal': appointmentTriggerSignal,
      if (eliteFocusMarker != null) 'elite_focus_marker': eliteFocusMarker,
      if (regularFocusMarker != null)
        'regular_focus_marker': regularFocusMarker,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ChainSignalsCompanion copyWith({
    Value<String>? userId,
    Value<String>? appointmentTriggerSignal,
    Value<String>? eliteFocusMarker,
    Value<String>? regularFocusMarker,
    Value<DateTime>? updatedAt,
    Value<int>? rowid,
  }) {
    return ChainSignalsCompanion(
      userId: userId ?? this.userId,
      appointmentTriggerSignal:
          appointmentTriggerSignal ?? this.appointmentTriggerSignal,
      eliteFocusMarker: eliteFocusMarker ?? this.eliteFocusMarker,
      regularFocusMarker: regularFocusMarker ?? this.regularFocusMarker,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (userId.present) {
      map['user_id'] = Variable<String>(userId.value);
    }
    if (appointmentTriggerSignal.present) {
      map['appointment_trigger_signal'] = Variable<String>(
        appointmentTriggerSignal.value,
      );
    }
    if (eliteFocusMarker.present) {
      map['elite_focus_marker'] = Variable<String>(eliteFocusMarker.value);
    }
    if (regularFocusMarker.present) {
      map['regular_focus_marker'] = Variable<String>(regularFocusMarker.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ChainSignalsCompanion(')
          ..write('userId: $userId, ')
          ..write('appointmentTriggerSignal: $appointmentTriggerSignal, ')
          ..write('eliteFocusMarker: $eliteFocusMarker, ')
          ..write('regularFocusMarker: $regularFocusMarker, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $FocusPrecedentRulesTable extends FocusPrecedentRules
    with TableInfo<$FocusPrecedentRulesTable, FocusPrecedentRule> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $FocusPrecedentRulesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _userIdMeta = const VerificationMeta('userId');
  @override
  late final GeneratedColumn<String> userId = GeneratedColumn<String>(
    'user_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _ruleTextMeta = const VerificationMeta(
    'ruleText',
  );
  @override
  late final GeneratedColumn<String> ruleText = GeneratedColumn<String>(
    'rule_text',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _deletedAtMeta = const VerificationMeta(
    'deletedAt',
  );
  @override
  late final GeneratedColumn<DateTime> deletedAt = GeneratedColumn<DateTime>(
    'deleted_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    userId,
    id,
    ruleText,
    createdAt,
    updatedAt,
    deletedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'focus_precedent_rules';
  @override
  VerificationContext validateIntegrity(
    Insertable<FocusPrecedentRule> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('user_id')) {
      context.handle(
        _userIdMeta,
        userId.isAcceptableOrUnknown(data['user_id']!, _userIdMeta),
      );
    } else if (isInserting) {
      context.missing(_userIdMeta);
    }
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('rule_text')) {
      context.handle(
        _ruleTextMeta,
        ruleText.isAcceptableOrUnknown(data['rule_text']!, _ruleTextMeta),
      );
    } else if (isInserting) {
      context.missing(_ruleTextMeta);
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    if (data.containsKey('deleted_at')) {
      context.handle(
        _deletedAtMeta,
        deletedAt.isAcceptableOrUnknown(data['deleted_at']!, _deletedAtMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {userId, id};
  @override
  FocusPrecedentRule map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return FocusPrecedentRule(
      userId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}user_id'],
      )!,
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      ruleText: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}rule_text'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
      deletedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}deleted_at'],
      ),
    );
  }

  @override
  $FocusPrecedentRulesTable createAlias(String alias) {
    return $FocusPrecedentRulesTable(attachedDatabase, alias);
  }
}

class FocusPrecedentRule extends DataClass
    implements Insertable<FocusPrecedentRule> {
  final String userId;
  final String id;
  final String ruleText;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;
  const FocusPrecedentRule({
    required this.userId,
    required this.id,
    required this.ruleText,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['user_id'] = Variable<String>(userId);
    map['id'] = Variable<String>(id);
    map['rule_text'] = Variable<String>(ruleText);
    map['created_at'] = Variable<DateTime>(createdAt);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    if (!nullToAbsent || deletedAt != null) {
      map['deleted_at'] = Variable<DateTime>(deletedAt);
    }
    return map;
  }

  FocusPrecedentRulesCompanion toCompanion(bool nullToAbsent) {
    return FocusPrecedentRulesCompanion(
      userId: Value(userId),
      id: Value(id),
      ruleText: Value(ruleText),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
      deletedAt: deletedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(deletedAt),
    );
  }

  factory FocusPrecedentRule.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return FocusPrecedentRule(
      userId: serializer.fromJson<String>(json['userId']),
      id: serializer.fromJson<String>(json['id']),
      ruleText: serializer.fromJson<String>(json['ruleText']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
      deletedAt: serializer.fromJson<DateTime?>(json['deletedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'userId': serializer.toJson<String>(userId),
      'id': serializer.toJson<String>(id),
      'ruleText': serializer.toJson<String>(ruleText),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
      'deletedAt': serializer.toJson<DateTime?>(deletedAt),
    };
  }

  FocusPrecedentRule copyWith({
    String? userId,
    String? id,
    String? ruleText,
    DateTime? createdAt,
    DateTime? updatedAt,
    Value<DateTime?> deletedAt = const Value.absent(),
  }) => FocusPrecedentRule(
    userId: userId ?? this.userId,
    id: id ?? this.id,
    ruleText: ruleText ?? this.ruleText,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
    deletedAt: deletedAt.present ? deletedAt.value : this.deletedAt,
  );
  FocusPrecedentRule copyWithCompanion(FocusPrecedentRulesCompanion data) {
    return FocusPrecedentRule(
      userId: data.userId.present ? data.userId.value : this.userId,
      id: data.id.present ? data.id.value : this.id,
      ruleText: data.ruleText.present ? data.ruleText.value : this.ruleText,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      deletedAt: data.deletedAt.present ? data.deletedAt.value : this.deletedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('FocusPrecedentRule(')
          ..write('userId: $userId, ')
          ..write('id: $id, ')
          ..write('ruleText: $ruleText, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('deletedAt: $deletedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(userId, id, ruleText, createdAt, updatedAt, deletedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is FocusPrecedentRule &&
          other.userId == this.userId &&
          other.id == this.id &&
          other.ruleText == this.ruleText &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt &&
          other.deletedAt == this.deletedAt);
}

class FocusPrecedentRulesCompanion extends UpdateCompanion<FocusPrecedentRule> {
  final Value<String> userId;
  final Value<String> id;
  final Value<String> ruleText;
  final Value<DateTime> createdAt;
  final Value<DateTime> updatedAt;
  final Value<DateTime?> deletedAt;
  final Value<int> rowid;
  const FocusPrecedentRulesCompanion({
    this.userId = const Value.absent(),
    this.id = const Value.absent(),
    this.ruleText = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.deletedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  FocusPrecedentRulesCompanion.insert({
    required String userId,
    required String id,
    required String ruleText,
    required DateTime createdAt,
    required DateTime updatedAt,
    this.deletedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : userId = Value(userId),
       id = Value(id),
       ruleText = Value(ruleText),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt);
  static Insertable<FocusPrecedentRule> custom({
    Expression<String>? userId,
    Expression<String>? id,
    Expression<String>? ruleText,
    Expression<DateTime>? createdAt,
    Expression<DateTime>? updatedAt,
    Expression<DateTime>? deletedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (userId != null) 'user_id': userId,
      if (id != null) 'id': id,
      if (ruleText != null) 'rule_text': ruleText,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (deletedAt != null) 'deleted_at': deletedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  FocusPrecedentRulesCompanion copyWith({
    Value<String>? userId,
    Value<String>? id,
    Value<String>? ruleText,
    Value<DateTime>? createdAt,
    Value<DateTime>? updatedAt,
    Value<DateTime?>? deletedAt,
    Value<int>? rowid,
  }) {
    return FocusPrecedentRulesCompanion(
      userId: userId ?? this.userId,
      id: id ?? this.id,
      ruleText: ruleText ?? this.ruleText,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      deletedAt: deletedAt ?? this.deletedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (userId.present) {
      map['user_id'] = Variable<String>(userId.value);
    }
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (ruleText.present) {
      map['rule_text'] = Variable<String>(ruleText.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (deletedAt.present) {
      map['deleted_at'] = Variable<DateTime>(deletedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('FocusPrecedentRulesCompanion(')
          ..write('userId: $userId, ')
          ..write('id: $id, ')
          ..write('ruleText: $ruleText, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $FocusAppointmentsTable extends FocusAppointments
    with TableInfo<$FocusAppointmentsTable, FocusAppointment> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $FocusAppointmentsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _userIdMeta = const VerificationMeta('userId');
  @override
  late final GeneratedColumn<String> userId = GeneratedColumn<String>(
    'user_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _taskIdMeta = const VerificationMeta('taskId');
  @override
  late final GeneratedColumn<String> taskId = GeneratedColumn<String>(
    'task_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _modeMeta = const VerificationMeta('mode');
  @override
  late final GeneratedColumn<String> mode = GeneratedColumn<String>(
    'mode',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _durationSecondsMeta = const VerificationMeta(
    'durationSeconds',
  );
  @override
  late final GeneratedColumn<int> durationSeconds = GeneratedColumn<int>(
    'duration_seconds',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _startedAtMeta = const VerificationMeta(
    'startedAt',
  );
  @override
  late final GeneratedColumn<DateTime> startedAt = GeneratedColumn<DateTime>(
    'started_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _endsAtMeta = const VerificationMeta('endsAt');
  @override
  late final GeneratedColumn<DateTime> endsAt = GeneratedColumn<DateTime>(
    'ends_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _statusMeta = const VerificationMeta('status');
  @override
  late final GeneratedColumn<String> status = GeneratedColumn<String>(
    'status',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _settledAtMeta = const VerificationMeta(
    'settledAt',
  );
  @override
  late final GeneratedColumn<DateTime> settledAt = GeneratedColumn<DateTime>(
    'settled_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _sessionIdMeta = const VerificationMeta(
    'sessionId',
  );
  @override
  late final GeneratedColumn<String> sessionId = GeneratedColumn<String>(
    'session_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _failureReasonMeta = const VerificationMeta(
    'failureReason',
  );
  @override
  late final GeneratedColumn<String> failureReason = GeneratedColumn<String>(
    'failure_reason',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _reviewDispositionMeta = const VerificationMeta(
    'reviewDisposition',
  );
  @override
  late final GeneratedColumn<String> reviewDisposition =
      GeneratedColumn<String>(
        'review_disposition',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
        defaultValue: const Constant('accepted'),
      );
  static const VerificationMeta _reviewDispositionUpdatedAtMeta =
      const VerificationMeta('reviewDispositionUpdatedAt');
  @override
  late final GeneratedColumn<DateTime> reviewDispositionUpdatedAt =
      GeneratedColumn<DateTime>(
        'review_disposition_updated_at',
        aliasedName,
        true,
        type: DriftSqlType.dateTime,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _configurationBasisSourceIdMeta =
      const VerificationMeta('configurationBasisSourceId');
  @override
  late final GeneratedColumn<String> configurationBasisSourceId =
      GeneratedColumn<String>(
        'configuration_basis_source_id',
        aliasedName,
        true,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _preparationSecondsMeta =
      const VerificationMeta('preparationSeconds');
  @override
  late final GeneratedColumn<int> preparationSeconds = GeneratedColumn<int>(
    'preparation_seconds',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    userId,
    id,
    taskId,
    mode,
    durationSeconds,
    startedAt,
    endsAt,
    status,
    settledAt,
    sessionId,
    failureReason,
    updatedAt,
    reviewDisposition,
    reviewDispositionUpdatedAt,
    configurationBasisSourceId,
    preparationSeconds,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'focus_appointments';
  @override
  VerificationContext validateIntegrity(
    Insertable<FocusAppointment> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('user_id')) {
      context.handle(
        _userIdMeta,
        userId.isAcceptableOrUnknown(data['user_id']!, _userIdMeta),
      );
    } else if (isInserting) {
      context.missing(_userIdMeta);
    }
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('task_id')) {
      context.handle(
        _taskIdMeta,
        taskId.isAcceptableOrUnknown(data['task_id']!, _taskIdMeta),
      );
    } else if (isInserting) {
      context.missing(_taskIdMeta);
    }
    if (data.containsKey('mode')) {
      context.handle(
        _modeMeta,
        mode.isAcceptableOrUnknown(data['mode']!, _modeMeta),
      );
    } else if (isInserting) {
      context.missing(_modeMeta);
    }
    if (data.containsKey('duration_seconds')) {
      context.handle(
        _durationSecondsMeta,
        durationSeconds.isAcceptableOrUnknown(
          data['duration_seconds']!,
          _durationSecondsMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_durationSecondsMeta);
    }
    if (data.containsKey('started_at')) {
      context.handle(
        _startedAtMeta,
        startedAt.isAcceptableOrUnknown(data['started_at']!, _startedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_startedAtMeta);
    }
    if (data.containsKey('ends_at')) {
      context.handle(
        _endsAtMeta,
        endsAt.isAcceptableOrUnknown(data['ends_at']!, _endsAtMeta),
      );
    } else if (isInserting) {
      context.missing(_endsAtMeta);
    }
    if (data.containsKey('status')) {
      context.handle(
        _statusMeta,
        status.isAcceptableOrUnknown(data['status']!, _statusMeta),
      );
    } else if (isInserting) {
      context.missing(_statusMeta);
    }
    if (data.containsKey('settled_at')) {
      context.handle(
        _settledAtMeta,
        settledAt.isAcceptableOrUnknown(data['settled_at']!, _settledAtMeta),
      );
    }
    if (data.containsKey('session_id')) {
      context.handle(
        _sessionIdMeta,
        sessionId.isAcceptableOrUnknown(data['session_id']!, _sessionIdMeta),
      );
    }
    if (data.containsKey('failure_reason')) {
      context.handle(
        _failureReasonMeta,
        failureReason.isAcceptableOrUnknown(
          data['failure_reason']!,
          _failureReasonMeta,
        ),
      );
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    if (data.containsKey('review_disposition')) {
      context.handle(
        _reviewDispositionMeta,
        reviewDisposition.isAcceptableOrUnknown(
          data['review_disposition']!,
          _reviewDispositionMeta,
        ),
      );
    }
    if (data.containsKey('review_disposition_updated_at')) {
      context.handle(
        _reviewDispositionUpdatedAtMeta,
        reviewDispositionUpdatedAt.isAcceptableOrUnknown(
          data['review_disposition_updated_at']!,
          _reviewDispositionUpdatedAtMeta,
        ),
      );
    }
    if (data.containsKey('configuration_basis_source_id')) {
      context.handle(
        _configurationBasisSourceIdMeta,
        configurationBasisSourceId.isAcceptableOrUnknown(
          data['configuration_basis_source_id']!,
          _configurationBasisSourceIdMeta,
        ),
      );
    }
    if (data.containsKey('preparation_seconds')) {
      context.handle(
        _preparationSecondsMeta,
        preparationSeconds.isAcceptableOrUnknown(
          data['preparation_seconds']!,
          _preparationSecondsMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {userId, id};
  @override
  FocusAppointment map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return FocusAppointment(
      userId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}user_id'],
      )!,
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      taskId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}task_id'],
      )!,
      mode: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}mode'],
      )!,
      durationSeconds: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}duration_seconds'],
      )!,
      startedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}started_at'],
      )!,
      endsAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}ends_at'],
      )!,
      status: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}status'],
      )!,
      settledAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}settled_at'],
      ),
      sessionId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}session_id'],
      ),
      failureReason: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}failure_reason'],
      ),
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
      reviewDisposition: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}review_disposition'],
      )!,
      reviewDispositionUpdatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}review_disposition_updated_at'],
      ),
      configurationBasisSourceId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}configuration_basis_source_id'],
      ),
      preparationSeconds: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}preparation_seconds'],
      ),
    );
  }

  @override
  $FocusAppointmentsTable createAlias(String alias) {
    return $FocusAppointmentsTable(attachedDatabase, alias);
  }
}

class FocusAppointment extends DataClass
    implements Insertable<FocusAppointment> {
  final String userId;
  final String id;
  final String taskId;
  final String mode;
  final int durationSeconds;
  final DateTime startedAt;
  final DateTime endsAt;
  final String status;
  final DateTime? settledAt;
  final String? sessionId;
  final String? failureReason;
  final DateTime updatedAt;
  final String reviewDisposition;
  final DateTime? reviewDispositionUpdatedAt;
  final String? configurationBasisSourceId;

  /// 本场显式存储的预约准备时长（秒）。旧记录为 `null`，读取时沿用
  /// 已存的 start/end 边界，不重算也不延后正在进行的预约。
  final int? preparationSeconds;
  const FocusAppointment({
    required this.userId,
    required this.id,
    required this.taskId,
    required this.mode,
    required this.durationSeconds,
    required this.startedAt,
    required this.endsAt,
    required this.status,
    this.settledAt,
    this.sessionId,
    this.failureReason,
    required this.updatedAt,
    required this.reviewDisposition,
    this.reviewDispositionUpdatedAt,
    this.configurationBasisSourceId,
    this.preparationSeconds,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['user_id'] = Variable<String>(userId);
    map['id'] = Variable<String>(id);
    map['task_id'] = Variable<String>(taskId);
    map['mode'] = Variable<String>(mode);
    map['duration_seconds'] = Variable<int>(durationSeconds);
    map['started_at'] = Variable<DateTime>(startedAt);
    map['ends_at'] = Variable<DateTime>(endsAt);
    map['status'] = Variable<String>(status);
    if (!nullToAbsent || settledAt != null) {
      map['settled_at'] = Variable<DateTime>(settledAt);
    }
    if (!nullToAbsent || sessionId != null) {
      map['session_id'] = Variable<String>(sessionId);
    }
    if (!nullToAbsent || failureReason != null) {
      map['failure_reason'] = Variable<String>(failureReason);
    }
    map['updated_at'] = Variable<DateTime>(updatedAt);
    map['review_disposition'] = Variable<String>(reviewDisposition);
    if (!nullToAbsent || reviewDispositionUpdatedAt != null) {
      map['review_disposition_updated_at'] = Variable<DateTime>(
        reviewDispositionUpdatedAt,
      );
    }
    if (!nullToAbsent || configurationBasisSourceId != null) {
      map['configuration_basis_source_id'] = Variable<String>(
        configurationBasisSourceId,
      );
    }
    if (!nullToAbsent || preparationSeconds != null) {
      map['preparation_seconds'] = Variable<int>(preparationSeconds);
    }
    return map;
  }

  FocusAppointmentsCompanion toCompanion(bool nullToAbsent) {
    return FocusAppointmentsCompanion(
      userId: Value(userId),
      id: Value(id),
      taskId: Value(taskId),
      mode: Value(mode),
      durationSeconds: Value(durationSeconds),
      startedAt: Value(startedAt),
      endsAt: Value(endsAt),
      status: Value(status),
      settledAt: settledAt == null && nullToAbsent
          ? const Value.absent()
          : Value(settledAt),
      sessionId: sessionId == null && nullToAbsent
          ? const Value.absent()
          : Value(sessionId),
      failureReason: failureReason == null && nullToAbsent
          ? const Value.absent()
          : Value(failureReason),
      updatedAt: Value(updatedAt),
      reviewDisposition: Value(reviewDisposition),
      reviewDispositionUpdatedAt:
          reviewDispositionUpdatedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(reviewDispositionUpdatedAt),
      configurationBasisSourceId:
          configurationBasisSourceId == null && nullToAbsent
          ? const Value.absent()
          : Value(configurationBasisSourceId),
      preparationSeconds: preparationSeconds == null && nullToAbsent
          ? const Value.absent()
          : Value(preparationSeconds),
    );
  }

  factory FocusAppointment.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return FocusAppointment(
      userId: serializer.fromJson<String>(json['userId']),
      id: serializer.fromJson<String>(json['id']),
      taskId: serializer.fromJson<String>(json['taskId']),
      mode: serializer.fromJson<String>(json['mode']),
      durationSeconds: serializer.fromJson<int>(json['durationSeconds']),
      startedAt: serializer.fromJson<DateTime>(json['startedAt']),
      endsAt: serializer.fromJson<DateTime>(json['endsAt']),
      status: serializer.fromJson<String>(json['status']),
      settledAt: serializer.fromJson<DateTime?>(json['settledAt']),
      sessionId: serializer.fromJson<String?>(json['sessionId']),
      failureReason: serializer.fromJson<String?>(json['failureReason']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
      reviewDisposition: serializer.fromJson<String>(json['reviewDisposition']),
      reviewDispositionUpdatedAt: serializer.fromJson<DateTime?>(
        json['reviewDispositionUpdatedAt'],
      ),
      configurationBasisSourceId: serializer.fromJson<String?>(
        json['configurationBasisSourceId'],
      ),
      preparationSeconds: serializer.fromJson<int?>(json['preparationSeconds']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'userId': serializer.toJson<String>(userId),
      'id': serializer.toJson<String>(id),
      'taskId': serializer.toJson<String>(taskId),
      'mode': serializer.toJson<String>(mode),
      'durationSeconds': serializer.toJson<int>(durationSeconds),
      'startedAt': serializer.toJson<DateTime>(startedAt),
      'endsAt': serializer.toJson<DateTime>(endsAt),
      'status': serializer.toJson<String>(status),
      'settledAt': serializer.toJson<DateTime?>(settledAt),
      'sessionId': serializer.toJson<String?>(sessionId),
      'failureReason': serializer.toJson<String?>(failureReason),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
      'reviewDisposition': serializer.toJson<String>(reviewDisposition),
      'reviewDispositionUpdatedAt': serializer.toJson<DateTime?>(
        reviewDispositionUpdatedAt,
      ),
      'configurationBasisSourceId': serializer.toJson<String?>(
        configurationBasisSourceId,
      ),
      'preparationSeconds': serializer.toJson<int?>(preparationSeconds),
    };
  }

  FocusAppointment copyWith({
    String? userId,
    String? id,
    String? taskId,
    String? mode,
    int? durationSeconds,
    DateTime? startedAt,
    DateTime? endsAt,
    String? status,
    Value<DateTime?> settledAt = const Value.absent(),
    Value<String?> sessionId = const Value.absent(),
    Value<String?> failureReason = const Value.absent(),
    DateTime? updatedAt,
    String? reviewDisposition,
    Value<DateTime?> reviewDispositionUpdatedAt = const Value.absent(),
    Value<String?> configurationBasisSourceId = const Value.absent(),
    Value<int?> preparationSeconds = const Value.absent(),
  }) => FocusAppointment(
    userId: userId ?? this.userId,
    id: id ?? this.id,
    taskId: taskId ?? this.taskId,
    mode: mode ?? this.mode,
    durationSeconds: durationSeconds ?? this.durationSeconds,
    startedAt: startedAt ?? this.startedAt,
    endsAt: endsAt ?? this.endsAt,
    status: status ?? this.status,
    settledAt: settledAt.present ? settledAt.value : this.settledAt,
    sessionId: sessionId.present ? sessionId.value : this.sessionId,
    failureReason: failureReason.present
        ? failureReason.value
        : this.failureReason,
    updatedAt: updatedAt ?? this.updatedAt,
    reviewDisposition: reviewDisposition ?? this.reviewDisposition,
    reviewDispositionUpdatedAt: reviewDispositionUpdatedAt.present
        ? reviewDispositionUpdatedAt.value
        : this.reviewDispositionUpdatedAt,
    configurationBasisSourceId: configurationBasisSourceId.present
        ? configurationBasisSourceId.value
        : this.configurationBasisSourceId,
    preparationSeconds: preparationSeconds.present
        ? preparationSeconds.value
        : this.preparationSeconds,
  );
  FocusAppointment copyWithCompanion(FocusAppointmentsCompanion data) {
    return FocusAppointment(
      userId: data.userId.present ? data.userId.value : this.userId,
      id: data.id.present ? data.id.value : this.id,
      taskId: data.taskId.present ? data.taskId.value : this.taskId,
      mode: data.mode.present ? data.mode.value : this.mode,
      durationSeconds: data.durationSeconds.present
          ? data.durationSeconds.value
          : this.durationSeconds,
      startedAt: data.startedAt.present ? data.startedAt.value : this.startedAt,
      endsAt: data.endsAt.present ? data.endsAt.value : this.endsAt,
      status: data.status.present ? data.status.value : this.status,
      settledAt: data.settledAt.present ? data.settledAt.value : this.settledAt,
      sessionId: data.sessionId.present ? data.sessionId.value : this.sessionId,
      failureReason: data.failureReason.present
          ? data.failureReason.value
          : this.failureReason,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      reviewDisposition: data.reviewDisposition.present
          ? data.reviewDisposition.value
          : this.reviewDisposition,
      reviewDispositionUpdatedAt: data.reviewDispositionUpdatedAt.present
          ? data.reviewDispositionUpdatedAt.value
          : this.reviewDispositionUpdatedAt,
      configurationBasisSourceId: data.configurationBasisSourceId.present
          ? data.configurationBasisSourceId.value
          : this.configurationBasisSourceId,
      preparationSeconds: data.preparationSeconds.present
          ? data.preparationSeconds.value
          : this.preparationSeconds,
    );
  }

  @override
  String toString() {
    return (StringBuffer('FocusAppointment(')
          ..write('userId: $userId, ')
          ..write('id: $id, ')
          ..write('taskId: $taskId, ')
          ..write('mode: $mode, ')
          ..write('durationSeconds: $durationSeconds, ')
          ..write('startedAt: $startedAt, ')
          ..write('endsAt: $endsAt, ')
          ..write('status: $status, ')
          ..write('settledAt: $settledAt, ')
          ..write('sessionId: $sessionId, ')
          ..write('failureReason: $failureReason, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('reviewDisposition: $reviewDisposition, ')
          ..write('reviewDispositionUpdatedAt: $reviewDispositionUpdatedAt, ')
          ..write('configurationBasisSourceId: $configurationBasisSourceId, ')
          ..write('preparationSeconds: $preparationSeconds')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    userId,
    id,
    taskId,
    mode,
    durationSeconds,
    startedAt,
    endsAt,
    status,
    settledAt,
    sessionId,
    failureReason,
    updatedAt,
    reviewDisposition,
    reviewDispositionUpdatedAt,
    configurationBasisSourceId,
    preparationSeconds,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is FocusAppointment &&
          other.userId == this.userId &&
          other.id == this.id &&
          other.taskId == this.taskId &&
          other.mode == this.mode &&
          other.durationSeconds == this.durationSeconds &&
          other.startedAt == this.startedAt &&
          other.endsAt == this.endsAt &&
          other.status == this.status &&
          other.settledAt == this.settledAt &&
          other.sessionId == this.sessionId &&
          other.failureReason == this.failureReason &&
          other.updatedAt == this.updatedAt &&
          other.reviewDisposition == this.reviewDisposition &&
          other.reviewDispositionUpdatedAt == this.reviewDispositionUpdatedAt &&
          other.configurationBasisSourceId == this.configurationBasisSourceId &&
          other.preparationSeconds == this.preparationSeconds);
}

class FocusAppointmentsCompanion extends UpdateCompanion<FocusAppointment> {
  final Value<String> userId;
  final Value<String> id;
  final Value<String> taskId;
  final Value<String> mode;
  final Value<int> durationSeconds;
  final Value<DateTime> startedAt;
  final Value<DateTime> endsAt;
  final Value<String> status;
  final Value<DateTime?> settledAt;
  final Value<String?> sessionId;
  final Value<String?> failureReason;
  final Value<DateTime> updatedAt;
  final Value<String> reviewDisposition;
  final Value<DateTime?> reviewDispositionUpdatedAt;
  final Value<String?> configurationBasisSourceId;
  final Value<int?> preparationSeconds;
  final Value<int> rowid;
  const FocusAppointmentsCompanion({
    this.userId = const Value.absent(),
    this.id = const Value.absent(),
    this.taskId = const Value.absent(),
    this.mode = const Value.absent(),
    this.durationSeconds = const Value.absent(),
    this.startedAt = const Value.absent(),
    this.endsAt = const Value.absent(),
    this.status = const Value.absent(),
    this.settledAt = const Value.absent(),
    this.sessionId = const Value.absent(),
    this.failureReason = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.reviewDisposition = const Value.absent(),
    this.reviewDispositionUpdatedAt = const Value.absent(),
    this.configurationBasisSourceId = const Value.absent(),
    this.preparationSeconds = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  FocusAppointmentsCompanion.insert({
    required String userId,
    required String id,
    required String taskId,
    required String mode,
    required int durationSeconds,
    required DateTime startedAt,
    required DateTime endsAt,
    required String status,
    this.settledAt = const Value.absent(),
    this.sessionId = const Value.absent(),
    this.failureReason = const Value.absent(),
    required DateTime updatedAt,
    this.reviewDisposition = const Value.absent(),
    this.reviewDispositionUpdatedAt = const Value.absent(),
    this.configurationBasisSourceId = const Value.absent(),
    this.preparationSeconds = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : userId = Value(userId),
       id = Value(id),
       taskId = Value(taskId),
       mode = Value(mode),
       durationSeconds = Value(durationSeconds),
       startedAt = Value(startedAt),
       endsAt = Value(endsAt),
       status = Value(status),
       updatedAt = Value(updatedAt);
  static Insertable<FocusAppointment> custom({
    Expression<String>? userId,
    Expression<String>? id,
    Expression<String>? taskId,
    Expression<String>? mode,
    Expression<int>? durationSeconds,
    Expression<DateTime>? startedAt,
    Expression<DateTime>? endsAt,
    Expression<String>? status,
    Expression<DateTime>? settledAt,
    Expression<String>? sessionId,
    Expression<String>? failureReason,
    Expression<DateTime>? updatedAt,
    Expression<String>? reviewDisposition,
    Expression<DateTime>? reviewDispositionUpdatedAt,
    Expression<String>? configurationBasisSourceId,
    Expression<int>? preparationSeconds,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (userId != null) 'user_id': userId,
      if (id != null) 'id': id,
      if (taskId != null) 'task_id': taskId,
      if (mode != null) 'mode': mode,
      if (durationSeconds != null) 'duration_seconds': durationSeconds,
      if (startedAt != null) 'started_at': startedAt,
      if (endsAt != null) 'ends_at': endsAt,
      if (status != null) 'status': status,
      if (settledAt != null) 'settled_at': settledAt,
      if (sessionId != null) 'session_id': sessionId,
      if (failureReason != null) 'failure_reason': failureReason,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (reviewDisposition != null) 'review_disposition': reviewDisposition,
      if (reviewDispositionUpdatedAt != null)
        'review_disposition_updated_at': reviewDispositionUpdatedAt,
      if (configurationBasisSourceId != null)
        'configuration_basis_source_id': configurationBasisSourceId,
      if (preparationSeconds != null) 'preparation_seconds': preparationSeconds,
      if (rowid != null) 'rowid': rowid,
    });
  }

  FocusAppointmentsCompanion copyWith({
    Value<String>? userId,
    Value<String>? id,
    Value<String>? taskId,
    Value<String>? mode,
    Value<int>? durationSeconds,
    Value<DateTime>? startedAt,
    Value<DateTime>? endsAt,
    Value<String>? status,
    Value<DateTime?>? settledAt,
    Value<String?>? sessionId,
    Value<String?>? failureReason,
    Value<DateTime>? updatedAt,
    Value<String>? reviewDisposition,
    Value<DateTime?>? reviewDispositionUpdatedAt,
    Value<String?>? configurationBasisSourceId,
    Value<int?>? preparationSeconds,
    Value<int>? rowid,
  }) {
    return FocusAppointmentsCompanion(
      userId: userId ?? this.userId,
      id: id ?? this.id,
      taskId: taskId ?? this.taskId,
      mode: mode ?? this.mode,
      durationSeconds: durationSeconds ?? this.durationSeconds,
      startedAt: startedAt ?? this.startedAt,
      endsAt: endsAt ?? this.endsAt,
      status: status ?? this.status,
      settledAt: settledAt ?? this.settledAt,
      sessionId: sessionId ?? this.sessionId,
      failureReason: failureReason ?? this.failureReason,
      updatedAt: updatedAt ?? this.updatedAt,
      reviewDisposition: reviewDisposition ?? this.reviewDisposition,
      reviewDispositionUpdatedAt:
          reviewDispositionUpdatedAt ?? this.reviewDispositionUpdatedAt,
      configurationBasisSourceId:
          configurationBasisSourceId ?? this.configurationBasisSourceId,
      preparationSeconds: preparationSeconds ?? this.preparationSeconds,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (userId.present) {
      map['user_id'] = Variable<String>(userId.value);
    }
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (taskId.present) {
      map['task_id'] = Variable<String>(taskId.value);
    }
    if (mode.present) {
      map['mode'] = Variable<String>(mode.value);
    }
    if (durationSeconds.present) {
      map['duration_seconds'] = Variable<int>(durationSeconds.value);
    }
    if (startedAt.present) {
      map['started_at'] = Variable<DateTime>(startedAt.value);
    }
    if (endsAt.present) {
      map['ends_at'] = Variable<DateTime>(endsAt.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (settledAt.present) {
      map['settled_at'] = Variable<DateTime>(settledAt.value);
    }
    if (sessionId.present) {
      map['session_id'] = Variable<String>(sessionId.value);
    }
    if (failureReason.present) {
      map['failure_reason'] = Variable<String>(failureReason.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (reviewDisposition.present) {
      map['review_disposition'] = Variable<String>(reviewDisposition.value);
    }
    if (reviewDispositionUpdatedAt.present) {
      map['review_disposition_updated_at'] = Variable<DateTime>(
        reviewDispositionUpdatedAt.value,
      );
    }
    if (configurationBasisSourceId.present) {
      map['configuration_basis_source_id'] = Variable<String>(
        configurationBasisSourceId.value,
      );
    }
    if (preparationSeconds.present) {
      map['preparation_seconds'] = Variable<int>(preparationSeconds.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('FocusAppointmentsCompanion(')
          ..write('userId: $userId, ')
          ..write('id: $id, ')
          ..write('taskId: $taskId, ')
          ..write('mode: $mode, ')
          ..write('durationSeconds: $durationSeconds, ')
          ..write('startedAt: $startedAt, ')
          ..write('endsAt: $endsAt, ')
          ..write('status: $status, ')
          ..write('settledAt: $settledAt, ')
          ..write('sessionId: $sessionId, ')
          ..write('failureReason: $failureReason, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('reviewDisposition: $reviewDisposition, ')
          ..write('reviewDispositionUpdatedAt: $reviewDispositionUpdatedAt, ')
          ..write('configurationBasisSourceId: $configurationBasisSourceId, ')
          ..write('preparationSeconds: $preparationSeconds, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $AppointmentChainRecordsTable extends AppointmentChainRecords
    with TableInfo<$AppointmentChainRecordsTable, AppointmentChainRecord> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $AppointmentChainRecordsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _userIdMeta = const VerificationMeta('userId');
  @override
  late final GeneratedColumn<String> userId = GeneratedColumn<String>(
    'user_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _currentConsecutiveMeta =
      const VerificationMeta('currentConsecutive');
  @override
  late final GeneratedColumn<int> currentConsecutive = GeneratedColumn<int>(
    'current_consecutive',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _bestConsecutiveMeta = const VerificationMeta(
    'bestConsecutive',
  );
  @override
  late final GeneratedColumn<int> bestConsecutive = GeneratedColumn<int>(
    'best_consecutive',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    userId,
    currentConsecutive,
    bestConsecutive,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'appointment_chain_records';
  @override
  VerificationContext validateIntegrity(
    Insertable<AppointmentChainRecord> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('user_id')) {
      context.handle(
        _userIdMeta,
        userId.isAcceptableOrUnknown(data['user_id']!, _userIdMeta),
      );
    } else if (isInserting) {
      context.missing(_userIdMeta);
    }
    if (data.containsKey('current_consecutive')) {
      context.handle(
        _currentConsecutiveMeta,
        currentConsecutive.isAcceptableOrUnknown(
          data['current_consecutive']!,
          _currentConsecutiveMeta,
        ),
      );
    }
    if (data.containsKey('best_consecutive')) {
      context.handle(
        _bestConsecutiveMeta,
        bestConsecutive.isAcceptableOrUnknown(
          data['best_consecutive']!,
          _bestConsecutiveMeta,
        ),
      );
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {userId};
  @override
  AppointmentChainRecord map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return AppointmentChainRecord(
      userId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}user_id'],
      )!,
      currentConsecutive: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}current_consecutive'],
      )!,
      bestConsecutive: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}best_consecutive'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $AppointmentChainRecordsTable createAlias(String alias) {
    return $AppointmentChainRecordsTable(attachedDatabase, alias);
  }
}

class AppointmentChainRecord extends DataClass
    implements Insertable<AppointmentChainRecord> {
  final String userId;
  final int currentConsecutive;
  final int bestConsecutive;
  final DateTime updatedAt;
  const AppointmentChainRecord({
    required this.userId,
    required this.currentConsecutive,
    required this.bestConsecutive,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['user_id'] = Variable<String>(userId);
    map['current_consecutive'] = Variable<int>(currentConsecutive);
    map['best_consecutive'] = Variable<int>(bestConsecutive);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    return map;
  }

  AppointmentChainRecordsCompanion toCompanion(bool nullToAbsent) {
    return AppointmentChainRecordsCompanion(
      userId: Value(userId),
      currentConsecutive: Value(currentConsecutive),
      bestConsecutive: Value(bestConsecutive),
      updatedAt: Value(updatedAt),
    );
  }

  factory AppointmentChainRecord.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return AppointmentChainRecord(
      userId: serializer.fromJson<String>(json['userId']),
      currentConsecutive: serializer.fromJson<int>(json['currentConsecutive']),
      bestConsecutive: serializer.fromJson<int>(json['bestConsecutive']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'userId': serializer.toJson<String>(userId),
      'currentConsecutive': serializer.toJson<int>(currentConsecutive),
      'bestConsecutive': serializer.toJson<int>(bestConsecutive),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
    };
  }

  AppointmentChainRecord copyWith({
    String? userId,
    int? currentConsecutive,
    int? bestConsecutive,
    DateTime? updatedAt,
  }) => AppointmentChainRecord(
    userId: userId ?? this.userId,
    currentConsecutive: currentConsecutive ?? this.currentConsecutive,
    bestConsecutive: bestConsecutive ?? this.bestConsecutive,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  AppointmentChainRecord copyWithCompanion(
    AppointmentChainRecordsCompanion data,
  ) {
    return AppointmentChainRecord(
      userId: data.userId.present ? data.userId.value : this.userId,
      currentConsecutive: data.currentConsecutive.present
          ? data.currentConsecutive.value
          : this.currentConsecutive,
      bestConsecutive: data.bestConsecutive.present
          ? data.bestConsecutive.value
          : this.bestConsecutive,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('AppointmentChainRecord(')
          ..write('userId: $userId, ')
          ..write('currentConsecutive: $currentConsecutive, ')
          ..write('bestConsecutive: $bestConsecutive, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(userId, currentConsecutive, bestConsecutive, updatedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is AppointmentChainRecord &&
          other.userId == this.userId &&
          other.currentConsecutive == this.currentConsecutive &&
          other.bestConsecutive == this.bestConsecutive &&
          other.updatedAt == this.updatedAt);
}

class AppointmentChainRecordsCompanion
    extends UpdateCompanion<AppointmentChainRecord> {
  final Value<String> userId;
  final Value<int> currentConsecutive;
  final Value<int> bestConsecutive;
  final Value<DateTime> updatedAt;
  final Value<int> rowid;
  const AppointmentChainRecordsCompanion({
    this.userId = const Value.absent(),
    this.currentConsecutive = const Value.absent(),
    this.bestConsecutive = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  AppointmentChainRecordsCompanion.insert({
    required String userId,
    this.currentConsecutive = const Value.absent(),
    this.bestConsecutive = const Value.absent(),
    required DateTime updatedAt,
    this.rowid = const Value.absent(),
  }) : userId = Value(userId),
       updatedAt = Value(updatedAt);
  static Insertable<AppointmentChainRecord> custom({
    Expression<String>? userId,
    Expression<int>? currentConsecutive,
    Expression<int>? bestConsecutive,
    Expression<DateTime>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (userId != null) 'user_id': userId,
      if (currentConsecutive != null) 'current_consecutive': currentConsecutive,
      if (bestConsecutive != null) 'best_consecutive': bestConsecutive,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  AppointmentChainRecordsCompanion copyWith({
    Value<String>? userId,
    Value<int>? currentConsecutive,
    Value<int>? bestConsecutive,
    Value<DateTime>? updatedAt,
    Value<int>? rowid,
  }) {
    return AppointmentChainRecordsCompanion(
      userId: userId ?? this.userId,
      currentConsecutive: currentConsecutive ?? this.currentConsecutive,
      bestConsecutive: bestConsecutive ?? this.bestConsecutive,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (userId.present) {
      map['user_id'] = Variable<String>(userId.value);
    }
    if (currentConsecutive.present) {
      map['current_consecutive'] = Variable<int>(currentConsecutive.value);
    }
    if (bestConsecutive.present) {
      map['best_consecutive'] = Variable<int>(bestConsecutive.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('AppointmentChainRecordsCompanion(')
          ..write('userId: $userId, ')
          ..write('currentConsecutive: $currentConsecutive, ')
          ..write('bestConsecutive: $bestConsecutive, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $FocusSourceDevicesTable extends FocusSourceDevices
    with TableInfo<$FocusSourceDevicesTable, FocusSourceDevice> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $FocusSourceDevicesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _userIdMeta = const VerificationMeta('userId');
  @override
  late final GeneratedColumn<String> userId = GeneratedColumn<String>(
    'user_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _deviceIdMeta = const VerificationMeta(
    'deviceId',
  );
  @override
  late final GeneratedColumn<String> deviceId = GeneratedColumn<String>(
    'device_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [userId, deviceId];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'focus_source_devices';
  @override
  VerificationContext validateIntegrity(
    Insertable<FocusSourceDevice> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('user_id')) {
      context.handle(
        _userIdMeta,
        userId.isAcceptableOrUnknown(data['user_id']!, _userIdMeta),
      );
    } else if (isInserting) {
      context.missing(_userIdMeta);
    }
    if (data.containsKey('device_id')) {
      context.handle(
        _deviceIdMeta,
        deviceId.isAcceptableOrUnknown(data['device_id']!, _deviceIdMeta),
      );
    } else if (isInserting) {
      context.missing(_deviceIdMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {userId};
  @override
  FocusSourceDevice map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return FocusSourceDevice(
      userId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}user_id'],
      )!,
      deviceId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}device_id'],
      )!,
    );
  }

  @override
  $FocusSourceDevicesTable createAlias(String alias) {
    return $FocusSourceDevicesTable(attachedDatabase, alias);
  }
}

class FocusSourceDevice extends DataClass
    implements Insertable<FocusSourceDevice> {
  final String userId;
  final String deviceId;
  const FocusSourceDevice({required this.userId, required this.deviceId});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['user_id'] = Variable<String>(userId);
    map['device_id'] = Variable<String>(deviceId);
    return map;
  }

  FocusSourceDevicesCompanion toCompanion(bool nullToAbsent) {
    return FocusSourceDevicesCompanion(
      userId: Value(userId),
      deviceId: Value(deviceId),
    );
  }

  factory FocusSourceDevice.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return FocusSourceDevice(
      userId: serializer.fromJson<String>(json['userId']),
      deviceId: serializer.fromJson<String>(json['deviceId']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'userId': serializer.toJson<String>(userId),
      'deviceId': serializer.toJson<String>(deviceId),
    };
  }

  FocusSourceDevice copyWith({String? userId, String? deviceId}) =>
      FocusSourceDevice(
        userId: userId ?? this.userId,
        deviceId: deviceId ?? this.deviceId,
      );
  FocusSourceDevice copyWithCompanion(FocusSourceDevicesCompanion data) {
    return FocusSourceDevice(
      userId: data.userId.present ? data.userId.value : this.userId,
      deviceId: data.deviceId.present ? data.deviceId.value : this.deviceId,
    );
  }

  @override
  String toString() {
    return (StringBuffer('FocusSourceDevice(')
          ..write('userId: $userId, ')
          ..write('deviceId: $deviceId')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(userId, deviceId);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is FocusSourceDevice &&
          other.userId == this.userId &&
          other.deviceId == this.deviceId);
}

class FocusSourceDevicesCompanion extends UpdateCompanion<FocusSourceDevice> {
  final Value<String> userId;
  final Value<String> deviceId;
  final Value<int> rowid;
  const FocusSourceDevicesCompanion({
    this.userId = const Value.absent(),
    this.deviceId = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  FocusSourceDevicesCompanion.insert({
    required String userId,
    required String deviceId,
    this.rowid = const Value.absent(),
  }) : userId = Value(userId),
       deviceId = Value(deviceId);
  static Insertable<FocusSourceDevice> custom({
    Expression<String>? userId,
    Expression<String>? deviceId,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (userId != null) 'user_id': userId,
      if (deviceId != null) 'device_id': deviceId,
      if (rowid != null) 'rowid': rowid,
    });
  }

  FocusSourceDevicesCompanion copyWith({
    Value<String>? userId,
    Value<String>? deviceId,
    Value<int>? rowid,
  }) {
    return FocusSourceDevicesCompanion(
      userId: userId ?? this.userId,
      deviceId: deviceId ?? this.deviceId,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (userId.present) {
      map['user_id'] = Variable<String>(userId.value);
    }
    if (deviceId.present) {
      map['device_id'] = Variable<String>(deviceId.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('FocusSourceDevicesCompanion(')
          ..write('userId: $userId, ')
          ..write('deviceId: $deviceId, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $FocusSyncSourcesTable extends FocusSyncSources
    with TableInfo<$FocusSyncSourcesTable, FocusSyncSource> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $FocusSyncSourcesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _userIdMeta = const VerificationMeta('userId');
  @override
  late final GeneratedColumn<String> userId = GeneratedColumn<String>(
    'user_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sourceIdMeta = const VerificationMeta(
    'sourceId',
  );
  @override
  late final GeneratedColumn<String> sourceId = GeneratedColumn<String>(
    'source_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _deviceIdMeta = const VerificationMeta(
    'deviceId',
  );
  @override
  late final GeneratedColumn<String> deviceId = GeneratedColumn<String>(
    'device_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _entityTypeMeta = const VerificationMeta(
    'entityType',
  );
  @override
  late final GeneratedColumn<String> entityType = GeneratedColumn<String>(
    'entity_type',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _entityIdMeta = const VerificationMeta(
    'entityId',
  );
  @override
  late final GeneratedColumn<String> entityId = GeneratedColumn<String>(
    'entity_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _parentSourceIdMeta = const VerificationMeta(
    'parentSourceId',
  );
  @override
  late final GeneratedColumn<String> parentSourceId = GeneratedColumn<String>(
    'parent_source_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _parentSourceIdsMeta = const VerificationMeta(
    'parentSourceIds',
  );
  @override
  late final GeneratedColumn<String> parentSourceIds = GeneratedColumn<String>(
    'parent_source_ids',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('[]'),
  );
  static const VerificationMeta _occurredAtMeta = const VerificationMeta(
    'occurredAt',
  );
  @override
  late final GeneratedColumn<DateTime> occurredAt = GeneratedColumn<DateTime>(
    'occurred_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _payloadMeta = const VerificationMeta(
    'payload',
  );
  @override
  late final GeneratedColumn<String> payload = GeneratedColumn<String>(
    'payload',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    userId,
    sourceId,
    deviceId,
    entityType,
    entityId,
    parentSourceId,
    parentSourceIds,
    occurredAt,
    payload,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'focus_sync_sources';
  @override
  VerificationContext validateIntegrity(
    Insertable<FocusSyncSource> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('user_id')) {
      context.handle(
        _userIdMeta,
        userId.isAcceptableOrUnknown(data['user_id']!, _userIdMeta),
      );
    } else if (isInserting) {
      context.missing(_userIdMeta);
    }
    if (data.containsKey('source_id')) {
      context.handle(
        _sourceIdMeta,
        sourceId.isAcceptableOrUnknown(data['source_id']!, _sourceIdMeta),
      );
    } else if (isInserting) {
      context.missing(_sourceIdMeta);
    }
    if (data.containsKey('device_id')) {
      context.handle(
        _deviceIdMeta,
        deviceId.isAcceptableOrUnknown(data['device_id']!, _deviceIdMeta),
      );
    } else if (isInserting) {
      context.missing(_deviceIdMeta);
    }
    if (data.containsKey('entity_type')) {
      context.handle(
        _entityTypeMeta,
        entityType.isAcceptableOrUnknown(data['entity_type']!, _entityTypeMeta),
      );
    } else if (isInserting) {
      context.missing(_entityTypeMeta);
    }
    if (data.containsKey('entity_id')) {
      context.handle(
        _entityIdMeta,
        entityId.isAcceptableOrUnknown(data['entity_id']!, _entityIdMeta),
      );
    } else if (isInserting) {
      context.missing(_entityIdMeta);
    }
    if (data.containsKey('parent_source_id')) {
      context.handle(
        _parentSourceIdMeta,
        parentSourceId.isAcceptableOrUnknown(
          data['parent_source_id']!,
          _parentSourceIdMeta,
        ),
      );
    }
    if (data.containsKey('parent_source_ids')) {
      context.handle(
        _parentSourceIdsMeta,
        parentSourceIds.isAcceptableOrUnknown(
          data['parent_source_ids']!,
          _parentSourceIdsMeta,
        ),
      );
    }
    if (data.containsKey('occurred_at')) {
      context.handle(
        _occurredAtMeta,
        occurredAt.isAcceptableOrUnknown(data['occurred_at']!, _occurredAtMeta),
      );
    } else if (isInserting) {
      context.missing(_occurredAtMeta);
    }
    if (data.containsKey('payload')) {
      context.handle(
        _payloadMeta,
        payload.isAcceptableOrUnknown(data['payload']!, _payloadMeta),
      );
    } else if (isInserting) {
      context.missing(_payloadMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {userId, sourceId};
  @override
  FocusSyncSource map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return FocusSyncSource(
      userId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}user_id'],
      )!,
      sourceId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}source_id'],
      )!,
      deviceId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}device_id'],
      )!,
      entityType: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}entity_type'],
      )!,
      entityId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}entity_id'],
      )!,
      parentSourceId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}parent_source_id'],
      ),
      parentSourceIds: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}parent_source_ids'],
      )!,
      occurredAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}occurred_at'],
      )!,
      payload: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}payload'],
      )!,
    );
  }

  @override
  $FocusSyncSourcesTable createAlias(String alias) {
    return $FocusSyncSourcesTable(attachedDatabase, alias);
  }
}

class FocusSyncSource extends DataClass implements Insertable<FocusSyncSource> {
  final String userId;
  final String sourceId;
  final String deviceId;
  final String entityType;
  final String entityId;
  final String? parentSourceId;
  final String parentSourceIds;
  final DateTime occurredAt;
  final String payload;
  const FocusSyncSource({
    required this.userId,
    required this.sourceId,
    required this.deviceId,
    required this.entityType,
    required this.entityId,
    this.parentSourceId,
    required this.parentSourceIds,
    required this.occurredAt,
    required this.payload,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['user_id'] = Variable<String>(userId);
    map['source_id'] = Variable<String>(sourceId);
    map['device_id'] = Variable<String>(deviceId);
    map['entity_type'] = Variable<String>(entityType);
    map['entity_id'] = Variable<String>(entityId);
    if (!nullToAbsent || parentSourceId != null) {
      map['parent_source_id'] = Variable<String>(parentSourceId);
    }
    map['parent_source_ids'] = Variable<String>(parentSourceIds);
    map['occurred_at'] = Variable<DateTime>(occurredAt);
    map['payload'] = Variable<String>(payload);
    return map;
  }

  FocusSyncSourcesCompanion toCompanion(bool nullToAbsent) {
    return FocusSyncSourcesCompanion(
      userId: Value(userId),
      sourceId: Value(sourceId),
      deviceId: Value(deviceId),
      entityType: Value(entityType),
      entityId: Value(entityId),
      parentSourceId: parentSourceId == null && nullToAbsent
          ? const Value.absent()
          : Value(parentSourceId),
      parentSourceIds: Value(parentSourceIds),
      occurredAt: Value(occurredAt),
      payload: Value(payload),
    );
  }

  factory FocusSyncSource.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return FocusSyncSource(
      userId: serializer.fromJson<String>(json['userId']),
      sourceId: serializer.fromJson<String>(json['sourceId']),
      deviceId: serializer.fromJson<String>(json['deviceId']),
      entityType: serializer.fromJson<String>(json['entityType']),
      entityId: serializer.fromJson<String>(json['entityId']),
      parentSourceId: serializer.fromJson<String?>(json['parentSourceId']),
      parentSourceIds: serializer.fromJson<String>(json['parentSourceIds']),
      occurredAt: serializer.fromJson<DateTime>(json['occurredAt']),
      payload: serializer.fromJson<String>(json['payload']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'userId': serializer.toJson<String>(userId),
      'sourceId': serializer.toJson<String>(sourceId),
      'deviceId': serializer.toJson<String>(deviceId),
      'entityType': serializer.toJson<String>(entityType),
      'entityId': serializer.toJson<String>(entityId),
      'parentSourceId': serializer.toJson<String?>(parentSourceId),
      'parentSourceIds': serializer.toJson<String>(parentSourceIds),
      'occurredAt': serializer.toJson<DateTime>(occurredAt),
      'payload': serializer.toJson<String>(payload),
    };
  }

  FocusSyncSource copyWith({
    String? userId,
    String? sourceId,
    String? deviceId,
    String? entityType,
    String? entityId,
    Value<String?> parentSourceId = const Value.absent(),
    String? parentSourceIds,
    DateTime? occurredAt,
    String? payload,
  }) => FocusSyncSource(
    userId: userId ?? this.userId,
    sourceId: sourceId ?? this.sourceId,
    deviceId: deviceId ?? this.deviceId,
    entityType: entityType ?? this.entityType,
    entityId: entityId ?? this.entityId,
    parentSourceId: parentSourceId.present
        ? parentSourceId.value
        : this.parentSourceId,
    parentSourceIds: parentSourceIds ?? this.parentSourceIds,
    occurredAt: occurredAt ?? this.occurredAt,
    payload: payload ?? this.payload,
  );
  FocusSyncSource copyWithCompanion(FocusSyncSourcesCompanion data) {
    return FocusSyncSource(
      userId: data.userId.present ? data.userId.value : this.userId,
      sourceId: data.sourceId.present ? data.sourceId.value : this.sourceId,
      deviceId: data.deviceId.present ? data.deviceId.value : this.deviceId,
      entityType: data.entityType.present
          ? data.entityType.value
          : this.entityType,
      entityId: data.entityId.present ? data.entityId.value : this.entityId,
      parentSourceId: data.parentSourceId.present
          ? data.parentSourceId.value
          : this.parentSourceId,
      parentSourceIds: data.parentSourceIds.present
          ? data.parentSourceIds.value
          : this.parentSourceIds,
      occurredAt: data.occurredAt.present
          ? data.occurredAt.value
          : this.occurredAt,
      payload: data.payload.present ? data.payload.value : this.payload,
    );
  }

  @override
  String toString() {
    return (StringBuffer('FocusSyncSource(')
          ..write('userId: $userId, ')
          ..write('sourceId: $sourceId, ')
          ..write('deviceId: $deviceId, ')
          ..write('entityType: $entityType, ')
          ..write('entityId: $entityId, ')
          ..write('parentSourceId: $parentSourceId, ')
          ..write('parentSourceIds: $parentSourceIds, ')
          ..write('occurredAt: $occurredAt, ')
          ..write('payload: $payload')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    userId,
    sourceId,
    deviceId,
    entityType,
    entityId,
    parentSourceId,
    parentSourceIds,
    occurredAt,
    payload,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is FocusSyncSource &&
          other.userId == this.userId &&
          other.sourceId == this.sourceId &&
          other.deviceId == this.deviceId &&
          other.entityType == this.entityType &&
          other.entityId == this.entityId &&
          other.parentSourceId == this.parentSourceId &&
          other.parentSourceIds == this.parentSourceIds &&
          other.occurredAt == this.occurredAt &&
          other.payload == this.payload);
}

class FocusSyncSourcesCompanion extends UpdateCompanion<FocusSyncSource> {
  final Value<String> userId;
  final Value<String> sourceId;
  final Value<String> deviceId;
  final Value<String> entityType;
  final Value<String> entityId;
  final Value<String?> parentSourceId;
  final Value<String> parentSourceIds;
  final Value<DateTime> occurredAt;
  final Value<String> payload;
  final Value<int> rowid;
  const FocusSyncSourcesCompanion({
    this.userId = const Value.absent(),
    this.sourceId = const Value.absent(),
    this.deviceId = const Value.absent(),
    this.entityType = const Value.absent(),
    this.entityId = const Value.absent(),
    this.parentSourceId = const Value.absent(),
    this.parentSourceIds = const Value.absent(),
    this.occurredAt = const Value.absent(),
    this.payload = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  FocusSyncSourcesCompanion.insert({
    required String userId,
    required String sourceId,
    required String deviceId,
    required String entityType,
    required String entityId,
    this.parentSourceId = const Value.absent(),
    this.parentSourceIds = const Value.absent(),
    required DateTime occurredAt,
    required String payload,
    this.rowid = const Value.absent(),
  }) : userId = Value(userId),
       sourceId = Value(sourceId),
       deviceId = Value(deviceId),
       entityType = Value(entityType),
       entityId = Value(entityId),
       occurredAt = Value(occurredAt),
       payload = Value(payload);
  static Insertable<FocusSyncSource> custom({
    Expression<String>? userId,
    Expression<String>? sourceId,
    Expression<String>? deviceId,
    Expression<String>? entityType,
    Expression<String>? entityId,
    Expression<String>? parentSourceId,
    Expression<String>? parentSourceIds,
    Expression<DateTime>? occurredAt,
    Expression<String>? payload,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (userId != null) 'user_id': userId,
      if (sourceId != null) 'source_id': sourceId,
      if (deviceId != null) 'device_id': deviceId,
      if (entityType != null) 'entity_type': entityType,
      if (entityId != null) 'entity_id': entityId,
      if (parentSourceId != null) 'parent_source_id': parentSourceId,
      if (parentSourceIds != null) 'parent_source_ids': parentSourceIds,
      if (occurredAt != null) 'occurred_at': occurredAt,
      if (payload != null) 'payload': payload,
      if (rowid != null) 'rowid': rowid,
    });
  }

  FocusSyncSourcesCompanion copyWith({
    Value<String>? userId,
    Value<String>? sourceId,
    Value<String>? deviceId,
    Value<String>? entityType,
    Value<String>? entityId,
    Value<String?>? parentSourceId,
    Value<String>? parentSourceIds,
    Value<DateTime>? occurredAt,
    Value<String>? payload,
    Value<int>? rowid,
  }) {
    return FocusSyncSourcesCompanion(
      userId: userId ?? this.userId,
      sourceId: sourceId ?? this.sourceId,
      deviceId: deviceId ?? this.deviceId,
      entityType: entityType ?? this.entityType,
      entityId: entityId ?? this.entityId,
      parentSourceId: parentSourceId ?? this.parentSourceId,
      parentSourceIds: parentSourceIds ?? this.parentSourceIds,
      occurredAt: occurredAt ?? this.occurredAt,
      payload: payload ?? this.payload,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (userId.present) {
      map['user_id'] = Variable<String>(userId.value);
    }
    if (sourceId.present) {
      map['source_id'] = Variable<String>(sourceId.value);
    }
    if (deviceId.present) {
      map['device_id'] = Variable<String>(deviceId.value);
    }
    if (entityType.present) {
      map['entity_type'] = Variable<String>(entityType.value);
    }
    if (entityId.present) {
      map['entity_id'] = Variable<String>(entityId.value);
    }
    if (parentSourceId.present) {
      map['parent_source_id'] = Variable<String>(parentSourceId.value);
    }
    if (parentSourceIds.present) {
      map['parent_source_ids'] = Variable<String>(parentSourceIds.value);
    }
    if (occurredAt.present) {
      map['occurred_at'] = Variable<DateTime>(occurredAt.value);
    }
    if (payload.present) {
      map['payload'] = Variable<String>(payload.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('FocusSyncSourcesCompanion(')
          ..write('userId: $userId, ')
          ..write('sourceId: $sourceId, ')
          ..write('deviceId: $deviceId, ')
          ..write('entityType: $entityType, ')
          ..write('entityId: $entityId, ')
          ..write('parentSourceId: $parentSourceId, ')
          ..write('parentSourceIds: $parentSourceIds, ')
          ..write('occurredAt: $occurredAt, ')
          ..write('payload: $payload, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $LocalCalendarSourcesTable extends LocalCalendarSources
    with TableInfo<$LocalCalendarSourcesTable, LocalCalendarSource> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $LocalCalendarSourcesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _userIdMeta = const VerificationMeta('userId');
  @override
  late final GeneratedColumn<String> userId = GeneratedColumn<String>(
    'user_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sourceIdMeta = const VerificationMeta(
    'sourceId',
  );
  @override
  late final GeneratedColumn<String> sourceId = GeneratedColumn<String>(
    'source_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _displayNameMeta = const VerificationMeta(
    'displayName',
  );
  @override
  late final GeneratedColumn<String> displayName = GeneratedColumn<String>(
    'display_name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _timeZoneIdMeta = const VerificationMeta(
    'timeZoneId',
  );
  @override
  late final GeneratedColumn<String> timeZoneId = GeneratedColumn<String>(
    'time_zone_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _localCalendarIdMeta = const VerificationMeta(
    'localCalendarId',
  );
  @override
  late final GeneratedColumn<String> localCalendarId = GeneratedColumn<String>(
    'local_calendar_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _isSelectedMeta = const VerificationMeta(
    'isSelected',
  );
  @override
  late final GeneratedColumn<bool> isSelected = GeneratedColumn<bool>(
    'is_selected',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_selected" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _isStaleMeta = const VerificationMeta(
    'isStale',
  );
  @override
  late final GeneratedColumn<bool> isStale = GeneratedColumn<bool>(
    'is_stale',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_stale" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _isDeletedMeta = const VerificationMeta(
    'isDeleted',
  );
  @override
  late final GeneratedColumn<bool> isDeleted = GeneratedColumn<bool>(
    'is_deleted',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_deleted" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    userId,
    sourceId,
    displayName,
    timeZoneId,
    localCalendarId,
    isSelected,
    isStale,
    isDeleted,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'local_calendar_sources';
  @override
  VerificationContext validateIntegrity(
    Insertable<LocalCalendarSource> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('user_id')) {
      context.handle(
        _userIdMeta,
        userId.isAcceptableOrUnknown(data['user_id']!, _userIdMeta),
      );
    } else if (isInserting) {
      context.missing(_userIdMeta);
    }
    if (data.containsKey('source_id')) {
      context.handle(
        _sourceIdMeta,
        sourceId.isAcceptableOrUnknown(data['source_id']!, _sourceIdMeta),
      );
    } else if (isInserting) {
      context.missing(_sourceIdMeta);
    }
    if (data.containsKey('display_name')) {
      context.handle(
        _displayNameMeta,
        displayName.isAcceptableOrUnknown(
          data['display_name']!,
          _displayNameMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_displayNameMeta);
    }
    if (data.containsKey('time_zone_id')) {
      context.handle(
        _timeZoneIdMeta,
        timeZoneId.isAcceptableOrUnknown(
          data['time_zone_id']!,
          _timeZoneIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_timeZoneIdMeta);
    }
    if (data.containsKey('local_calendar_id')) {
      context.handle(
        _localCalendarIdMeta,
        localCalendarId.isAcceptableOrUnknown(
          data['local_calendar_id']!,
          _localCalendarIdMeta,
        ),
      );
    }
    if (data.containsKey('is_selected')) {
      context.handle(
        _isSelectedMeta,
        isSelected.isAcceptableOrUnknown(data['is_selected']!, _isSelectedMeta),
      );
    }
    if (data.containsKey('is_stale')) {
      context.handle(
        _isStaleMeta,
        isStale.isAcceptableOrUnknown(data['is_stale']!, _isStaleMeta),
      );
    }
    if (data.containsKey('is_deleted')) {
      context.handle(
        _isDeletedMeta,
        isDeleted.isAcceptableOrUnknown(data['is_deleted']!, _isDeletedMeta),
      );
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {userId, sourceId};
  @override
  LocalCalendarSource map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return LocalCalendarSource(
      userId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}user_id'],
      )!,
      sourceId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}source_id'],
      )!,
      displayName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}display_name'],
      )!,
      timeZoneId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}time_zone_id'],
      )!,
      localCalendarId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}local_calendar_id'],
      ),
      isSelected: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_selected'],
      )!,
      isStale: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_stale'],
      )!,
      isDeleted: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_deleted'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $LocalCalendarSourcesTable createAlias(String alias) {
    return $LocalCalendarSourcesTable(attachedDatabase, alias);
  }
}

class LocalCalendarSource extends DataClass
    implements Insertable<LocalCalendarSource> {
  final String userId;
  final String sourceId;
  final String displayName;
  final String timeZoneId;
  final String? localCalendarId;
  final bool isSelected;
  final bool isStale;
  final bool isDeleted;
  final DateTime updatedAt;
  const LocalCalendarSource({
    required this.userId,
    required this.sourceId,
    required this.displayName,
    required this.timeZoneId,
    this.localCalendarId,
    required this.isSelected,
    required this.isStale,
    required this.isDeleted,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['user_id'] = Variable<String>(userId);
    map['source_id'] = Variable<String>(sourceId);
    map['display_name'] = Variable<String>(displayName);
    map['time_zone_id'] = Variable<String>(timeZoneId);
    if (!nullToAbsent || localCalendarId != null) {
      map['local_calendar_id'] = Variable<String>(localCalendarId);
    }
    map['is_selected'] = Variable<bool>(isSelected);
    map['is_stale'] = Variable<bool>(isStale);
    map['is_deleted'] = Variable<bool>(isDeleted);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    return map;
  }

  LocalCalendarSourcesCompanion toCompanion(bool nullToAbsent) {
    return LocalCalendarSourcesCompanion(
      userId: Value(userId),
      sourceId: Value(sourceId),
      displayName: Value(displayName),
      timeZoneId: Value(timeZoneId),
      localCalendarId: localCalendarId == null && nullToAbsent
          ? const Value.absent()
          : Value(localCalendarId),
      isSelected: Value(isSelected),
      isStale: Value(isStale),
      isDeleted: Value(isDeleted),
      updatedAt: Value(updatedAt),
    );
  }

  factory LocalCalendarSource.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return LocalCalendarSource(
      userId: serializer.fromJson<String>(json['userId']),
      sourceId: serializer.fromJson<String>(json['sourceId']),
      displayName: serializer.fromJson<String>(json['displayName']),
      timeZoneId: serializer.fromJson<String>(json['timeZoneId']),
      localCalendarId: serializer.fromJson<String?>(json['localCalendarId']),
      isSelected: serializer.fromJson<bool>(json['isSelected']),
      isStale: serializer.fromJson<bool>(json['isStale']),
      isDeleted: serializer.fromJson<bool>(json['isDeleted']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'userId': serializer.toJson<String>(userId),
      'sourceId': serializer.toJson<String>(sourceId),
      'displayName': serializer.toJson<String>(displayName),
      'timeZoneId': serializer.toJson<String>(timeZoneId),
      'localCalendarId': serializer.toJson<String?>(localCalendarId),
      'isSelected': serializer.toJson<bool>(isSelected),
      'isStale': serializer.toJson<bool>(isStale),
      'isDeleted': serializer.toJson<bool>(isDeleted),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
    };
  }

  LocalCalendarSource copyWith({
    String? userId,
    String? sourceId,
    String? displayName,
    String? timeZoneId,
    Value<String?> localCalendarId = const Value.absent(),
    bool? isSelected,
    bool? isStale,
    bool? isDeleted,
    DateTime? updatedAt,
  }) => LocalCalendarSource(
    userId: userId ?? this.userId,
    sourceId: sourceId ?? this.sourceId,
    displayName: displayName ?? this.displayName,
    timeZoneId: timeZoneId ?? this.timeZoneId,
    localCalendarId: localCalendarId.present
        ? localCalendarId.value
        : this.localCalendarId,
    isSelected: isSelected ?? this.isSelected,
    isStale: isStale ?? this.isStale,
    isDeleted: isDeleted ?? this.isDeleted,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  LocalCalendarSource copyWithCompanion(LocalCalendarSourcesCompanion data) {
    return LocalCalendarSource(
      userId: data.userId.present ? data.userId.value : this.userId,
      sourceId: data.sourceId.present ? data.sourceId.value : this.sourceId,
      displayName: data.displayName.present
          ? data.displayName.value
          : this.displayName,
      timeZoneId: data.timeZoneId.present
          ? data.timeZoneId.value
          : this.timeZoneId,
      localCalendarId: data.localCalendarId.present
          ? data.localCalendarId.value
          : this.localCalendarId,
      isSelected: data.isSelected.present
          ? data.isSelected.value
          : this.isSelected,
      isStale: data.isStale.present ? data.isStale.value : this.isStale,
      isDeleted: data.isDeleted.present ? data.isDeleted.value : this.isDeleted,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('LocalCalendarSource(')
          ..write('userId: $userId, ')
          ..write('sourceId: $sourceId, ')
          ..write('displayName: $displayName, ')
          ..write('timeZoneId: $timeZoneId, ')
          ..write('localCalendarId: $localCalendarId, ')
          ..write('isSelected: $isSelected, ')
          ..write('isStale: $isStale, ')
          ..write('isDeleted: $isDeleted, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    userId,
    sourceId,
    displayName,
    timeZoneId,
    localCalendarId,
    isSelected,
    isStale,
    isDeleted,
    updatedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is LocalCalendarSource &&
          other.userId == this.userId &&
          other.sourceId == this.sourceId &&
          other.displayName == this.displayName &&
          other.timeZoneId == this.timeZoneId &&
          other.localCalendarId == this.localCalendarId &&
          other.isSelected == this.isSelected &&
          other.isStale == this.isStale &&
          other.isDeleted == this.isDeleted &&
          other.updatedAt == this.updatedAt);
}

class LocalCalendarSourcesCompanion
    extends UpdateCompanion<LocalCalendarSource> {
  final Value<String> userId;
  final Value<String> sourceId;
  final Value<String> displayName;
  final Value<String> timeZoneId;
  final Value<String?> localCalendarId;
  final Value<bool> isSelected;
  final Value<bool> isStale;
  final Value<bool> isDeleted;
  final Value<DateTime> updatedAt;
  final Value<int> rowid;
  const LocalCalendarSourcesCompanion({
    this.userId = const Value.absent(),
    this.sourceId = const Value.absent(),
    this.displayName = const Value.absent(),
    this.timeZoneId = const Value.absent(),
    this.localCalendarId = const Value.absent(),
    this.isSelected = const Value.absent(),
    this.isStale = const Value.absent(),
    this.isDeleted = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  LocalCalendarSourcesCompanion.insert({
    required String userId,
    required String sourceId,
    required String displayName,
    required String timeZoneId,
    this.localCalendarId = const Value.absent(),
    this.isSelected = const Value.absent(),
    this.isStale = const Value.absent(),
    this.isDeleted = const Value.absent(),
    required DateTime updatedAt,
    this.rowid = const Value.absent(),
  }) : userId = Value(userId),
       sourceId = Value(sourceId),
       displayName = Value(displayName),
       timeZoneId = Value(timeZoneId),
       updatedAt = Value(updatedAt);
  static Insertable<LocalCalendarSource> custom({
    Expression<String>? userId,
    Expression<String>? sourceId,
    Expression<String>? displayName,
    Expression<String>? timeZoneId,
    Expression<String>? localCalendarId,
    Expression<bool>? isSelected,
    Expression<bool>? isStale,
    Expression<bool>? isDeleted,
    Expression<DateTime>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (userId != null) 'user_id': userId,
      if (sourceId != null) 'source_id': sourceId,
      if (displayName != null) 'display_name': displayName,
      if (timeZoneId != null) 'time_zone_id': timeZoneId,
      if (localCalendarId != null) 'local_calendar_id': localCalendarId,
      if (isSelected != null) 'is_selected': isSelected,
      if (isStale != null) 'is_stale': isStale,
      if (isDeleted != null) 'is_deleted': isDeleted,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  LocalCalendarSourcesCompanion copyWith({
    Value<String>? userId,
    Value<String>? sourceId,
    Value<String>? displayName,
    Value<String>? timeZoneId,
    Value<String?>? localCalendarId,
    Value<bool>? isSelected,
    Value<bool>? isStale,
    Value<bool>? isDeleted,
    Value<DateTime>? updatedAt,
    Value<int>? rowid,
  }) {
    return LocalCalendarSourcesCompanion(
      userId: userId ?? this.userId,
      sourceId: sourceId ?? this.sourceId,
      displayName: displayName ?? this.displayName,
      timeZoneId: timeZoneId ?? this.timeZoneId,
      localCalendarId: localCalendarId ?? this.localCalendarId,
      isSelected: isSelected ?? this.isSelected,
      isStale: isStale ?? this.isStale,
      isDeleted: isDeleted ?? this.isDeleted,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (userId.present) {
      map['user_id'] = Variable<String>(userId.value);
    }
    if (sourceId.present) {
      map['source_id'] = Variable<String>(sourceId.value);
    }
    if (displayName.present) {
      map['display_name'] = Variable<String>(displayName.value);
    }
    if (timeZoneId.present) {
      map['time_zone_id'] = Variable<String>(timeZoneId.value);
    }
    if (localCalendarId.present) {
      map['local_calendar_id'] = Variable<String>(localCalendarId.value);
    }
    if (isSelected.present) {
      map['is_selected'] = Variable<bool>(isSelected.value);
    }
    if (isStale.present) {
      map['is_stale'] = Variable<bool>(isStale.value);
    }
    if (isDeleted.present) {
      map['is_deleted'] = Variable<bool>(isDeleted.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('LocalCalendarSourcesCompanion(')
          ..write('userId: $userId, ')
          ..write('sourceId: $sourceId, ')
          ..write('displayName: $displayName, ')
          ..write('timeZoneId: $timeZoneId, ')
          ..write('localCalendarId: $localCalendarId, ')
          ..write('isSelected: $isSelected, ')
          ..write('isStale: $isStale, ')
          ..write('isDeleted: $isDeleted, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $LocalCalendarBlocksTable extends LocalCalendarBlocks
    with TableInfo<$LocalCalendarBlocksTable, LocalCalendarBlock> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $LocalCalendarBlocksTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _userIdMeta = const VerificationMeta('userId');
  @override
  late final GeneratedColumn<String> userId = GeneratedColumn<String>(
    'user_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sourceIdMeta = const VerificationMeta(
    'sourceId',
  );
  @override
  late final GeneratedColumn<String> sourceId = GeneratedColumn<String>(
    'source_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sourceEventIdMeta = const VerificationMeta(
    'sourceEventId',
  );
  @override
  late final GeneratedColumn<String> sourceEventId = GeneratedColumn<String>(
    'source_event_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _occurrenceIdMeta = const VerificationMeta(
    'occurrenceId',
  );
  @override
  late final GeneratedColumn<String> occurrenceId = GeneratedColumn<String>(
    'occurrence_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _eventIdentityMeta = const VerificationMeta(
    'eventIdentity',
  );
  @override
  late final GeneratedColumn<String> eventIdentity = GeneratedColumn<String>(
    'event_identity',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _titleMeta = const VerificationMeta('title');
  @override
  late final GeneratedColumn<String> title = GeneratedColumn<String>(
    'title',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _startsAtMeta = const VerificationMeta(
    'startsAt',
  );
  @override
  late final GeneratedColumn<DateTime> startsAt = GeneratedColumn<DateTime>(
    'starts_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _endsAtMeta = const VerificationMeta('endsAt');
  @override
  late final GeneratedColumn<DateTime> endsAt = GeneratedColumn<DateTime>(
    'ends_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _allDayMeta = const VerificationMeta('allDay');
  @override
  late final GeneratedColumn<bool> allDay = GeneratedColumn<bool>(
    'all_day',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("all_day" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _allDayStartDateMeta = const VerificationMeta(
    'allDayStartDate',
  );
  @override
  late final GeneratedColumn<String> allDayStartDate = GeneratedColumn<String>(
    'all_day_start_date',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _allDayEndDateExclusiveMeta =
      const VerificationMeta('allDayEndDateExclusive');
  @override
  late final GeneratedColumn<String> allDayEndDateExclusive =
      GeneratedColumn<String>(
        'all_day_end_date_exclusive',
        aliasedName,
        true,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _availabilityMeta = const VerificationMeta(
    'availability',
  );
  @override
  late final GeneratedColumn<String> availability = GeneratedColumn<String>(
    'availability',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _timeZoneIdMeta = const VerificationMeta(
    'timeZoneId',
  );
  @override
  late final GeneratedColumn<String> timeZoneId = GeneratedColumn<String>(
    'time_zone_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    userId,
    sourceId,
    sourceEventId,
    occurrenceId,
    eventIdentity,
    title,
    startsAt,
    endsAt,
    allDay,
    allDayStartDate,
    allDayEndDateExclusive,
    availability,
    timeZoneId,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'local_calendar_blocks';
  @override
  VerificationContext validateIntegrity(
    Insertable<LocalCalendarBlock> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('user_id')) {
      context.handle(
        _userIdMeta,
        userId.isAcceptableOrUnknown(data['user_id']!, _userIdMeta),
      );
    } else if (isInserting) {
      context.missing(_userIdMeta);
    }
    if (data.containsKey('source_id')) {
      context.handle(
        _sourceIdMeta,
        sourceId.isAcceptableOrUnknown(data['source_id']!, _sourceIdMeta),
      );
    } else if (isInserting) {
      context.missing(_sourceIdMeta);
    }
    if (data.containsKey('source_event_id')) {
      context.handle(
        _sourceEventIdMeta,
        sourceEventId.isAcceptableOrUnknown(
          data['source_event_id']!,
          _sourceEventIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_sourceEventIdMeta);
    }
    if (data.containsKey('occurrence_id')) {
      context.handle(
        _occurrenceIdMeta,
        occurrenceId.isAcceptableOrUnknown(
          data['occurrence_id']!,
          _occurrenceIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_occurrenceIdMeta);
    }
    if (data.containsKey('event_identity')) {
      context.handle(
        _eventIdentityMeta,
        eventIdentity.isAcceptableOrUnknown(
          data['event_identity']!,
          _eventIdentityMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_eventIdentityMeta);
    }
    if (data.containsKey('title')) {
      context.handle(
        _titleMeta,
        title.isAcceptableOrUnknown(data['title']!, _titleMeta),
      );
    } else if (isInserting) {
      context.missing(_titleMeta);
    }
    if (data.containsKey('starts_at')) {
      context.handle(
        _startsAtMeta,
        startsAt.isAcceptableOrUnknown(data['starts_at']!, _startsAtMeta),
      );
    } else if (isInserting) {
      context.missing(_startsAtMeta);
    }
    if (data.containsKey('ends_at')) {
      context.handle(
        _endsAtMeta,
        endsAt.isAcceptableOrUnknown(data['ends_at']!, _endsAtMeta),
      );
    } else if (isInserting) {
      context.missing(_endsAtMeta);
    }
    if (data.containsKey('all_day')) {
      context.handle(
        _allDayMeta,
        allDay.isAcceptableOrUnknown(data['all_day']!, _allDayMeta),
      );
    }
    if (data.containsKey('all_day_start_date')) {
      context.handle(
        _allDayStartDateMeta,
        allDayStartDate.isAcceptableOrUnknown(
          data['all_day_start_date']!,
          _allDayStartDateMeta,
        ),
      );
    }
    if (data.containsKey('all_day_end_date_exclusive')) {
      context.handle(
        _allDayEndDateExclusiveMeta,
        allDayEndDateExclusive.isAcceptableOrUnknown(
          data['all_day_end_date_exclusive']!,
          _allDayEndDateExclusiveMeta,
        ),
      );
    }
    if (data.containsKey('availability')) {
      context.handle(
        _availabilityMeta,
        availability.isAcceptableOrUnknown(
          data['availability']!,
          _availabilityMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_availabilityMeta);
    }
    if (data.containsKey('time_zone_id')) {
      context.handle(
        _timeZoneIdMeta,
        timeZoneId.isAcceptableOrUnknown(
          data['time_zone_id']!,
          _timeZoneIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_timeZoneIdMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {userId, sourceId, occurrenceId};
  @override
  LocalCalendarBlock map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return LocalCalendarBlock(
      userId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}user_id'],
      )!,
      sourceId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}source_id'],
      )!,
      sourceEventId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}source_event_id'],
      )!,
      occurrenceId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}occurrence_id'],
      )!,
      eventIdentity: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}event_identity'],
      )!,
      title: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}title'],
      )!,
      startsAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}starts_at'],
      )!,
      endsAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}ends_at'],
      )!,
      allDay: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}all_day'],
      )!,
      allDayStartDate: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}all_day_start_date'],
      ),
      allDayEndDateExclusive: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}all_day_end_date_exclusive'],
      ),
      availability: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}availability'],
      )!,
      timeZoneId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}time_zone_id'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $LocalCalendarBlocksTable createAlias(String alias) {
    return $LocalCalendarBlocksTable(attachedDatabase, alias);
  }
}

class LocalCalendarBlock extends DataClass
    implements Insertable<LocalCalendarBlock> {
  final String userId;
  final String sourceId;
  final String sourceEventId;
  final String occurrenceId;
  final String eventIdentity;
  final String title;
  final DateTime startsAt;
  final DateTime endsAt;
  final bool allDay;
  final String? allDayStartDate;
  final String? allDayEndDateExclusive;
  final String availability;
  final String timeZoneId;
  final DateTime updatedAt;
  const LocalCalendarBlock({
    required this.userId,
    required this.sourceId,
    required this.sourceEventId,
    required this.occurrenceId,
    required this.eventIdentity,
    required this.title,
    required this.startsAt,
    required this.endsAt,
    required this.allDay,
    this.allDayStartDate,
    this.allDayEndDateExclusive,
    required this.availability,
    required this.timeZoneId,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['user_id'] = Variable<String>(userId);
    map['source_id'] = Variable<String>(sourceId);
    map['source_event_id'] = Variable<String>(sourceEventId);
    map['occurrence_id'] = Variable<String>(occurrenceId);
    map['event_identity'] = Variable<String>(eventIdentity);
    map['title'] = Variable<String>(title);
    map['starts_at'] = Variable<DateTime>(startsAt);
    map['ends_at'] = Variable<DateTime>(endsAt);
    map['all_day'] = Variable<bool>(allDay);
    if (!nullToAbsent || allDayStartDate != null) {
      map['all_day_start_date'] = Variable<String>(allDayStartDate);
    }
    if (!nullToAbsent || allDayEndDateExclusive != null) {
      map['all_day_end_date_exclusive'] = Variable<String>(
        allDayEndDateExclusive,
      );
    }
    map['availability'] = Variable<String>(availability);
    map['time_zone_id'] = Variable<String>(timeZoneId);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    return map;
  }

  LocalCalendarBlocksCompanion toCompanion(bool nullToAbsent) {
    return LocalCalendarBlocksCompanion(
      userId: Value(userId),
      sourceId: Value(sourceId),
      sourceEventId: Value(sourceEventId),
      occurrenceId: Value(occurrenceId),
      eventIdentity: Value(eventIdentity),
      title: Value(title),
      startsAt: Value(startsAt),
      endsAt: Value(endsAt),
      allDay: Value(allDay),
      allDayStartDate: allDayStartDate == null && nullToAbsent
          ? const Value.absent()
          : Value(allDayStartDate),
      allDayEndDateExclusive: allDayEndDateExclusive == null && nullToAbsent
          ? const Value.absent()
          : Value(allDayEndDateExclusive),
      availability: Value(availability),
      timeZoneId: Value(timeZoneId),
      updatedAt: Value(updatedAt),
    );
  }

  factory LocalCalendarBlock.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return LocalCalendarBlock(
      userId: serializer.fromJson<String>(json['userId']),
      sourceId: serializer.fromJson<String>(json['sourceId']),
      sourceEventId: serializer.fromJson<String>(json['sourceEventId']),
      occurrenceId: serializer.fromJson<String>(json['occurrenceId']),
      eventIdentity: serializer.fromJson<String>(json['eventIdentity']),
      title: serializer.fromJson<String>(json['title']),
      startsAt: serializer.fromJson<DateTime>(json['startsAt']),
      endsAt: serializer.fromJson<DateTime>(json['endsAt']),
      allDay: serializer.fromJson<bool>(json['allDay']),
      allDayStartDate: serializer.fromJson<String?>(json['allDayStartDate']),
      allDayEndDateExclusive: serializer.fromJson<String?>(
        json['allDayEndDateExclusive'],
      ),
      availability: serializer.fromJson<String>(json['availability']),
      timeZoneId: serializer.fromJson<String>(json['timeZoneId']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'userId': serializer.toJson<String>(userId),
      'sourceId': serializer.toJson<String>(sourceId),
      'sourceEventId': serializer.toJson<String>(sourceEventId),
      'occurrenceId': serializer.toJson<String>(occurrenceId),
      'eventIdentity': serializer.toJson<String>(eventIdentity),
      'title': serializer.toJson<String>(title),
      'startsAt': serializer.toJson<DateTime>(startsAt),
      'endsAt': serializer.toJson<DateTime>(endsAt),
      'allDay': serializer.toJson<bool>(allDay),
      'allDayStartDate': serializer.toJson<String?>(allDayStartDate),
      'allDayEndDateExclusive': serializer.toJson<String?>(
        allDayEndDateExclusive,
      ),
      'availability': serializer.toJson<String>(availability),
      'timeZoneId': serializer.toJson<String>(timeZoneId),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
    };
  }

  LocalCalendarBlock copyWith({
    String? userId,
    String? sourceId,
    String? sourceEventId,
    String? occurrenceId,
    String? eventIdentity,
    String? title,
    DateTime? startsAt,
    DateTime? endsAt,
    bool? allDay,
    Value<String?> allDayStartDate = const Value.absent(),
    Value<String?> allDayEndDateExclusive = const Value.absent(),
    String? availability,
    String? timeZoneId,
    DateTime? updatedAt,
  }) => LocalCalendarBlock(
    userId: userId ?? this.userId,
    sourceId: sourceId ?? this.sourceId,
    sourceEventId: sourceEventId ?? this.sourceEventId,
    occurrenceId: occurrenceId ?? this.occurrenceId,
    eventIdentity: eventIdentity ?? this.eventIdentity,
    title: title ?? this.title,
    startsAt: startsAt ?? this.startsAt,
    endsAt: endsAt ?? this.endsAt,
    allDay: allDay ?? this.allDay,
    allDayStartDate: allDayStartDate.present
        ? allDayStartDate.value
        : this.allDayStartDate,
    allDayEndDateExclusive: allDayEndDateExclusive.present
        ? allDayEndDateExclusive.value
        : this.allDayEndDateExclusive,
    availability: availability ?? this.availability,
    timeZoneId: timeZoneId ?? this.timeZoneId,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  LocalCalendarBlock copyWithCompanion(LocalCalendarBlocksCompanion data) {
    return LocalCalendarBlock(
      userId: data.userId.present ? data.userId.value : this.userId,
      sourceId: data.sourceId.present ? data.sourceId.value : this.sourceId,
      sourceEventId: data.sourceEventId.present
          ? data.sourceEventId.value
          : this.sourceEventId,
      occurrenceId: data.occurrenceId.present
          ? data.occurrenceId.value
          : this.occurrenceId,
      eventIdentity: data.eventIdentity.present
          ? data.eventIdentity.value
          : this.eventIdentity,
      title: data.title.present ? data.title.value : this.title,
      startsAt: data.startsAt.present ? data.startsAt.value : this.startsAt,
      endsAt: data.endsAt.present ? data.endsAt.value : this.endsAt,
      allDay: data.allDay.present ? data.allDay.value : this.allDay,
      allDayStartDate: data.allDayStartDate.present
          ? data.allDayStartDate.value
          : this.allDayStartDate,
      allDayEndDateExclusive: data.allDayEndDateExclusive.present
          ? data.allDayEndDateExclusive.value
          : this.allDayEndDateExclusive,
      availability: data.availability.present
          ? data.availability.value
          : this.availability,
      timeZoneId: data.timeZoneId.present
          ? data.timeZoneId.value
          : this.timeZoneId,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('LocalCalendarBlock(')
          ..write('userId: $userId, ')
          ..write('sourceId: $sourceId, ')
          ..write('sourceEventId: $sourceEventId, ')
          ..write('occurrenceId: $occurrenceId, ')
          ..write('eventIdentity: $eventIdentity, ')
          ..write('title: $title, ')
          ..write('startsAt: $startsAt, ')
          ..write('endsAt: $endsAt, ')
          ..write('allDay: $allDay, ')
          ..write('allDayStartDate: $allDayStartDate, ')
          ..write('allDayEndDateExclusive: $allDayEndDateExclusive, ')
          ..write('availability: $availability, ')
          ..write('timeZoneId: $timeZoneId, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    userId,
    sourceId,
    sourceEventId,
    occurrenceId,
    eventIdentity,
    title,
    startsAt,
    endsAt,
    allDay,
    allDayStartDate,
    allDayEndDateExclusive,
    availability,
    timeZoneId,
    updatedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is LocalCalendarBlock &&
          other.userId == this.userId &&
          other.sourceId == this.sourceId &&
          other.sourceEventId == this.sourceEventId &&
          other.occurrenceId == this.occurrenceId &&
          other.eventIdentity == this.eventIdentity &&
          other.title == this.title &&
          other.startsAt == this.startsAt &&
          other.endsAt == this.endsAt &&
          other.allDay == this.allDay &&
          other.allDayStartDate == this.allDayStartDate &&
          other.allDayEndDateExclusive == this.allDayEndDateExclusive &&
          other.availability == this.availability &&
          other.timeZoneId == this.timeZoneId &&
          other.updatedAt == this.updatedAt);
}

class LocalCalendarBlocksCompanion extends UpdateCompanion<LocalCalendarBlock> {
  final Value<String> userId;
  final Value<String> sourceId;
  final Value<String> sourceEventId;
  final Value<String> occurrenceId;
  final Value<String> eventIdentity;
  final Value<String> title;
  final Value<DateTime> startsAt;
  final Value<DateTime> endsAt;
  final Value<bool> allDay;
  final Value<String?> allDayStartDate;
  final Value<String?> allDayEndDateExclusive;
  final Value<String> availability;
  final Value<String> timeZoneId;
  final Value<DateTime> updatedAt;
  final Value<int> rowid;
  const LocalCalendarBlocksCompanion({
    this.userId = const Value.absent(),
    this.sourceId = const Value.absent(),
    this.sourceEventId = const Value.absent(),
    this.occurrenceId = const Value.absent(),
    this.eventIdentity = const Value.absent(),
    this.title = const Value.absent(),
    this.startsAt = const Value.absent(),
    this.endsAt = const Value.absent(),
    this.allDay = const Value.absent(),
    this.allDayStartDate = const Value.absent(),
    this.allDayEndDateExclusive = const Value.absent(),
    this.availability = const Value.absent(),
    this.timeZoneId = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  LocalCalendarBlocksCompanion.insert({
    required String userId,
    required String sourceId,
    required String sourceEventId,
    required String occurrenceId,
    required String eventIdentity,
    required String title,
    required DateTime startsAt,
    required DateTime endsAt,
    this.allDay = const Value.absent(),
    this.allDayStartDate = const Value.absent(),
    this.allDayEndDateExclusive = const Value.absent(),
    required String availability,
    required String timeZoneId,
    required DateTime updatedAt,
    this.rowid = const Value.absent(),
  }) : userId = Value(userId),
       sourceId = Value(sourceId),
       sourceEventId = Value(sourceEventId),
       occurrenceId = Value(occurrenceId),
       eventIdentity = Value(eventIdentity),
       title = Value(title),
       startsAt = Value(startsAt),
       endsAt = Value(endsAt),
       availability = Value(availability),
       timeZoneId = Value(timeZoneId),
       updatedAt = Value(updatedAt);
  static Insertable<LocalCalendarBlock> custom({
    Expression<String>? userId,
    Expression<String>? sourceId,
    Expression<String>? sourceEventId,
    Expression<String>? occurrenceId,
    Expression<String>? eventIdentity,
    Expression<String>? title,
    Expression<DateTime>? startsAt,
    Expression<DateTime>? endsAt,
    Expression<bool>? allDay,
    Expression<String>? allDayStartDate,
    Expression<String>? allDayEndDateExclusive,
    Expression<String>? availability,
    Expression<String>? timeZoneId,
    Expression<DateTime>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (userId != null) 'user_id': userId,
      if (sourceId != null) 'source_id': sourceId,
      if (sourceEventId != null) 'source_event_id': sourceEventId,
      if (occurrenceId != null) 'occurrence_id': occurrenceId,
      if (eventIdentity != null) 'event_identity': eventIdentity,
      if (title != null) 'title': title,
      if (startsAt != null) 'starts_at': startsAt,
      if (endsAt != null) 'ends_at': endsAt,
      if (allDay != null) 'all_day': allDay,
      if (allDayStartDate != null) 'all_day_start_date': allDayStartDate,
      if (allDayEndDateExclusive != null)
        'all_day_end_date_exclusive': allDayEndDateExclusive,
      if (availability != null) 'availability': availability,
      if (timeZoneId != null) 'time_zone_id': timeZoneId,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  LocalCalendarBlocksCompanion copyWith({
    Value<String>? userId,
    Value<String>? sourceId,
    Value<String>? sourceEventId,
    Value<String>? occurrenceId,
    Value<String>? eventIdentity,
    Value<String>? title,
    Value<DateTime>? startsAt,
    Value<DateTime>? endsAt,
    Value<bool>? allDay,
    Value<String?>? allDayStartDate,
    Value<String?>? allDayEndDateExclusive,
    Value<String>? availability,
    Value<String>? timeZoneId,
    Value<DateTime>? updatedAt,
    Value<int>? rowid,
  }) {
    return LocalCalendarBlocksCompanion(
      userId: userId ?? this.userId,
      sourceId: sourceId ?? this.sourceId,
      sourceEventId: sourceEventId ?? this.sourceEventId,
      occurrenceId: occurrenceId ?? this.occurrenceId,
      eventIdentity: eventIdentity ?? this.eventIdentity,
      title: title ?? this.title,
      startsAt: startsAt ?? this.startsAt,
      endsAt: endsAt ?? this.endsAt,
      allDay: allDay ?? this.allDay,
      allDayStartDate: allDayStartDate ?? this.allDayStartDate,
      allDayEndDateExclusive:
          allDayEndDateExclusive ?? this.allDayEndDateExclusive,
      availability: availability ?? this.availability,
      timeZoneId: timeZoneId ?? this.timeZoneId,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (userId.present) {
      map['user_id'] = Variable<String>(userId.value);
    }
    if (sourceId.present) {
      map['source_id'] = Variable<String>(sourceId.value);
    }
    if (sourceEventId.present) {
      map['source_event_id'] = Variable<String>(sourceEventId.value);
    }
    if (occurrenceId.present) {
      map['occurrence_id'] = Variable<String>(occurrenceId.value);
    }
    if (eventIdentity.present) {
      map['event_identity'] = Variable<String>(eventIdentity.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (startsAt.present) {
      map['starts_at'] = Variable<DateTime>(startsAt.value);
    }
    if (endsAt.present) {
      map['ends_at'] = Variable<DateTime>(endsAt.value);
    }
    if (allDay.present) {
      map['all_day'] = Variable<bool>(allDay.value);
    }
    if (allDayStartDate.present) {
      map['all_day_start_date'] = Variable<String>(allDayStartDate.value);
    }
    if (allDayEndDateExclusive.present) {
      map['all_day_end_date_exclusive'] = Variable<String>(
        allDayEndDateExclusive.value,
      );
    }
    if (availability.present) {
      map['availability'] = Variable<String>(availability.value);
    }
    if (timeZoneId.present) {
      map['time_zone_id'] = Variable<String>(timeZoneId.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('LocalCalendarBlocksCompanion(')
          ..write('userId: $userId, ')
          ..write('sourceId: $sourceId, ')
          ..write('sourceEventId: $sourceEventId, ')
          ..write('occurrenceId: $occurrenceId, ')
          ..write('eventIdentity: $eventIdentity, ')
          ..write('title: $title, ')
          ..write('startsAt: $startsAt, ')
          ..write('endsAt: $endsAt, ')
          ..write('allDay: $allDay, ')
          ..write('allDayStartDate: $allDayStartDate, ')
          ..write('allDayEndDateExclusive: $allDayEndDateExclusive, ')
          ..write('availability: $availability, ')
          ..write('timeZoneId: $timeZoneId, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $LocalSchedulesTable extends LocalSchedules
    with TableInfo<$LocalSchedulesTable, LocalSchedule> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $LocalSchedulesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _userIdMeta = const VerificationMeta('userId');
  @override
  late final GeneratedColumn<String> userId = GeneratedColumn<String>(
    'user_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _titleMeta = const VerificationMeta('title');
  @override
  late final GeneratedColumn<String> title = GeneratedColumn<String>(
    'title',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _notesMeta = const VerificationMeta('notes');
  @override
  late final GeneratedColumn<String> notes = GeneratedColumn<String>(
    'notes',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _startsAtMeta = const VerificationMeta(
    'startsAt',
  );
  @override
  late final GeneratedColumn<DateTime> startsAt = GeneratedColumn<DateTime>(
    'starts_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _endsAtMeta = const VerificationMeta('endsAt');
  @override
  late final GeneratedColumn<DateTime> endsAt = GeneratedColumn<DateTime>(
    'ends_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _allDayMeta = const VerificationMeta('allDay');
  @override
  late final GeneratedColumn<bool> allDay = GeneratedColumn<bool>(
    'all_day',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("all_day" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _allDayStartDateMeta = const VerificationMeta(
    'allDayStartDate',
  );
  @override
  late final GeneratedColumn<String> allDayStartDate = GeneratedColumn<String>(
    'all_day_start_date',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _allDayEndDateExclusiveMeta =
      const VerificationMeta('allDayEndDateExclusive');
  @override
  late final GeneratedColumn<String> allDayEndDateExclusive =
      GeneratedColumn<String>(
        'all_day_end_date_exclusive',
        aliasedName,
        true,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _isCompletedMeta = const VerificationMeta(
    'isCompleted',
  );
  @override
  late final GeneratedColumn<bool> isCompleted = GeneratedColumn<bool>(
    'is_completed',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_completed" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _completedAtMeta = const VerificationMeta(
    'completedAt',
  );
  @override
  late final GeneratedColumn<DateTime> completedAt = GeneratedColumn<DateTime>(
    'completed_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _taskIdMeta = const VerificationMeta('taskId');
  @override
  late final GeneratedColumn<String> taskId = GeneratedColumn<String>(
    'task_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _reminderMinutesBeforeMeta =
      const VerificationMeta('reminderMinutesBefore');
  @override
  late final GeneratedColumn<int> reminderMinutesBefore = GeneratedColumn<int>(
    'reminder_minutes_before',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _originMeta = const VerificationMeta('origin');
  @override
  late final GeneratedColumn<String> origin = GeneratedColumn<String>(
    'origin',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('owned'),
  );
  static const VerificationMeta _sourceIdsMeta = const VerificationMeta(
    'sourceIds',
  );
  @override
  late final GeneratedColumn<String> sourceIds = GeneratedColumn<String>(
    'source_ids',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('[]'),
  );
  static const VerificationMeta _sourceNamesMeta = const VerificationMeta(
    'sourceNames',
  );
  @override
  late final GeneratedColumn<String> sourceNames = GeneratedColumn<String>(
    'source_names',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('[]'),
  );
  static const VerificationMeta _sourceEventIdMeta = const VerificationMeta(
    'sourceEventId',
  );
  @override
  late final GeneratedColumn<String> sourceEventId = GeneratedColumn<String>(
    'source_event_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _occurrenceIdMeta = const VerificationMeta(
    'occurrenceId',
  );
  @override
  late final GeneratedColumn<String> occurrenceId = GeneratedColumn<String>(
    'occurrence_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _eventIdentityMeta = const VerificationMeta(
    'eventIdentity',
  );
  @override
  late final GeneratedColumn<String> eventIdentity = GeneratedColumn<String>(
    'event_identity',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _recurrenceIdMeta = const VerificationMeta(
    'recurrenceId',
  );
  @override
  late final GeneratedColumn<String> recurrenceId = GeneratedColumn<String>(
    'recurrence_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _recurrenceSeriesIdMeta =
      const VerificationMeta('recurrenceSeriesId');
  @override
  late final GeneratedColumn<String> recurrenceSeriesId =
      GeneratedColumn<String>(
        'recurrence_series_id',
        aliasedName,
        true,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _recurrenceDateMeta = const VerificationMeta(
    'recurrenceDate',
  );
  @override
  late final GeneratedColumn<String> recurrenceDate = GeneratedColumn<String>(
    'recurrence_date',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _recurrenceTimeZoneIdMeta =
      const VerificationMeta('recurrenceTimeZoneId');
  @override
  late final GeneratedColumn<String> recurrenceTimeZoneId =
      GeneratedColumn<String>(
        'recurrence_time_zone_id',
        aliasedName,
        true,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _recurrenceStartMinutesMeta =
      const VerificationMeta('recurrenceStartMinutes');
  @override
  late final GeneratedColumn<int> recurrenceStartMinutes = GeneratedColumn<int>(
    'recurrence_start_minutes',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _isRecurrenceExceptionMeta =
      const VerificationMeta('isRecurrenceException');
  @override
  late final GeneratedColumn<bool> isRecurrenceException =
      GeneratedColumn<bool>(
        'is_recurrence_exception',
        aliasedName,
        false,
        type: DriftSqlType.bool,
        requiredDuringInsert: false,
        defaultConstraints: GeneratedColumn.constraintIsAlways(
          'CHECK ("is_recurrence_exception" IN (0, 1))',
        ),
        defaultValue: const Constant(false),
      );
  static const VerificationMeta _isRecurrenceCancelledMeta =
      const VerificationMeta('isRecurrenceCancelled');
  @override
  late final GeneratedColumn<bool> isRecurrenceCancelled =
      GeneratedColumn<bool>(
        'is_recurrence_cancelled',
        aliasedName,
        false,
        type: DriftSqlType.bool,
        requiredDuringInsert: false,
        defaultConstraints: GeneratedColumn.constraintIsAlways(
          'CHECK ("is_recurrence_cancelled" IN (0, 1))',
        ),
        defaultValue: const Constant(false),
      );
  static const VerificationMeta _nationalFocusCardIdMeta =
      const VerificationMeta('nationalFocusCardId');
  @override
  late final GeneratedColumn<String> nationalFocusCardId =
      GeneratedColumn<String>(
        'national_focus_card_id',
        aliasedName,
        true,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    userId,
    id,
    title,
    notes,
    startsAt,
    endsAt,
    allDay,
    allDayStartDate,
    allDayEndDateExclusive,
    isCompleted,
    completedAt,
    taskId,
    reminderMinutesBefore,
    origin,
    sourceIds,
    sourceNames,
    sourceEventId,
    occurrenceId,
    eventIdentity,
    recurrenceId,
    recurrenceSeriesId,
    recurrenceDate,
    recurrenceTimeZoneId,
    recurrenceStartMinutes,
    isRecurrenceException,
    isRecurrenceCancelled,
    nationalFocusCardId,
    createdAt,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'local_schedules';
  @override
  VerificationContext validateIntegrity(
    Insertable<LocalSchedule> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('user_id')) {
      context.handle(
        _userIdMeta,
        userId.isAcceptableOrUnknown(data['user_id']!, _userIdMeta),
      );
    } else if (isInserting) {
      context.missing(_userIdMeta);
    }
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('title')) {
      context.handle(
        _titleMeta,
        title.isAcceptableOrUnknown(data['title']!, _titleMeta),
      );
    } else if (isInserting) {
      context.missing(_titleMeta);
    }
    if (data.containsKey('notes')) {
      context.handle(
        _notesMeta,
        notes.isAcceptableOrUnknown(data['notes']!, _notesMeta),
      );
    }
    if (data.containsKey('starts_at')) {
      context.handle(
        _startsAtMeta,
        startsAt.isAcceptableOrUnknown(data['starts_at']!, _startsAtMeta),
      );
    } else if (isInserting) {
      context.missing(_startsAtMeta);
    }
    if (data.containsKey('ends_at')) {
      context.handle(
        _endsAtMeta,
        endsAt.isAcceptableOrUnknown(data['ends_at']!, _endsAtMeta),
      );
    } else if (isInserting) {
      context.missing(_endsAtMeta);
    }
    if (data.containsKey('all_day')) {
      context.handle(
        _allDayMeta,
        allDay.isAcceptableOrUnknown(data['all_day']!, _allDayMeta),
      );
    }
    if (data.containsKey('all_day_start_date')) {
      context.handle(
        _allDayStartDateMeta,
        allDayStartDate.isAcceptableOrUnknown(
          data['all_day_start_date']!,
          _allDayStartDateMeta,
        ),
      );
    }
    if (data.containsKey('all_day_end_date_exclusive')) {
      context.handle(
        _allDayEndDateExclusiveMeta,
        allDayEndDateExclusive.isAcceptableOrUnknown(
          data['all_day_end_date_exclusive']!,
          _allDayEndDateExclusiveMeta,
        ),
      );
    }
    if (data.containsKey('is_completed')) {
      context.handle(
        _isCompletedMeta,
        isCompleted.isAcceptableOrUnknown(
          data['is_completed']!,
          _isCompletedMeta,
        ),
      );
    }
    if (data.containsKey('completed_at')) {
      context.handle(
        _completedAtMeta,
        completedAt.isAcceptableOrUnknown(
          data['completed_at']!,
          _completedAtMeta,
        ),
      );
    }
    if (data.containsKey('task_id')) {
      context.handle(
        _taskIdMeta,
        taskId.isAcceptableOrUnknown(data['task_id']!, _taskIdMeta),
      );
    }
    if (data.containsKey('reminder_minutes_before')) {
      context.handle(
        _reminderMinutesBeforeMeta,
        reminderMinutesBefore.isAcceptableOrUnknown(
          data['reminder_minutes_before']!,
          _reminderMinutesBeforeMeta,
        ),
      );
    }
    if (data.containsKey('origin')) {
      context.handle(
        _originMeta,
        origin.isAcceptableOrUnknown(data['origin']!, _originMeta),
      );
    }
    if (data.containsKey('source_ids')) {
      context.handle(
        _sourceIdsMeta,
        sourceIds.isAcceptableOrUnknown(data['source_ids']!, _sourceIdsMeta),
      );
    }
    if (data.containsKey('source_names')) {
      context.handle(
        _sourceNamesMeta,
        sourceNames.isAcceptableOrUnknown(
          data['source_names']!,
          _sourceNamesMeta,
        ),
      );
    }
    if (data.containsKey('source_event_id')) {
      context.handle(
        _sourceEventIdMeta,
        sourceEventId.isAcceptableOrUnknown(
          data['source_event_id']!,
          _sourceEventIdMeta,
        ),
      );
    }
    if (data.containsKey('occurrence_id')) {
      context.handle(
        _occurrenceIdMeta,
        occurrenceId.isAcceptableOrUnknown(
          data['occurrence_id']!,
          _occurrenceIdMeta,
        ),
      );
    }
    if (data.containsKey('event_identity')) {
      context.handle(
        _eventIdentityMeta,
        eventIdentity.isAcceptableOrUnknown(
          data['event_identity']!,
          _eventIdentityMeta,
        ),
      );
    }
    if (data.containsKey('recurrence_id')) {
      context.handle(
        _recurrenceIdMeta,
        recurrenceId.isAcceptableOrUnknown(
          data['recurrence_id']!,
          _recurrenceIdMeta,
        ),
      );
    }
    if (data.containsKey('recurrence_series_id')) {
      context.handle(
        _recurrenceSeriesIdMeta,
        recurrenceSeriesId.isAcceptableOrUnknown(
          data['recurrence_series_id']!,
          _recurrenceSeriesIdMeta,
        ),
      );
    }
    if (data.containsKey('recurrence_date')) {
      context.handle(
        _recurrenceDateMeta,
        recurrenceDate.isAcceptableOrUnknown(
          data['recurrence_date']!,
          _recurrenceDateMeta,
        ),
      );
    }
    if (data.containsKey('recurrence_time_zone_id')) {
      context.handle(
        _recurrenceTimeZoneIdMeta,
        recurrenceTimeZoneId.isAcceptableOrUnknown(
          data['recurrence_time_zone_id']!,
          _recurrenceTimeZoneIdMeta,
        ),
      );
    }
    if (data.containsKey('recurrence_start_minutes')) {
      context.handle(
        _recurrenceStartMinutesMeta,
        recurrenceStartMinutes.isAcceptableOrUnknown(
          data['recurrence_start_minutes']!,
          _recurrenceStartMinutesMeta,
        ),
      );
    }
    if (data.containsKey('is_recurrence_exception')) {
      context.handle(
        _isRecurrenceExceptionMeta,
        isRecurrenceException.isAcceptableOrUnknown(
          data['is_recurrence_exception']!,
          _isRecurrenceExceptionMeta,
        ),
      );
    }
    if (data.containsKey('is_recurrence_cancelled')) {
      context.handle(
        _isRecurrenceCancelledMeta,
        isRecurrenceCancelled.isAcceptableOrUnknown(
          data['is_recurrence_cancelled']!,
          _isRecurrenceCancelledMeta,
        ),
      );
    }
    if (data.containsKey('national_focus_card_id')) {
      context.handle(
        _nationalFocusCardIdMeta,
        nationalFocusCardId.isAcceptableOrUnknown(
          data['national_focus_card_id']!,
          _nationalFocusCardIdMeta,
        ),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {userId, id};
  @override
  LocalSchedule map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return LocalSchedule(
      userId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}user_id'],
      )!,
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      title: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}title'],
      )!,
      notes: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}notes'],
      )!,
      startsAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}starts_at'],
      )!,
      endsAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}ends_at'],
      )!,
      allDay: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}all_day'],
      )!,
      allDayStartDate: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}all_day_start_date'],
      ),
      allDayEndDateExclusive: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}all_day_end_date_exclusive'],
      ),
      isCompleted: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_completed'],
      )!,
      completedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}completed_at'],
      ),
      taskId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}task_id'],
      ),
      reminderMinutesBefore: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}reminder_minutes_before'],
      ),
      origin: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}origin'],
      )!,
      sourceIds: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}source_ids'],
      )!,
      sourceNames: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}source_names'],
      )!,
      sourceEventId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}source_event_id'],
      ),
      occurrenceId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}occurrence_id'],
      ),
      eventIdentity: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}event_identity'],
      ),
      recurrenceId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}recurrence_id'],
      ),
      recurrenceSeriesId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}recurrence_series_id'],
      ),
      recurrenceDate: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}recurrence_date'],
      ),
      recurrenceTimeZoneId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}recurrence_time_zone_id'],
      ),
      recurrenceStartMinutes: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}recurrence_start_minutes'],
      ),
      isRecurrenceException: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_recurrence_exception'],
      )!,
      isRecurrenceCancelled: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_recurrence_cancelled'],
      )!,
      nationalFocusCardId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}national_focus_card_id'],
      ),
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $LocalSchedulesTable createAlias(String alias) {
    return $LocalSchedulesTable(attachedDatabase, alias);
  }
}

class LocalSchedule extends DataClass implements Insertable<LocalSchedule> {
  final String userId;
  final String id;
  final String title;
  final String notes;
  final DateTime startsAt;
  final DateTime endsAt;
  final bool allDay;
  final String? allDayStartDate;
  final String? allDayEndDateExclusive;
  final bool isCompleted;
  final DateTime? completedAt;
  final String? taskId;

  /// 可选提醒偏移（开始前多少分钟）；投递不在本表，未设置即不提醒。
  final int? reminderMinutesBefore;
  final String origin;
  final String sourceIds;
  final String sourceNames;
  final String? sourceEventId;
  final String? occurrenceId;
  final String? eventIdentity;

  /// 重复规则的当前归属；null 表示独立日程。
  final String? recurrenceId;

  /// 稳定系列身份：“本次及以后”截断后仍保留原值，实例身份不漂移。
  final String? recurrenceSeriesId;

  /// 该实例原始的本地开始日期（规则时区），展开与去重的稳定依据。
  final String? recurrenceDate;

  /// 生成该实例时使用的 IANA 时区，随实例保存以防后续重算漂移。
  final String? recurrenceTimeZoneId;

  /// 生成该实例时的本地开始分钟，配合时区与日期锁定原来的挂钟时刻。
  final int? recurrenceStartMinutes;

  /// 已确认的“仅本次”改写：实例被单独改写过，规则不再覆盖它。
  final bool isRecurrenceException;

  /// 单实例删除的墓碑：行保留以免再次展开时复活，读取时过滤。
  final bool isRecurrenceCancelled;

  /// 42：该日程指向的国策卡；与 `taskId` 互斥（一条日程只能挂一种业务对象）。
  final String? nationalFocusCardId;
  final DateTime createdAt;
  final DateTime updatedAt;
  const LocalSchedule({
    required this.userId,
    required this.id,
    required this.title,
    required this.notes,
    required this.startsAt,
    required this.endsAt,
    required this.allDay,
    this.allDayStartDate,
    this.allDayEndDateExclusive,
    required this.isCompleted,
    this.completedAt,
    this.taskId,
    this.reminderMinutesBefore,
    required this.origin,
    required this.sourceIds,
    required this.sourceNames,
    this.sourceEventId,
    this.occurrenceId,
    this.eventIdentity,
    this.recurrenceId,
    this.recurrenceSeriesId,
    this.recurrenceDate,
    this.recurrenceTimeZoneId,
    this.recurrenceStartMinutes,
    required this.isRecurrenceException,
    required this.isRecurrenceCancelled,
    this.nationalFocusCardId,
    required this.createdAt,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['user_id'] = Variable<String>(userId);
    map['id'] = Variable<String>(id);
    map['title'] = Variable<String>(title);
    map['notes'] = Variable<String>(notes);
    map['starts_at'] = Variable<DateTime>(startsAt);
    map['ends_at'] = Variable<DateTime>(endsAt);
    map['all_day'] = Variable<bool>(allDay);
    if (!nullToAbsent || allDayStartDate != null) {
      map['all_day_start_date'] = Variable<String>(allDayStartDate);
    }
    if (!nullToAbsent || allDayEndDateExclusive != null) {
      map['all_day_end_date_exclusive'] = Variable<String>(
        allDayEndDateExclusive,
      );
    }
    map['is_completed'] = Variable<bool>(isCompleted);
    if (!nullToAbsent || completedAt != null) {
      map['completed_at'] = Variable<DateTime>(completedAt);
    }
    if (!nullToAbsent || taskId != null) {
      map['task_id'] = Variable<String>(taskId);
    }
    if (!nullToAbsent || reminderMinutesBefore != null) {
      map['reminder_minutes_before'] = Variable<int>(reminderMinutesBefore);
    }
    map['origin'] = Variable<String>(origin);
    map['source_ids'] = Variable<String>(sourceIds);
    map['source_names'] = Variable<String>(sourceNames);
    if (!nullToAbsent || sourceEventId != null) {
      map['source_event_id'] = Variable<String>(sourceEventId);
    }
    if (!nullToAbsent || occurrenceId != null) {
      map['occurrence_id'] = Variable<String>(occurrenceId);
    }
    if (!nullToAbsent || eventIdentity != null) {
      map['event_identity'] = Variable<String>(eventIdentity);
    }
    if (!nullToAbsent || recurrenceId != null) {
      map['recurrence_id'] = Variable<String>(recurrenceId);
    }
    if (!nullToAbsent || recurrenceSeriesId != null) {
      map['recurrence_series_id'] = Variable<String>(recurrenceSeriesId);
    }
    if (!nullToAbsent || recurrenceDate != null) {
      map['recurrence_date'] = Variable<String>(recurrenceDate);
    }
    if (!nullToAbsent || recurrenceTimeZoneId != null) {
      map['recurrence_time_zone_id'] = Variable<String>(recurrenceTimeZoneId);
    }
    if (!nullToAbsent || recurrenceStartMinutes != null) {
      map['recurrence_start_minutes'] = Variable<int>(recurrenceStartMinutes);
    }
    map['is_recurrence_exception'] = Variable<bool>(isRecurrenceException);
    map['is_recurrence_cancelled'] = Variable<bool>(isRecurrenceCancelled);
    if (!nullToAbsent || nationalFocusCardId != null) {
      map['national_focus_card_id'] = Variable<String>(nationalFocusCardId);
    }
    map['created_at'] = Variable<DateTime>(createdAt);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    return map;
  }

  LocalSchedulesCompanion toCompanion(bool nullToAbsent) {
    return LocalSchedulesCompanion(
      userId: Value(userId),
      id: Value(id),
      title: Value(title),
      notes: Value(notes),
      startsAt: Value(startsAt),
      endsAt: Value(endsAt),
      allDay: Value(allDay),
      allDayStartDate: allDayStartDate == null && nullToAbsent
          ? const Value.absent()
          : Value(allDayStartDate),
      allDayEndDateExclusive: allDayEndDateExclusive == null && nullToAbsent
          ? const Value.absent()
          : Value(allDayEndDateExclusive),
      isCompleted: Value(isCompleted),
      completedAt: completedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(completedAt),
      taskId: taskId == null && nullToAbsent
          ? const Value.absent()
          : Value(taskId),
      reminderMinutesBefore: reminderMinutesBefore == null && nullToAbsent
          ? const Value.absent()
          : Value(reminderMinutesBefore),
      origin: Value(origin),
      sourceIds: Value(sourceIds),
      sourceNames: Value(sourceNames),
      sourceEventId: sourceEventId == null && nullToAbsent
          ? const Value.absent()
          : Value(sourceEventId),
      occurrenceId: occurrenceId == null && nullToAbsent
          ? const Value.absent()
          : Value(occurrenceId),
      eventIdentity: eventIdentity == null && nullToAbsent
          ? const Value.absent()
          : Value(eventIdentity),
      recurrenceId: recurrenceId == null && nullToAbsent
          ? const Value.absent()
          : Value(recurrenceId),
      recurrenceSeriesId: recurrenceSeriesId == null && nullToAbsent
          ? const Value.absent()
          : Value(recurrenceSeriesId),
      recurrenceDate: recurrenceDate == null && nullToAbsent
          ? const Value.absent()
          : Value(recurrenceDate),
      recurrenceTimeZoneId: recurrenceTimeZoneId == null && nullToAbsent
          ? const Value.absent()
          : Value(recurrenceTimeZoneId),
      recurrenceStartMinutes: recurrenceStartMinutes == null && nullToAbsent
          ? const Value.absent()
          : Value(recurrenceStartMinutes),
      isRecurrenceException: Value(isRecurrenceException),
      isRecurrenceCancelled: Value(isRecurrenceCancelled),
      nationalFocusCardId: nationalFocusCardId == null && nullToAbsent
          ? const Value.absent()
          : Value(nationalFocusCardId),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
    );
  }

  factory LocalSchedule.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return LocalSchedule(
      userId: serializer.fromJson<String>(json['userId']),
      id: serializer.fromJson<String>(json['id']),
      title: serializer.fromJson<String>(json['title']),
      notes: serializer.fromJson<String>(json['notes']),
      startsAt: serializer.fromJson<DateTime>(json['startsAt']),
      endsAt: serializer.fromJson<DateTime>(json['endsAt']),
      allDay: serializer.fromJson<bool>(json['allDay']),
      allDayStartDate: serializer.fromJson<String?>(json['allDayStartDate']),
      allDayEndDateExclusive: serializer.fromJson<String?>(
        json['allDayEndDateExclusive'],
      ),
      isCompleted: serializer.fromJson<bool>(json['isCompleted']),
      completedAt: serializer.fromJson<DateTime?>(json['completedAt']),
      taskId: serializer.fromJson<String?>(json['taskId']),
      reminderMinutesBefore: serializer.fromJson<int?>(
        json['reminderMinutesBefore'],
      ),
      origin: serializer.fromJson<String>(json['origin']),
      sourceIds: serializer.fromJson<String>(json['sourceIds']),
      sourceNames: serializer.fromJson<String>(json['sourceNames']),
      sourceEventId: serializer.fromJson<String?>(json['sourceEventId']),
      occurrenceId: serializer.fromJson<String?>(json['occurrenceId']),
      eventIdentity: serializer.fromJson<String?>(json['eventIdentity']),
      recurrenceId: serializer.fromJson<String?>(json['recurrenceId']),
      recurrenceSeriesId: serializer.fromJson<String?>(
        json['recurrenceSeriesId'],
      ),
      recurrenceDate: serializer.fromJson<String?>(json['recurrenceDate']),
      recurrenceTimeZoneId: serializer.fromJson<String?>(
        json['recurrenceTimeZoneId'],
      ),
      recurrenceStartMinutes: serializer.fromJson<int?>(
        json['recurrenceStartMinutes'],
      ),
      isRecurrenceException: serializer.fromJson<bool>(
        json['isRecurrenceException'],
      ),
      isRecurrenceCancelled: serializer.fromJson<bool>(
        json['isRecurrenceCancelled'],
      ),
      nationalFocusCardId: serializer.fromJson<String?>(
        json['nationalFocusCardId'],
      ),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'userId': serializer.toJson<String>(userId),
      'id': serializer.toJson<String>(id),
      'title': serializer.toJson<String>(title),
      'notes': serializer.toJson<String>(notes),
      'startsAt': serializer.toJson<DateTime>(startsAt),
      'endsAt': serializer.toJson<DateTime>(endsAt),
      'allDay': serializer.toJson<bool>(allDay),
      'allDayStartDate': serializer.toJson<String?>(allDayStartDate),
      'allDayEndDateExclusive': serializer.toJson<String?>(
        allDayEndDateExclusive,
      ),
      'isCompleted': serializer.toJson<bool>(isCompleted),
      'completedAt': serializer.toJson<DateTime?>(completedAt),
      'taskId': serializer.toJson<String?>(taskId),
      'reminderMinutesBefore': serializer.toJson<int?>(reminderMinutesBefore),
      'origin': serializer.toJson<String>(origin),
      'sourceIds': serializer.toJson<String>(sourceIds),
      'sourceNames': serializer.toJson<String>(sourceNames),
      'sourceEventId': serializer.toJson<String?>(sourceEventId),
      'occurrenceId': serializer.toJson<String?>(occurrenceId),
      'eventIdentity': serializer.toJson<String?>(eventIdentity),
      'recurrenceId': serializer.toJson<String?>(recurrenceId),
      'recurrenceSeriesId': serializer.toJson<String?>(recurrenceSeriesId),
      'recurrenceDate': serializer.toJson<String?>(recurrenceDate),
      'recurrenceTimeZoneId': serializer.toJson<String?>(recurrenceTimeZoneId),
      'recurrenceStartMinutes': serializer.toJson<int?>(recurrenceStartMinutes),
      'isRecurrenceException': serializer.toJson<bool>(isRecurrenceException),
      'isRecurrenceCancelled': serializer.toJson<bool>(isRecurrenceCancelled),
      'nationalFocusCardId': serializer.toJson<String?>(nationalFocusCardId),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
    };
  }

  LocalSchedule copyWith({
    String? userId,
    String? id,
    String? title,
    String? notes,
    DateTime? startsAt,
    DateTime? endsAt,
    bool? allDay,
    Value<String?> allDayStartDate = const Value.absent(),
    Value<String?> allDayEndDateExclusive = const Value.absent(),
    bool? isCompleted,
    Value<DateTime?> completedAt = const Value.absent(),
    Value<String?> taskId = const Value.absent(),
    Value<int?> reminderMinutesBefore = const Value.absent(),
    String? origin,
    String? sourceIds,
    String? sourceNames,
    Value<String?> sourceEventId = const Value.absent(),
    Value<String?> occurrenceId = const Value.absent(),
    Value<String?> eventIdentity = const Value.absent(),
    Value<String?> recurrenceId = const Value.absent(),
    Value<String?> recurrenceSeriesId = const Value.absent(),
    Value<String?> recurrenceDate = const Value.absent(),
    Value<String?> recurrenceTimeZoneId = const Value.absent(),
    Value<int?> recurrenceStartMinutes = const Value.absent(),
    bool? isRecurrenceException,
    bool? isRecurrenceCancelled,
    Value<String?> nationalFocusCardId = const Value.absent(),
    DateTime? createdAt,
    DateTime? updatedAt,
  }) => LocalSchedule(
    userId: userId ?? this.userId,
    id: id ?? this.id,
    title: title ?? this.title,
    notes: notes ?? this.notes,
    startsAt: startsAt ?? this.startsAt,
    endsAt: endsAt ?? this.endsAt,
    allDay: allDay ?? this.allDay,
    allDayStartDate: allDayStartDate.present
        ? allDayStartDate.value
        : this.allDayStartDate,
    allDayEndDateExclusive: allDayEndDateExclusive.present
        ? allDayEndDateExclusive.value
        : this.allDayEndDateExclusive,
    isCompleted: isCompleted ?? this.isCompleted,
    completedAt: completedAt.present ? completedAt.value : this.completedAt,
    taskId: taskId.present ? taskId.value : this.taskId,
    reminderMinutesBefore: reminderMinutesBefore.present
        ? reminderMinutesBefore.value
        : this.reminderMinutesBefore,
    origin: origin ?? this.origin,
    sourceIds: sourceIds ?? this.sourceIds,
    sourceNames: sourceNames ?? this.sourceNames,
    sourceEventId: sourceEventId.present
        ? sourceEventId.value
        : this.sourceEventId,
    occurrenceId: occurrenceId.present ? occurrenceId.value : this.occurrenceId,
    eventIdentity: eventIdentity.present
        ? eventIdentity.value
        : this.eventIdentity,
    recurrenceId: recurrenceId.present ? recurrenceId.value : this.recurrenceId,
    recurrenceSeriesId: recurrenceSeriesId.present
        ? recurrenceSeriesId.value
        : this.recurrenceSeriesId,
    recurrenceDate: recurrenceDate.present
        ? recurrenceDate.value
        : this.recurrenceDate,
    recurrenceTimeZoneId: recurrenceTimeZoneId.present
        ? recurrenceTimeZoneId.value
        : this.recurrenceTimeZoneId,
    recurrenceStartMinutes: recurrenceStartMinutes.present
        ? recurrenceStartMinutes.value
        : this.recurrenceStartMinutes,
    isRecurrenceException: isRecurrenceException ?? this.isRecurrenceException,
    isRecurrenceCancelled: isRecurrenceCancelled ?? this.isRecurrenceCancelled,
    nationalFocusCardId: nationalFocusCardId.present
        ? nationalFocusCardId.value
        : this.nationalFocusCardId,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  LocalSchedule copyWithCompanion(LocalSchedulesCompanion data) {
    return LocalSchedule(
      userId: data.userId.present ? data.userId.value : this.userId,
      id: data.id.present ? data.id.value : this.id,
      title: data.title.present ? data.title.value : this.title,
      notes: data.notes.present ? data.notes.value : this.notes,
      startsAt: data.startsAt.present ? data.startsAt.value : this.startsAt,
      endsAt: data.endsAt.present ? data.endsAt.value : this.endsAt,
      allDay: data.allDay.present ? data.allDay.value : this.allDay,
      allDayStartDate: data.allDayStartDate.present
          ? data.allDayStartDate.value
          : this.allDayStartDate,
      allDayEndDateExclusive: data.allDayEndDateExclusive.present
          ? data.allDayEndDateExclusive.value
          : this.allDayEndDateExclusive,
      isCompleted: data.isCompleted.present
          ? data.isCompleted.value
          : this.isCompleted,
      completedAt: data.completedAt.present
          ? data.completedAt.value
          : this.completedAt,
      taskId: data.taskId.present ? data.taskId.value : this.taskId,
      reminderMinutesBefore: data.reminderMinutesBefore.present
          ? data.reminderMinutesBefore.value
          : this.reminderMinutesBefore,
      origin: data.origin.present ? data.origin.value : this.origin,
      sourceIds: data.sourceIds.present ? data.sourceIds.value : this.sourceIds,
      sourceNames: data.sourceNames.present
          ? data.sourceNames.value
          : this.sourceNames,
      sourceEventId: data.sourceEventId.present
          ? data.sourceEventId.value
          : this.sourceEventId,
      occurrenceId: data.occurrenceId.present
          ? data.occurrenceId.value
          : this.occurrenceId,
      eventIdentity: data.eventIdentity.present
          ? data.eventIdentity.value
          : this.eventIdentity,
      recurrenceId: data.recurrenceId.present
          ? data.recurrenceId.value
          : this.recurrenceId,
      recurrenceSeriesId: data.recurrenceSeriesId.present
          ? data.recurrenceSeriesId.value
          : this.recurrenceSeriesId,
      recurrenceDate: data.recurrenceDate.present
          ? data.recurrenceDate.value
          : this.recurrenceDate,
      recurrenceTimeZoneId: data.recurrenceTimeZoneId.present
          ? data.recurrenceTimeZoneId.value
          : this.recurrenceTimeZoneId,
      recurrenceStartMinutes: data.recurrenceStartMinutes.present
          ? data.recurrenceStartMinutes.value
          : this.recurrenceStartMinutes,
      isRecurrenceException: data.isRecurrenceException.present
          ? data.isRecurrenceException.value
          : this.isRecurrenceException,
      isRecurrenceCancelled: data.isRecurrenceCancelled.present
          ? data.isRecurrenceCancelled.value
          : this.isRecurrenceCancelled,
      nationalFocusCardId: data.nationalFocusCardId.present
          ? data.nationalFocusCardId.value
          : this.nationalFocusCardId,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('LocalSchedule(')
          ..write('userId: $userId, ')
          ..write('id: $id, ')
          ..write('title: $title, ')
          ..write('notes: $notes, ')
          ..write('startsAt: $startsAt, ')
          ..write('endsAt: $endsAt, ')
          ..write('allDay: $allDay, ')
          ..write('allDayStartDate: $allDayStartDate, ')
          ..write('allDayEndDateExclusive: $allDayEndDateExclusive, ')
          ..write('isCompleted: $isCompleted, ')
          ..write('completedAt: $completedAt, ')
          ..write('taskId: $taskId, ')
          ..write('reminderMinutesBefore: $reminderMinutesBefore, ')
          ..write('origin: $origin, ')
          ..write('sourceIds: $sourceIds, ')
          ..write('sourceNames: $sourceNames, ')
          ..write('sourceEventId: $sourceEventId, ')
          ..write('occurrenceId: $occurrenceId, ')
          ..write('eventIdentity: $eventIdentity, ')
          ..write('recurrenceId: $recurrenceId, ')
          ..write('recurrenceSeriesId: $recurrenceSeriesId, ')
          ..write('recurrenceDate: $recurrenceDate, ')
          ..write('recurrenceTimeZoneId: $recurrenceTimeZoneId, ')
          ..write('recurrenceStartMinutes: $recurrenceStartMinutes, ')
          ..write('isRecurrenceException: $isRecurrenceException, ')
          ..write('isRecurrenceCancelled: $isRecurrenceCancelled, ')
          ..write('nationalFocusCardId: $nationalFocusCardId, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hashAll([
    userId,
    id,
    title,
    notes,
    startsAt,
    endsAt,
    allDay,
    allDayStartDate,
    allDayEndDateExclusive,
    isCompleted,
    completedAt,
    taskId,
    reminderMinutesBefore,
    origin,
    sourceIds,
    sourceNames,
    sourceEventId,
    occurrenceId,
    eventIdentity,
    recurrenceId,
    recurrenceSeriesId,
    recurrenceDate,
    recurrenceTimeZoneId,
    recurrenceStartMinutes,
    isRecurrenceException,
    isRecurrenceCancelled,
    nationalFocusCardId,
    createdAt,
    updatedAt,
  ]);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is LocalSchedule &&
          other.userId == this.userId &&
          other.id == this.id &&
          other.title == this.title &&
          other.notes == this.notes &&
          other.startsAt == this.startsAt &&
          other.endsAt == this.endsAt &&
          other.allDay == this.allDay &&
          other.allDayStartDate == this.allDayStartDate &&
          other.allDayEndDateExclusive == this.allDayEndDateExclusive &&
          other.isCompleted == this.isCompleted &&
          other.completedAt == this.completedAt &&
          other.taskId == this.taskId &&
          other.reminderMinutesBefore == this.reminderMinutesBefore &&
          other.origin == this.origin &&
          other.sourceIds == this.sourceIds &&
          other.sourceNames == this.sourceNames &&
          other.sourceEventId == this.sourceEventId &&
          other.occurrenceId == this.occurrenceId &&
          other.eventIdentity == this.eventIdentity &&
          other.recurrenceId == this.recurrenceId &&
          other.recurrenceSeriesId == this.recurrenceSeriesId &&
          other.recurrenceDate == this.recurrenceDate &&
          other.recurrenceTimeZoneId == this.recurrenceTimeZoneId &&
          other.recurrenceStartMinutes == this.recurrenceStartMinutes &&
          other.isRecurrenceException == this.isRecurrenceException &&
          other.isRecurrenceCancelled == this.isRecurrenceCancelled &&
          other.nationalFocusCardId == this.nationalFocusCardId &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt);
}

class LocalSchedulesCompanion extends UpdateCompanion<LocalSchedule> {
  final Value<String> userId;
  final Value<String> id;
  final Value<String> title;
  final Value<String> notes;
  final Value<DateTime> startsAt;
  final Value<DateTime> endsAt;
  final Value<bool> allDay;
  final Value<String?> allDayStartDate;
  final Value<String?> allDayEndDateExclusive;
  final Value<bool> isCompleted;
  final Value<DateTime?> completedAt;
  final Value<String?> taskId;
  final Value<int?> reminderMinutesBefore;
  final Value<String> origin;
  final Value<String> sourceIds;
  final Value<String> sourceNames;
  final Value<String?> sourceEventId;
  final Value<String?> occurrenceId;
  final Value<String?> eventIdentity;
  final Value<String?> recurrenceId;
  final Value<String?> recurrenceSeriesId;
  final Value<String?> recurrenceDate;
  final Value<String?> recurrenceTimeZoneId;
  final Value<int?> recurrenceStartMinutes;
  final Value<bool> isRecurrenceException;
  final Value<bool> isRecurrenceCancelled;
  final Value<String?> nationalFocusCardId;
  final Value<DateTime> createdAt;
  final Value<DateTime> updatedAt;
  final Value<int> rowid;
  const LocalSchedulesCompanion({
    this.userId = const Value.absent(),
    this.id = const Value.absent(),
    this.title = const Value.absent(),
    this.notes = const Value.absent(),
    this.startsAt = const Value.absent(),
    this.endsAt = const Value.absent(),
    this.allDay = const Value.absent(),
    this.allDayStartDate = const Value.absent(),
    this.allDayEndDateExclusive = const Value.absent(),
    this.isCompleted = const Value.absent(),
    this.completedAt = const Value.absent(),
    this.taskId = const Value.absent(),
    this.reminderMinutesBefore = const Value.absent(),
    this.origin = const Value.absent(),
    this.sourceIds = const Value.absent(),
    this.sourceNames = const Value.absent(),
    this.sourceEventId = const Value.absent(),
    this.occurrenceId = const Value.absent(),
    this.eventIdentity = const Value.absent(),
    this.recurrenceId = const Value.absent(),
    this.recurrenceSeriesId = const Value.absent(),
    this.recurrenceDate = const Value.absent(),
    this.recurrenceTimeZoneId = const Value.absent(),
    this.recurrenceStartMinutes = const Value.absent(),
    this.isRecurrenceException = const Value.absent(),
    this.isRecurrenceCancelled = const Value.absent(),
    this.nationalFocusCardId = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  LocalSchedulesCompanion.insert({
    required String userId,
    required String id,
    required String title,
    this.notes = const Value.absent(),
    required DateTime startsAt,
    required DateTime endsAt,
    this.allDay = const Value.absent(),
    this.allDayStartDate = const Value.absent(),
    this.allDayEndDateExclusive = const Value.absent(),
    this.isCompleted = const Value.absent(),
    this.completedAt = const Value.absent(),
    this.taskId = const Value.absent(),
    this.reminderMinutesBefore = const Value.absent(),
    this.origin = const Value.absent(),
    this.sourceIds = const Value.absent(),
    this.sourceNames = const Value.absent(),
    this.sourceEventId = const Value.absent(),
    this.occurrenceId = const Value.absent(),
    this.eventIdentity = const Value.absent(),
    this.recurrenceId = const Value.absent(),
    this.recurrenceSeriesId = const Value.absent(),
    this.recurrenceDate = const Value.absent(),
    this.recurrenceTimeZoneId = const Value.absent(),
    this.recurrenceStartMinutes = const Value.absent(),
    this.isRecurrenceException = const Value.absent(),
    this.isRecurrenceCancelled = const Value.absent(),
    this.nationalFocusCardId = const Value.absent(),
    required DateTime createdAt,
    required DateTime updatedAt,
    this.rowid = const Value.absent(),
  }) : userId = Value(userId),
       id = Value(id),
       title = Value(title),
       startsAt = Value(startsAt),
       endsAt = Value(endsAt),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt);
  static Insertable<LocalSchedule> custom({
    Expression<String>? userId,
    Expression<String>? id,
    Expression<String>? title,
    Expression<String>? notes,
    Expression<DateTime>? startsAt,
    Expression<DateTime>? endsAt,
    Expression<bool>? allDay,
    Expression<String>? allDayStartDate,
    Expression<String>? allDayEndDateExclusive,
    Expression<bool>? isCompleted,
    Expression<DateTime>? completedAt,
    Expression<String>? taskId,
    Expression<int>? reminderMinutesBefore,
    Expression<String>? origin,
    Expression<String>? sourceIds,
    Expression<String>? sourceNames,
    Expression<String>? sourceEventId,
    Expression<String>? occurrenceId,
    Expression<String>? eventIdentity,
    Expression<String>? recurrenceId,
    Expression<String>? recurrenceSeriesId,
    Expression<String>? recurrenceDate,
    Expression<String>? recurrenceTimeZoneId,
    Expression<int>? recurrenceStartMinutes,
    Expression<bool>? isRecurrenceException,
    Expression<bool>? isRecurrenceCancelled,
    Expression<String>? nationalFocusCardId,
    Expression<DateTime>? createdAt,
    Expression<DateTime>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (userId != null) 'user_id': userId,
      if (id != null) 'id': id,
      if (title != null) 'title': title,
      if (notes != null) 'notes': notes,
      if (startsAt != null) 'starts_at': startsAt,
      if (endsAt != null) 'ends_at': endsAt,
      if (allDay != null) 'all_day': allDay,
      if (allDayStartDate != null) 'all_day_start_date': allDayStartDate,
      if (allDayEndDateExclusive != null)
        'all_day_end_date_exclusive': allDayEndDateExclusive,
      if (isCompleted != null) 'is_completed': isCompleted,
      if (completedAt != null) 'completed_at': completedAt,
      if (taskId != null) 'task_id': taskId,
      if (reminderMinutesBefore != null)
        'reminder_minutes_before': reminderMinutesBefore,
      if (origin != null) 'origin': origin,
      if (sourceIds != null) 'source_ids': sourceIds,
      if (sourceNames != null) 'source_names': sourceNames,
      if (sourceEventId != null) 'source_event_id': sourceEventId,
      if (occurrenceId != null) 'occurrence_id': occurrenceId,
      if (eventIdentity != null) 'event_identity': eventIdentity,
      if (recurrenceId != null) 'recurrence_id': recurrenceId,
      if (recurrenceSeriesId != null)
        'recurrence_series_id': recurrenceSeriesId,
      if (recurrenceDate != null) 'recurrence_date': recurrenceDate,
      if (recurrenceTimeZoneId != null)
        'recurrence_time_zone_id': recurrenceTimeZoneId,
      if (recurrenceStartMinutes != null)
        'recurrence_start_minutes': recurrenceStartMinutes,
      if (isRecurrenceException != null)
        'is_recurrence_exception': isRecurrenceException,
      if (isRecurrenceCancelled != null)
        'is_recurrence_cancelled': isRecurrenceCancelled,
      if (nationalFocusCardId != null)
        'national_focus_card_id': nationalFocusCardId,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  LocalSchedulesCompanion copyWith({
    Value<String>? userId,
    Value<String>? id,
    Value<String>? title,
    Value<String>? notes,
    Value<DateTime>? startsAt,
    Value<DateTime>? endsAt,
    Value<bool>? allDay,
    Value<String?>? allDayStartDate,
    Value<String?>? allDayEndDateExclusive,
    Value<bool>? isCompleted,
    Value<DateTime?>? completedAt,
    Value<String?>? taskId,
    Value<int?>? reminderMinutesBefore,
    Value<String>? origin,
    Value<String>? sourceIds,
    Value<String>? sourceNames,
    Value<String?>? sourceEventId,
    Value<String?>? occurrenceId,
    Value<String?>? eventIdentity,
    Value<String?>? recurrenceId,
    Value<String?>? recurrenceSeriesId,
    Value<String?>? recurrenceDate,
    Value<String?>? recurrenceTimeZoneId,
    Value<int?>? recurrenceStartMinutes,
    Value<bool>? isRecurrenceException,
    Value<bool>? isRecurrenceCancelled,
    Value<String?>? nationalFocusCardId,
    Value<DateTime>? createdAt,
    Value<DateTime>? updatedAt,
    Value<int>? rowid,
  }) {
    return LocalSchedulesCompanion(
      userId: userId ?? this.userId,
      id: id ?? this.id,
      title: title ?? this.title,
      notes: notes ?? this.notes,
      startsAt: startsAt ?? this.startsAt,
      endsAt: endsAt ?? this.endsAt,
      allDay: allDay ?? this.allDay,
      allDayStartDate: allDayStartDate ?? this.allDayStartDate,
      allDayEndDateExclusive:
          allDayEndDateExclusive ?? this.allDayEndDateExclusive,
      isCompleted: isCompleted ?? this.isCompleted,
      completedAt: completedAt ?? this.completedAt,
      taskId: taskId ?? this.taskId,
      reminderMinutesBefore:
          reminderMinutesBefore ?? this.reminderMinutesBefore,
      origin: origin ?? this.origin,
      sourceIds: sourceIds ?? this.sourceIds,
      sourceNames: sourceNames ?? this.sourceNames,
      sourceEventId: sourceEventId ?? this.sourceEventId,
      occurrenceId: occurrenceId ?? this.occurrenceId,
      eventIdentity: eventIdentity ?? this.eventIdentity,
      recurrenceId: recurrenceId ?? this.recurrenceId,
      recurrenceSeriesId: recurrenceSeriesId ?? this.recurrenceSeriesId,
      recurrenceDate: recurrenceDate ?? this.recurrenceDate,
      recurrenceTimeZoneId: recurrenceTimeZoneId ?? this.recurrenceTimeZoneId,
      recurrenceStartMinutes:
          recurrenceStartMinutes ?? this.recurrenceStartMinutes,
      isRecurrenceException:
          isRecurrenceException ?? this.isRecurrenceException,
      isRecurrenceCancelled:
          isRecurrenceCancelled ?? this.isRecurrenceCancelled,
      nationalFocusCardId: nationalFocusCardId ?? this.nationalFocusCardId,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (userId.present) {
      map['user_id'] = Variable<String>(userId.value);
    }
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (notes.present) {
      map['notes'] = Variable<String>(notes.value);
    }
    if (startsAt.present) {
      map['starts_at'] = Variable<DateTime>(startsAt.value);
    }
    if (endsAt.present) {
      map['ends_at'] = Variable<DateTime>(endsAt.value);
    }
    if (allDay.present) {
      map['all_day'] = Variable<bool>(allDay.value);
    }
    if (allDayStartDate.present) {
      map['all_day_start_date'] = Variable<String>(allDayStartDate.value);
    }
    if (allDayEndDateExclusive.present) {
      map['all_day_end_date_exclusive'] = Variable<String>(
        allDayEndDateExclusive.value,
      );
    }
    if (isCompleted.present) {
      map['is_completed'] = Variable<bool>(isCompleted.value);
    }
    if (completedAt.present) {
      map['completed_at'] = Variable<DateTime>(completedAt.value);
    }
    if (taskId.present) {
      map['task_id'] = Variable<String>(taskId.value);
    }
    if (reminderMinutesBefore.present) {
      map['reminder_minutes_before'] = Variable<int>(
        reminderMinutesBefore.value,
      );
    }
    if (origin.present) {
      map['origin'] = Variable<String>(origin.value);
    }
    if (sourceIds.present) {
      map['source_ids'] = Variable<String>(sourceIds.value);
    }
    if (sourceNames.present) {
      map['source_names'] = Variable<String>(sourceNames.value);
    }
    if (sourceEventId.present) {
      map['source_event_id'] = Variable<String>(sourceEventId.value);
    }
    if (occurrenceId.present) {
      map['occurrence_id'] = Variable<String>(occurrenceId.value);
    }
    if (eventIdentity.present) {
      map['event_identity'] = Variable<String>(eventIdentity.value);
    }
    if (recurrenceId.present) {
      map['recurrence_id'] = Variable<String>(recurrenceId.value);
    }
    if (recurrenceSeriesId.present) {
      map['recurrence_series_id'] = Variable<String>(recurrenceSeriesId.value);
    }
    if (recurrenceDate.present) {
      map['recurrence_date'] = Variable<String>(recurrenceDate.value);
    }
    if (recurrenceTimeZoneId.present) {
      map['recurrence_time_zone_id'] = Variable<String>(
        recurrenceTimeZoneId.value,
      );
    }
    if (recurrenceStartMinutes.present) {
      map['recurrence_start_minutes'] = Variable<int>(
        recurrenceStartMinutes.value,
      );
    }
    if (isRecurrenceException.present) {
      map['is_recurrence_exception'] = Variable<bool>(
        isRecurrenceException.value,
      );
    }
    if (isRecurrenceCancelled.present) {
      map['is_recurrence_cancelled'] = Variable<bool>(
        isRecurrenceCancelled.value,
      );
    }
    if (nationalFocusCardId.present) {
      map['national_focus_card_id'] = Variable<String>(
        nationalFocusCardId.value,
      );
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('LocalSchedulesCompanion(')
          ..write('userId: $userId, ')
          ..write('id: $id, ')
          ..write('title: $title, ')
          ..write('notes: $notes, ')
          ..write('startsAt: $startsAt, ')
          ..write('endsAt: $endsAt, ')
          ..write('allDay: $allDay, ')
          ..write('allDayStartDate: $allDayStartDate, ')
          ..write('allDayEndDateExclusive: $allDayEndDateExclusive, ')
          ..write('isCompleted: $isCompleted, ')
          ..write('completedAt: $completedAt, ')
          ..write('taskId: $taskId, ')
          ..write('reminderMinutesBefore: $reminderMinutesBefore, ')
          ..write('origin: $origin, ')
          ..write('sourceIds: $sourceIds, ')
          ..write('sourceNames: $sourceNames, ')
          ..write('sourceEventId: $sourceEventId, ')
          ..write('occurrenceId: $occurrenceId, ')
          ..write('eventIdentity: $eventIdentity, ')
          ..write('recurrenceId: $recurrenceId, ')
          ..write('recurrenceSeriesId: $recurrenceSeriesId, ')
          ..write('recurrenceDate: $recurrenceDate, ')
          ..write('recurrenceTimeZoneId: $recurrenceTimeZoneId, ')
          ..write('recurrenceStartMinutes: $recurrenceStartMinutes, ')
          ..write('isRecurrenceException: $isRecurrenceException, ')
          ..write('isRecurrenceCancelled: $isRecurrenceCancelled, ')
          ..write('nationalFocusCardId: $nationalFocusCardId, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $LocalScheduleRecurrencesTable extends LocalScheduleRecurrences
    with TableInfo<$LocalScheduleRecurrencesTable, LocalScheduleRecurrence> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $LocalScheduleRecurrencesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _userIdMeta = const VerificationMeta('userId');
  @override
  late final GeneratedColumn<String> userId = GeneratedColumn<String>(
    'user_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _frequencyMeta = const VerificationMeta(
    'frequency',
  );
  @override
  late final GeneratedColumn<String> frequency = GeneratedColumn<String>(
    'frequency',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _weekdaysMeta = const VerificationMeta(
    'weekdays',
  );
  @override
  late final GeneratedColumn<String> weekdays = GeneratedColumn<String>(
    'weekdays',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('[]'),
  );
  static const VerificationMeta _firstDateMeta = const VerificationMeta(
    'firstDate',
  );
  @override
  late final GeneratedColumn<String> firstDate = GeneratedColumn<String>(
    'first_date',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _endDateMeta = const VerificationMeta(
    'endDate',
  );
  @override
  late final GeneratedColumn<String> endDate = GeneratedColumn<String>(
    'end_date',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _timeZoneIdMeta = const VerificationMeta(
    'timeZoneId',
  );
  @override
  late final GeneratedColumn<String> timeZoneId = GeneratedColumn<String>(
    'time_zone_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _allDayMeta = const VerificationMeta('allDay');
  @override
  late final GeneratedColumn<bool> allDay = GeneratedColumn<bool>(
    'all_day',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("all_day" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _startMinutesOfDayMeta = const VerificationMeta(
    'startMinutesOfDay',
  );
  @override
  late final GeneratedColumn<int> startMinutesOfDay = GeneratedColumn<int>(
    'start_minutes_of_day',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _durationMinutesMeta = const VerificationMeta(
    'durationMinutes',
  );
  @override
  late final GeneratedColumn<int> durationMinutes = GeneratedColumn<int>(
    'duration_minutes',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(60),
  );
  static const VerificationMeta _daySpanMeta = const VerificationMeta(
    'daySpan',
  );
  @override
  late final GeneratedColumn<int> daySpan = GeneratedColumn<int>(
    'day_span',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(1),
  );
  static const VerificationMeta _shiftDaysMeta = const VerificationMeta(
    'shiftDays',
  );
  @override
  late final GeneratedColumn<int> shiftDays = GeneratedColumn<int>(
    'shift_days',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _titleMeta = const VerificationMeta('title');
  @override
  late final GeneratedColumn<String> title = GeneratedColumn<String>(
    'title',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _notesMeta = const VerificationMeta('notes');
  @override
  late final GeneratedColumn<String> notes = GeneratedColumn<String>(
    'notes',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _taskIdMeta = const VerificationMeta('taskId');
  @override
  late final GeneratedColumn<String> taskId = GeneratedColumn<String>(
    'task_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _reminderMinutesBeforeMeta =
      const VerificationMeta('reminderMinutesBefore');
  @override
  late final GeneratedColumn<int> reminderMinutesBefore = GeneratedColumn<int>(
    'reminder_minutes_before',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _nationalFocusCardIdMeta =
      const VerificationMeta('nationalFocusCardId');
  @override
  late final GeneratedColumn<String> nationalFocusCardId =
      GeneratedColumn<String>(
        'national_focus_card_id',
        aliasedName,
        true,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    userId,
    id,
    frequency,
    weekdays,
    firstDate,
    endDate,
    timeZoneId,
    allDay,
    startMinutesOfDay,
    durationMinutes,
    daySpan,
    shiftDays,
    title,
    notes,
    taskId,
    reminderMinutesBefore,
    nationalFocusCardId,
    createdAt,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'local_schedule_recurrences';
  @override
  VerificationContext validateIntegrity(
    Insertable<LocalScheduleRecurrence> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('user_id')) {
      context.handle(
        _userIdMeta,
        userId.isAcceptableOrUnknown(data['user_id']!, _userIdMeta),
      );
    } else if (isInserting) {
      context.missing(_userIdMeta);
    }
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('frequency')) {
      context.handle(
        _frequencyMeta,
        frequency.isAcceptableOrUnknown(data['frequency']!, _frequencyMeta),
      );
    } else if (isInserting) {
      context.missing(_frequencyMeta);
    }
    if (data.containsKey('weekdays')) {
      context.handle(
        _weekdaysMeta,
        weekdays.isAcceptableOrUnknown(data['weekdays']!, _weekdaysMeta),
      );
    }
    if (data.containsKey('first_date')) {
      context.handle(
        _firstDateMeta,
        firstDate.isAcceptableOrUnknown(data['first_date']!, _firstDateMeta),
      );
    } else if (isInserting) {
      context.missing(_firstDateMeta);
    }
    if (data.containsKey('end_date')) {
      context.handle(
        _endDateMeta,
        endDate.isAcceptableOrUnknown(data['end_date']!, _endDateMeta),
      );
    }
    if (data.containsKey('time_zone_id')) {
      context.handle(
        _timeZoneIdMeta,
        timeZoneId.isAcceptableOrUnknown(
          data['time_zone_id']!,
          _timeZoneIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_timeZoneIdMeta);
    }
    if (data.containsKey('all_day')) {
      context.handle(
        _allDayMeta,
        allDay.isAcceptableOrUnknown(data['all_day']!, _allDayMeta),
      );
    }
    if (data.containsKey('start_minutes_of_day')) {
      context.handle(
        _startMinutesOfDayMeta,
        startMinutesOfDay.isAcceptableOrUnknown(
          data['start_minutes_of_day']!,
          _startMinutesOfDayMeta,
        ),
      );
    }
    if (data.containsKey('duration_minutes')) {
      context.handle(
        _durationMinutesMeta,
        durationMinutes.isAcceptableOrUnknown(
          data['duration_minutes']!,
          _durationMinutesMeta,
        ),
      );
    }
    if (data.containsKey('day_span')) {
      context.handle(
        _daySpanMeta,
        daySpan.isAcceptableOrUnknown(data['day_span']!, _daySpanMeta),
      );
    }
    if (data.containsKey('shift_days')) {
      context.handle(
        _shiftDaysMeta,
        shiftDays.isAcceptableOrUnknown(data['shift_days']!, _shiftDaysMeta),
      );
    }
    if (data.containsKey('title')) {
      context.handle(
        _titleMeta,
        title.isAcceptableOrUnknown(data['title']!, _titleMeta),
      );
    }
    if (data.containsKey('notes')) {
      context.handle(
        _notesMeta,
        notes.isAcceptableOrUnknown(data['notes']!, _notesMeta),
      );
    }
    if (data.containsKey('task_id')) {
      context.handle(
        _taskIdMeta,
        taskId.isAcceptableOrUnknown(data['task_id']!, _taskIdMeta),
      );
    }
    if (data.containsKey('reminder_minutes_before')) {
      context.handle(
        _reminderMinutesBeforeMeta,
        reminderMinutesBefore.isAcceptableOrUnknown(
          data['reminder_minutes_before']!,
          _reminderMinutesBeforeMeta,
        ),
      );
    }
    if (data.containsKey('national_focus_card_id')) {
      context.handle(
        _nationalFocusCardIdMeta,
        nationalFocusCardId.isAcceptableOrUnknown(
          data['national_focus_card_id']!,
          _nationalFocusCardIdMeta,
        ),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {userId, id};
  @override
  LocalScheduleRecurrence map(
    Map<String, dynamic> data, {
    String? tablePrefix,
  }) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return LocalScheduleRecurrence(
      userId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}user_id'],
      )!,
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      frequency: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}frequency'],
      )!,
      weekdays: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}weekdays'],
      )!,
      firstDate: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}first_date'],
      )!,
      endDate: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}end_date'],
      ),
      timeZoneId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}time_zone_id'],
      )!,
      allDay: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}all_day'],
      )!,
      startMinutesOfDay: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}start_minutes_of_day'],
      )!,
      durationMinutes: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}duration_minutes'],
      )!,
      daySpan: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}day_span'],
      )!,
      shiftDays: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}shift_days'],
      )!,
      title: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}title'],
      )!,
      notes: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}notes'],
      )!,
      taskId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}task_id'],
      ),
      reminderMinutesBefore: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}reminder_minutes_before'],
      ),
      nationalFocusCardId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}national_focus_card_id'],
      ),
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $LocalScheduleRecurrencesTable createAlias(String alias) {
    return $LocalScheduleRecurrencesTable(attachedDatabase, alias);
  }
}

class LocalScheduleRecurrence extends DataClass
    implements Insertable<LocalScheduleRecurrence> {
  final String userId;
  final String id;
  final String frequency;
  final String weekdays;
  final String firstDate;
  final String? endDate;
  final String timeZoneId;
  final bool allDay;
  final int startMinutesOfDay;
  final int durationMinutes;
  final int daySpan;

  /// 可见日期相对原始发生日期的日历位移（天）；0 表示未改期。
  ///
  /// 实例的 `recurrence_date` 是原始发生身份，"本次及以后"改期只改变这里的
  /// 位移，因此取消过的某一期不会因为挪动日期而复活或抵消别的实例。
  final int shiftDays;

  /// 规则自己的内容模板：之后按范围补齐的实例都从这里取内容，而不是从系列里
  /// 任意一条实例推断。"仅本次"例外不改写它。
  final String title;
  final String notes;
  final String? taskId;

  /// 规则模板自带的提醒偏移（分钟）。旧规则为 null，表示"不提醒"；
  /// 懒展开的新实例继承它，历史实例上的显式配置不被迁移改写。
  final int? reminderMinutesBefore;

  /// 42：规则模板指向的国策卡；与 `taskId` 互斥。
  final String? nationalFocusCardId;
  final DateTime createdAt;
  final DateTime updatedAt;
  const LocalScheduleRecurrence({
    required this.userId,
    required this.id,
    required this.frequency,
    required this.weekdays,
    required this.firstDate,
    this.endDate,
    required this.timeZoneId,
    required this.allDay,
    required this.startMinutesOfDay,
    required this.durationMinutes,
    required this.daySpan,
    required this.shiftDays,
    required this.title,
    required this.notes,
    this.taskId,
    this.reminderMinutesBefore,
    this.nationalFocusCardId,
    required this.createdAt,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['user_id'] = Variable<String>(userId);
    map['id'] = Variable<String>(id);
    map['frequency'] = Variable<String>(frequency);
    map['weekdays'] = Variable<String>(weekdays);
    map['first_date'] = Variable<String>(firstDate);
    if (!nullToAbsent || endDate != null) {
      map['end_date'] = Variable<String>(endDate);
    }
    map['time_zone_id'] = Variable<String>(timeZoneId);
    map['all_day'] = Variable<bool>(allDay);
    map['start_minutes_of_day'] = Variable<int>(startMinutesOfDay);
    map['duration_minutes'] = Variable<int>(durationMinutes);
    map['day_span'] = Variable<int>(daySpan);
    map['shift_days'] = Variable<int>(shiftDays);
    map['title'] = Variable<String>(title);
    map['notes'] = Variable<String>(notes);
    if (!nullToAbsent || taskId != null) {
      map['task_id'] = Variable<String>(taskId);
    }
    if (!nullToAbsent || reminderMinutesBefore != null) {
      map['reminder_minutes_before'] = Variable<int>(reminderMinutesBefore);
    }
    if (!nullToAbsent || nationalFocusCardId != null) {
      map['national_focus_card_id'] = Variable<String>(nationalFocusCardId);
    }
    map['created_at'] = Variable<DateTime>(createdAt);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    return map;
  }

  LocalScheduleRecurrencesCompanion toCompanion(bool nullToAbsent) {
    return LocalScheduleRecurrencesCompanion(
      userId: Value(userId),
      id: Value(id),
      frequency: Value(frequency),
      weekdays: Value(weekdays),
      firstDate: Value(firstDate),
      endDate: endDate == null && nullToAbsent
          ? const Value.absent()
          : Value(endDate),
      timeZoneId: Value(timeZoneId),
      allDay: Value(allDay),
      startMinutesOfDay: Value(startMinutesOfDay),
      durationMinutes: Value(durationMinutes),
      daySpan: Value(daySpan),
      shiftDays: Value(shiftDays),
      title: Value(title),
      notes: Value(notes),
      taskId: taskId == null && nullToAbsent
          ? const Value.absent()
          : Value(taskId),
      reminderMinutesBefore: reminderMinutesBefore == null && nullToAbsent
          ? const Value.absent()
          : Value(reminderMinutesBefore),
      nationalFocusCardId: nationalFocusCardId == null && nullToAbsent
          ? const Value.absent()
          : Value(nationalFocusCardId),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
    );
  }

  factory LocalScheduleRecurrence.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return LocalScheduleRecurrence(
      userId: serializer.fromJson<String>(json['userId']),
      id: serializer.fromJson<String>(json['id']),
      frequency: serializer.fromJson<String>(json['frequency']),
      weekdays: serializer.fromJson<String>(json['weekdays']),
      firstDate: serializer.fromJson<String>(json['firstDate']),
      endDate: serializer.fromJson<String?>(json['endDate']),
      timeZoneId: serializer.fromJson<String>(json['timeZoneId']),
      allDay: serializer.fromJson<bool>(json['allDay']),
      startMinutesOfDay: serializer.fromJson<int>(json['startMinutesOfDay']),
      durationMinutes: serializer.fromJson<int>(json['durationMinutes']),
      daySpan: serializer.fromJson<int>(json['daySpan']),
      shiftDays: serializer.fromJson<int>(json['shiftDays']),
      title: serializer.fromJson<String>(json['title']),
      notes: serializer.fromJson<String>(json['notes']),
      taskId: serializer.fromJson<String?>(json['taskId']),
      reminderMinutesBefore: serializer.fromJson<int?>(
        json['reminderMinutesBefore'],
      ),
      nationalFocusCardId: serializer.fromJson<String?>(
        json['nationalFocusCardId'],
      ),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'userId': serializer.toJson<String>(userId),
      'id': serializer.toJson<String>(id),
      'frequency': serializer.toJson<String>(frequency),
      'weekdays': serializer.toJson<String>(weekdays),
      'firstDate': serializer.toJson<String>(firstDate),
      'endDate': serializer.toJson<String?>(endDate),
      'timeZoneId': serializer.toJson<String>(timeZoneId),
      'allDay': serializer.toJson<bool>(allDay),
      'startMinutesOfDay': serializer.toJson<int>(startMinutesOfDay),
      'durationMinutes': serializer.toJson<int>(durationMinutes),
      'daySpan': serializer.toJson<int>(daySpan),
      'shiftDays': serializer.toJson<int>(shiftDays),
      'title': serializer.toJson<String>(title),
      'notes': serializer.toJson<String>(notes),
      'taskId': serializer.toJson<String?>(taskId),
      'reminderMinutesBefore': serializer.toJson<int?>(reminderMinutesBefore),
      'nationalFocusCardId': serializer.toJson<String?>(nationalFocusCardId),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
    };
  }

  LocalScheduleRecurrence copyWith({
    String? userId,
    String? id,
    String? frequency,
    String? weekdays,
    String? firstDate,
    Value<String?> endDate = const Value.absent(),
    String? timeZoneId,
    bool? allDay,
    int? startMinutesOfDay,
    int? durationMinutes,
    int? daySpan,
    int? shiftDays,
    String? title,
    String? notes,
    Value<String?> taskId = const Value.absent(),
    Value<int?> reminderMinutesBefore = const Value.absent(),
    Value<String?> nationalFocusCardId = const Value.absent(),
    DateTime? createdAt,
    DateTime? updatedAt,
  }) => LocalScheduleRecurrence(
    userId: userId ?? this.userId,
    id: id ?? this.id,
    frequency: frequency ?? this.frequency,
    weekdays: weekdays ?? this.weekdays,
    firstDate: firstDate ?? this.firstDate,
    endDate: endDate.present ? endDate.value : this.endDate,
    timeZoneId: timeZoneId ?? this.timeZoneId,
    allDay: allDay ?? this.allDay,
    startMinutesOfDay: startMinutesOfDay ?? this.startMinutesOfDay,
    durationMinutes: durationMinutes ?? this.durationMinutes,
    daySpan: daySpan ?? this.daySpan,
    shiftDays: shiftDays ?? this.shiftDays,
    title: title ?? this.title,
    notes: notes ?? this.notes,
    taskId: taskId.present ? taskId.value : this.taskId,
    reminderMinutesBefore: reminderMinutesBefore.present
        ? reminderMinutesBefore.value
        : this.reminderMinutesBefore,
    nationalFocusCardId: nationalFocusCardId.present
        ? nationalFocusCardId.value
        : this.nationalFocusCardId,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  LocalScheduleRecurrence copyWithCompanion(
    LocalScheduleRecurrencesCompanion data,
  ) {
    return LocalScheduleRecurrence(
      userId: data.userId.present ? data.userId.value : this.userId,
      id: data.id.present ? data.id.value : this.id,
      frequency: data.frequency.present ? data.frequency.value : this.frequency,
      weekdays: data.weekdays.present ? data.weekdays.value : this.weekdays,
      firstDate: data.firstDate.present ? data.firstDate.value : this.firstDate,
      endDate: data.endDate.present ? data.endDate.value : this.endDate,
      timeZoneId: data.timeZoneId.present
          ? data.timeZoneId.value
          : this.timeZoneId,
      allDay: data.allDay.present ? data.allDay.value : this.allDay,
      startMinutesOfDay: data.startMinutesOfDay.present
          ? data.startMinutesOfDay.value
          : this.startMinutesOfDay,
      durationMinutes: data.durationMinutes.present
          ? data.durationMinutes.value
          : this.durationMinutes,
      daySpan: data.daySpan.present ? data.daySpan.value : this.daySpan,
      shiftDays: data.shiftDays.present ? data.shiftDays.value : this.shiftDays,
      title: data.title.present ? data.title.value : this.title,
      notes: data.notes.present ? data.notes.value : this.notes,
      taskId: data.taskId.present ? data.taskId.value : this.taskId,
      reminderMinutesBefore: data.reminderMinutesBefore.present
          ? data.reminderMinutesBefore.value
          : this.reminderMinutesBefore,
      nationalFocusCardId: data.nationalFocusCardId.present
          ? data.nationalFocusCardId.value
          : this.nationalFocusCardId,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('LocalScheduleRecurrence(')
          ..write('userId: $userId, ')
          ..write('id: $id, ')
          ..write('frequency: $frequency, ')
          ..write('weekdays: $weekdays, ')
          ..write('firstDate: $firstDate, ')
          ..write('endDate: $endDate, ')
          ..write('timeZoneId: $timeZoneId, ')
          ..write('allDay: $allDay, ')
          ..write('startMinutesOfDay: $startMinutesOfDay, ')
          ..write('durationMinutes: $durationMinutes, ')
          ..write('daySpan: $daySpan, ')
          ..write('shiftDays: $shiftDays, ')
          ..write('title: $title, ')
          ..write('notes: $notes, ')
          ..write('taskId: $taskId, ')
          ..write('reminderMinutesBefore: $reminderMinutesBefore, ')
          ..write('nationalFocusCardId: $nationalFocusCardId, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    userId,
    id,
    frequency,
    weekdays,
    firstDate,
    endDate,
    timeZoneId,
    allDay,
    startMinutesOfDay,
    durationMinutes,
    daySpan,
    shiftDays,
    title,
    notes,
    taskId,
    reminderMinutesBefore,
    nationalFocusCardId,
    createdAt,
    updatedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is LocalScheduleRecurrence &&
          other.userId == this.userId &&
          other.id == this.id &&
          other.frequency == this.frequency &&
          other.weekdays == this.weekdays &&
          other.firstDate == this.firstDate &&
          other.endDate == this.endDate &&
          other.timeZoneId == this.timeZoneId &&
          other.allDay == this.allDay &&
          other.startMinutesOfDay == this.startMinutesOfDay &&
          other.durationMinutes == this.durationMinutes &&
          other.daySpan == this.daySpan &&
          other.shiftDays == this.shiftDays &&
          other.title == this.title &&
          other.notes == this.notes &&
          other.taskId == this.taskId &&
          other.reminderMinutesBefore == this.reminderMinutesBefore &&
          other.nationalFocusCardId == this.nationalFocusCardId &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt);
}

class LocalScheduleRecurrencesCompanion
    extends UpdateCompanion<LocalScheduleRecurrence> {
  final Value<String> userId;
  final Value<String> id;
  final Value<String> frequency;
  final Value<String> weekdays;
  final Value<String> firstDate;
  final Value<String?> endDate;
  final Value<String> timeZoneId;
  final Value<bool> allDay;
  final Value<int> startMinutesOfDay;
  final Value<int> durationMinutes;
  final Value<int> daySpan;
  final Value<int> shiftDays;
  final Value<String> title;
  final Value<String> notes;
  final Value<String?> taskId;
  final Value<int?> reminderMinutesBefore;
  final Value<String?> nationalFocusCardId;
  final Value<DateTime> createdAt;
  final Value<DateTime> updatedAt;
  final Value<int> rowid;
  const LocalScheduleRecurrencesCompanion({
    this.userId = const Value.absent(),
    this.id = const Value.absent(),
    this.frequency = const Value.absent(),
    this.weekdays = const Value.absent(),
    this.firstDate = const Value.absent(),
    this.endDate = const Value.absent(),
    this.timeZoneId = const Value.absent(),
    this.allDay = const Value.absent(),
    this.startMinutesOfDay = const Value.absent(),
    this.durationMinutes = const Value.absent(),
    this.daySpan = const Value.absent(),
    this.shiftDays = const Value.absent(),
    this.title = const Value.absent(),
    this.notes = const Value.absent(),
    this.taskId = const Value.absent(),
    this.reminderMinutesBefore = const Value.absent(),
    this.nationalFocusCardId = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  LocalScheduleRecurrencesCompanion.insert({
    required String userId,
    required String id,
    required String frequency,
    this.weekdays = const Value.absent(),
    required String firstDate,
    this.endDate = const Value.absent(),
    required String timeZoneId,
    this.allDay = const Value.absent(),
    this.startMinutesOfDay = const Value.absent(),
    this.durationMinutes = const Value.absent(),
    this.daySpan = const Value.absent(),
    this.shiftDays = const Value.absent(),
    this.title = const Value.absent(),
    this.notes = const Value.absent(),
    this.taskId = const Value.absent(),
    this.reminderMinutesBefore = const Value.absent(),
    this.nationalFocusCardId = const Value.absent(),
    required DateTime createdAt,
    required DateTime updatedAt,
    this.rowid = const Value.absent(),
  }) : userId = Value(userId),
       id = Value(id),
       frequency = Value(frequency),
       firstDate = Value(firstDate),
       timeZoneId = Value(timeZoneId),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt);
  static Insertable<LocalScheduleRecurrence> custom({
    Expression<String>? userId,
    Expression<String>? id,
    Expression<String>? frequency,
    Expression<String>? weekdays,
    Expression<String>? firstDate,
    Expression<String>? endDate,
    Expression<String>? timeZoneId,
    Expression<bool>? allDay,
    Expression<int>? startMinutesOfDay,
    Expression<int>? durationMinutes,
    Expression<int>? daySpan,
    Expression<int>? shiftDays,
    Expression<String>? title,
    Expression<String>? notes,
    Expression<String>? taskId,
    Expression<int>? reminderMinutesBefore,
    Expression<String>? nationalFocusCardId,
    Expression<DateTime>? createdAt,
    Expression<DateTime>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (userId != null) 'user_id': userId,
      if (id != null) 'id': id,
      if (frequency != null) 'frequency': frequency,
      if (weekdays != null) 'weekdays': weekdays,
      if (firstDate != null) 'first_date': firstDate,
      if (endDate != null) 'end_date': endDate,
      if (timeZoneId != null) 'time_zone_id': timeZoneId,
      if (allDay != null) 'all_day': allDay,
      if (startMinutesOfDay != null) 'start_minutes_of_day': startMinutesOfDay,
      if (durationMinutes != null) 'duration_minutes': durationMinutes,
      if (daySpan != null) 'day_span': daySpan,
      if (shiftDays != null) 'shift_days': shiftDays,
      if (title != null) 'title': title,
      if (notes != null) 'notes': notes,
      if (taskId != null) 'task_id': taskId,
      if (reminderMinutesBefore != null)
        'reminder_minutes_before': reminderMinutesBefore,
      if (nationalFocusCardId != null)
        'national_focus_card_id': nationalFocusCardId,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  LocalScheduleRecurrencesCompanion copyWith({
    Value<String>? userId,
    Value<String>? id,
    Value<String>? frequency,
    Value<String>? weekdays,
    Value<String>? firstDate,
    Value<String?>? endDate,
    Value<String>? timeZoneId,
    Value<bool>? allDay,
    Value<int>? startMinutesOfDay,
    Value<int>? durationMinutes,
    Value<int>? daySpan,
    Value<int>? shiftDays,
    Value<String>? title,
    Value<String>? notes,
    Value<String?>? taskId,
    Value<int?>? reminderMinutesBefore,
    Value<String?>? nationalFocusCardId,
    Value<DateTime>? createdAt,
    Value<DateTime>? updatedAt,
    Value<int>? rowid,
  }) {
    return LocalScheduleRecurrencesCompanion(
      userId: userId ?? this.userId,
      id: id ?? this.id,
      frequency: frequency ?? this.frequency,
      weekdays: weekdays ?? this.weekdays,
      firstDate: firstDate ?? this.firstDate,
      endDate: endDate ?? this.endDate,
      timeZoneId: timeZoneId ?? this.timeZoneId,
      allDay: allDay ?? this.allDay,
      startMinutesOfDay: startMinutesOfDay ?? this.startMinutesOfDay,
      durationMinutes: durationMinutes ?? this.durationMinutes,
      daySpan: daySpan ?? this.daySpan,
      shiftDays: shiftDays ?? this.shiftDays,
      title: title ?? this.title,
      notes: notes ?? this.notes,
      taskId: taskId ?? this.taskId,
      reminderMinutesBefore:
          reminderMinutesBefore ?? this.reminderMinutesBefore,
      nationalFocusCardId: nationalFocusCardId ?? this.nationalFocusCardId,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (userId.present) {
      map['user_id'] = Variable<String>(userId.value);
    }
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (frequency.present) {
      map['frequency'] = Variable<String>(frequency.value);
    }
    if (weekdays.present) {
      map['weekdays'] = Variable<String>(weekdays.value);
    }
    if (firstDate.present) {
      map['first_date'] = Variable<String>(firstDate.value);
    }
    if (endDate.present) {
      map['end_date'] = Variable<String>(endDate.value);
    }
    if (timeZoneId.present) {
      map['time_zone_id'] = Variable<String>(timeZoneId.value);
    }
    if (allDay.present) {
      map['all_day'] = Variable<bool>(allDay.value);
    }
    if (startMinutesOfDay.present) {
      map['start_minutes_of_day'] = Variable<int>(startMinutesOfDay.value);
    }
    if (durationMinutes.present) {
      map['duration_minutes'] = Variable<int>(durationMinutes.value);
    }
    if (daySpan.present) {
      map['day_span'] = Variable<int>(daySpan.value);
    }
    if (shiftDays.present) {
      map['shift_days'] = Variable<int>(shiftDays.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (notes.present) {
      map['notes'] = Variable<String>(notes.value);
    }
    if (taskId.present) {
      map['task_id'] = Variable<String>(taskId.value);
    }
    if (reminderMinutesBefore.present) {
      map['reminder_minutes_before'] = Variable<int>(
        reminderMinutesBefore.value,
      );
    }
    if (nationalFocusCardId.present) {
      map['national_focus_card_id'] = Variable<String>(
        nationalFocusCardId.value,
      );
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('LocalScheduleRecurrencesCompanion(')
          ..write('userId: $userId, ')
          ..write('id: $id, ')
          ..write('frequency: $frequency, ')
          ..write('weekdays: $weekdays, ')
          ..write('firstDate: $firstDate, ')
          ..write('endDate: $endDate, ')
          ..write('timeZoneId: $timeZoneId, ')
          ..write('allDay: $allDay, ')
          ..write('startMinutesOfDay: $startMinutesOfDay, ')
          ..write('durationMinutes: $durationMinutes, ')
          ..write('daySpan: $daySpan, ')
          ..write('shiftDays: $shiftDays, ')
          ..write('title: $title, ')
          ..write('notes: $notes, ')
          ..write('taskId: $taskId, ')
          ..write('reminderMinutesBefore: $reminderMinutesBefore, ')
          ..write('nationalFocusCardId: $nationalFocusCardId, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $LocalScheduleMigrationsTable extends LocalScheduleMigrations
    with TableInfo<$LocalScheduleMigrationsTable, LocalScheduleMigration> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $LocalScheduleMigrationsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _userIdMeta = const VerificationMeta('userId');
  @override
  late final GeneratedColumn<String> userId = GeneratedColumn<String>(
    'user_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _migrationIdMeta = const VerificationMeta(
    'migrationId',
  );
  @override
  late final GeneratedColumn<String> migrationId = GeneratedColumn<String>(
    'migration_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _statusMeta = const VerificationMeta('status');
  @override
  late final GeneratedColumn<String> status = GeneratedColumn<String>(
    'status',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sourceBlockCountMeta = const VerificationMeta(
    'sourceBlockCount',
  );
  @override
  late final GeneratedColumn<int> sourceBlockCount = GeneratedColumn<int>(
    'source_block_count',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _promotedCountMeta = const VerificationMeta(
    'promotedCount',
  );
  @override
  late final GeneratedColumn<int> promotedCount = GeneratedColumn<int>(
    'promoted_count',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _promotedScheduleIdsMeta =
      const VerificationMeta('promotedScheduleIds');
  @override
  late final GeneratedColumn<String> promotedScheduleIds =
      GeneratedColumn<String>(
        'promoted_schedule_ids',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
        defaultValue: const Constant('[]'),
      );
  static const VerificationMeta _backupPayloadMeta = const VerificationMeta(
    'backupPayload',
  );
  @override
  late final GeneratedColumn<String> backupPayload = GeneratedColumn<String>(
    'backup_payload',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _completedAtMeta = const VerificationMeta(
    'completedAt',
  );
  @override
  late final GeneratedColumn<DateTime> completedAt = GeneratedColumn<DateTime>(
    'completed_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _rolledBackAtMeta = const VerificationMeta(
    'rolledBackAt',
  );
  @override
  late final GeneratedColumn<DateTime> rolledBackAt = GeneratedColumn<DateTime>(
    'rolled_back_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    userId,
    migrationId,
    status,
    sourceBlockCount,
    promotedCount,
    promotedScheduleIds,
    backupPayload,
    createdAt,
    completedAt,
    rolledBackAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'local_schedule_migrations';
  @override
  VerificationContext validateIntegrity(
    Insertable<LocalScheduleMigration> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('user_id')) {
      context.handle(
        _userIdMeta,
        userId.isAcceptableOrUnknown(data['user_id']!, _userIdMeta),
      );
    } else if (isInserting) {
      context.missing(_userIdMeta);
    }
    if (data.containsKey('migration_id')) {
      context.handle(
        _migrationIdMeta,
        migrationId.isAcceptableOrUnknown(
          data['migration_id']!,
          _migrationIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_migrationIdMeta);
    }
    if (data.containsKey('status')) {
      context.handle(
        _statusMeta,
        status.isAcceptableOrUnknown(data['status']!, _statusMeta),
      );
    } else if (isInserting) {
      context.missing(_statusMeta);
    }
    if (data.containsKey('source_block_count')) {
      context.handle(
        _sourceBlockCountMeta,
        sourceBlockCount.isAcceptableOrUnknown(
          data['source_block_count']!,
          _sourceBlockCountMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_sourceBlockCountMeta);
    }
    if (data.containsKey('promoted_count')) {
      context.handle(
        _promotedCountMeta,
        promotedCount.isAcceptableOrUnknown(
          data['promoted_count']!,
          _promotedCountMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_promotedCountMeta);
    }
    if (data.containsKey('promoted_schedule_ids')) {
      context.handle(
        _promotedScheduleIdsMeta,
        promotedScheduleIds.isAcceptableOrUnknown(
          data['promoted_schedule_ids']!,
          _promotedScheduleIdsMeta,
        ),
      );
    }
    if (data.containsKey('backup_payload')) {
      context.handle(
        _backupPayloadMeta,
        backupPayload.isAcceptableOrUnknown(
          data['backup_payload']!,
          _backupPayloadMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_backupPayloadMeta);
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('completed_at')) {
      context.handle(
        _completedAtMeta,
        completedAt.isAcceptableOrUnknown(
          data['completed_at']!,
          _completedAtMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_completedAtMeta);
    }
    if (data.containsKey('rolled_back_at')) {
      context.handle(
        _rolledBackAtMeta,
        rolledBackAt.isAcceptableOrUnknown(
          data['rolled_back_at']!,
          _rolledBackAtMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {userId};
  @override
  LocalScheduleMigration map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return LocalScheduleMigration(
      userId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}user_id'],
      )!,
      migrationId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}migration_id'],
      )!,
      status: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}status'],
      )!,
      sourceBlockCount: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}source_block_count'],
      )!,
      promotedCount: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}promoted_count'],
      )!,
      promotedScheduleIds: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}promoted_schedule_ids'],
      )!,
      backupPayload: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}backup_payload'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
      completedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}completed_at'],
      )!,
      rolledBackAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}rolled_back_at'],
      ),
    );
  }

  @override
  $LocalScheduleMigrationsTable createAlias(String alias) {
    return $LocalScheduleMigrationsTable(attachedDatabase, alias);
  }
}

class LocalScheduleMigration extends DataClass
    implements Insertable<LocalScheduleMigration> {
  final String userId;
  final String migrationId;
  final String status;
  final int sourceBlockCount;
  final int promotedCount;
  final String promotedScheduleIds;
  final String backupPayload;
  final DateTime createdAt;
  final DateTime completedAt;
  final DateTime? rolledBackAt;
  const LocalScheduleMigration({
    required this.userId,
    required this.migrationId,
    required this.status,
    required this.sourceBlockCount,
    required this.promotedCount,
    required this.promotedScheduleIds,
    required this.backupPayload,
    required this.createdAt,
    required this.completedAt,
    this.rolledBackAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['user_id'] = Variable<String>(userId);
    map['migration_id'] = Variable<String>(migrationId);
    map['status'] = Variable<String>(status);
    map['source_block_count'] = Variable<int>(sourceBlockCount);
    map['promoted_count'] = Variable<int>(promotedCount);
    map['promoted_schedule_ids'] = Variable<String>(promotedScheduleIds);
    map['backup_payload'] = Variable<String>(backupPayload);
    map['created_at'] = Variable<DateTime>(createdAt);
    map['completed_at'] = Variable<DateTime>(completedAt);
    if (!nullToAbsent || rolledBackAt != null) {
      map['rolled_back_at'] = Variable<DateTime>(rolledBackAt);
    }
    return map;
  }

  LocalScheduleMigrationsCompanion toCompanion(bool nullToAbsent) {
    return LocalScheduleMigrationsCompanion(
      userId: Value(userId),
      migrationId: Value(migrationId),
      status: Value(status),
      sourceBlockCount: Value(sourceBlockCount),
      promotedCount: Value(promotedCount),
      promotedScheduleIds: Value(promotedScheduleIds),
      backupPayload: Value(backupPayload),
      createdAt: Value(createdAt),
      completedAt: Value(completedAt),
      rolledBackAt: rolledBackAt == null && nullToAbsent
          ? const Value.absent()
          : Value(rolledBackAt),
    );
  }

  factory LocalScheduleMigration.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return LocalScheduleMigration(
      userId: serializer.fromJson<String>(json['userId']),
      migrationId: serializer.fromJson<String>(json['migrationId']),
      status: serializer.fromJson<String>(json['status']),
      sourceBlockCount: serializer.fromJson<int>(json['sourceBlockCount']),
      promotedCount: serializer.fromJson<int>(json['promotedCount']),
      promotedScheduleIds: serializer.fromJson<String>(
        json['promotedScheduleIds'],
      ),
      backupPayload: serializer.fromJson<String>(json['backupPayload']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      completedAt: serializer.fromJson<DateTime>(json['completedAt']),
      rolledBackAt: serializer.fromJson<DateTime?>(json['rolledBackAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'userId': serializer.toJson<String>(userId),
      'migrationId': serializer.toJson<String>(migrationId),
      'status': serializer.toJson<String>(status),
      'sourceBlockCount': serializer.toJson<int>(sourceBlockCount),
      'promotedCount': serializer.toJson<int>(promotedCount),
      'promotedScheduleIds': serializer.toJson<String>(promotedScheduleIds),
      'backupPayload': serializer.toJson<String>(backupPayload),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'completedAt': serializer.toJson<DateTime>(completedAt),
      'rolledBackAt': serializer.toJson<DateTime?>(rolledBackAt),
    };
  }

  LocalScheduleMigration copyWith({
    String? userId,
    String? migrationId,
    String? status,
    int? sourceBlockCount,
    int? promotedCount,
    String? promotedScheduleIds,
    String? backupPayload,
    DateTime? createdAt,
    DateTime? completedAt,
    Value<DateTime?> rolledBackAt = const Value.absent(),
  }) => LocalScheduleMigration(
    userId: userId ?? this.userId,
    migrationId: migrationId ?? this.migrationId,
    status: status ?? this.status,
    sourceBlockCount: sourceBlockCount ?? this.sourceBlockCount,
    promotedCount: promotedCount ?? this.promotedCount,
    promotedScheduleIds: promotedScheduleIds ?? this.promotedScheduleIds,
    backupPayload: backupPayload ?? this.backupPayload,
    createdAt: createdAt ?? this.createdAt,
    completedAt: completedAt ?? this.completedAt,
    rolledBackAt: rolledBackAt.present ? rolledBackAt.value : this.rolledBackAt,
  );
  LocalScheduleMigration copyWithCompanion(
    LocalScheduleMigrationsCompanion data,
  ) {
    return LocalScheduleMigration(
      userId: data.userId.present ? data.userId.value : this.userId,
      migrationId: data.migrationId.present
          ? data.migrationId.value
          : this.migrationId,
      status: data.status.present ? data.status.value : this.status,
      sourceBlockCount: data.sourceBlockCount.present
          ? data.sourceBlockCount.value
          : this.sourceBlockCount,
      promotedCount: data.promotedCount.present
          ? data.promotedCount.value
          : this.promotedCount,
      promotedScheduleIds: data.promotedScheduleIds.present
          ? data.promotedScheduleIds.value
          : this.promotedScheduleIds,
      backupPayload: data.backupPayload.present
          ? data.backupPayload.value
          : this.backupPayload,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      completedAt: data.completedAt.present
          ? data.completedAt.value
          : this.completedAt,
      rolledBackAt: data.rolledBackAt.present
          ? data.rolledBackAt.value
          : this.rolledBackAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('LocalScheduleMigration(')
          ..write('userId: $userId, ')
          ..write('migrationId: $migrationId, ')
          ..write('status: $status, ')
          ..write('sourceBlockCount: $sourceBlockCount, ')
          ..write('promotedCount: $promotedCount, ')
          ..write('promotedScheduleIds: $promotedScheduleIds, ')
          ..write('backupPayload: $backupPayload, ')
          ..write('createdAt: $createdAt, ')
          ..write('completedAt: $completedAt, ')
          ..write('rolledBackAt: $rolledBackAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    userId,
    migrationId,
    status,
    sourceBlockCount,
    promotedCount,
    promotedScheduleIds,
    backupPayload,
    createdAt,
    completedAt,
    rolledBackAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is LocalScheduleMigration &&
          other.userId == this.userId &&
          other.migrationId == this.migrationId &&
          other.status == this.status &&
          other.sourceBlockCount == this.sourceBlockCount &&
          other.promotedCount == this.promotedCount &&
          other.promotedScheduleIds == this.promotedScheduleIds &&
          other.backupPayload == this.backupPayload &&
          other.createdAt == this.createdAt &&
          other.completedAt == this.completedAt &&
          other.rolledBackAt == this.rolledBackAt);
}

class LocalScheduleMigrationsCompanion
    extends UpdateCompanion<LocalScheduleMigration> {
  final Value<String> userId;
  final Value<String> migrationId;
  final Value<String> status;
  final Value<int> sourceBlockCount;
  final Value<int> promotedCount;
  final Value<String> promotedScheduleIds;
  final Value<String> backupPayload;
  final Value<DateTime> createdAt;
  final Value<DateTime> completedAt;
  final Value<DateTime?> rolledBackAt;
  final Value<int> rowid;
  const LocalScheduleMigrationsCompanion({
    this.userId = const Value.absent(),
    this.migrationId = const Value.absent(),
    this.status = const Value.absent(),
    this.sourceBlockCount = const Value.absent(),
    this.promotedCount = const Value.absent(),
    this.promotedScheduleIds = const Value.absent(),
    this.backupPayload = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.completedAt = const Value.absent(),
    this.rolledBackAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  LocalScheduleMigrationsCompanion.insert({
    required String userId,
    required String migrationId,
    required String status,
    required int sourceBlockCount,
    required int promotedCount,
    this.promotedScheduleIds = const Value.absent(),
    required String backupPayload,
    required DateTime createdAt,
    required DateTime completedAt,
    this.rolledBackAt = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : userId = Value(userId),
       migrationId = Value(migrationId),
       status = Value(status),
       sourceBlockCount = Value(sourceBlockCount),
       promotedCount = Value(promotedCount),
       backupPayload = Value(backupPayload),
       createdAt = Value(createdAt),
       completedAt = Value(completedAt);
  static Insertable<LocalScheduleMigration> custom({
    Expression<String>? userId,
    Expression<String>? migrationId,
    Expression<String>? status,
    Expression<int>? sourceBlockCount,
    Expression<int>? promotedCount,
    Expression<String>? promotedScheduleIds,
    Expression<String>? backupPayload,
    Expression<DateTime>? createdAt,
    Expression<DateTime>? completedAt,
    Expression<DateTime>? rolledBackAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (userId != null) 'user_id': userId,
      if (migrationId != null) 'migration_id': migrationId,
      if (status != null) 'status': status,
      if (sourceBlockCount != null) 'source_block_count': sourceBlockCount,
      if (promotedCount != null) 'promoted_count': promotedCount,
      if (promotedScheduleIds != null)
        'promoted_schedule_ids': promotedScheduleIds,
      if (backupPayload != null) 'backup_payload': backupPayload,
      if (createdAt != null) 'created_at': createdAt,
      if (completedAt != null) 'completed_at': completedAt,
      if (rolledBackAt != null) 'rolled_back_at': rolledBackAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  LocalScheduleMigrationsCompanion copyWith({
    Value<String>? userId,
    Value<String>? migrationId,
    Value<String>? status,
    Value<int>? sourceBlockCount,
    Value<int>? promotedCount,
    Value<String>? promotedScheduleIds,
    Value<String>? backupPayload,
    Value<DateTime>? createdAt,
    Value<DateTime>? completedAt,
    Value<DateTime?>? rolledBackAt,
    Value<int>? rowid,
  }) {
    return LocalScheduleMigrationsCompanion(
      userId: userId ?? this.userId,
      migrationId: migrationId ?? this.migrationId,
      status: status ?? this.status,
      sourceBlockCount: sourceBlockCount ?? this.sourceBlockCount,
      promotedCount: promotedCount ?? this.promotedCount,
      promotedScheduleIds: promotedScheduleIds ?? this.promotedScheduleIds,
      backupPayload: backupPayload ?? this.backupPayload,
      createdAt: createdAt ?? this.createdAt,
      completedAt: completedAt ?? this.completedAt,
      rolledBackAt: rolledBackAt ?? this.rolledBackAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (userId.present) {
      map['user_id'] = Variable<String>(userId.value);
    }
    if (migrationId.present) {
      map['migration_id'] = Variable<String>(migrationId.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (sourceBlockCount.present) {
      map['source_block_count'] = Variable<int>(sourceBlockCount.value);
    }
    if (promotedCount.present) {
      map['promoted_count'] = Variable<int>(promotedCount.value);
    }
    if (promotedScheduleIds.present) {
      map['promoted_schedule_ids'] = Variable<String>(
        promotedScheduleIds.value,
      );
    }
    if (backupPayload.present) {
      map['backup_payload'] = Variable<String>(backupPayload.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (completedAt.present) {
      map['completed_at'] = Variable<DateTime>(completedAt.value);
    }
    if (rolledBackAt.present) {
      map['rolled_back_at'] = Variable<DateTime>(rolledBackAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('LocalScheduleMigrationsCompanion(')
          ..write('userId: $userId, ')
          ..write('migrationId: $migrationId, ')
          ..write('status: $status, ')
          ..write('sourceBlockCount: $sourceBlockCount, ')
          ..write('promotedCount: $promotedCount, ')
          ..write('promotedScheduleIds: $promotedScheduleIds, ')
          ..write('backupPayload: $backupPayload, ')
          ..write('createdAt: $createdAt, ')
          ..write('completedAt: $completedAt, ')
          ..write('rolledBackAt: $rolledBackAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $LocalQuickNotesTable extends LocalQuickNotes
    with TableInfo<$LocalQuickNotesTable, LocalQuickNote> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $LocalQuickNotesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _userIdMeta = const VerificationMeta('userId');
  @override
  late final GeneratedColumn<String> userId = GeneratedColumn<String>(
    'user_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _dateKeyMeta = const VerificationMeta(
    'dateKey',
  );
  @override
  late final GeneratedColumn<String> dateKey = GeneratedColumn<String>(
    'date_key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _noteTextMeta = const VerificationMeta(
    'noteText',
  );
  @override
  late final GeneratedColumn<String> noteText = GeneratedColumn<String>(
    'text',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _tagMeta = const VerificationMeta('tag');
  @override
  late final GeneratedColumn<String> tag = GeneratedColumn<String>(
    'tag',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    userId,
    id,
    dateKey,
    noteText,
    tag,
    createdAt,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'local_quick_notes';
  @override
  VerificationContext validateIntegrity(
    Insertable<LocalQuickNote> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('user_id')) {
      context.handle(
        _userIdMeta,
        userId.isAcceptableOrUnknown(data['user_id']!, _userIdMeta),
      );
    } else if (isInserting) {
      context.missing(_userIdMeta);
    }
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('date_key')) {
      context.handle(
        _dateKeyMeta,
        dateKey.isAcceptableOrUnknown(data['date_key']!, _dateKeyMeta),
      );
    } else if (isInserting) {
      context.missing(_dateKeyMeta);
    }
    if (data.containsKey('text')) {
      context.handle(
        _noteTextMeta,
        noteText.isAcceptableOrUnknown(data['text']!, _noteTextMeta),
      );
    } else if (isInserting) {
      context.missing(_noteTextMeta);
    }
    if (data.containsKey('tag')) {
      context.handle(
        _tagMeta,
        tag.isAcceptableOrUnknown(data['tag']!, _tagMeta),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {userId, id};
  @override
  LocalQuickNote map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return LocalQuickNote(
      userId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}user_id'],
      )!,
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      dateKey: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}date_key'],
      )!,
      noteText: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}text'],
      )!,
      tag: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}tag'],
      ),
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $LocalQuickNotesTable createAlias(String alias) {
    return $LocalQuickNotesTable(attachedDatabase, alias);
  }
}

class LocalQuickNote extends DataClass implements Insertable<LocalQuickNote> {
  final String userId;
  final String id;

  /// 账号显示时区下的公民日，`YYYY-MM-DD`。
  final String dateKey;

  /// 必填短句。SQLite 列名固定为 `text`；Dart 侧改名以避开继承的
  /// `text()` 列构建方法。
  final String noteText;

  /// 可选单枚轻标签：`mood` / `event` / `idea`；空值表示未选。
  final String? tag;
  final DateTime createdAt;
  final DateTime updatedAt;
  const LocalQuickNote({
    required this.userId,
    required this.id,
    required this.dateKey,
    required this.noteText,
    this.tag,
    required this.createdAt,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['user_id'] = Variable<String>(userId);
    map['id'] = Variable<String>(id);
    map['date_key'] = Variable<String>(dateKey);
    map['text'] = Variable<String>(noteText);
    if (!nullToAbsent || tag != null) {
      map['tag'] = Variable<String>(tag);
    }
    map['created_at'] = Variable<DateTime>(createdAt);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    return map;
  }

  LocalQuickNotesCompanion toCompanion(bool nullToAbsent) {
    return LocalQuickNotesCompanion(
      userId: Value(userId),
      id: Value(id),
      dateKey: Value(dateKey),
      noteText: Value(noteText),
      tag: tag == null && nullToAbsent ? const Value.absent() : Value(tag),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
    );
  }

  factory LocalQuickNote.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return LocalQuickNote(
      userId: serializer.fromJson<String>(json['userId']),
      id: serializer.fromJson<String>(json['id']),
      dateKey: serializer.fromJson<String>(json['dateKey']),
      noteText: serializer.fromJson<String>(json['noteText']),
      tag: serializer.fromJson<String?>(json['tag']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'userId': serializer.toJson<String>(userId),
      'id': serializer.toJson<String>(id),
      'dateKey': serializer.toJson<String>(dateKey),
      'noteText': serializer.toJson<String>(noteText),
      'tag': serializer.toJson<String?>(tag),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
    };
  }

  LocalQuickNote copyWith({
    String? userId,
    String? id,
    String? dateKey,
    String? noteText,
    Value<String?> tag = const Value.absent(),
    DateTime? createdAt,
    DateTime? updatedAt,
  }) => LocalQuickNote(
    userId: userId ?? this.userId,
    id: id ?? this.id,
    dateKey: dateKey ?? this.dateKey,
    noteText: noteText ?? this.noteText,
    tag: tag.present ? tag.value : this.tag,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  LocalQuickNote copyWithCompanion(LocalQuickNotesCompanion data) {
    return LocalQuickNote(
      userId: data.userId.present ? data.userId.value : this.userId,
      id: data.id.present ? data.id.value : this.id,
      dateKey: data.dateKey.present ? data.dateKey.value : this.dateKey,
      noteText: data.noteText.present ? data.noteText.value : this.noteText,
      tag: data.tag.present ? data.tag.value : this.tag,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('LocalQuickNote(')
          ..write('userId: $userId, ')
          ..write('id: $id, ')
          ..write('dateKey: $dateKey, ')
          ..write('noteText: $noteText, ')
          ..write('tag: $tag, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(userId, id, dateKey, noteText, tag, createdAt, updatedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is LocalQuickNote &&
          other.userId == this.userId &&
          other.id == this.id &&
          other.dateKey == this.dateKey &&
          other.noteText == this.noteText &&
          other.tag == this.tag &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt);
}

class LocalQuickNotesCompanion extends UpdateCompanion<LocalQuickNote> {
  final Value<String> userId;
  final Value<String> id;
  final Value<String> dateKey;
  final Value<String> noteText;
  final Value<String?> tag;
  final Value<DateTime> createdAt;
  final Value<DateTime> updatedAt;
  final Value<int> rowid;
  const LocalQuickNotesCompanion({
    this.userId = const Value.absent(),
    this.id = const Value.absent(),
    this.dateKey = const Value.absent(),
    this.noteText = const Value.absent(),
    this.tag = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  LocalQuickNotesCompanion.insert({
    required String userId,
    required String id,
    required String dateKey,
    required String noteText,
    this.tag = const Value.absent(),
    required DateTime createdAt,
    required DateTime updatedAt,
    this.rowid = const Value.absent(),
  }) : userId = Value(userId),
       id = Value(id),
       dateKey = Value(dateKey),
       noteText = Value(noteText),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt);
  static Insertable<LocalQuickNote> custom({
    Expression<String>? userId,
    Expression<String>? id,
    Expression<String>? dateKey,
    Expression<String>? noteText,
    Expression<String>? tag,
    Expression<DateTime>? createdAt,
    Expression<DateTime>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (userId != null) 'user_id': userId,
      if (id != null) 'id': id,
      if (dateKey != null) 'date_key': dateKey,
      if (noteText != null) 'text': noteText,
      if (tag != null) 'tag': tag,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  LocalQuickNotesCompanion copyWith({
    Value<String>? userId,
    Value<String>? id,
    Value<String>? dateKey,
    Value<String>? noteText,
    Value<String?>? tag,
    Value<DateTime>? createdAt,
    Value<DateTime>? updatedAt,
    Value<int>? rowid,
  }) {
    return LocalQuickNotesCompanion(
      userId: userId ?? this.userId,
      id: id ?? this.id,
      dateKey: dateKey ?? this.dateKey,
      noteText: noteText ?? this.noteText,
      tag: tag ?? this.tag,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (userId.present) {
      map['user_id'] = Variable<String>(userId.value);
    }
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (dateKey.present) {
      map['date_key'] = Variable<String>(dateKey.value);
    }
    if (noteText.present) {
      map['text'] = Variable<String>(noteText.value);
    }
    if (tag.present) {
      map['tag'] = Variable<String>(tag.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('LocalQuickNotesCompanion(')
          ..write('userId: $userId, ')
          ..write('id: $id, ')
          ..write('dateKey: $dateKey, ')
          ..write('noteText: $noteText, ')
          ..write('tag: $tag, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $LocalNationalFocusLightingLogsTable
    extends LocalNationalFocusLightingLogs
    with
        TableInfo<
          $LocalNationalFocusLightingLogsTable,
          LocalNationalFocusLightingLog
        > {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $LocalNationalFocusLightingLogsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _userIdMeta = const VerificationMeta('userId');
  @override
  late final GeneratedColumn<String> userId = GeneratedColumn<String>(
    'user_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _cardIdMeta = const VerificationMeta('cardId');
  @override
  late final GeneratedColumn<String> cardId = GeneratedColumn<String>(
    'card_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _litAtMeta = const VerificationMeta('litAt');
  @override
  late final GeneratedColumn<DateTime> litAt = GeneratedColumn<DateTime>(
    'lit_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _dateKeyMeta = const VerificationMeta(
    'dateKey',
  );
  @override
  late final GeneratedColumn<String> dateKey = GeneratedColumn<String>(
    'date_key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [userId, id, cardId, litAt, dateKey];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'local_national_focus_lighting_logs';
  @override
  VerificationContext validateIntegrity(
    Insertable<LocalNationalFocusLightingLog> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('user_id')) {
      context.handle(
        _userIdMeta,
        userId.isAcceptableOrUnknown(data['user_id']!, _userIdMeta),
      );
    } else if (isInserting) {
      context.missing(_userIdMeta);
    }
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('card_id')) {
      context.handle(
        _cardIdMeta,
        cardId.isAcceptableOrUnknown(data['card_id']!, _cardIdMeta),
      );
    } else if (isInserting) {
      context.missing(_cardIdMeta);
    }
    if (data.containsKey('lit_at')) {
      context.handle(
        _litAtMeta,
        litAt.isAcceptableOrUnknown(data['lit_at']!, _litAtMeta),
      );
    } else if (isInserting) {
      context.missing(_litAtMeta);
    }
    if (data.containsKey('date_key')) {
      context.handle(
        _dateKeyMeta,
        dateKey.isAcceptableOrUnknown(data['date_key']!, _dateKeyMeta),
      );
    } else if (isInserting) {
      context.missing(_dateKeyMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {userId, id};
  @override
  LocalNationalFocusLightingLog map(
    Map<String, dynamic> data, {
    String? tablePrefix,
  }) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return LocalNationalFocusLightingLog(
      userId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}user_id'],
      )!,
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      cardId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}card_id'],
      )!,
      litAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}lit_at'],
      )!,
      dateKey: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}date_key'],
      )!,
    );
  }

  @override
  $LocalNationalFocusLightingLogsTable createAlias(String alias) {
    return $LocalNationalFocusLightingLogsTable(attachedDatabase, alias);
  }
}

class LocalNationalFocusLightingLog extends DataClass
    implements Insertable<LocalNationalFocusLightingLog> {
  final String userId;
  final String id;
  final String cardId;
  final DateTime litAt;
  final String dateKey;
  const LocalNationalFocusLightingLog({
    required this.userId,
    required this.id,
    required this.cardId,
    required this.litAt,
    required this.dateKey,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['user_id'] = Variable<String>(userId);
    map['id'] = Variable<String>(id);
    map['card_id'] = Variable<String>(cardId);
    map['lit_at'] = Variable<DateTime>(litAt);
    map['date_key'] = Variable<String>(dateKey);
    return map;
  }

  LocalNationalFocusLightingLogsCompanion toCompanion(bool nullToAbsent) {
    return LocalNationalFocusLightingLogsCompanion(
      userId: Value(userId),
      id: Value(id),
      cardId: Value(cardId),
      litAt: Value(litAt),
      dateKey: Value(dateKey),
    );
  }

  factory LocalNationalFocusLightingLog.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return LocalNationalFocusLightingLog(
      userId: serializer.fromJson<String>(json['userId']),
      id: serializer.fromJson<String>(json['id']),
      cardId: serializer.fromJson<String>(json['cardId']),
      litAt: serializer.fromJson<DateTime>(json['litAt']),
      dateKey: serializer.fromJson<String>(json['dateKey']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'userId': serializer.toJson<String>(userId),
      'id': serializer.toJson<String>(id),
      'cardId': serializer.toJson<String>(cardId),
      'litAt': serializer.toJson<DateTime>(litAt),
      'dateKey': serializer.toJson<String>(dateKey),
    };
  }

  LocalNationalFocusLightingLog copyWith({
    String? userId,
    String? id,
    String? cardId,
    DateTime? litAt,
    String? dateKey,
  }) => LocalNationalFocusLightingLog(
    userId: userId ?? this.userId,
    id: id ?? this.id,
    cardId: cardId ?? this.cardId,
    litAt: litAt ?? this.litAt,
    dateKey: dateKey ?? this.dateKey,
  );
  LocalNationalFocusLightingLog copyWithCompanion(
    LocalNationalFocusLightingLogsCompanion data,
  ) {
    return LocalNationalFocusLightingLog(
      userId: data.userId.present ? data.userId.value : this.userId,
      id: data.id.present ? data.id.value : this.id,
      cardId: data.cardId.present ? data.cardId.value : this.cardId,
      litAt: data.litAt.present ? data.litAt.value : this.litAt,
      dateKey: data.dateKey.present ? data.dateKey.value : this.dateKey,
    );
  }

  @override
  String toString() {
    return (StringBuffer('LocalNationalFocusLightingLog(')
          ..write('userId: $userId, ')
          ..write('id: $id, ')
          ..write('cardId: $cardId, ')
          ..write('litAt: $litAt, ')
          ..write('dateKey: $dateKey')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(userId, id, cardId, litAt, dateKey);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is LocalNationalFocusLightingLog &&
          other.userId == this.userId &&
          other.id == this.id &&
          other.cardId == this.cardId &&
          other.litAt == this.litAt &&
          other.dateKey == this.dateKey);
}

class LocalNationalFocusLightingLogsCompanion
    extends UpdateCompanion<LocalNationalFocusLightingLog> {
  final Value<String> userId;
  final Value<String> id;
  final Value<String> cardId;
  final Value<DateTime> litAt;
  final Value<String> dateKey;
  final Value<int> rowid;
  const LocalNationalFocusLightingLogsCompanion({
    this.userId = const Value.absent(),
    this.id = const Value.absent(),
    this.cardId = const Value.absent(),
    this.litAt = const Value.absent(),
    this.dateKey = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  LocalNationalFocusLightingLogsCompanion.insert({
    required String userId,
    required String id,
    required String cardId,
    required DateTime litAt,
    required String dateKey,
    this.rowid = const Value.absent(),
  }) : userId = Value(userId),
       id = Value(id),
       cardId = Value(cardId),
       litAt = Value(litAt),
       dateKey = Value(dateKey);
  static Insertable<LocalNationalFocusLightingLog> custom({
    Expression<String>? userId,
    Expression<String>? id,
    Expression<String>? cardId,
    Expression<DateTime>? litAt,
    Expression<String>? dateKey,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (userId != null) 'user_id': userId,
      if (id != null) 'id': id,
      if (cardId != null) 'card_id': cardId,
      if (litAt != null) 'lit_at': litAt,
      if (dateKey != null) 'date_key': dateKey,
      if (rowid != null) 'rowid': rowid,
    });
  }

  LocalNationalFocusLightingLogsCompanion copyWith({
    Value<String>? userId,
    Value<String>? id,
    Value<String>? cardId,
    Value<DateTime>? litAt,
    Value<String>? dateKey,
    Value<int>? rowid,
  }) {
    return LocalNationalFocusLightingLogsCompanion(
      userId: userId ?? this.userId,
      id: id ?? this.id,
      cardId: cardId ?? this.cardId,
      litAt: litAt ?? this.litAt,
      dateKey: dateKey ?? this.dateKey,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (userId.present) {
      map['user_id'] = Variable<String>(userId.value);
    }
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (cardId.present) {
      map['card_id'] = Variable<String>(cardId.value);
    }
    if (litAt.present) {
      map['lit_at'] = Variable<DateTime>(litAt.value);
    }
    if (dateKey.present) {
      map['date_key'] = Variable<String>(dateKey.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('LocalNationalFocusLightingLogsCompanion(')
          ..write('userId: $userId, ')
          ..write('id: $id, ')
          ..write('cardId: $cardId, ')
          ..write('litAt: $litAt, ')
          ..write('dateKey: $dateKey, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $LocalUserLifecycleStatesTable extends LocalUserLifecycleStates
    with TableInfo<$LocalUserLifecycleStatesTable, LocalUserLifecycleState> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $LocalUserLifecycleStatesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _userIdMeta = const VerificationMeta('userId');
  @override
  late final GeneratedColumn<String> userId = GeneratedColumn<String>(
    'user_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _isSuspendedMeta = const VerificationMeta(
    'isSuspended',
  );
  @override
  late final GeneratedColumn<bool> isSuspended = GeneratedColumn<bool>(
    'is_suspended',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_suspended" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _suspendedAtMeta = const VerificationMeta(
    'suspendedAt',
  );
  @override
  late final GeneratedColumn<DateTime> suspendedAt = GeneratedColumn<DateTime>(
    'suspended_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _purgeEligibleAtMeta = const VerificationMeta(
    'purgeEligibleAt',
  );
  @override
  late final GeneratedColumn<DateTime> purgeEligibleAt =
      GeneratedColumn<DateTime>(
        'purge_eligible_at',
        aliasedName,
        true,
        type: DriftSqlType.dateTime,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _isEligibleForPurgeMeta =
      const VerificationMeta('isEligibleForPurge');
  @override
  late final GeneratedColumn<bool> isEligibleForPurge = GeneratedColumn<bool>(
    'is_eligible_for_purge',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_eligible_for_purge" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _checkedAtMeta = const VerificationMeta(
    'checkedAt',
  );
  @override
  late final GeneratedColumn<DateTime> checkedAt = GeneratedColumn<DateTime>(
    'checked_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    userId,
    isSuspended,
    suspendedAt,
    purgeEligibleAt,
    isEligibleForPurge,
    checkedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'local_user_lifecycle_states';
  @override
  VerificationContext validateIntegrity(
    Insertable<LocalUserLifecycleState> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('user_id')) {
      context.handle(
        _userIdMeta,
        userId.isAcceptableOrUnknown(data['user_id']!, _userIdMeta),
      );
    } else if (isInserting) {
      context.missing(_userIdMeta);
    }
    if (data.containsKey('is_suspended')) {
      context.handle(
        _isSuspendedMeta,
        isSuspended.isAcceptableOrUnknown(
          data['is_suspended']!,
          _isSuspendedMeta,
        ),
      );
    }
    if (data.containsKey('suspended_at')) {
      context.handle(
        _suspendedAtMeta,
        suspendedAt.isAcceptableOrUnknown(
          data['suspended_at']!,
          _suspendedAtMeta,
        ),
      );
    }
    if (data.containsKey('purge_eligible_at')) {
      context.handle(
        _purgeEligibleAtMeta,
        purgeEligibleAt.isAcceptableOrUnknown(
          data['purge_eligible_at']!,
          _purgeEligibleAtMeta,
        ),
      );
    }
    if (data.containsKey('is_eligible_for_purge')) {
      context.handle(
        _isEligibleForPurgeMeta,
        isEligibleForPurge.isAcceptableOrUnknown(
          data['is_eligible_for_purge']!,
          _isEligibleForPurgeMeta,
        ),
      );
    }
    if (data.containsKey('checked_at')) {
      context.handle(
        _checkedAtMeta,
        checkedAt.isAcceptableOrUnknown(data['checked_at']!, _checkedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_checkedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {userId};
  @override
  LocalUserLifecycleState map(
    Map<String, dynamic> data, {
    String? tablePrefix,
  }) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return LocalUserLifecycleState(
      userId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}user_id'],
      )!,
      isSuspended: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_suspended'],
      )!,
      suspendedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}suspended_at'],
      ),
      purgeEligibleAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}purge_eligible_at'],
      ),
      isEligibleForPurge: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_eligible_for_purge'],
      )!,
      checkedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}checked_at'],
      )!,
    );
  }

  @override
  $LocalUserLifecycleStatesTable createAlias(String alias) {
    return $LocalUserLifecycleStatesTable(attachedDatabase, alias);
  }
}

class LocalUserLifecycleState extends DataClass
    implements Insertable<LocalUserLifecycleState> {
  final String userId;
  final bool isSuspended;
  final DateTime? suspendedAt;
  final DateTime? purgeEligibleAt;
  final bool isEligibleForPurge;
  final DateTime checkedAt;
  const LocalUserLifecycleState({
    required this.userId,
    required this.isSuspended,
    this.suspendedAt,
    this.purgeEligibleAt,
    required this.isEligibleForPurge,
    required this.checkedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['user_id'] = Variable<String>(userId);
    map['is_suspended'] = Variable<bool>(isSuspended);
    if (!nullToAbsent || suspendedAt != null) {
      map['suspended_at'] = Variable<DateTime>(suspendedAt);
    }
    if (!nullToAbsent || purgeEligibleAt != null) {
      map['purge_eligible_at'] = Variable<DateTime>(purgeEligibleAt);
    }
    map['is_eligible_for_purge'] = Variable<bool>(isEligibleForPurge);
    map['checked_at'] = Variable<DateTime>(checkedAt);
    return map;
  }

  LocalUserLifecycleStatesCompanion toCompanion(bool nullToAbsent) {
    return LocalUserLifecycleStatesCompanion(
      userId: Value(userId),
      isSuspended: Value(isSuspended),
      suspendedAt: suspendedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(suspendedAt),
      purgeEligibleAt: purgeEligibleAt == null && nullToAbsent
          ? const Value.absent()
          : Value(purgeEligibleAt),
      isEligibleForPurge: Value(isEligibleForPurge),
      checkedAt: Value(checkedAt),
    );
  }

  factory LocalUserLifecycleState.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return LocalUserLifecycleState(
      userId: serializer.fromJson<String>(json['userId']),
      isSuspended: serializer.fromJson<bool>(json['isSuspended']),
      suspendedAt: serializer.fromJson<DateTime?>(json['suspendedAt']),
      purgeEligibleAt: serializer.fromJson<DateTime?>(json['purgeEligibleAt']),
      isEligibleForPurge: serializer.fromJson<bool>(json['isEligibleForPurge']),
      checkedAt: serializer.fromJson<DateTime>(json['checkedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'userId': serializer.toJson<String>(userId),
      'isSuspended': serializer.toJson<bool>(isSuspended),
      'suspendedAt': serializer.toJson<DateTime?>(suspendedAt),
      'purgeEligibleAt': serializer.toJson<DateTime?>(purgeEligibleAt),
      'isEligibleForPurge': serializer.toJson<bool>(isEligibleForPurge),
      'checkedAt': serializer.toJson<DateTime>(checkedAt),
    };
  }

  LocalUserLifecycleState copyWith({
    String? userId,
    bool? isSuspended,
    Value<DateTime?> suspendedAt = const Value.absent(),
    Value<DateTime?> purgeEligibleAt = const Value.absent(),
    bool? isEligibleForPurge,
    DateTime? checkedAt,
  }) => LocalUserLifecycleState(
    userId: userId ?? this.userId,
    isSuspended: isSuspended ?? this.isSuspended,
    suspendedAt: suspendedAt.present ? suspendedAt.value : this.suspendedAt,
    purgeEligibleAt: purgeEligibleAt.present
        ? purgeEligibleAt.value
        : this.purgeEligibleAt,
    isEligibleForPurge: isEligibleForPurge ?? this.isEligibleForPurge,
    checkedAt: checkedAt ?? this.checkedAt,
  );
  LocalUserLifecycleState copyWithCompanion(
    LocalUserLifecycleStatesCompanion data,
  ) {
    return LocalUserLifecycleState(
      userId: data.userId.present ? data.userId.value : this.userId,
      isSuspended: data.isSuspended.present
          ? data.isSuspended.value
          : this.isSuspended,
      suspendedAt: data.suspendedAt.present
          ? data.suspendedAt.value
          : this.suspendedAt,
      purgeEligibleAt: data.purgeEligibleAt.present
          ? data.purgeEligibleAt.value
          : this.purgeEligibleAt,
      isEligibleForPurge: data.isEligibleForPurge.present
          ? data.isEligibleForPurge.value
          : this.isEligibleForPurge,
      checkedAt: data.checkedAt.present ? data.checkedAt.value : this.checkedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('LocalUserLifecycleState(')
          ..write('userId: $userId, ')
          ..write('isSuspended: $isSuspended, ')
          ..write('suspendedAt: $suspendedAt, ')
          ..write('purgeEligibleAt: $purgeEligibleAt, ')
          ..write('isEligibleForPurge: $isEligibleForPurge, ')
          ..write('checkedAt: $checkedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    userId,
    isSuspended,
    suspendedAt,
    purgeEligibleAt,
    isEligibleForPurge,
    checkedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is LocalUserLifecycleState &&
          other.userId == this.userId &&
          other.isSuspended == this.isSuspended &&
          other.suspendedAt == this.suspendedAt &&
          other.purgeEligibleAt == this.purgeEligibleAt &&
          other.isEligibleForPurge == this.isEligibleForPurge &&
          other.checkedAt == this.checkedAt);
}

class LocalUserLifecycleStatesCompanion
    extends UpdateCompanion<LocalUserLifecycleState> {
  final Value<String> userId;
  final Value<bool> isSuspended;
  final Value<DateTime?> suspendedAt;
  final Value<DateTime?> purgeEligibleAt;
  final Value<bool> isEligibleForPurge;
  final Value<DateTime> checkedAt;
  final Value<int> rowid;
  const LocalUserLifecycleStatesCompanion({
    this.userId = const Value.absent(),
    this.isSuspended = const Value.absent(),
    this.suspendedAt = const Value.absent(),
    this.purgeEligibleAt = const Value.absent(),
    this.isEligibleForPurge = const Value.absent(),
    this.checkedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  LocalUserLifecycleStatesCompanion.insert({
    required String userId,
    this.isSuspended = const Value.absent(),
    this.suspendedAt = const Value.absent(),
    this.purgeEligibleAt = const Value.absent(),
    this.isEligibleForPurge = const Value.absent(),
    required DateTime checkedAt,
    this.rowid = const Value.absent(),
  }) : userId = Value(userId),
       checkedAt = Value(checkedAt);
  static Insertable<LocalUserLifecycleState> custom({
    Expression<String>? userId,
    Expression<bool>? isSuspended,
    Expression<DateTime>? suspendedAt,
    Expression<DateTime>? purgeEligibleAt,
    Expression<bool>? isEligibleForPurge,
    Expression<DateTime>? checkedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (userId != null) 'user_id': userId,
      if (isSuspended != null) 'is_suspended': isSuspended,
      if (suspendedAt != null) 'suspended_at': suspendedAt,
      if (purgeEligibleAt != null) 'purge_eligible_at': purgeEligibleAt,
      if (isEligibleForPurge != null)
        'is_eligible_for_purge': isEligibleForPurge,
      if (checkedAt != null) 'checked_at': checkedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  LocalUserLifecycleStatesCompanion copyWith({
    Value<String>? userId,
    Value<bool>? isSuspended,
    Value<DateTime?>? suspendedAt,
    Value<DateTime?>? purgeEligibleAt,
    Value<bool>? isEligibleForPurge,
    Value<DateTime>? checkedAt,
    Value<int>? rowid,
  }) {
    return LocalUserLifecycleStatesCompanion(
      userId: userId ?? this.userId,
      isSuspended: isSuspended ?? this.isSuspended,
      suspendedAt: suspendedAt ?? this.suspendedAt,
      purgeEligibleAt: purgeEligibleAt ?? this.purgeEligibleAt,
      isEligibleForPurge: isEligibleForPurge ?? this.isEligibleForPurge,
      checkedAt: checkedAt ?? this.checkedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (userId.present) {
      map['user_id'] = Variable<String>(userId.value);
    }
    if (isSuspended.present) {
      map['is_suspended'] = Variable<bool>(isSuspended.value);
    }
    if (suspendedAt.present) {
      map['suspended_at'] = Variable<DateTime>(suspendedAt.value);
    }
    if (purgeEligibleAt.present) {
      map['purge_eligible_at'] = Variable<DateTime>(purgeEligibleAt.value);
    }
    if (isEligibleForPurge.present) {
      map['is_eligible_for_purge'] = Variable<bool>(isEligibleForPurge.value);
    }
    if (checkedAt.present) {
      map['checked_at'] = Variable<DateTime>(checkedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('LocalUserLifecycleStatesCompanion(')
          ..write('userId: $userId, ')
          ..write('isSuspended: $isSuspended, ')
          ..write('suspendedAt: $suspendedAt, ')
          ..write('purgeEligibleAt: $purgeEligibleAt, ')
          ..write('isEligibleForPurge: $isEligibleForPurge, ')
          ..write('checkedAt: $checkedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $LocalProfileAccountsTable extends LocalProfileAccounts
    with TableInfo<$LocalProfileAccountsTable, LocalProfileAccount> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $LocalProfileAccountsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _userIdMeta = const VerificationMeta('userId');
  @override
  late final GeneratedColumn<String> userId = GeneratedColumn<String>(
    'user_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _displayNameMeta = const VerificationMeta(
    'displayName',
  );
  @override
  late final GeneratedColumn<String> displayName = GeneratedColumn<String>(
    'display_name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _avatarMimeTypeMeta = const VerificationMeta(
    'avatarMimeType',
  );
  @override
  late final GeneratedColumn<String> avatarMimeType = GeneratedColumn<String>(
    'avatar_mime_type',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _avatarBytesMeta = const VerificationMeta(
    'avatarBytes',
  );
  @override
  late final GeneratedColumn<Uint8List> avatarBytes =
      GeneratedColumn<Uint8List>(
        'avatar_bytes',
        aliasedName,
        true,
        type: DriftSqlType.blob,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _pendingSaveMeta = const VerificationMeta(
    'pendingSave',
  );
  @override
  late final GeneratedColumn<bool> pendingSave = GeneratedColumn<bool>(
    'pending_save',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("pending_save" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _syncErrorMeta = const VerificationMeta(
    'syncError',
  );
  @override
  late final GeneratedColumn<String> syncError = GeneratedColumn<String>(
    'sync_error',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _editSequenceMeta = const VerificationMeta(
    'editSequence',
  );
  @override
  late final GeneratedColumn<int> editSequence = GeneratedColumn<int>(
    'edit_sequence',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _timeZoneIdMeta = const VerificationMeta(
    'timeZoneId',
  );
  @override
  late final GeneratedColumn<String> timeZoneId = GeneratedColumn<String>(
    'time_zone_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _timeZoneRevisionMeta = const VerificationMeta(
    'timeZoneRevision',
  );
  @override
  late final GeneratedColumn<int> timeZoneRevision = GeneratedColumn<int>(
    'time_zone_revision',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _pendingTimeZoneUploadMeta =
      const VerificationMeta('pendingTimeZoneUpload');
  @override
  late final GeneratedColumn<bool> pendingTimeZoneUpload =
      GeneratedColumn<bool>(
        'pending_time_zone_upload',
        aliasedName,
        false,
        type: DriftSqlType.bool,
        requiredDuringInsert: false,
        defaultConstraints: GeneratedColumn.constraintIsAlways(
          'CHECK ("pending_time_zone_upload" IN (0, 1))',
        ),
        defaultValue: const Constant(false),
      );
  static const VerificationMeta _personalSignatureMeta = const VerificationMeta(
    'personalSignature',
  );
  @override
  late final GeneratedColumn<String> personalSignature =
      GeneratedColumn<String>(
        'personal_signature',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
        defaultValue: const Constant(''),
      );
  @override
  List<GeneratedColumn> get $columns => [
    userId,
    displayName,
    avatarMimeType,
    avatarBytes,
    pendingSave,
    syncError,
    updatedAt,
    editSequence,
    timeZoneId,
    timeZoneRevision,
    pendingTimeZoneUpload,
    personalSignature,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'local_profile_accounts';
  @override
  VerificationContext validateIntegrity(
    Insertable<LocalProfileAccount> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('user_id')) {
      context.handle(
        _userIdMeta,
        userId.isAcceptableOrUnknown(data['user_id']!, _userIdMeta),
      );
    } else if (isInserting) {
      context.missing(_userIdMeta);
    }
    if (data.containsKey('display_name')) {
      context.handle(
        _displayNameMeta,
        displayName.isAcceptableOrUnknown(
          data['display_name']!,
          _displayNameMeta,
        ),
      );
    }
    if (data.containsKey('avatar_mime_type')) {
      context.handle(
        _avatarMimeTypeMeta,
        avatarMimeType.isAcceptableOrUnknown(
          data['avatar_mime_type']!,
          _avatarMimeTypeMeta,
        ),
      );
    }
    if (data.containsKey('avatar_bytes')) {
      context.handle(
        _avatarBytesMeta,
        avatarBytes.isAcceptableOrUnknown(
          data['avatar_bytes']!,
          _avatarBytesMeta,
        ),
      );
    }
    if (data.containsKey('pending_save')) {
      context.handle(
        _pendingSaveMeta,
        pendingSave.isAcceptableOrUnknown(
          data['pending_save']!,
          _pendingSaveMeta,
        ),
      );
    }
    if (data.containsKey('sync_error')) {
      context.handle(
        _syncErrorMeta,
        syncError.isAcceptableOrUnknown(data['sync_error']!, _syncErrorMeta),
      );
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    if (data.containsKey('edit_sequence')) {
      context.handle(
        _editSequenceMeta,
        editSequence.isAcceptableOrUnknown(
          data['edit_sequence']!,
          _editSequenceMeta,
        ),
      );
    }
    if (data.containsKey('time_zone_id')) {
      context.handle(
        _timeZoneIdMeta,
        timeZoneId.isAcceptableOrUnknown(
          data['time_zone_id']!,
          _timeZoneIdMeta,
        ),
      );
    }
    if (data.containsKey('time_zone_revision')) {
      context.handle(
        _timeZoneRevisionMeta,
        timeZoneRevision.isAcceptableOrUnknown(
          data['time_zone_revision']!,
          _timeZoneRevisionMeta,
        ),
      );
    }
    if (data.containsKey('pending_time_zone_upload')) {
      context.handle(
        _pendingTimeZoneUploadMeta,
        pendingTimeZoneUpload.isAcceptableOrUnknown(
          data['pending_time_zone_upload']!,
          _pendingTimeZoneUploadMeta,
        ),
      );
    }
    if (data.containsKey('personal_signature')) {
      context.handle(
        _personalSignatureMeta,
        personalSignature.isAcceptableOrUnknown(
          data['personal_signature']!,
          _personalSignatureMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {userId};
  @override
  LocalProfileAccount map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return LocalProfileAccount(
      userId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}user_id'],
      )!,
      displayName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}display_name'],
      )!,
      avatarMimeType: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}avatar_mime_type'],
      ),
      avatarBytes: attachedDatabase.typeMapping.read(
        DriftSqlType.blob,
        data['${effectivePrefix}avatar_bytes'],
      ),
      pendingSave: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}pending_save'],
      )!,
      syncError: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}sync_error'],
      ),
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
      editSequence: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}edit_sequence'],
      )!,
      timeZoneId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}time_zone_id'],
      ),
      timeZoneRevision: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}time_zone_revision'],
      )!,
      pendingTimeZoneUpload: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}pending_time_zone_upload'],
      )!,
      personalSignature: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}personal_signature'],
      )!,
    );
  }

  @override
  $LocalProfileAccountsTable createAlias(String alias) {
    return $LocalProfileAccountsTable(attachedDatabase, alias);
  }
}

class LocalProfileAccount extends DataClass
    implements Insertable<LocalProfileAccount> {
  final String userId;
  final String displayName;
  final String? avatarMimeType;
  final Uint8List? avatarBytes;
  final bool pendingSave;
  final String? syncError;
  final DateTime updatedAt;

  /// Increments on every payload change so a late network response can only
  /// commit when no newer local edit happened meanwhile.
  final int editSequence;

  /// The account display time zone (IANA identifier), shared by every device.
  ///
  /// Null means the account has not recorded one yet: display then uses a fixed
  /// fallback instead of the device zone. `focus_preferences.display_time_zone_id`
  /// is the superseded device-level field and is only read to seed this value.
  final String? timeZoneId;

  /// Server-owned revision of [timeZoneId] that this device last observed.
  ///
  /// Cached so an explicit edit can name the exact account value it is based
  /// on. It is not a local counter: only the account store advances it, which
  /// is what keeps two devices from ordering their edits by wall clocks.
  final int timeZoneRevision;

  /// Set only by an edit that changed the display time zone on this device and
  /// has not been accepted by the account store yet.
  ///
  /// A nickname or avatar upload must not re-send a cached time zone it did not
  /// choose: another device may already have a newer account value, and an
  /// account value always wins over a stale device copy. The flag survives a
  /// restart so an offline time-zone edit is still delivered exactly once.
  final bool pendingTimeZoneUpload;

  /// 42：账号个人签名（自由文本，默认空串）。
  ///
  /// 与昵称、头像同属账号资料：不进入业务快照（恢复业务数据不滚动账号
  /// 身份），随账号彻底清除一并删除。
  final String personalSignature;
  const LocalProfileAccount({
    required this.userId,
    required this.displayName,
    this.avatarMimeType,
    this.avatarBytes,
    required this.pendingSave,
    this.syncError,
    required this.updatedAt,
    required this.editSequence,
    this.timeZoneId,
    required this.timeZoneRevision,
    required this.pendingTimeZoneUpload,
    required this.personalSignature,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['user_id'] = Variable<String>(userId);
    map['display_name'] = Variable<String>(displayName);
    if (!nullToAbsent || avatarMimeType != null) {
      map['avatar_mime_type'] = Variable<String>(avatarMimeType);
    }
    if (!nullToAbsent || avatarBytes != null) {
      map['avatar_bytes'] = Variable<Uint8List>(avatarBytes);
    }
    map['pending_save'] = Variable<bool>(pendingSave);
    if (!nullToAbsent || syncError != null) {
      map['sync_error'] = Variable<String>(syncError);
    }
    map['updated_at'] = Variable<DateTime>(updatedAt);
    map['edit_sequence'] = Variable<int>(editSequence);
    if (!nullToAbsent || timeZoneId != null) {
      map['time_zone_id'] = Variable<String>(timeZoneId);
    }
    map['time_zone_revision'] = Variable<int>(timeZoneRevision);
    map['pending_time_zone_upload'] = Variable<bool>(pendingTimeZoneUpload);
    map['personal_signature'] = Variable<String>(personalSignature);
    return map;
  }

  LocalProfileAccountsCompanion toCompanion(bool nullToAbsent) {
    return LocalProfileAccountsCompanion(
      userId: Value(userId),
      displayName: Value(displayName),
      avatarMimeType: avatarMimeType == null && nullToAbsent
          ? const Value.absent()
          : Value(avatarMimeType),
      avatarBytes: avatarBytes == null && nullToAbsent
          ? const Value.absent()
          : Value(avatarBytes),
      pendingSave: Value(pendingSave),
      syncError: syncError == null && nullToAbsent
          ? const Value.absent()
          : Value(syncError),
      updatedAt: Value(updatedAt),
      editSequence: Value(editSequence),
      timeZoneId: timeZoneId == null && nullToAbsent
          ? const Value.absent()
          : Value(timeZoneId),
      timeZoneRevision: Value(timeZoneRevision),
      pendingTimeZoneUpload: Value(pendingTimeZoneUpload),
      personalSignature: Value(personalSignature),
    );
  }

  factory LocalProfileAccount.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return LocalProfileAccount(
      userId: serializer.fromJson<String>(json['userId']),
      displayName: serializer.fromJson<String>(json['displayName']),
      avatarMimeType: serializer.fromJson<String?>(json['avatarMimeType']),
      avatarBytes: serializer.fromJson<Uint8List?>(json['avatarBytes']),
      pendingSave: serializer.fromJson<bool>(json['pendingSave']),
      syncError: serializer.fromJson<String?>(json['syncError']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
      editSequence: serializer.fromJson<int>(json['editSequence']),
      timeZoneId: serializer.fromJson<String?>(json['timeZoneId']),
      timeZoneRevision: serializer.fromJson<int>(json['timeZoneRevision']),
      pendingTimeZoneUpload: serializer.fromJson<bool>(
        json['pendingTimeZoneUpload'],
      ),
      personalSignature: serializer.fromJson<String>(json['personalSignature']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'userId': serializer.toJson<String>(userId),
      'displayName': serializer.toJson<String>(displayName),
      'avatarMimeType': serializer.toJson<String?>(avatarMimeType),
      'avatarBytes': serializer.toJson<Uint8List?>(avatarBytes),
      'pendingSave': serializer.toJson<bool>(pendingSave),
      'syncError': serializer.toJson<String?>(syncError),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
      'editSequence': serializer.toJson<int>(editSequence),
      'timeZoneId': serializer.toJson<String?>(timeZoneId),
      'timeZoneRevision': serializer.toJson<int>(timeZoneRevision),
      'pendingTimeZoneUpload': serializer.toJson<bool>(pendingTimeZoneUpload),
      'personalSignature': serializer.toJson<String>(personalSignature),
    };
  }

  LocalProfileAccount copyWith({
    String? userId,
    String? displayName,
    Value<String?> avatarMimeType = const Value.absent(),
    Value<Uint8List?> avatarBytes = const Value.absent(),
    bool? pendingSave,
    Value<String?> syncError = const Value.absent(),
    DateTime? updatedAt,
    int? editSequence,
    Value<String?> timeZoneId = const Value.absent(),
    int? timeZoneRevision,
    bool? pendingTimeZoneUpload,
    String? personalSignature,
  }) => LocalProfileAccount(
    userId: userId ?? this.userId,
    displayName: displayName ?? this.displayName,
    avatarMimeType: avatarMimeType.present
        ? avatarMimeType.value
        : this.avatarMimeType,
    avatarBytes: avatarBytes.present ? avatarBytes.value : this.avatarBytes,
    pendingSave: pendingSave ?? this.pendingSave,
    syncError: syncError.present ? syncError.value : this.syncError,
    updatedAt: updatedAt ?? this.updatedAt,
    editSequence: editSequence ?? this.editSequence,
    timeZoneId: timeZoneId.present ? timeZoneId.value : this.timeZoneId,
    timeZoneRevision: timeZoneRevision ?? this.timeZoneRevision,
    pendingTimeZoneUpload: pendingTimeZoneUpload ?? this.pendingTimeZoneUpload,
    personalSignature: personalSignature ?? this.personalSignature,
  );
  LocalProfileAccount copyWithCompanion(LocalProfileAccountsCompanion data) {
    return LocalProfileAccount(
      userId: data.userId.present ? data.userId.value : this.userId,
      displayName: data.displayName.present
          ? data.displayName.value
          : this.displayName,
      avatarMimeType: data.avatarMimeType.present
          ? data.avatarMimeType.value
          : this.avatarMimeType,
      avatarBytes: data.avatarBytes.present
          ? data.avatarBytes.value
          : this.avatarBytes,
      pendingSave: data.pendingSave.present
          ? data.pendingSave.value
          : this.pendingSave,
      syncError: data.syncError.present ? data.syncError.value : this.syncError,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      editSequence: data.editSequence.present
          ? data.editSequence.value
          : this.editSequence,
      timeZoneId: data.timeZoneId.present
          ? data.timeZoneId.value
          : this.timeZoneId,
      timeZoneRevision: data.timeZoneRevision.present
          ? data.timeZoneRevision.value
          : this.timeZoneRevision,
      pendingTimeZoneUpload: data.pendingTimeZoneUpload.present
          ? data.pendingTimeZoneUpload.value
          : this.pendingTimeZoneUpload,
      personalSignature: data.personalSignature.present
          ? data.personalSignature.value
          : this.personalSignature,
    );
  }

  @override
  String toString() {
    return (StringBuffer('LocalProfileAccount(')
          ..write('userId: $userId, ')
          ..write('displayName: $displayName, ')
          ..write('avatarMimeType: $avatarMimeType, ')
          ..write('avatarBytes: $avatarBytes, ')
          ..write('pendingSave: $pendingSave, ')
          ..write('syncError: $syncError, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('editSequence: $editSequence, ')
          ..write('timeZoneId: $timeZoneId, ')
          ..write('timeZoneRevision: $timeZoneRevision, ')
          ..write('pendingTimeZoneUpload: $pendingTimeZoneUpload, ')
          ..write('personalSignature: $personalSignature')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    userId,
    displayName,
    avatarMimeType,
    $driftBlobEquality.hash(avatarBytes),
    pendingSave,
    syncError,
    updatedAt,
    editSequence,
    timeZoneId,
    timeZoneRevision,
    pendingTimeZoneUpload,
    personalSignature,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is LocalProfileAccount &&
          other.userId == this.userId &&
          other.displayName == this.displayName &&
          other.avatarMimeType == this.avatarMimeType &&
          $driftBlobEquality.equals(other.avatarBytes, this.avatarBytes) &&
          other.pendingSave == this.pendingSave &&
          other.syncError == this.syncError &&
          other.updatedAt == this.updatedAt &&
          other.editSequence == this.editSequence &&
          other.timeZoneId == this.timeZoneId &&
          other.timeZoneRevision == this.timeZoneRevision &&
          other.pendingTimeZoneUpload == this.pendingTimeZoneUpload &&
          other.personalSignature == this.personalSignature);
}

class LocalProfileAccountsCompanion
    extends UpdateCompanion<LocalProfileAccount> {
  final Value<String> userId;
  final Value<String> displayName;
  final Value<String?> avatarMimeType;
  final Value<Uint8List?> avatarBytes;
  final Value<bool> pendingSave;
  final Value<String?> syncError;
  final Value<DateTime> updatedAt;
  final Value<int> editSequence;
  final Value<String?> timeZoneId;
  final Value<int> timeZoneRevision;
  final Value<bool> pendingTimeZoneUpload;
  final Value<String> personalSignature;
  final Value<int> rowid;
  const LocalProfileAccountsCompanion({
    this.userId = const Value.absent(),
    this.displayName = const Value.absent(),
    this.avatarMimeType = const Value.absent(),
    this.avatarBytes = const Value.absent(),
    this.pendingSave = const Value.absent(),
    this.syncError = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.editSequence = const Value.absent(),
    this.timeZoneId = const Value.absent(),
    this.timeZoneRevision = const Value.absent(),
    this.pendingTimeZoneUpload = const Value.absent(),
    this.personalSignature = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  LocalProfileAccountsCompanion.insert({
    required String userId,
    this.displayName = const Value.absent(),
    this.avatarMimeType = const Value.absent(),
    this.avatarBytes = const Value.absent(),
    this.pendingSave = const Value.absent(),
    this.syncError = const Value.absent(),
    required DateTime updatedAt,
    this.editSequence = const Value.absent(),
    this.timeZoneId = const Value.absent(),
    this.timeZoneRevision = const Value.absent(),
    this.pendingTimeZoneUpload = const Value.absent(),
    this.personalSignature = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : userId = Value(userId),
       updatedAt = Value(updatedAt);
  static Insertable<LocalProfileAccount> custom({
    Expression<String>? userId,
    Expression<String>? displayName,
    Expression<String>? avatarMimeType,
    Expression<Uint8List>? avatarBytes,
    Expression<bool>? pendingSave,
    Expression<String>? syncError,
    Expression<DateTime>? updatedAt,
    Expression<int>? editSequence,
    Expression<String>? timeZoneId,
    Expression<int>? timeZoneRevision,
    Expression<bool>? pendingTimeZoneUpload,
    Expression<String>? personalSignature,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (userId != null) 'user_id': userId,
      if (displayName != null) 'display_name': displayName,
      if (avatarMimeType != null) 'avatar_mime_type': avatarMimeType,
      if (avatarBytes != null) 'avatar_bytes': avatarBytes,
      if (pendingSave != null) 'pending_save': pendingSave,
      if (syncError != null) 'sync_error': syncError,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (editSequence != null) 'edit_sequence': editSequence,
      if (timeZoneId != null) 'time_zone_id': timeZoneId,
      if (timeZoneRevision != null) 'time_zone_revision': timeZoneRevision,
      if (pendingTimeZoneUpload != null)
        'pending_time_zone_upload': pendingTimeZoneUpload,
      if (personalSignature != null) 'personal_signature': personalSignature,
      if (rowid != null) 'rowid': rowid,
    });
  }

  LocalProfileAccountsCompanion copyWith({
    Value<String>? userId,
    Value<String>? displayName,
    Value<String?>? avatarMimeType,
    Value<Uint8List?>? avatarBytes,
    Value<bool>? pendingSave,
    Value<String?>? syncError,
    Value<DateTime>? updatedAt,
    Value<int>? editSequence,
    Value<String?>? timeZoneId,
    Value<int>? timeZoneRevision,
    Value<bool>? pendingTimeZoneUpload,
    Value<String>? personalSignature,
    Value<int>? rowid,
  }) {
    return LocalProfileAccountsCompanion(
      userId: userId ?? this.userId,
      displayName: displayName ?? this.displayName,
      avatarMimeType: avatarMimeType ?? this.avatarMimeType,
      avatarBytes: avatarBytes ?? this.avatarBytes,
      pendingSave: pendingSave ?? this.pendingSave,
      syncError: syncError ?? this.syncError,
      updatedAt: updatedAt ?? this.updatedAt,
      editSequence: editSequence ?? this.editSequence,
      timeZoneId: timeZoneId ?? this.timeZoneId,
      timeZoneRevision: timeZoneRevision ?? this.timeZoneRevision,
      pendingTimeZoneUpload:
          pendingTimeZoneUpload ?? this.pendingTimeZoneUpload,
      personalSignature: personalSignature ?? this.personalSignature,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (userId.present) {
      map['user_id'] = Variable<String>(userId.value);
    }
    if (displayName.present) {
      map['display_name'] = Variable<String>(displayName.value);
    }
    if (avatarMimeType.present) {
      map['avatar_mime_type'] = Variable<String>(avatarMimeType.value);
    }
    if (avatarBytes.present) {
      map['avatar_bytes'] = Variable<Uint8List>(avatarBytes.value);
    }
    if (pendingSave.present) {
      map['pending_save'] = Variable<bool>(pendingSave.value);
    }
    if (syncError.present) {
      map['sync_error'] = Variable<String>(syncError.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (editSequence.present) {
      map['edit_sequence'] = Variable<int>(editSequence.value);
    }
    if (timeZoneId.present) {
      map['time_zone_id'] = Variable<String>(timeZoneId.value);
    }
    if (timeZoneRevision.present) {
      map['time_zone_revision'] = Variable<int>(timeZoneRevision.value);
    }
    if (pendingTimeZoneUpload.present) {
      map['pending_time_zone_upload'] = Variable<bool>(
        pendingTimeZoneUpload.value,
      );
    }
    if (personalSignature.present) {
      map['personal_signature'] = Variable<String>(personalSignature.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('LocalProfileAccountsCompanion(')
          ..write('userId: $userId, ')
          ..write('displayName: $displayName, ')
          ..write('avatarMimeType: $avatarMimeType, ')
          ..write('avatarBytes: $avatarBytes, ')
          ..write('pendingSave: $pendingSave, ')
          ..write('syncError: $syncError, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('editSequence: $editSequence, ')
          ..write('timeZoneId: $timeZoneId, ')
          ..write('timeZoneRevision: $timeZoneRevision, ')
          ..write('pendingTimeZoneUpload: $pendingTimeZoneUpload, ')
          ..write('personalSignature: $personalSignature, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $LocalProfileClearMarksTable extends LocalProfileClearMarks
    with TableInfo<$LocalProfileClearMarksTable, LocalProfileClearMark> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $LocalProfileClearMarksTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _userIdMeta = const VerificationMeta('userId');
  @override
  late final GeneratedColumn<String> userId = GeneratedColumn<String>(
    'user_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _generationMeta = const VerificationMeta(
    'generation',
  );
  @override
  late final GeneratedColumn<int> generation = GeneratedColumn<int>(
    'generation',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _clearedAtMeta = const VerificationMeta(
    'clearedAt',
  );
  @override
  late final GeneratedColumn<DateTime> clearedAt = GeneratedColumn<DateTime>(
    'cleared_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [userId, generation, clearedAt];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'local_profile_clear_marks';
  @override
  VerificationContext validateIntegrity(
    Insertable<LocalProfileClearMark> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('user_id')) {
      context.handle(
        _userIdMeta,
        userId.isAcceptableOrUnknown(data['user_id']!, _userIdMeta),
      );
    } else if (isInserting) {
      context.missing(_userIdMeta);
    }
    if (data.containsKey('generation')) {
      context.handle(
        _generationMeta,
        generation.isAcceptableOrUnknown(data['generation']!, _generationMeta),
      );
    }
    if (data.containsKey('cleared_at')) {
      context.handle(
        _clearedAtMeta,
        clearedAt.isAcceptableOrUnknown(data['cleared_at']!, _clearedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_clearedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {userId};
  @override
  LocalProfileClearMark map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return LocalProfileClearMark(
      userId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}user_id'],
      )!,
      generation: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}generation'],
      )!,
      clearedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}cleared_at'],
      )!,
    );
  }

  @override
  $LocalProfileClearMarksTable createAlias(String alias) {
    return $LocalProfileClearMarksTable(attachedDatabase, alias);
  }
}

class LocalProfileClearMark extends DataClass
    implements Insertable<LocalProfileClearMark> {
  final String userId;
  final int generation;
  final DateTime clearedAt;
  const LocalProfileClearMark({
    required this.userId,
    required this.generation,
    required this.clearedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['user_id'] = Variable<String>(userId);
    map['generation'] = Variable<int>(generation);
    map['cleared_at'] = Variable<DateTime>(clearedAt);
    return map;
  }

  LocalProfileClearMarksCompanion toCompanion(bool nullToAbsent) {
    return LocalProfileClearMarksCompanion(
      userId: Value(userId),
      generation: Value(generation),
      clearedAt: Value(clearedAt),
    );
  }

  factory LocalProfileClearMark.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return LocalProfileClearMark(
      userId: serializer.fromJson<String>(json['userId']),
      generation: serializer.fromJson<int>(json['generation']),
      clearedAt: serializer.fromJson<DateTime>(json['clearedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'userId': serializer.toJson<String>(userId),
      'generation': serializer.toJson<int>(generation),
      'clearedAt': serializer.toJson<DateTime>(clearedAt),
    };
  }

  LocalProfileClearMark copyWith({
    String? userId,
    int? generation,
    DateTime? clearedAt,
  }) => LocalProfileClearMark(
    userId: userId ?? this.userId,
    generation: generation ?? this.generation,
    clearedAt: clearedAt ?? this.clearedAt,
  );
  LocalProfileClearMark copyWithCompanion(
    LocalProfileClearMarksCompanion data,
  ) {
    return LocalProfileClearMark(
      userId: data.userId.present ? data.userId.value : this.userId,
      generation: data.generation.present
          ? data.generation.value
          : this.generation,
      clearedAt: data.clearedAt.present ? data.clearedAt.value : this.clearedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('LocalProfileClearMark(')
          ..write('userId: $userId, ')
          ..write('generation: $generation, ')
          ..write('clearedAt: $clearedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(userId, generation, clearedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is LocalProfileClearMark &&
          other.userId == this.userId &&
          other.generation == this.generation &&
          other.clearedAt == this.clearedAt);
}

class LocalProfileClearMarksCompanion
    extends UpdateCompanion<LocalProfileClearMark> {
  final Value<String> userId;
  final Value<int> generation;
  final Value<DateTime> clearedAt;
  final Value<int> rowid;
  const LocalProfileClearMarksCompanion({
    this.userId = const Value.absent(),
    this.generation = const Value.absent(),
    this.clearedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  LocalProfileClearMarksCompanion.insert({
    required String userId,
    this.generation = const Value.absent(),
    required DateTime clearedAt,
    this.rowid = const Value.absent(),
  }) : userId = Value(userId),
       clearedAt = Value(clearedAt);
  static Insertable<LocalProfileClearMark> custom({
    Expression<String>? userId,
    Expression<int>? generation,
    Expression<DateTime>? clearedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (userId != null) 'user_id': userId,
      if (generation != null) 'generation': generation,
      if (clearedAt != null) 'cleared_at': clearedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  LocalProfileClearMarksCompanion copyWith({
    Value<String>? userId,
    Value<int>? generation,
    Value<DateTime>? clearedAt,
    Value<int>? rowid,
  }) {
    return LocalProfileClearMarksCompanion(
      userId: userId ?? this.userId,
      generation: generation ?? this.generation,
      clearedAt: clearedAt ?? this.clearedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (userId.present) {
      map['user_id'] = Variable<String>(userId.value);
    }
    if (generation.present) {
      map['generation'] = Variable<int>(generation.value);
    }
    if (clearedAt.present) {
      map['cleared_at'] = Variable<DateTime>(clearedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('LocalProfileClearMarksCompanion(')
          ..write('userId: $userId, ')
          ..write('generation: $generation, ')
          ..write('clearedAt: $clearedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $LocalCloudRecoveryPointsTable extends LocalCloudRecoveryPoints
    with TableInfo<$LocalCloudRecoveryPointsTable, LocalCloudRecoveryPoint> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $LocalCloudRecoveryPointsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _userIdMeta = const VerificationMeta('userId');
  @override
  late final GeneratedColumn<String> userId = GeneratedColumn<String>(
    'user_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _reasonMeta = const VerificationMeta('reason');
  @override
  late final GeneratedColumn<String> reason = GeneratedColumn<String>(
    'reason',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sourceDeviceNameMeta = const VerificationMeta(
    'sourceDeviceName',
  );
  @override
  late final GeneratedColumn<String> sourceDeviceName = GeneratedColumn<String>(
    'source_device_name',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _dataUpdatedAtMeta = const VerificationMeta(
    'dataUpdatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> dataUpdatedAt =
      GeneratedColumn<DateTime>(
        'data_updated_at',
        aliasedName,
        false,
        type: DriftSqlType.dateTime,
        requiredDuringInsert: true,
      );
  static const VerificationMeta _rowCountMeta = const VerificationMeta(
    'rowCount',
  );
  @override
  late final GeneratedColumn<int> rowCount = GeneratedColumn<int>(
    'row_count',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _payloadMeta = const VerificationMeta(
    'payload',
  );
  @override
  late final GeneratedColumn<String> payload = GeneratedColumn<String>(
    'payload',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    userId,
    createdAt,
    reason,
    sourceDeviceName,
    dataUpdatedAt,
    rowCount,
    payload,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'local_cloud_recovery_points';
  @override
  VerificationContext validateIntegrity(
    Insertable<LocalCloudRecoveryPoint> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('user_id')) {
      context.handle(
        _userIdMeta,
        userId.isAcceptableOrUnknown(data['user_id']!, _userIdMeta),
      );
    } else if (isInserting) {
      context.missing(_userIdMeta);
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('reason')) {
      context.handle(
        _reasonMeta,
        reason.isAcceptableOrUnknown(data['reason']!, _reasonMeta),
      );
    } else if (isInserting) {
      context.missing(_reasonMeta);
    }
    if (data.containsKey('source_device_name')) {
      context.handle(
        _sourceDeviceNameMeta,
        sourceDeviceName.isAcceptableOrUnknown(
          data['source_device_name']!,
          _sourceDeviceNameMeta,
        ),
      );
    }
    if (data.containsKey('data_updated_at')) {
      context.handle(
        _dataUpdatedAtMeta,
        dataUpdatedAt.isAcceptableOrUnknown(
          data['data_updated_at']!,
          _dataUpdatedAtMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_dataUpdatedAtMeta);
    }
    if (data.containsKey('row_count')) {
      context.handle(
        _rowCountMeta,
        rowCount.isAcceptableOrUnknown(data['row_count']!, _rowCountMeta),
      );
    } else if (isInserting) {
      context.missing(_rowCountMeta);
    }
    if (data.containsKey('payload')) {
      context.handle(
        _payloadMeta,
        payload.isAcceptableOrUnknown(data['payload']!, _payloadMeta),
      );
    } else if (isInserting) {
      context.missing(_payloadMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  LocalCloudRecoveryPoint map(
    Map<String, dynamic> data, {
    String? tablePrefix,
  }) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return LocalCloudRecoveryPoint(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      userId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}user_id'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
      reason: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}reason'],
      )!,
      sourceDeviceName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}source_device_name'],
      ),
      dataUpdatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}data_updated_at'],
      )!,
      rowCount: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}row_count'],
      )!,
      payload: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}payload'],
      )!,
    );
  }

  @override
  $LocalCloudRecoveryPointsTable createAlias(String alias) {
    return $LocalCloudRecoveryPointsTable(attachedDatabase, alias);
  }
}

class LocalCloudRecoveryPoint extends DataClass
    implements Insertable<LocalCloudRecoveryPoint> {
  final String id;
  final String userId;
  final DateTime createdAt;
  final String reason;
  final String? sourceDeviceName;
  final DateTime dataUpdatedAt;
  final int rowCount;
  final String payload;
  const LocalCloudRecoveryPoint({
    required this.id,
    required this.userId,
    required this.createdAt,
    required this.reason,
    this.sourceDeviceName,
    required this.dataUpdatedAt,
    required this.rowCount,
    required this.payload,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['user_id'] = Variable<String>(userId);
    map['created_at'] = Variable<DateTime>(createdAt);
    map['reason'] = Variable<String>(reason);
    if (!nullToAbsent || sourceDeviceName != null) {
      map['source_device_name'] = Variable<String>(sourceDeviceName);
    }
    map['data_updated_at'] = Variable<DateTime>(dataUpdatedAt);
    map['row_count'] = Variable<int>(rowCount);
    map['payload'] = Variable<String>(payload);
    return map;
  }

  LocalCloudRecoveryPointsCompanion toCompanion(bool nullToAbsent) {
    return LocalCloudRecoveryPointsCompanion(
      id: Value(id),
      userId: Value(userId),
      createdAt: Value(createdAt),
      reason: Value(reason),
      sourceDeviceName: sourceDeviceName == null && nullToAbsent
          ? const Value.absent()
          : Value(sourceDeviceName),
      dataUpdatedAt: Value(dataUpdatedAt),
      rowCount: Value(rowCount),
      payload: Value(payload),
    );
  }

  factory LocalCloudRecoveryPoint.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return LocalCloudRecoveryPoint(
      id: serializer.fromJson<String>(json['id']),
      userId: serializer.fromJson<String>(json['userId']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      reason: serializer.fromJson<String>(json['reason']),
      sourceDeviceName: serializer.fromJson<String?>(json['sourceDeviceName']),
      dataUpdatedAt: serializer.fromJson<DateTime>(json['dataUpdatedAt']),
      rowCount: serializer.fromJson<int>(json['rowCount']),
      payload: serializer.fromJson<String>(json['payload']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'userId': serializer.toJson<String>(userId),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'reason': serializer.toJson<String>(reason),
      'sourceDeviceName': serializer.toJson<String?>(sourceDeviceName),
      'dataUpdatedAt': serializer.toJson<DateTime>(dataUpdatedAt),
      'rowCount': serializer.toJson<int>(rowCount),
      'payload': serializer.toJson<String>(payload),
    };
  }

  LocalCloudRecoveryPoint copyWith({
    String? id,
    String? userId,
    DateTime? createdAt,
    String? reason,
    Value<String?> sourceDeviceName = const Value.absent(),
    DateTime? dataUpdatedAt,
    int? rowCount,
    String? payload,
  }) => LocalCloudRecoveryPoint(
    id: id ?? this.id,
    userId: userId ?? this.userId,
    createdAt: createdAt ?? this.createdAt,
    reason: reason ?? this.reason,
    sourceDeviceName: sourceDeviceName.present
        ? sourceDeviceName.value
        : this.sourceDeviceName,
    dataUpdatedAt: dataUpdatedAt ?? this.dataUpdatedAt,
    rowCount: rowCount ?? this.rowCount,
    payload: payload ?? this.payload,
  );
  LocalCloudRecoveryPoint copyWithCompanion(
    LocalCloudRecoveryPointsCompanion data,
  ) {
    return LocalCloudRecoveryPoint(
      id: data.id.present ? data.id.value : this.id,
      userId: data.userId.present ? data.userId.value : this.userId,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      reason: data.reason.present ? data.reason.value : this.reason,
      sourceDeviceName: data.sourceDeviceName.present
          ? data.sourceDeviceName.value
          : this.sourceDeviceName,
      dataUpdatedAt: data.dataUpdatedAt.present
          ? data.dataUpdatedAt.value
          : this.dataUpdatedAt,
      rowCount: data.rowCount.present ? data.rowCount.value : this.rowCount,
      payload: data.payload.present ? data.payload.value : this.payload,
    );
  }

  @override
  String toString() {
    return (StringBuffer('LocalCloudRecoveryPoint(')
          ..write('id: $id, ')
          ..write('userId: $userId, ')
          ..write('createdAt: $createdAt, ')
          ..write('reason: $reason, ')
          ..write('sourceDeviceName: $sourceDeviceName, ')
          ..write('dataUpdatedAt: $dataUpdatedAt, ')
          ..write('rowCount: $rowCount, ')
          ..write('payload: $payload')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    userId,
    createdAt,
    reason,
    sourceDeviceName,
    dataUpdatedAt,
    rowCount,
    payload,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is LocalCloudRecoveryPoint &&
          other.id == this.id &&
          other.userId == this.userId &&
          other.createdAt == this.createdAt &&
          other.reason == this.reason &&
          other.sourceDeviceName == this.sourceDeviceName &&
          other.dataUpdatedAt == this.dataUpdatedAt &&
          other.rowCount == this.rowCount &&
          other.payload == this.payload);
}

class LocalCloudRecoveryPointsCompanion
    extends UpdateCompanion<LocalCloudRecoveryPoint> {
  final Value<String> id;
  final Value<String> userId;
  final Value<DateTime> createdAt;
  final Value<String> reason;
  final Value<String?> sourceDeviceName;
  final Value<DateTime> dataUpdatedAt;
  final Value<int> rowCount;
  final Value<String> payload;
  final Value<int> rowid;
  const LocalCloudRecoveryPointsCompanion({
    this.id = const Value.absent(),
    this.userId = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.reason = const Value.absent(),
    this.sourceDeviceName = const Value.absent(),
    this.dataUpdatedAt = const Value.absent(),
    this.rowCount = const Value.absent(),
    this.payload = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  LocalCloudRecoveryPointsCompanion.insert({
    required String id,
    required String userId,
    required DateTime createdAt,
    required String reason,
    this.sourceDeviceName = const Value.absent(),
    required DateTime dataUpdatedAt,
    required int rowCount,
    required String payload,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       userId = Value(userId),
       createdAt = Value(createdAt),
       reason = Value(reason),
       dataUpdatedAt = Value(dataUpdatedAt),
       rowCount = Value(rowCount),
       payload = Value(payload);
  static Insertable<LocalCloudRecoveryPoint> custom({
    Expression<String>? id,
    Expression<String>? userId,
    Expression<DateTime>? createdAt,
    Expression<String>? reason,
    Expression<String>? sourceDeviceName,
    Expression<DateTime>? dataUpdatedAt,
    Expression<int>? rowCount,
    Expression<String>? payload,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (userId != null) 'user_id': userId,
      if (createdAt != null) 'created_at': createdAt,
      if (reason != null) 'reason': reason,
      if (sourceDeviceName != null) 'source_device_name': sourceDeviceName,
      if (dataUpdatedAt != null) 'data_updated_at': dataUpdatedAt,
      if (rowCount != null) 'row_count': rowCount,
      if (payload != null) 'payload': payload,
      if (rowid != null) 'rowid': rowid,
    });
  }

  LocalCloudRecoveryPointsCompanion copyWith({
    Value<String>? id,
    Value<String>? userId,
    Value<DateTime>? createdAt,
    Value<String>? reason,
    Value<String?>? sourceDeviceName,
    Value<DateTime>? dataUpdatedAt,
    Value<int>? rowCount,
    Value<String>? payload,
    Value<int>? rowid,
  }) {
    return LocalCloudRecoveryPointsCompanion(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      createdAt: createdAt ?? this.createdAt,
      reason: reason ?? this.reason,
      sourceDeviceName: sourceDeviceName ?? this.sourceDeviceName,
      dataUpdatedAt: dataUpdatedAt ?? this.dataUpdatedAt,
      rowCount: rowCount ?? this.rowCount,
      payload: payload ?? this.payload,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (userId.present) {
      map['user_id'] = Variable<String>(userId.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (reason.present) {
      map['reason'] = Variable<String>(reason.value);
    }
    if (sourceDeviceName.present) {
      map['source_device_name'] = Variable<String>(sourceDeviceName.value);
    }
    if (dataUpdatedAt.present) {
      map['data_updated_at'] = Variable<DateTime>(dataUpdatedAt.value);
    }
    if (rowCount.present) {
      map['row_count'] = Variable<int>(rowCount.value);
    }
    if (payload.present) {
      map['payload'] = Variable<String>(payload.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('LocalCloudRecoveryPointsCompanion(')
          ..write('id: $id, ')
          ..write('userId: $userId, ')
          ..write('createdAt: $createdAt, ')
          ..write('reason: $reason, ')
          ..write('sourceDeviceName: $sourceDeviceName, ')
          ..write('dataUpdatedAt: $dataUpdatedAt, ')
          ..write('rowCount: $rowCount, ')
          ..write('payload: $payload, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$PactaDatabase extends GeneratedDatabase {
  _$PactaDatabase(QueryExecutor e) : super(e);
  $PactaDatabaseManager get managers => $PactaDatabaseManager(this);
  late final $LocalGoalsTable localGoals = $LocalGoalsTable(this);
  late final $LocalTasksTable localTasks = $LocalTasksTable(this);
  late final $LocalNationalFocusCardsTable localNationalFocusCards =
      $LocalNationalFocusCardsTable(this);
  late final $LocalNationalFocusGroupsTable localNationalFocusGroups =
      $LocalNationalFocusGroupsTable(this);
  late final $LocalNationalFocusStrengtheningLevelsTable
  localNationalFocusStrengtheningLevels =
      $LocalNationalFocusStrengtheningLevelsTable(this);
  late final $LocalNationalFocusMaintenanceTable localNationalFocusMaintenance =
      $LocalNationalFocusMaintenanceTable(this);
  late final $LocalNationalFocusFailuresTable localNationalFocusFailures =
      $LocalNationalFocusFailuresTable(this);
  late final $LocalNationalFocusCardEditsTable localNationalFocusCardEdits =
      $LocalNationalFocusCardEditsTable(this);
  late final $TaskSyncEntriesTable taskSyncEntries = $TaskSyncEntriesTable(
    this,
  );
  late final $FocusSessionsTable focusSessions = $FocusSessionsTable(this);
  late final $FocusNodesTable focusNodes = $FocusNodesTable(this);
  late final $FocusChainRecordsTable focusChainRecords =
      $FocusChainRecordsTable(this);
  late final $FocusPreferencesTable focusPreferences = $FocusPreferencesTable(
    this,
  );
  late final $ChainSignalsTable chainSignals = $ChainSignalsTable(this);
  late final $FocusPrecedentRulesTable focusPrecedentRules =
      $FocusPrecedentRulesTable(this);
  late final $FocusAppointmentsTable focusAppointments =
      $FocusAppointmentsTable(this);
  late final $AppointmentChainRecordsTable appointmentChainRecords =
      $AppointmentChainRecordsTable(this);
  late final $FocusSourceDevicesTable focusSourceDevices =
      $FocusSourceDevicesTable(this);
  late final $FocusSyncSourcesTable focusSyncSources = $FocusSyncSourcesTable(
    this,
  );
  late final $LocalCalendarSourcesTable localCalendarSources =
      $LocalCalendarSourcesTable(this);
  late final $LocalCalendarBlocksTable localCalendarBlocks =
      $LocalCalendarBlocksTable(this);
  late final $LocalSchedulesTable localSchedules = $LocalSchedulesTable(this);
  late final $LocalScheduleRecurrencesTable localScheduleRecurrences =
      $LocalScheduleRecurrencesTable(this);
  late final $LocalScheduleMigrationsTable localScheduleMigrations =
      $LocalScheduleMigrationsTable(this);
  late final $LocalQuickNotesTable localQuickNotes = $LocalQuickNotesTable(
    this,
  );
  late final $LocalNationalFocusLightingLogsTable
  localNationalFocusLightingLogs = $LocalNationalFocusLightingLogsTable(this);
  late final $LocalUserLifecycleStatesTable localUserLifecycleStates =
      $LocalUserLifecycleStatesTable(this);
  late final $LocalProfileAccountsTable localProfileAccounts =
      $LocalProfileAccountsTable(this);
  late final $LocalProfileClearMarksTable localProfileClearMarks =
      $LocalProfileClearMarksTable(this);
  late final $LocalCloudRecoveryPointsTable localCloudRecoveryPoints =
      $LocalCloudRecoveryPointsTable(this);
  late final Index localNationalFocusCardEditsUserCardTime = Index(
    'local_national_focus_card_edits_user_card_time',
    'CREATE INDEX local_national_focus_card_edits_user_card_time ON local_national_focus_card_edits (user_id, card_id, edited_at)',
  );
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    localGoals,
    localTasks,
    localNationalFocusCards,
    localNationalFocusGroups,
    localNationalFocusStrengtheningLevels,
    localNationalFocusMaintenance,
    localNationalFocusFailures,
    localNationalFocusCardEdits,
    taskSyncEntries,
    focusSessions,
    focusNodes,
    focusChainRecords,
    focusPreferences,
    chainSignals,
    focusPrecedentRules,
    focusAppointments,
    appointmentChainRecords,
    focusSourceDevices,
    focusSyncSources,
    localCalendarSources,
    localCalendarBlocks,
    localSchedules,
    localScheduleRecurrences,
    localScheduleMigrations,
    localQuickNotes,
    localNationalFocusLightingLogs,
    localUserLifecycleStates,
    localProfileAccounts,
    localProfileClearMarks,
    localCloudRecoveryPoints,
    localNationalFocusCardEditsUserCardTime,
  ];
}

typedef $$LocalGoalsTableCreateCompanionBuilder = LocalGoalsCompanion Function({
  required String userId,
  required String id,
  required String title,
  Value<String> description,
  required String classification,
  required DateTime createdAt,
  required DateTime updatedAt,
  Value<DateTime?> deletedAt,
  Value<bool> isPinned,
  Value<int?> sortOrder,
  Value<int> rowid,
});
typedef $$LocalGoalsTableUpdateCompanionBuilder = LocalGoalsCompanion Function({
  Value<String> userId,
  Value<String> id,
  Value<String> title,
  Value<String> description,
  Value<String> classification,
  Value<DateTime> createdAt,
  Value<DateTime> updatedAt,
  Value<DateTime?> deletedAt,
  Value<bool> isPinned,
  Value<int?> sortOrder,
  Value<int> rowid,
});

class $$LocalGoalsTableFilterComposer
    extends Composer<_$PactaDatabase, $LocalGoalsTable> {
  $$LocalGoalsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get userId => $composableBuilder(
    column: $table.userId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get description => $composableBuilder(
    column: $table.description,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get classification => $composableBuilder(
    column: $table.classification,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isPinned => $composableBuilder(
    column: $table.isPinned,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get sortOrder => $composableBuilder(
    column: $table.sortOrder,
    builder: (column) => ColumnFilters(column),
  );
}

class $$LocalGoalsTableOrderingComposer
    extends Composer<_$PactaDatabase, $LocalGoalsTable> {
  $$LocalGoalsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get userId => $composableBuilder(
    column: $table.userId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get description => $composableBuilder(
    column: $table.description,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get classification => $composableBuilder(
    column: $table.classification,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isPinned => $composableBuilder(
    column: $table.isPinned,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get sortOrder => $composableBuilder(
    column: $table.sortOrder,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$LocalGoalsTableAnnotationComposer
    extends Composer<_$PactaDatabase, $LocalGoalsTable> {
  $$LocalGoalsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get userId =>
      $composableBuilder(column: $table.userId, builder: (column) => column);

  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<String> get description => $composableBuilder(
    column: $table.description,
    builder: (column) => column,
  );

  GeneratedColumn<String> get classification => $composableBuilder(
    column: $table.classification,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumn<DateTime> get deletedAt =>
      $composableBuilder(column: $table.deletedAt, builder: (column) => column);

  GeneratedColumn<bool> get isPinned =>
      $composableBuilder(column: $table.isPinned, builder: (column) => column);

  GeneratedColumn<int> get sortOrder =>
      $composableBuilder(column: $table.sortOrder, builder: (column) => column);
}

class $$LocalGoalsTableTableManager
    extends
        RootTableManager<
          _$PactaDatabase,
          $LocalGoalsTable,
          LocalGoal,
          $$LocalGoalsTableFilterComposer,
          $$LocalGoalsTableOrderingComposer,
          $$LocalGoalsTableAnnotationComposer,
          $$LocalGoalsTableCreateCompanionBuilder,
          $$LocalGoalsTableUpdateCompanionBuilder,
          (
            LocalGoal,
            BaseReferences<_$PactaDatabase, $LocalGoalsTable, LocalGoal>,
          ),
          LocalGoal,
          PrefetchHooks Function()
        > {
  $$LocalGoalsTableTableManager(_$PactaDatabase db, $LocalGoalsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$LocalGoalsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$LocalGoalsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$LocalGoalsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> userId = const Value.absent(),
                Value<String> id = const Value.absent(),
                Value<String> title = const Value.absent(),
                Value<String> description = const Value.absent(),
                Value<String> classification = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<DateTime?> deletedAt = const Value.absent(),
                Value<bool> isPinned = const Value.absent(),
                Value<int?> sortOrder = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LocalGoalsCompanion(
                userId: userId,
                id: id,
                title: title,
                description: description,
                classification: classification,
                createdAt: createdAt,
                updatedAt: updatedAt,
                deletedAt: deletedAt,
                isPinned: isPinned,
                sortOrder: sortOrder,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String userId,
                required String id,
                required String title,
                Value<String> description = const Value.absent(),
                required String classification,
                required DateTime createdAt,
                required DateTime updatedAt,
                Value<DateTime?> deletedAt = const Value.absent(),
                Value<bool> isPinned = const Value.absent(),
                Value<int?> sortOrder = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LocalGoalsCompanion.insert(
                userId: userId,
                id: id,
                title: title,
                description: description,
                classification: classification,
                createdAt: createdAt,
                updatedAt: updatedAt,
                deletedAt: deletedAt,
                isPinned: isPinned,
                sortOrder: sortOrder,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$LocalGoalsTable, LocalGoal>(table),
                  BaseReferences<_$PactaDatabase, $LocalGoalsTable, LocalGoal>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$LocalGoalsTableProcessedTableManager =
    ProcessedTableManager<
      _$PactaDatabase,
      $LocalGoalsTable,
      LocalGoal,
      $$LocalGoalsTableFilterComposer,
      $$LocalGoalsTableOrderingComposer,
      $$LocalGoalsTableAnnotationComposer,
      $$LocalGoalsTableCreateCompanionBuilder,
      $$LocalGoalsTableUpdateCompanionBuilder,
      (LocalGoal, BaseReferences<_$PactaDatabase, $LocalGoalsTable, LocalGoal>),
      LocalGoal,
      PrefetchHooks Function()
    >;
typedef $$LocalTasksTableCreateCompanionBuilder = LocalTasksCompanion Function({
  required String userId,
  required String id,
  required String goalId,
  required String title,
  Value<String> description,
  required String classification,
  Value<int?> estimatedMinutes,
  Value<DateTime?> deadline,
  Value<bool> isComplete,
  Value<int> focusProgressSeconds,
  required DateTime createdAt,
  required DateTime updatedAt,
  Value<DateTime?> deletedAt,
  Value<int> rowid,
});
typedef $$LocalTasksTableUpdateCompanionBuilder = LocalTasksCompanion Function({
  Value<String> userId,
  Value<String> id,
  Value<String> goalId,
  Value<String> title,
  Value<String> description,
  Value<String> classification,
  Value<int?> estimatedMinutes,
  Value<DateTime?> deadline,
  Value<bool> isComplete,
  Value<int> focusProgressSeconds,
  Value<DateTime> createdAt,
  Value<DateTime> updatedAt,
  Value<DateTime?> deletedAt,
  Value<int> rowid,
});

class $$LocalTasksTableFilterComposer
    extends Composer<_$PactaDatabase, $LocalTasksTable> {
  $$LocalTasksTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get userId => $composableBuilder(
    column: $table.userId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get goalId => $composableBuilder(
    column: $table.goalId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get description => $composableBuilder(
    column: $table.description,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get classification => $composableBuilder(
    column: $table.classification,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get estimatedMinutes => $composableBuilder(
    column: $table.estimatedMinutes,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get deadline => $composableBuilder(
    column: $table.deadline,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isComplete => $composableBuilder(
    column: $table.isComplete,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get focusProgressSeconds => $composableBuilder(
    column: $table.focusProgressSeconds,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$LocalTasksTableOrderingComposer
    extends Composer<_$PactaDatabase, $LocalTasksTable> {
  $$LocalTasksTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get userId => $composableBuilder(
    column: $table.userId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get goalId => $composableBuilder(
    column: $table.goalId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get description => $composableBuilder(
    column: $table.description,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get classification => $composableBuilder(
    column: $table.classification,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get estimatedMinutes => $composableBuilder(
    column: $table.estimatedMinutes,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get deadline => $composableBuilder(
    column: $table.deadline,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isComplete => $composableBuilder(
    column: $table.isComplete,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get focusProgressSeconds => $composableBuilder(
    column: $table.focusProgressSeconds,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$LocalTasksTableAnnotationComposer
    extends Composer<_$PactaDatabase, $LocalTasksTable> {
  $$LocalTasksTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get userId =>
      $composableBuilder(column: $table.userId, builder: (column) => column);

  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get goalId =>
      $composableBuilder(column: $table.goalId, builder: (column) => column);

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<String> get description => $composableBuilder(
    column: $table.description,
    builder: (column) => column,
  );

  GeneratedColumn<String> get classification => $composableBuilder(
    column: $table.classification,
    builder: (column) => column,
  );

  GeneratedColumn<int> get estimatedMinutes => $composableBuilder(
    column: $table.estimatedMinutes,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get deadline =>
      $composableBuilder(column: $table.deadline, builder: (column) => column);

  GeneratedColumn<bool> get isComplete => $composableBuilder(
    column: $table.isComplete,
    builder: (column) => column,
  );

  GeneratedColumn<int> get focusProgressSeconds => $composableBuilder(
    column: $table.focusProgressSeconds,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumn<DateTime> get deletedAt =>
      $composableBuilder(column: $table.deletedAt, builder: (column) => column);
}

class $$LocalTasksTableTableManager
    extends
        RootTableManager<
          _$PactaDatabase,
          $LocalTasksTable,
          LocalTask,
          $$LocalTasksTableFilterComposer,
          $$LocalTasksTableOrderingComposer,
          $$LocalTasksTableAnnotationComposer,
          $$LocalTasksTableCreateCompanionBuilder,
          $$LocalTasksTableUpdateCompanionBuilder,
          (
            LocalTask,
            BaseReferences<_$PactaDatabase, $LocalTasksTable, LocalTask>,
          ),
          LocalTask,
          PrefetchHooks Function()
        > {
  $$LocalTasksTableTableManager(_$PactaDatabase db, $LocalTasksTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$LocalTasksTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$LocalTasksTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$LocalTasksTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> userId = const Value.absent(),
                Value<String> id = const Value.absent(),
                Value<String> goalId = const Value.absent(),
                Value<String> title = const Value.absent(),
                Value<String> description = const Value.absent(),
                Value<String> classification = const Value.absent(),
                Value<int?> estimatedMinutes = const Value.absent(),
                Value<DateTime?> deadline = const Value.absent(),
                Value<bool> isComplete = const Value.absent(),
                Value<int> focusProgressSeconds = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<DateTime?> deletedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LocalTasksCompanion(
                userId: userId,
                id: id,
                goalId: goalId,
                title: title,
                description: description,
                classification: classification,
                estimatedMinutes: estimatedMinutes,
                deadline: deadline,
                isComplete: isComplete,
                focusProgressSeconds: focusProgressSeconds,
                createdAt: createdAt,
                updatedAt: updatedAt,
                deletedAt: deletedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String userId,
                required String id,
                required String goalId,
                required String title,
                Value<String> description = const Value.absent(),
                required String classification,
                Value<int?> estimatedMinutes = const Value.absent(),
                Value<DateTime?> deadline = const Value.absent(),
                Value<bool> isComplete = const Value.absent(),
                Value<int> focusProgressSeconds = const Value.absent(),
                required DateTime createdAt,
                required DateTime updatedAt,
                Value<DateTime?> deletedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LocalTasksCompanion.insert(
                userId: userId,
                id: id,
                goalId: goalId,
                title: title,
                description: description,
                classification: classification,
                estimatedMinutes: estimatedMinutes,
                deadline: deadline,
                isComplete: isComplete,
                focusProgressSeconds: focusProgressSeconds,
                createdAt: createdAt,
                updatedAt: updatedAt,
                deletedAt: deletedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$LocalTasksTable, LocalTask>(table),
                  BaseReferences<_$PactaDatabase, $LocalTasksTable, LocalTask>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$LocalTasksTableProcessedTableManager =
    ProcessedTableManager<
      _$PactaDatabase,
      $LocalTasksTable,
      LocalTask,
      $$LocalTasksTableFilterComposer,
      $$LocalTasksTableOrderingComposer,
      $$LocalTasksTableAnnotationComposer,
      $$LocalTasksTableCreateCompanionBuilder,
      $$LocalTasksTableUpdateCompanionBuilder,
      (LocalTask, BaseReferences<_$PactaDatabase, $LocalTasksTable, LocalTask>),
      LocalTask,
      PrefetchHooks Function()
    >;
typedef $$LocalNationalFocusCardsTableCreateCompanionBuilder =
    LocalNationalFocusCardsCompanion Function({
      required String userId,
      required String id,
      required String name,
      required String triggerCondition,
      required String action,
      Value<String?> scope,
      Value<String?> exceptionNotes,
      Value<bool> isInTree,
      Value<String?> parentId,
      Value<String> state,
      Value<int> successfulDays,
      Value<int> currentConsecutiveDays,
      Value<int> bestConsecutiveDays,
      Value<bool> maintenanceCycleStarted,
      Value<String?> failureReason,
      Value<String?> cascadeSourceCardId,
      Value<String?> cascadePriorState,
      Value<String?> groupId,
      Value<String?> parentGroupId,
      Value<String?> cascadeSourceGroupId,
      Value<String> reviewDisposition,
      Value<int?> activeStrengtheningLevel,
      Value<String?> iconKey,
      required DateTime createdAt,
      required DateTime updatedAt,
      Value<DateTime?> deletedAt,
      Value<int> rowid,
    });
typedef $$LocalNationalFocusCardsTableUpdateCompanionBuilder =
    LocalNationalFocusCardsCompanion Function({
      Value<String> userId,
      Value<String> id,
      Value<String> name,
      Value<String> triggerCondition,
      Value<String> action,
      Value<String?> scope,
      Value<String?> exceptionNotes,
      Value<bool> isInTree,
      Value<String?> parentId,
      Value<String> state,
      Value<int> successfulDays,
      Value<int> currentConsecutiveDays,
      Value<int> bestConsecutiveDays,
      Value<bool> maintenanceCycleStarted,
      Value<String?> failureReason,
      Value<String?> cascadeSourceCardId,
      Value<String?> cascadePriorState,
      Value<String?> groupId,
      Value<String?> parentGroupId,
      Value<String?> cascadeSourceGroupId,
      Value<String> reviewDisposition,
      Value<int?> activeStrengtheningLevel,
      Value<String?> iconKey,
      Value<DateTime> createdAt,
      Value<DateTime> updatedAt,
      Value<DateTime?> deletedAt,
      Value<int> rowid,
    });

class $$LocalNationalFocusCardsTableFilterComposer
    extends Composer<_$PactaDatabase, $LocalNationalFocusCardsTable> {
  $$LocalNationalFocusCardsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get userId => $composableBuilder(
    column: $table.userId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get triggerCondition => $composableBuilder(
    column: $table.triggerCondition,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get action => $composableBuilder(
    column: $table.action,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get scope => $composableBuilder(
    column: $table.scope,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get exceptionNotes => $composableBuilder(
    column: $table.exceptionNotes,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isInTree => $composableBuilder(
    column: $table.isInTree,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get parentId => $composableBuilder(
    column: $table.parentId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get state => $composableBuilder(
    column: $table.state,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get successfulDays => $composableBuilder(
    column: $table.successfulDays,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get currentConsecutiveDays => $composableBuilder(
    column: $table.currentConsecutiveDays,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get bestConsecutiveDays => $composableBuilder(
    column: $table.bestConsecutiveDays,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get maintenanceCycleStarted => $composableBuilder(
    column: $table.maintenanceCycleStarted,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get failureReason => $composableBuilder(
    column: $table.failureReason,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get cascadeSourceCardId => $composableBuilder(
    column: $table.cascadeSourceCardId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get cascadePriorState => $composableBuilder(
    column: $table.cascadePriorState,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get groupId => $composableBuilder(
    column: $table.groupId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get parentGroupId => $composableBuilder(
    column: $table.parentGroupId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get cascadeSourceGroupId => $composableBuilder(
    column: $table.cascadeSourceGroupId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get reviewDisposition => $composableBuilder(
    column: $table.reviewDisposition,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get activeStrengtheningLevel => $composableBuilder(
    column: $table.activeStrengtheningLevel,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get iconKey => $composableBuilder(
    column: $table.iconKey,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$LocalNationalFocusCardsTableOrderingComposer
    extends Composer<_$PactaDatabase, $LocalNationalFocusCardsTable> {
  $$LocalNationalFocusCardsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get userId => $composableBuilder(
    column: $table.userId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get triggerCondition => $composableBuilder(
    column: $table.triggerCondition,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get action => $composableBuilder(
    column: $table.action,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get scope => $composableBuilder(
    column: $table.scope,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get exceptionNotes => $composableBuilder(
    column: $table.exceptionNotes,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isInTree => $composableBuilder(
    column: $table.isInTree,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get parentId => $composableBuilder(
    column: $table.parentId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get state => $composableBuilder(
    column: $table.state,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get successfulDays => $composableBuilder(
    column: $table.successfulDays,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get currentConsecutiveDays => $composableBuilder(
    column: $table.currentConsecutiveDays,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get bestConsecutiveDays => $composableBuilder(
    column: $table.bestConsecutiveDays,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get maintenanceCycleStarted => $composableBuilder(
    column: $table.maintenanceCycleStarted,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get failureReason => $composableBuilder(
    column: $table.failureReason,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get cascadeSourceCardId => $composableBuilder(
    column: $table.cascadeSourceCardId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get cascadePriorState => $composableBuilder(
    column: $table.cascadePriorState,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get groupId => $composableBuilder(
    column: $table.groupId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get parentGroupId => $composableBuilder(
    column: $table.parentGroupId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get cascadeSourceGroupId => $composableBuilder(
    column: $table.cascadeSourceGroupId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get reviewDisposition => $composableBuilder(
    column: $table.reviewDisposition,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get activeStrengtheningLevel => $composableBuilder(
    column: $table.activeStrengtheningLevel,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get iconKey => $composableBuilder(
    column: $table.iconKey,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$LocalNationalFocusCardsTableAnnotationComposer
    extends Composer<_$PactaDatabase, $LocalNationalFocusCardsTable> {
  $$LocalNationalFocusCardsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get userId =>
      $composableBuilder(column: $table.userId, builder: (column) => column);

  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get triggerCondition => $composableBuilder(
    column: $table.triggerCondition,
    builder: (column) => column,
  );

  GeneratedColumn<String> get action =>
      $composableBuilder(column: $table.action, builder: (column) => column);

  GeneratedColumn<String> get scope =>
      $composableBuilder(column: $table.scope, builder: (column) => column);

  GeneratedColumn<String> get exceptionNotes => $composableBuilder(
    column: $table.exceptionNotes,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get isInTree =>
      $composableBuilder(column: $table.isInTree, builder: (column) => column);

  GeneratedColumn<String> get parentId =>
      $composableBuilder(column: $table.parentId, builder: (column) => column);

  GeneratedColumn<String> get state =>
      $composableBuilder(column: $table.state, builder: (column) => column);

  GeneratedColumn<int> get successfulDays => $composableBuilder(
    column: $table.successfulDays,
    builder: (column) => column,
  );

  GeneratedColumn<int> get currentConsecutiveDays => $composableBuilder(
    column: $table.currentConsecutiveDays,
    builder: (column) => column,
  );

  GeneratedColumn<int> get bestConsecutiveDays => $composableBuilder(
    column: $table.bestConsecutiveDays,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get maintenanceCycleStarted => $composableBuilder(
    column: $table.maintenanceCycleStarted,
    builder: (column) => column,
  );

  GeneratedColumn<String> get failureReason => $composableBuilder(
    column: $table.failureReason,
    builder: (column) => column,
  );

  GeneratedColumn<String> get cascadeSourceCardId => $composableBuilder(
    column: $table.cascadeSourceCardId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get cascadePriorState => $composableBuilder(
    column: $table.cascadePriorState,
    builder: (column) => column,
  );

  GeneratedColumn<String> get groupId =>
      $composableBuilder(column: $table.groupId, builder: (column) => column);

  GeneratedColumn<String> get parentGroupId => $composableBuilder(
    column: $table.parentGroupId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get cascadeSourceGroupId => $composableBuilder(
    column: $table.cascadeSourceGroupId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get reviewDisposition => $composableBuilder(
    column: $table.reviewDisposition,
    builder: (column) => column,
  );

  GeneratedColumn<int> get activeStrengtheningLevel => $composableBuilder(
    column: $table.activeStrengtheningLevel,
    builder: (column) => column,
  );

  GeneratedColumn<String> get iconKey =>
      $composableBuilder(column: $table.iconKey, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumn<DateTime> get deletedAt =>
      $composableBuilder(column: $table.deletedAt, builder: (column) => column);
}

class $$LocalNationalFocusCardsTableTableManager
    extends
        RootTableManager<
          _$PactaDatabase,
          $LocalNationalFocusCardsTable,
          LocalNationalFocusCard,
          $$LocalNationalFocusCardsTableFilterComposer,
          $$LocalNationalFocusCardsTableOrderingComposer,
          $$LocalNationalFocusCardsTableAnnotationComposer,
          $$LocalNationalFocusCardsTableCreateCompanionBuilder,
          $$LocalNationalFocusCardsTableUpdateCompanionBuilder,
          (
            LocalNationalFocusCard,
            BaseReferences<
              _$PactaDatabase,
              $LocalNationalFocusCardsTable,
              LocalNationalFocusCard
            >,
          ),
          LocalNationalFocusCard,
          PrefetchHooks Function()
        > {
  $$LocalNationalFocusCardsTableTableManager(
    _$PactaDatabase db,
    $LocalNationalFocusCardsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$LocalNationalFocusCardsTableFilterComposer(
                $db: db,
                $table: table,
              ),
          createOrderingComposer: () =>
              $$LocalNationalFocusCardsTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$LocalNationalFocusCardsTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> userId = const Value.absent(),
                Value<String> id = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String> triggerCondition = const Value.absent(),
                Value<String> action = const Value.absent(),
                Value<String?> scope = const Value.absent(),
                Value<String?> exceptionNotes = const Value.absent(),
                Value<bool> isInTree = const Value.absent(),
                Value<String?> parentId = const Value.absent(),
                Value<String> state = const Value.absent(),
                Value<int> successfulDays = const Value.absent(),
                Value<int> currentConsecutiveDays = const Value.absent(),
                Value<int> bestConsecutiveDays = const Value.absent(),
                Value<bool> maintenanceCycleStarted = const Value.absent(),
                Value<String?> failureReason = const Value.absent(),
                Value<String?> cascadeSourceCardId = const Value.absent(),
                Value<String?> cascadePriorState = const Value.absent(),
                Value<String?> groupId = const Value.absent(),
                Value<String?> parentGroupId = const Value.absent(),
                Value<String?> cascadeSourceGroupId = const Value.absent(),
                Value<String> reviewDisposition = const Value.absent(),
                Value<int?> activeStrengtheningLevel = const Value.absent(),
                Value<String?> iconKey = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<DateTime?> deletedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LocalNationalFocusCardsCompanion(
                userId: userId,
                id: id,
                name: name,
                triggerCondition: triggerCondition,
                action: action,
                scope: scope,
                exceptionNotes: exceptionNotes,
                isInTree: isInTree,
                parentId: parentId,
                state: state,
                successfulDays: successfulDays,
                currentConsecutiveDays: currentConsecutiveDays,
                bestConsecutiveDays: bestConsecutiveDays,
                maintenanceCycleStarted: maintenanceCycleStarted,
                failureReason: failureReason,
                cascadeSourceCardId: cascadeSourceCardId,
                cascadePriorState: cascadePriorState,
                groupId: groupId,
                parentGroupId: parentGroupId,
                cascadeSourceGroupId: cascadeSourceGroupId,
                reviewDisposition: reviewDisposition,
                activeStrengtheningLevel: activeStrengtheningLevel,
                iconKey: iconKey,
                createdAt: createdAt,
                updatedAt: updatedAt,
                deletedAt: deletedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String userId,
                required String id,
                required String name,
                required String triggerCondition,
                required String action,
                Value<String?> scope = const Value.absent(),
                Value<String?> exceptionNotes = const Value.absent(),
                Value<bool> isInTree = const Value.absent(),
                Value<String?> parentId = const Value.absent(),
                Value<String> state = const Value.absent(),
                Value<int> successfulDays = const Value.absent(),
                Value<int> currentConsecutiveDays = const Value.absent(),
                Value<int> bestConsecutiveDays = const Value.absent(),
                Value<bool> maintenanceCycleStarted = const Value.absent(),
                Value<String?> failureReason = const Value.absent(),
                Value<String?> cascadeSourceCardId = const Value.absent(),
                Value<String?> cascadePriorState = const Value.absent(),
                Value<String?> groupId = const Value.absent(),
                Value<String?> parentGroupId = const Value.absent(),
                Value<String?> cascadeSourceGroupId = const Value.absent(),
                Value<String> reviewDisposition = const Value.absent(),
                Value<int?> activeStrengtheningLevel = const Value.absent(),
                Value<String?> iconKey = const Value.absent(),
                required DateTime createdAt,
                required DateTime updatedAt,
                Value<DateTime?> deletedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LocalNationalFocusCardsCompanion.insert(
                userId: userId,
                id: id,
                name: name,
                triggerCondition: triggerCondition,
                action: action,
                scope: scope,
                exceptionNotes: exceptionNotes,
                isInTree: isInTree,
                parentId: parentId,
                state: state,
                successfulDays: successfulDays,
                currentConsecutiveDays: currentConsecutiveDays,
                bestConsecutiveDays: bestConsecutiveDays,
                maintenanceCycleStarted: maintenanceCycleStarted,
                failureReason: failureReason,
                cascadeSourceCardId: cascadeSourceCardId,
                cascadePriorState: cascadePriorState,
                groupId: groupId,
                parentGroupId: parentGroupId,
                cascadeSourceGroupId: cascadeSourceGroupId,
                reviewDisposition: reviewDisposition,
                activeStrengtheningLevel: activeStrengtheningLevel,
                iconKey: iconKey,
                createdAt: createdAt,
                updatedAt: updatedAt,
                deletedAt: deletedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<
                    $LocalNationalFocusCardsTable,
                    LocalNationalFocusCard
                  >(table),
                  BaseReferences<
                    _$PactaDatabase,
                    $LocalNationalFocusCardsTable,
                    LocalNationalFocusCard
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$LocalNationalFocusCardsTableProcessedTableManager =
    ProcessedTableManager<
      _$PactaDatabase,
      $LocalNationalFocusCardsTable,
      LocalNationalFocusCard,
      $$LocalNationalFocusCardsTableFilterComposer,
      $$LocalNationalFocusCardsTableOrderingComposer,
      $$LocalNationalFocusCardsTableAnnotationComposer,
      $$LocalNationalFocusCardsTableCreateCompanionBuilder,
      $$LocalNationalFocusCardsTableUpdateCompanionBuilder,
      (
        LocalNationalFocusCard,
        BaseReferences<
          _$PactaDatabase,
          $LocalNationalFocusCardsTable,
          LocalNationalFocusCard
        >,
      ),
      LocalNationalFocusCard,
      PrefetchHooks Function()
    >;
typedef $$LocalNationalFocusGroupsTableCreateCompanionBuilder =
    LocalNationalFocusGroupsCompanion Function({
      required String userId,
      required String id,
      required String name,
      Value<String?> iconKey,
      Value<String?> parentCardId,
      Value<String?> parentGroupId,
      Value<int> allowedFailures,
      required DateTime createdAt,
      required DateTime updatedAt,
      Value<int> rowid,
    });
typedef $$LocalNationalFocusGroupsTableUpdateCompanionBuilder =
    LocalNationalFocusGroupsCompanion Function({
      Value<String> userId,
      Value<String> id,
      Value<String> name,
      Value<String?> iconKey,
      Value<String?> parentCardId,
      Value<String?> parentGroupId,
      Value<int> allowedFailures,
      Value<DateTime> createdAt,
      Value<DateTime> updatedAt,
      Value<int> rowid,
    });

class $$LocalNationalFocusGroupsTableFilterComposer
    extends Composer<_$PactaDatabase, $LocalNationalFocusGroupsTable> {
  $$LocalNationalFocusGroupsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get userId => $composableBuilder(
    column: $table.userId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get iconKey => $composableBuilder(
    column: $table.iconKey,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get parentCardId => $composableBuilder(
    column: $table.parentCardId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get parentGroupId => $composableBuilder(
    column: $table.parentGroupId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get allowedFailures => $composableBuilder(
    column: $table.allowedFailures,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$LocalNationalFocusGroupsTableOrderingComposer
    extends Composer<_$PactaDatabase, $LocalNationalFocusGroupsTable> {
  $$LocalNationalFocusGroupsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get userId => $composableBuilder(
    column: $table.userId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get iconKey => $composableBuilder(
    column: $table.iconKey,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get parentCardId => $composableBuilder(
    column: $table.parentCardId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get parentGroupId => $composableBuilder(
    column: $table.parentGroupId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get allowedFailures => $composableBuilder(
    column: $table.allowedFailures,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$LocalNationalFocusGroupsTableAnnotationComposer
    extends Composer<_$PactaDatabase, $LocalNationalFocusGroupsTable> {
  $$LocalNationalFocusGroupsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get userId =>
      $composableBuilder(column: $table.userId, builder: (column) => column);

  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get iconKey =>
      $composableBuilder(column: $table.iconKey, builder: (column) => column);

  GeneratedColumn<String> get parentCardId => $composableBuilder(
    column: $table.parentCardId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get parentGroupId => $composableBuilder(
    column: $table.parentGroupId,
    builder: (column) => column,
  );

  GeneratedColumn<int> get allowedFailures => $composableBuilder(
    column: $table.allowedFailures,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$LocalNationalFocusGroupsTableTableManager
    extends
        RootTableManager<
          _$PactaDatabase,
          $LocalNationalFocusGroupsTable,
          LocalNationalFocusGroup,
          $$LocalNationalFocusGroupsTableFilterComposer,
          $$LocalNationalFocusGroupsTableOrderingComposer,
          $$LocalNationalFocusGroupsTableAnnotationComposer,
          $$LocalNationalFocusGroupsTableCreateCompanionBuilder,
          $$LocalNationalFocusGroupsTableUpdateCompanionBuilder,
          (
            LocalNationalFocusGroup,
            BaseReferences<
              _$PactaDatabase,
              $LocalNationalFocusGroupsTable,
              LocalNationalFocusGroup
            >,
          ),
          LocalNationalFocusGroup,
          PrefetchHooks Function()
        > {
  $$LocalNationalFocusGroupsTableTableManager(
    _$PactaDatabase db,
    $LocalNationalFocusGroupsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$LocalNationalFocusGroupsTableFilterComposer(
                $db: db,
                $table: table,
              ),
          createOrderingComposer: () =>
              $$LocalNationalFocusGroupsTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$LocalNationalFocusGroupsTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> userId = const Value.absent(),
                Value<String> id = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String?> iconKey = const Value.absent(),
                Value<String?> parentCardId = const Value.absent(),
                Value<String?> parentGroupId = const Value.absent(),
                Value<int> allowedFailures = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LocalNationalFocusGroupsCompanion(
                userId: userId,
                id: id,
                name: name,
                iconKey: iconKey,
                parentCardId: parentCardId,
                parentGroupId: parentGroupId,
                allowedFailures: allowedFailures,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String userId,
                required String id,
                required String name,
                Value<String?> iconKey = const Value.absent(),
                Value<String?> parentCardId = const Value.absent(),
                Value<String?> parentGroupId = const Value.absent(),
                Value<int> allowedFailures = const Value.absent(),
                required DateTime createdAt,
                required DateTime updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => LocalNationalFocusGroupsCompanion.insert(
                userId: userId,
                id: id,
                name: name,
                iconKey: iconKey,
                parentCardId: parentCardId,
                parentGroupId: parentGroupId,
                allowedFailures: allowedFailures,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<
                    $LocalNationalFocusGroupsTable,
                    LocalNationalFocusGroup
                  >(table),
                  BaseReferences<
                    _$PactaDatabase,
                    $LocalNationalFocusGroupsTable,
                    LocalNationalFocusGroup
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$LocalNationalFocusGroupsTableProcessedTableManager =
    ProcessedTableManager<
      _$PactaDatabase,
      $LocalNationalFocusGroupsTable,
      LocalNationalFocusGroup,
      $$LocalNationalFocusGroupsTableFilterComposer,
      $$LocalNationalFocusGroupsTableOrderingComposer,
      $$LocalNationalFocusGroupsTableAnnotationComposer,
      $$LocalNationalFocusGroupsTableCreateCompanionBuilder,
      $$LocalNationalFocusGroupsTableUpdateCompanionBuilder,
      (
        LocalNationalFocusGroup,
        BaseReferences<
          _$PactaDatabase,
          $LocalNationalFocusGroupsTable,
          LocalNationalFocusGroup
        >,
      ),
      LocalNationalFocusGroup,
      PrefetchHooks Function()
    >;
typedef $$LocalNationalFocusStrengtheningLevelsTableCreateCompanionBuilder =
    LocalNationalFocusStrengtheningLevelsCompanion Function({
      required String userId,
      required String cardId,
      required int levelNumber,
      Value<String?> triggerConditionOverride,
      Value<String?> actionOverride,
      required DateTime createdAt,
      required DateTime updatedAt,
      Value<int> rowid,
    });
typedef $$LocalNationalFocusStrengtheningLevelsTableUpdateCompanionBuilder =
    LocalNationalFocusStrengtheningLevelsCompanion Function({
      Value<String> userId,
      Value<String> cardId,
      Value<int> levelNumber,
      Value<String?> triggerConditionOverride,
      Value<String?> actionOverride,
      Value<DateTime> createdAt,
      Value<DateTime> updatedAt,
      Value<int> rowid,
    });

class $$LocalNationalFocusStrengtheningLevelsTableFilterComposer
    extends
        Composer<_$PactaDatabase, $LocalNationalFocusStrengtheningLevelsTable> {
  $$LocalNationalFocusStrengtheningLevelsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get userId => $composableBuilder(
    column: $table.userId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get cardId => $composableBuilder(
    column: $table.cardId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get levelNumber => $composableBuilder(
    column: $table.levelNumber,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get triggerConditionOverride => $composableBuilder(
    column: $table.triggerConditionOverride,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get actionOverride => $composableBuilder(
    column: $table.actionOverride,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$LocalNationalFocusStrengtheningLevelsTableOrderingComposer
    extends
        Composer<_$PactaDatabase, $LocalNationalFocusStrengtheningLevelsTable> {
  $$LocalNationalFocusStrengtheningLevelsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get userId => $composableBuilder(
    column: $table.userId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get cardId => $composableBuilder(
    column: $table.cardId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get levelNumber => $composableBuilder(
    column: $table.levelNumber,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get triggerConditionOverride => $composableBuilder(
    column: $table.triggerConditionOverride,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get actionOverride => $composableBuilder(
    column: $table.actionOverride,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$LocalNationalFocusStrengtheningLevelsTableAnnotationComposer
    extends
        Composer<_$PactaDatabase, $LocalNationalFocusStrengtheningLevelsTable> {
  $$LocalNationalFocusStrengtheningLevelsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get userId =>
      $composableBuilder(column: $table.userId, builder: (column) => column);

  GeneratedColumn<String> get cardId =>
      $composableBuilder(column: $table.cardId, builder: (column) => column);

  GeneratedColumn<int> get levelNumber => $composableBuilder(
    column: $table.levelNumber,
    builder: (column) => column,
  );

  GeneratedColumn<String> get triggerConditionOverride => $composableBuilder(
    column: $table.triggerConditionOverride,
    builder: (column) => column,
  );

  GeneratedColumn<String> get actionOverride => $composableBuilder(
    column: $table.actionOverride,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$LocalNationalFocusStrengtheningLevelsTableTableManager
    extends
        RootTableManager<
          _$PactaDatabase,
          $LocalNationalFocusStrengtheningLevelsTable,
          LocalNationalFocusStrengtheningLevel,
          $$LocalNationalFocusStrengtheningLevelsTableFilterComposer,
          $$LocalNationalFocusStrengtheningLevelsTableOrderingComposer,
          $$LocalNationalFocusStrengtheningLevelsTableAnnotationComposer,
          $$LocalNationalFocusStrengtheningLevelsTableCreateCompanionBuilder,
          $$LocalNationalFocusStrengtheningLevelsTableUpdateCompanionBuilder,
          (
            LocalNationalFocusStrengtheningLevel,
            BaseReferences<
              _$PactaDatabase,
              $LocalNationalFocusStrengtheningLevelsTable,
              LocalNationalFocusStrengtheningLevel
            >,
          ),
          LocalNationalFocusStrengtheningLevel,
          PrefetchHooks Function()
        > {
  $$LocalNationalFocusStrengtheningLevelsTableTableManager(
    _$PactaDatabase db,
    $LocalNationalFocusStrengtheningLevelsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$LocalNationalFocusStrengtheningLevelsTableFilterComposer(
                $db: db,
                $table: table,
              ),
          createOrderingComposer: () =>
              $$LocalNationalFocusStrengtheningLevelsTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$LocalNationalFocusStrengtheningLevelsTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> userId = const Value.absent(),
                Value<String> cardId = const Value.absent(),
                Value<int> levelNumber = const Value.absent(),
                Value<String?> triggerConditionOverride = const Value.absent(),
                Value<String?> actionOverride = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LocalNationalFocusStrengtheningLevelsCompanion(
                userId: userId,
                cardId: cardId,
                levelNumber: levelNumber,
                triggerConditionOverride: triggerConditionOverride,
                actionOverride: actionOverride,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String userId,
                required String cardId,
                required int levelNumber,
                Value<String?> triggerConditionOverride = const Value.absent(),
                Value<String?> actionOverride = const Value.absent(),
                required DateTime createdAt,
                required DateTime updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => LocalNationalFocusStrengtheningLevelsCompanion.insert(
                userId: userId,
                cardId: cardId,
                levelNumber: levelNumber,
                triggerConditionOverride: triggerConditionOverride,
                actionOverride: actionOverride,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<
                    $LocalNationalFocusStrengtheningLevelsTable,
                    LocalNationalFocusStrengtheningLevel
                  >(table),
                  BaseReferences<
                    _$PactaDatabase,
                    $LocalNationalFocusStrengtheningLevelsTable,
                    LocalNationalFocusStrengtheningLevel
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$LocalNationalFocusStrengtheningLevelsTableProcessedTableManager =
    ProcessedTableManager<
      _$PactaDatabase,
      $LocalNationalFocusStrengtheningLevelsTable,
      LocalNationalFocusStrengtheningLevel,
      $$LocalNationalFocusStrengtheningLevelsTableFilterComposer,
      $$LocalNationalFocusStrengtheningLevelsTableOrderingComposer,
      $$LocalNationalFocusStrengtheningLevelsTableAnnotationComposer,
      $$LocalNationalFocusStrengtheningLevelsTableCreateCompanionBuilder,
      $$LocalNationalFocusStrengtheningLevelsTableUpdateCompanionBuilder,
      (
        LocalNationalFocusStrengtheningLevel,
        BaseReferences<
          _$PactaDatabase,
          $LocalNationalFocusStrengtheningLevelsTable,
          LocalNationalFocusStrengtheningLevel
        >,
      ),
      LocalNationalFocusStrengtheningLevel,
      PrefetchHooks Function()
    >;
typedef $$LocalNationalFocusMaintenanceTableCreateCompanionBuilder =
    LocalNationalFocusMaintenanceCompanion Function({
      required String userId,
      required DateTime lastSettledCheckpointAt,
      Value<int> rowid,
    });
typedef $$LocalNationalFocusMaintenanceTableUpdateCompanionBuilder =
    LocalNationalFocusMaintenanceCompanion Function({
      Value<String> userId,
      Value<DateTime> lastSettledCheckpointAt,
      Value<int> rowid,
    });

class $$LocalNationalFocusMaintenanceTableFilterComposer
    extends Composer<_$PactaDatabase, $LocalNationalFocusMaintenanceTable> {
  $$LocalNationalFocusMaintenanceTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get userId => $composableBuilder(
    column: $table.userId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get lastSettledCheckpointAt => $composableBuilder(
    column: $table.lastSettledCheckpointAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$LocalNationalFocusMaintenanceTableOrderingComposer
    extends Composer<_$PactaDatabase, $LocalNationalFocusMaintenanceTable> {
  $$LocalNationalFocusMaintenanceTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get userId => $composableBuilder(
    column: $table.userId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get lastSettledCheckpointAt => $composableBuilder(
    column: $table.lastSettledCheckpointAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$LocalNationalFocusMaintenanceTableAnnotationComposer
    extends Composer<_$PactaDatabase, $LocalNationalFocusMaintenanceTable> {
  $$LocalNationalFocusMaintenanceTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get userId =>
      $composableBuilder(column: $table.userId, builder: (column) => column);

  GeneratedColumn<DateTime> get lastSettledCheckpointAt => $composableBuilder(
    column: $table.lastSettledCheckpointAt,
    builder: (column) => column,
  );
}

class $$LocalNationalFocusMaintenanceTableTableManager
    extends
        RootTableManager<
          _$PactaDatabase,
          $LocalNationalFocusMaintenanceTable,
          LocalNationalFocusMaintenanceData,
          $$LocalNationalFocusMaintenanceTableFilterComposer,
          $$LocalNationalFocusMaintenanceTableOrderingComposer,
          $$LocalNationalFocusMaintenanceTableAnnotationComposer,
          $$LocalNationalFocusMaintenanceTableCreateCompanionBuilder,
          $$LocalNationalFocusMaintenanceTableUpdateCompanionBuilder,
          (
            LocalNationalFocusMaintenanceData,
            BaseReferences<
              _$PactaDatabase,
              $LocalNationalFocusMaintenanceTable,
              LocalNationalFocusMaintenanceData
            >,
          ),
          LocalNationalFocusMaintenanceData,
          PrefetchHooks Function()
        > {
  $$LocalNationalFocusMaintenanceTableTableManager(
    _$PactaDatabase db,
    $LocalNationalFocusMaintenanceTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$LocalNationalFocusMaintenanceTableFilterComposer(
                $db: db,
                $table: table,
              ),
          createOrderingComposer: () =>
              $$LocalNationalFocusMaintenanceTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$LocalNationalFocusMaintenanceTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> userId = const Value.absent(),
                Value<DateTime> lastSettledCheckpointAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LocalNationalFocusMaintenanceCompanion(
                userId: userId,
                lastSettledCheckpointAt: lastSettledCheckpointAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String userId,
                required DateTime lastSettledCheckpointAt,
                Value<int> rowid = const Value.absent(),
              }) => LocalNationalFocusMaintenanceCompanion.insert(
                userId: userId,
                lastSettledCheckpointAt: lastSettledCheckpointAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<
                    $LocalNationalFocusMaintenanceTable,
                    LocalNationalFocusMaintenanceData
                  >(table),
                  BaseReferences<
                    _$PactaDatabase,
                    $LocalNationalFocusMaintenanceTable,
                    LocalNationalFocusMaintenanceData
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$LocalNationalFocusMaintenanceTableProcessedTableManager =
    ProcessedTableManager<
      _$PactaDatabase,
      $LocalNationalFocusMaintenanceTable,
      LocalNationalFocusMaintenanceData,
      $$LocalNationalFocusMaintenanceTableFilterComposer,
      $$LocalNationalFocusMaintenanceTableOrderingComposer,
      $$LocalNationalFocusMaintenanceTableAnnotationComposer,
      $$LocalNationalFocusMaintenanceTableCreateCompanionBuilder,
      $$LocalNationalFocusMaintenanceTableUpdateCompanionBuilder,
      (
        LocalNationalFocusMaintenanceData,
        BaseReferences<
          _$PactaDatabase,
          $LocalNationalFocusMaintenanceTable,
          LocalNationalFocusMaintenanceData
        >,
      ),
      LocalNationalFocusMaintenanceData,
      PrefetchHooks Function()
    >;
typedef $$LocalNationalFocusFailuresTableCreateCompanionBuilder =
    LocalNationalFocusFailuresCompanion Function({
      required String userId,
      required String id,
      required String batchId,
      required String cardId,
      required DateTime checkpointAt,
      required String cause,
      Value<String?> failureReason,
      Value<String?> sharedExplanation,
      required String treeSnapshot,
      Value<String> reviewDisposition,
      Value<DateTime?> reviewedAt,
      Value<int> rowid,
    });
typedef $$LocalNationalFocusFailuresTableUpdateCompanionBuilder =
    LocalNationalFocusFailuresCompanion Function({
      Value<String> userId,
      Value<String> id,
      Value<String> batchId,
      Value<String> cardId,
      Value<DateTime> checkpointAt,
      Value<String> cause,
      Value<String?> failureReason,
      Value<String?> sharedExplanation,
      Value<String> treeSnapshot,
      Value<String> reviewDisposition,
      Value<DateTime?> reviewedAt,
      Value<int> rowid,
    });

class $$LocalNationalFocusFailuresTableFilterComposer
    extends Composer<_$PactaDatabase, $LocalNationalFocusFailuresTable> {
  $$LocalNationalFocusFailuresTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get userId => $composableBuilder(
    column: $table.userId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get batchId => $composableBuilder(
    column: $table.batchId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get cardId => $composableBuilder(
    column: $table.cardId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get checkpointAt => $composableBuilder(
    column: $table.checkpointAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get cause => $composableBuilder(
    column: $table.cause,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get failureReason => $composableBuilder(
    column: $table.failureReason,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sharedExplanation => $composableBuilder(
    column: $table.sharedExplanation,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get treeSnapshot => $composableBuilder(
    column: $table.treeSnapshot,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get reviewDisposition => $composableBuilder(
    column: $table.reviewDisposition,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get reviewedAt => $composableBuilder(
    column: $table.reviewedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$LocalNationalFocusFailuresTableOrderingComposer
    extends Composer<_$PactaDatabase, $LocalNationalFocusFailuresTable> {
  $$LocalNationalFocusFailuresTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get userId => $composableBuilder(
    column: $table.userId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get batchId => $composableBuilder(
    column: $table.batchId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get cardId => $composableBuilder(
    column: $table.cardId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get checkpointAt => $composableBuilder(
    column: $table.checkpointAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get cause => $composableBuilder(
    column: $table.cause,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get failureReason => $composableBuilder(
    column: $table.failureReason,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sharedExplanation => $composableBuilder(
    column: $table.sharedExplanation,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get treeSnapshot => $composableBuilder(
    column: $table.treeSnapshot,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get reviewDisposition => $composableBuilder(
    column: $table.reviewDisposition,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get reviewedAt => $composableBuilder(
    column: $table.reviewedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$LocalNationalFocusFailuresTableAnnotationComposer
    extends Composer<_$PactaDatabase, $LocalNationalFocusFailuresTable> {
  $$LocalNationalFocusFailuresTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get userId =>
      $composableBuilder(column: $table.userId, builder: (column) => column);

  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get batchId =>
      $composableBuilder(column: $table.batchId, builder: (column) => column);

  GeneratedColumn<String> get cardId =>
      $composableBuilder(column: $table.cardId, builder: (column) => column);

  GeneratedColumn<DateTime> get checkpointAt => $composableBuilder(
    column: $table.checkpointAt,
    builder: (column) => column,
  );

  GeneratedColumn<String> get cause =>
      $composableBuilder(column: $table.cause, builder: (column) => column);

  GeneratedColumn<String> get failureReason => $composableBuilder(
    column: $table.failureReason,
    builder: (column) => column,
  );

  GeneratedColumn<String> get sharedExplanation => $composableBuilder(
    column: $table.sharedExplanation,
    builder: (column) => column,
  );

  GeneratedColumn<String> get treeSnapshot => $composableBuilder(
    column: $table.treeSnapshot,
    builder: (column) => column,
  );

  GeneratedColumn<String> get reviewDisposition => $composableBuilder(
    column: $table.reviewDisposition,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get reviewedAt => $composableBuilder(
    column: $table.reviewedAt,
    builder: (column) => column,
  );
}

class $$LocalNationalFocusFailuresTableTableManager
    extends
        RootTableManager<
          _$PactaDatabase,
          $LocalNationalFocusFailuresTable,
          LocalNationalFocusFailure,
          $$LocalNationalFocusFailuresTableFilterComposer,
          $$LocalNationalFocusFailuresTableOrderingComposer,
          $$LocalNationalFocusFailuresTableAnnotationComposer,
          $$LocalNationalFocusFailuresTableCreateCompanionBuilder,
          $$LocalNationalFocusFailuresTableUpdateCompanionBuilder,
          (
            LocalNationalFocusFailure,
            BaseReferences<
              _$PactaDatabase,
              $LocalNationalFocusFailuresTable,
              LocalNationalFocusFailure
            >,
          ),
          LocalNationalFocusFailure,
          PrefetchHooks Function()
        > {
  $$LocalNationalFocusFailuresTableTableManager(
    _$PactaDatabase db,
    $LocalNationalFocusFailuresTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$LocalNationalFocusFailuresTableFilterComposer(
                $db: db,
                $table: table,
              ),
          createOrderingComposer: () =>
              $$LocalNationalFocusFailuresTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$LocalNationalFocusFailuresTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> userId = const Value.absent(),
                Value<String> id = const Value.absent(),
                Value<String> batchId = const Value.absent(),
                Value<String> cardId = const Value.absent(),
                Value<DateTime> checkpointAt = const Value.absent(),
                Value<String> cause = const Value.absent(),
                Value<String?> failureReason = const Value.absent(),
                Value<String?> sharedExplanation = const Value.absent(),
                Value<String> treeSnapshot = const Value.absent(),
                Value<String> reviewDisposition = const Value.absent(),
                Value<DateTime?> reviewedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LocalNationalFocusFailuresCompanion(
                userId: userId,
                id: id,
                batchId: batchId,
                cardId: cardId,
                checkpointAt: checkpointAt,
                cause: cause,
                failureReason: failureReason,
                sharedExplanation: sharedExplanation,
                treeSnapshot: treeSnapshot,
                reviewDisposition: reviewDisposition,
                reviewedAt: reviewedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String userId,
                required String id,
                required String batchId,
                required String cardId,
                required DateTime checkpointAt,
                required String cause,
                Value<String?> failureReason = const Value.absent(),
                Value<String?> sharedExplanation = const Value.absent(),
                required String treeSnapshot,
                Value<String> reviewDisposition = const Value.absent(),
                Value<DateTime?> reviewedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LocalNationalFocusFailuresCompanion.insert(
                userId: userId,
                id: id,
                batchId: batchId,
                cardId: cardId,
                checkpointAt: checkpointAt,
                cause: cause,
                failureReason: failureReason,
                sharedExplanation: sharedExplanation,
                treeSnapshot: treeSnapshot,
                reviewDisposition: reviewDisposition,
                reviewedAt: reviewedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<
                    $LocalNationalFocusFailuresTable,
                    LocalNationalFocusFailure
                  >(table),
                  BaseReferences<
                    _$PactaDatabase,
                    $LocalNationalFocusFailuresTable,
                    LocalNationalFocusFailure
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$LocalNationalFocusFailuresTableProcessedTableManager =
    ProcessedTableManager<
      _$PactaDatabase,
      $LocalNationalFocusFailuresTable,
      LocalNationalFocusFailure,
      $$LocalNationalFocusFailuresTableFilterComposer,
      $$LocalNationalFocusFailuresTableOrderingComposer,
      $$LocalNationalFocusFailuresTableAnnotationComposer,
      $$LocalNationalFocusFailuresTableCreateCompanionBuilder,
      $$LocalNationalFocusFailuresTableUpdateCompanionBuilder,
      (
        LocalNationalFocusFailure,
        BaseReferences<
          _$PactaDatabase,
          $LocalNationalFocusFailuresTable,
          LocalNationalFocusFailure
        >,
      ),
      LocalNationalFocusFailure,
      PrefetchHooks Function()
    >;
typedef $$LocalNationalFocusCardEditsTableCreateCompanionBuilder =
    LocalNationalFocusCardEditsCompanion Function({
      required String id,
      required String userId,
      required String cardId,
      required DateTime editedAt,
      required String source,
      required String operation,
      required String name,
      required String action,
      Value<String?> exceptionNotes,
      Value<int?> activeStrengtheningLevel,
      Value<String> strengtheningLevelsJson,
      Value<String> changedFieldsJson,
      Value<int> rowid,
    });
typedef $$LocalNationalFocusCardEditsTableUpdateCompanionBuilder =
    LocalNationalFocusCardEditsCompanion Function({
      Value<String> id,
      Value<String> userId,
      Value<String> cardId,
      Value<DateTime> editedAt,
      Value<String> source,
      Value<String> operation,
      Value<String> name,
      Value<String> action,
      Value<String?> exceptionNotes,
      Value<int?> activeStrengtheningLevel,
      Value<String> strengtheningLevelsJson,
      Value<String> changedFieldsJson,
      Value<int> rowid,
    });

class $$LocalNationalFocusCardEditsTableFilterComposer
    extends Composer<_$PactaDatabase, $LocalNationalFocusCardEditsTable> {
  $$LocalNationalFocusCardEditsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get userId => $composableBuilder(
    column: $table.userId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get cardId => $composableBuilder(
    column: $table.cardId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get editedAt => $composableBuilder(
    column: $table.editedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get source => $composableBuilder(
    column: $table.source,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get operation => $composableBuilder(
    column: $table.operation,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get action => $composableBuilder(
    column: $table.action,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get exceptionNotes => $composableBuilder(
    column: $table.exceptionNotes,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get activeStrengtheningLevel => $composableBuilder(
    column: $table.activeStrengtheningLevel,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get strengtheningLevelsJson => $composableBuilder(
    column: $table.strengtheningLevelsJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get changedFieldsJson => $composableBuilder(
    column: $table.changedFieldsJson,
    builder: (column) => ColumnFilters(column),
  );
}

class $$LocalNationalFocusCardEditsTableOrderingComposer
    extends Composer<_$PactaDatabase, $LocalNationalFocusCardEditsTable> {
  $$LocalNationalFocusCardEditsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get userId => $composableBuilder(
    column: $table.userId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get cardId => $composableBuilder(
    column: $table.cardId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get editedAt => $composableBuilder(
    column: $table.editedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get source => $composableBuilder(
    column: $table.source,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get operation => $composableBuilder(
    column: $table.operation,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get action => $composableBuilder(
    column: $table.action,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get exceptionNotes => $composableBuilder(
    column: $table.exceptionNotes,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get activeStrengtheningLevel => $composableBuilder(
    column: $table.activeStrengtheningLevel,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get strengtheningLevelsJson => $composableBuilder(
    column: $table.strengtheningLevelsJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get changedFieldsJson => $composableBuilder(
    column: $table.changedFieldsJson,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$LocalNationalFocusCardEditsTableAnnotationComposer
    extends Composer<_$PactaDatabase, $LocalNationalFocusCardEditsTable> {
  $$LocalNationalFocusCardEditsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get userId =>
      $composableBuilder(column: $table.userId, builder: (column) => column);

  GeneratedColumn<String> get cardId =>
      $composableBuilder(column: $table.cardId, builder: (column) => column);

  GeneratedColumn<DateTime> get editedAt =>
      $composableBuilder(column: $table.editedAt, builder: (column) => column);

  GeneratedColumn<String> get source =>
      $composableBuilder(column: $table.source, builder: (column) => column);

  GeneratedColumn<String> get operation =>
      $composableBuilder(column: $table.operation, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get action =>
      $composableBuilder(column: $table.action, builder: (column) => column);

  GeneratedColumn<String> get exceptionNotes => $composableBuilder(
    column: $table.exceptionNotes,
    builder: (column) => column,
  );

  GeneratedColumn<int> get activeStrengtheningLevel => $composableBuilder(
    column: $table.activeStrengtheningLevel,
    builder: (column) => column,
  );

  GeneratedColumn<String> get strengtheningLevelsJson => $composableBuilder(
    column: $table.strengtheningLevelsJson,
    builder: (column) => column,
  );

  GeneratedColumn<String> get changedFieldsJson => $composableBuilder(
    column: $table.changedFieldsJson,
    builder: (column) => column,
  );
}

class $$LocalNationalFocusCardEditsTableTableManager
    extends
        RootTableManager<
          _$PactaDatabase,
          $LocalNationalFocusCardEditsTable,
          LocalNationalFocusCardEdit,
          $$LocalNationalFocusCardEditsTableFilterComposer,
          $$LocalNationalFocusCardEditsTableOrderingComposer,
          $$LocalNationalFocusCardEditsTableAnnotationComposer,
          $$LocalNationalFocusCardEditsTableCreateCompanionBuilder,
          $$LocalNationalFocusCardEditsTableUpdateCompanionBuilder,
          (
            LocalNationalFocusCardEdit,
            BaseReferences<
              _$PactaDatabase,
              $LocalNationalFocusCardEditsTable,
              LocalNationalFocusCardEdit
            >,
          ),
          LocalNationalFocusCardEdit,
          PrefetchHooks Function()
        > {
  $$LocalNationalFocusCardEditsTableTableManager(
    _$PactaDatabase db,
    $LocalNationalFocusCardEditsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$LocalNationalFocusCardEditsTableFilterComposer(
                $db: db,
                $table: table,
              ),
          createOrderingComposer: () =>
              $$LocalNationalFocusCardEditsTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$LocalNationalFocusCardEditsTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> userId = const Value.absent(),
                Value<String> cardId = const Value.absent(),
                Value<DateTime> editedAt = const Value.absent(),
                Value<String> source = const Value.absent(),
                Value<String> operation = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String> action = const Value.absent(),
                Value<String?> exceptionNotes = const Value.absent(),
                Value<int?> activeStrengtheningLevel = const Value.absent(),
                Value<String> strengtheningLevelsJson = const Value.absent(),
                Value<String> changedFieldsJson = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LocalNationalFocusCardEditsCompanion(
                id: id,
                userId: userId,
                cardId: cardId,
                editedAt: editedAt,
                source: source,
                operation: operation,
                name: name,
                action: action,
                exceptionNotes: exceptionNotes,
                activeStrengtheningLevel: activeStrengtheningLevel,
                strengtheningLevelsJson: strengtheningLevelsJson,
                changedFieldsJson: changedFieldsJson,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String userId,
                required String cardId,
                required DateTime editedAt,
                required String source,
                required String operation,
                required String name,
                required String action,
                Value<String?> exceptionNotes = const Value.absent(),
                Value<int?> activeStrengtheningLevel = const Value.absent(),
                Value<String> strengtheningLevelsJson = const Value.absent(),
                Value<String> changedFieldsJson = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LocalNationalFocusCardEditsCompanion.insert(
                id: id,
                userId: userId,
                cardId: cardId,
                editedAt: editedAt,
                source: source,
                operation: operation,
                name: name,
                action: action,
                exceptionNotes: exceptionNotes,
                activeStrengtheningLevel: activeStrengtheningLevel,
                strengtheningLevelsJson: strengtheningLevelsJson,
                changedFieldsJson: changedFieldsJson,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<
                    $LocalNationalFocusCardEditsTable,
                    LocalNationalFocusCardEdit
                  >(table),
                  BaseReferences<
                    _$PactaDatabase,
                    $LocalNationalFocusCardEditsTable,
                    LocalNationalFocusCardEdit
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$LocalNationalFocusCardEditsTableProcessedTableManager =
    ProcessedTableManager<
      _$PactaDatabase,
      $LocalNationalFocusCardEditsTable,
      LocalNationalFocusCardEdit,
      $$LocalNationalFocusCardEditsTableFilterComposer,
      $$LocalNationalFocusCardEditsTableOrderingComposer,
      $$LocalNationalFocusCardEditsTableAnnotationComposer,
      $$LocalNationalFocusCardEditsTableCreateCompanionBuilder,
      $$LocalNationalFocusCardEditsTableUpdateCompanionBuilder,
      (
        LocalNationalFocusCardEdit,
        BaseReferences<
          _$PactaDatabase,
          $LocalNationalFocusCardEditsTable,
          LocalNationalFocusCardEdit
        >,
      ),
      LocalNationalFocusCardEdit,
      PrefetchHooks Function()
    >;
typedef $$TaskSyncEntriesTableCreateCompanionBuilder =
    TaskSyncEntriesCompanion Function({
      required String userId,
      required String entityType,
      required String entityId,
      required DateTime updatedAt,
      Value<int> rowid,
    });
typedef $$TaskSyncEntriesTableUpdateCompanionBuilder =
    TaskSyncEntriesCompanion Function({
      Value<String> userId,
      Value<String> entityType,
      Value<String> entityId,
      Value<DateTime> updatedAt,
      Value<int> rowid,
    });

class $$TaskSyncEntriesTableFilterComposer
    extends Composer<_$PactaDatabase, $TaskSyncEntriesTable> {
  $$TaskSyncEntriesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get userId => $composableBuilder(
    column: $table.userId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get entityType => $composableBuilder(
    column: $table.entityType,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get entityId => $composableBuilder(
    column: $table.entityId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$TaskSyncEntriesTableOrderingComposer
    extends Composer<_$PactaDatabase, $TaskSyncEntriesTable> {
  $$TaskSyncEntriesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get userId => $composableBuilder(
    column: $table.userId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get entityType => $composableBuilder(
    column: $table.entityType,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get entityId => $composableBuilder(
    column: $table.entityId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$TaskSyncEntriesTableAnnotationComposer
    extends Composer<_$PactaDatabase, $TaskSyncEntriesTable> {
  $$TaskSyncEntriesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get userId =>
      $composableBuilder(column: $table.userId, builder: (column) => column);

  GeneratedColumn<String> get entityType => $composableBuilder(
    column: $table.entityType,
    builder: (column) => column,
  );

  GeneratedColumn<String> get entityId =>
      $composableBuilder(column: $table.entityId, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$TaskSyncEntriesTableTableManager
    extends
        RootTableManager<
          _$PactaDatabase,
          $TaskSyncEntriesTable,
          TaskSyncEntry,
          $$TaskSyncEntriesTableFilterComposer,
          $$TaskSyncEntriesTableOrderingComposer,
          $$TaskSyncEntriesTableAnnotationComposer,
          $$TaskSyncEntriesTableCreateCompanionBuilder,
          $$TaskSyncEntriesTableUpdateCompanionBuilder,
          (
            TaskSyncEntry,
            BaseReferences<
              _$PactaDatabase,
              $TaskSyncEntriesTable,
              TaskSyncEntry
            >,
          ),
          TaskSyncEntry,
          PrefetchHooks Function()
        > {
  $$TaskSyncEntriesTableTableManager(
    _$PactaDatabase db,
    $TaskSyncEntriesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$TaskSyncEntriesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$TaskSyncEntriesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$TaskSyncEntriesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> userId = const Value.absent(),
                Value<String> entityType = const Value.absent(),
                Value<String> entityId = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => TaskSyncEntriesCompanion(
                userId: userId,
                entityType: entityType,
                entityId: entityId,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String userId,
                required String entityType,
                required String entityId,
                required DateTime updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => TaskSyncEntriesCompanion.insert(
                userId: userId,
                entityType: entityType,
                entityId: entityId,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$TaskSyncEntriesTable, TaskSyncEntry>(table),
                  BaseReferences<
                    _$PactaDatabase,
                    $TaskSyncEntriesTable,
                    TaskSyncEntry
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$TaskSyncEntriesTableProcessedTableManager =
    ProcessedTableManager<
      _$PactaDatabase,
      $TaskSyncEntriesTable,
      TaskSyncEntry,
      $$TaskSyncEntriesTableFilterComposer,
      $$TaskSyncEntriesTableOrderingComposer,
      $$TaskSyncEntriesTableAnnotationComposer,
      $$TaskSyncEntriesTableCreateCompanionBuilder,
      $$TaskSyncEntriesTableUpdateCompanionBuilder,
      (
        TaskSyncEntry,
        BaseReferences<_$PactaDatabase, $TaskSyncEntriesTable, TaskSyncEntry>,
      ),
      TaskSyncEntry,
      PrefetchHooks Function()
    >;
typedef $$FocusSessionsTableCreateCompanionBuilder =
    FocusSessionsCompanion Function({
      required String userId,
      required String id,
      Value<String?> appointmentId,
      required String taskId,
      required String mode,
      required int durationSeconds,
      required DateTime startedAt,
      required DateTime endsAt,
      required String status,
      Value<DateTime?> completedAt,
      Value<int> effectiveSeconds,
      Value<String> completionType,
      Value<String?> completionRuleText,
      Value<DateTime?> pausedAt,
      Value<int> pausedSeconds,
      Value<String?> pauseRuleText,
      Value<String?> failureReason,
      Value<String> effectiveIntervals,
      Value<String> reviewDisposition,
      Value<DateTime?> reviewDispositionUpdatedAt,
      Value<String?> configurationBasisSourceId,
      Value<String?> outcomeBasisSourceId,
      Value<int> rowid,
    });
typedef $$FocusSessionsTableUpdateCompanionBuilder =
    FocusSessionsCompanion Function({
      Value<String> userId,
      Value<String> id,
      Value<String?> appointmentId,
      Value<String> taskId,
      Value<String> mode,
      Value<int> durationSeconds,
      Value<DateTime> startedAt,
      Value<DateTime> endsAt,
      Value<String> status,
      Value<DateTime?> completedAt,
      Value<int> effectiveSeconds,
      Value<String> completionType,
      Value<String?> completionRuleText,
      Value<DateTime?> pausedAt,
      Value<int> pausedSeconds,
      Value<String?> pauseRuleText,
      Value<String?> failureReason,
      Value<String> effectiveIntervals,
      Value<String> reviewDisposition,
      Value<DateTime?> reviewDispositionUpdatedAt,
      Value<String?> configurationBasisSourceId,
      Value<String?> outcomeBasisSourceId,
      Value<int> rowid,
    });

class $$FocusSessionsTableFilterComposer
    extends Composer<_$PactaDatabase, $FocusSessionsTable> {
  $$FocusSessionsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get userId => $composableBuilder(
    column: $table.userId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get appointmentId => $composableBuilder(
    column: $table.appointmentId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get taskId => $composableBuilder(
    column: $table.taskId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get mode => $composableBuilder(
    column: $table.mode,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get durationSeconds => $composableBuilder(
    column: $table.durationSeconds,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get startedAt => $composableBuilder(
    column: $table.startedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get endsAt => $composableBuilder(
    column: $table.endsAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get completedAt => $composableBuilder(
    column: $table.completedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get effectiveSeconds => $composableBuilder(
    column: $table.effectiveSeconds,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get completionType => $composableBuilder(
    column: $table.completionType,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get completionRuleText => $composableBuilder(
    column: $table.completionRuleText,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get pausedAt => $composableBuilder(
    column: $table.pausedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get pausedSeconds => $composableBuilder(
    column: $table.pausedSeconds,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get pauseRuleText => $composableBuilder(
    column: $table.pauseRuleText,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get failureReason => $composableBuilder(
    column: $table.failureReason,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get effectiveIntervals => $composableBuilder(
    column: $table.effectiveIntervals,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get reviewDisposition => $composableBuilder(
    column: $table.reviewDisposition,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get reviewDispositionUpdatedAt => $composableBuilder(
    column: $table.reviewDispositionUpdatedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get configurationBasisSourceId => $composableBuilder(
    column: $table.configurationBasisSourceId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get outcomeBasisSourceId => $composableBuilder(
    column: $table.outcomeBasisSourceId,
    builder: (column) => ColumnFilters(column),
  );
}

class $$FocusSessionsTableOrderingComposer
    extends Composer<_$PactaDatabase, $FocusSessionsTable> {
  $$FocusSessionsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get userId => $composableBuilder(
    column: $table.userId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get appointmentId => $composableBuilder(
    column: $table.appointmentId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get taskId => $composableBuilder(
    column: $table.taskId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get mode => $composableBuilder(
    column: $table.mode,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get durationSeconds => $composableBuilder(
    column: $table.durationSeconds,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get startedAt => $composableBuilder(
    column: $table.startedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get endsAt => $composableBuilder(
    column: $table.endsAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get completedAt => $composableBuilder(
    column: $table.completedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get effectiveSeconds => $composableBuilder(
    column: $table.effectiveSeconds,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get completionType => $composableBuilder(
    column: $table.completionType,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get completionRuleText => $composableBuilder(
    column: $table.completionRuleText,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get pausedAt => $composableBuilder(
    column: $table.pausedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get pausedSeconds => $composableBuilder(
    column: $table.pausedSeconds,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get pauseRuleText => $composableBuilder(
    column: $table.pauseRuleText,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get failureReason => $composableBuilder(
    column: $table.failureReason,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get effectiveIntervals => $composableBuilder(
    column: $table.effectiveIntervals,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get reviewDisposition => $composableBuilder(
    column: $table.reviewDisposition,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get reviewDispositionUpdatedAt =>
      $composableBuilder(
        column: $table.reviewDispositionUpdatedAt,
        builder: (column) => ColumnOrderings(column),
      );

  ColumnOrderings<String> get configurationBasisSourceId => $composableBuilder(
    column: $table.configurationBasisSourceId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get outcomeBasisSourceId => $composableBuilder(
    column: $table.outcomeBasisSourceId,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$FocusSessionsTableAnnotationComposer
    extends Composer<_$PactaDatabase, $FocusSessionsTable> {
  $$FocusSessionsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get userId =>
      $composableBuilder(column: $table.userId, builder: (column) => column);

  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get appointmentId => $composableBuilder(
    column: $table.appointmentId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get taskId =>
      $composableBuilder(column: $table.taskId, builder: (column) => column);

  GeneratedColumn<String> get mode =>
      $composableBuilder(column: $table.mode, builder: (column) => column);

  GeneratedColumn<int> get durationSeconds => $composableBuilder(
    column: $table.durationSeconds,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get startedAt =>
      $composableBuilder(column: $table.startedAt, builder: (column) => column);

  GeneratedColumn<DateTime> get endsAt =>
      $composableBuilder(column: $table.endsAt, builder: (column) => column);

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<DateTime> get completedAt => $composableBuilder(
    column: $table.completedAt,
    builder: (column) => column,
  );

  GeneratedColumn<int> get effectiveSeconds => $composableBuilder(
    column: $table.effectiveSeconds,
    builder: (column) => column,
  );

  GeneratedColumn<String> get completionType => $composableBuilder(
    column: $table.completionType,
    builder: (column) => column,
  );

  GeneratedColumn<String> get completionRuleText => $composableBuilder(
    column: $table.completionRuleText,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get pausedAt =>
      $composableBuilder(column: $table.pausedAt, builder: (column) => column);

  GeneratedColumn<int> get pausedSeconds => $composableBuilder(
    column: $table.pausedSeconds,
    builder: (column) => column,
  );

  GeneratedColumn<String> get pauseRuleText => $composableBuilder(
    column: $table.pauseRuleText,
    builder: (column) => column,
  );

  GeneratedColumn<String> get failureReason => $composableBuilder(
    column: $table.failureReason,
    builder: (column) => column,
  );

  GeneratedColumn<String> get effectiveIntervals => $composableBuilder(
    column: $table.effectiveIntervals,
    builder: (column) => column,
  );

  GeneratedColumn<String> get reviewDisposition => $composableBuilder(
    column: $table.reviewDisposition,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get reviewDispositionUpdatedAt =>
      $composableBuilder(
        column: $table.reviewDispositionUpdatedAt,
        builder: (column) => column,
      );

  GeneratedColumn<String> get configurationBasisSourceId => $composableBuilder(
    column: $table.configurationBasisSourceId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get outcomeBasisSourceId => $composableBuilder(
    column: $table.outcomeBasisSourceId,
    builder: (column) => column,
  );
}

class $$FocusSessionsTableTableManager
    extends
        RootTableManager<
          _$PactaDatabase,
          $FocusSessionsTable,
          FocusSession,
          $$FocusSessionsTableFilterComposer,
          $$FocusSessionsTableOrderingComposer,
          $$FocusSessionsTableAnnotationComposer,
          $$FocusSessionsTableCreateCompanionBuilder,
          $$FocusSessionsTableUpdateCompanionBuilder,
          (
            FocusSession,
            BaseReferences<_$PactaDatabase, $FocusSessionsTable, FocusSession>,
          ),
          FocusSession,
          PrefetchHooks Function()
        > {
  $$FocusSessionsTableTableManager(
    _$PactaDatabase db,
    $FocusSessionsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$FocusSessionsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$FocusSessionsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$FocusSessionsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> userId = const Value.absent(),
                Value<String> id = const Value.absent(),
                Value<String?> appointmentId = const Value.absent(),
                Value<String> taskId = const Value.absent(),
                Value<String> mode = const Value.absent(),
                Value<int> durationSeconds = const Value.absent(),
                Value<DateTime> startedAt = const Value.absent(),
                Value<DateTime> endsAt = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<DateTime?> completedAt = const Value.absent(),
                Value<int> effectiveSeconds = const Value.absent(),
                Value<String> completionType = const Value.absent(),
                Value<String?> completionRuleText = const Value.absent(),
                Value<DateTime?> pausedAt = const Value.absent(),
                Value<int> pausedSeconds = const Value.absent(),
                Value<String?> pauseRuleText = const Value.absent(),
                Value<String?> failureReason = const Value.absent(),
                Value<String> effectiveIntervals = const Value.absent(),
                Value<String> reviewDisposition = const Value.absent(),
                Value<DateTime?> reviewDispositionUpdatedAt =
                    const Value.absent(),
                Value<String?> configurationBasisSourceId =
                    const Value.absent(),
                Value<String?> outcomeBasisSourceId = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => FocusSessionsCompanion(
                userId: userId,
                id: id,
                appointmentId: appointmentId,
                taskId: taskId,
                mode: mode,
                durationSeconds: durationSeconds,
                startedAt: startedAt,
                endsAt: endsAt,
                status: status,
                completedAt: completedAt,
                effectiveSeconds: effectiveSeconds,
                completionType: completionType,
                completionRuleText: completionRuleText,
                pausedAt: pausedAt,
                pausedSeconds: pausedSeconds,
                pauseRuleText: pauseRuleText,
                failureReason: failureReason,
                effectiveIntervals: effectiveIntervals,
                reviewDisposition: reviewDisposition,
                reviewDispositionUpdatedAt: reviewDispositionUpdatedAt,
                configurationBasisSourceId: configurationBasisSourceId,
                outcomeBasisSourceId: outcomeBasisSourceId,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String userId,
                required String id,
                Value<String?> appointmentId = const Value.absent(),
                required String taskId,
                required String mode,
                required int durationSeconds,
                required DateTime startedAt,
                required DateTime endsAt,
                required String status,
                Value<DateTime?> completedAt = const Value.absent(),
                Value<int> effectiveSeconds = const Value.absent(),
                Value<String> completionType = const Value.absent(),
                Value<String?> completionRuleText = const Value.absent(),
                Value<DateTime?> pausedAt = const Value.absent(),
                Value<int> pausedSeconds = const Value.absent(),
                Value<String?> pauseRuleText = const Value.absent(),
                Value<String?> failureReason = const Value.absent(),
                Value<String> effectiveIntervals = const Value.absent(),
                Value<String> reviewDisposition = const Value.absent(),
                Value<DateTime?> reviewDispositionUpdatedAt =
                    const Value.absent(),
                Value<String?> configurationBasisSourceId =
                    const Value.absent(),
                Value<String?> outcomeBasisSourceId = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => FocusSessionsCompanion.insert(
                userId: userId,
                id: id,
                appointmentId: appointmentId,
                taskId: taskId,
                mode: mode,
                durationSeconds: durationSeconds,
                startedAt: startedAt,
                endsAt: endsAt,
                status: status,
                completedAt: completedAt,
                effectiveSeconds: effectiveSeconds,
                completionType: completionType,
                completionRuleText: completionRuleText,
                pausedAt: pausedAt,
                pausedSeconds: pausedSeconds,
                pauseRuleText: pauseRuleText,
                failureReason: failureReason,
                effectiveIntervals: effectiveIntervals,
                reviewDisposition: reviewDisposition,
                reviewDispositionUpdatedAt: reviewDispositionUpdatedAt,
                configurationBasisSourceId: configurationBasisSourceId,
                outcomeBasisSourceId: outcomeBasisSourceId,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$FocusSessionsTable, FocusSession>(table),
                  BaseReferences<
                    _$PactaDatabase,
                    $FocusSessionsTable,
                    FocusSession
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$FocusSessionsTableProcessedTableManager =
    ProcessedTableManager<
      _$PactaDatabase,
      $FocusSessionsTable,
      FocusSession,
      $$FocusSessionsTableFilterComposer,
      $$FocusSessionsTableOrderingComposer,
      $$FocusSessionsTableAnnotationComposer,
      $$FocusSessionsTableCreateCompanionBuilder,
      $$FocusSessionsTableUpdateCompanionBuilder,
      (
        FocusSession,
        BaseReferences<_$PactaDatabase, $FocusSessionsTable, FocusSession>,
      ),
      FocusSession,
      PrefetchHooks Function()
    >;
typedef $$FocusNodesTableCreateCompanionBuilder = FocusNodesCompanion Function({
  required String userId,
  required String id,
  required String sessionId,
  required String taskId,
  required String mode,
  required DateTime createdAt,
  required int effectiveSeconds,
  Value<String?> note,
  Value<int> rowid,
});
typedef $$FocusNodesTableUpdateCompanionBuilder = FocusNodesCompanion Function({
  Value<String> userId,
  Value<String> id,
  Value<String> sessionId,
  Value<String> taskId,
  Value<String> mode,
  Value<DateTime> createdAt,
  Value<int> effectiveSeconds,
  Value<String?> note,
  Value<int> rowid,
});

class $$FocusNodesTableFilterComposer
    extends Composer<_$PactaDatabase, $FocusNodesTable> {
  $$FocusNodesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get userId => $composableBuilder(
    column: $table.userId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sessionId => $composableBuilder(
    column: $table.sessionId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get taskId => $composableBuilder(
    column: $table.taskId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get mode => $composableBuilder(
    column: $table.mode,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get effectiveSeconds => $composableBuilder(
    column: $table.effectiveSeconds,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get note => $composableBuilder(
    column: $table.note,
    builder: (column) => ColumnFilters(column),
  );
}

class $$FocusNodesTableOrderingComposer
    extends Composer<_$PactaDatabase, $FocusNodesTable> {
  $$FocusNodesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get userId => $composableBuilder(
    column: $table.userId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sessionId => $composableBuilder(
    column: $table.sessionId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get taskId => $composableBuilder(
    column: $table.taskId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get mode => $composableBuilder(
    column: $table.mode,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get effectiveSeconds => $composableBuilder(
    column: $table.effectiveSeconds,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get note => $composableBuilder(
    column: $table.note,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$FocusNodesTableAnnotationComposer
    extends Composer<_$PactaDatabase, $FocusNodesTable> {
  $$FocusNodesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get userId =>
      $composableBuilder(column: $table.userId, builder: (column) => column);

  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get sessionId =>
      $composableBuilder(column: $table.sessionId, builder: (column) => column);

  GeneratedColumn<String> get taskId =>
      $composableBuilder(column: $table.taskId, builder: (column) => column);

  GeneratedColumn<String> get mode =>
      $composableBuilder(column: $table.mode, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<int> get effectiveSeconds => $composableBuilder(
    column: $table.effectiveSeconds,
    builder: (column) => column,
  );

  GeneratedColumn<String> get note =>
      $composableBuilder(column: $table.note, builder: (column) => column);
}

class $$FocusNodesTableTableManager
    extends
        RootTableManager<
          _$PactaDatabase,
          $FocusNodesTable,
          FocusNode,
          $$FocusNodesTableFilterComposer,
          $$FocusNodesTableOrderingComposer,
          $$FocusNodesTableAnnotationComposer,
          $$FocusNodesTableCreateCompanionBuilder,
          $$FocusNodesTableUpdateCompanionBuilder,
          (
            FocusNode,
            BaseReferences<_$PactaDatabase, $FocusNodesTable, FocusNode>,
          ),
          FocusNode,
          PrefetchHooks Function()
        > {
  $$FocusNodesTableTableManager(_$PactaDatabase db, $FocusNodesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$FocusNodesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$FocusNodesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$FocusNodesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> userId = const Value.absent(),
                Value<String> id = const Value.absent(),
                Value<String> sessionId = const Value.absent(),
                Value<String> taskId = const Value.absent(),
                Value<String> mode = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<int> effectiveSeconds = const Value.absent(),
                Value<String?> note = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => FocusNodesCompanion(
                userId: userId,
                id: id,
                sessionId: sessionId,
                taskId: taskId,
                mode: mode,
                createdAt: createdAt,
                effectiveSeconds: effectiveSeconds,
                note: note,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String userId,
                required String id,
                required String sessionId,
                required String taskId,
                required String mode,
                required DateTime createdAt,
                required int effectiveSeconds,
                Value<String?> note = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => FocusNodesCompanion.insert(
                userId: userId,
                id: id,
                sessionId: sessionId,
                taskId: taskId,
                mode: mode,
                createdAt: createdAt,
                effectiveSeconds: effectiveSeconds,
                note: note,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$FocusNodesTable, FocusNode>(table),
                  BaseReferences<_$PactaDatabase, $FocusNodesTable, FocusNode>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$FocusNodesTableProcessedTableManager =
    ProcessedTableManager<
      _$PactaDatabase,
      $FocusNodesTable,
      FocusNode,
      $$FocusNodesTableFilterComposer,
      $$FocusNodesTableOrderingComposer,
      $$FocusNodesTableAnnotationComposer,
      $$FocusNodesTableCreateCompanionBuilder,
      $$FocusNodesTableUpdateCompanionBuilder,
      (FocusNode, BaseReferences<_$PactaDatabase, $FocusNodesTable, FocusNode>),
      FocusNode,
      PrefetchHooks Function()
    >;
typedef $$FocusChainRecordsTableCreateCompanionBuilder =
    FocusChainRecordsCompanion Function({
      required String userId,
      required String mode,
      Value<int> currentConsecutive,
      Value<int> bestConsecutive,
      required DateTime updatedAt,
      Value<int> rowid,
    });
typedef $$FocusChainRecordsTableUpdateCompanionBuilder =
    FocusChainRecordsCompanion Function({
      Value<String> userId,
      Value<String> mode,
      Value<int> currentConsecutive,
      Value<int> bestConsecutive,
      Value<DateTime> updatedAt,
      Value<int> rowid,
    });

class $$FocusChainRecordsTableFilterComposer
    extends Composer<_$PactaDatabase, $FocusChainRecordsTable> {
  $$FocusChainRecordsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get userId => $composableBuilder(
    column: $table.userId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get mode => $composableBuilder(
    column: $table.mode,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get currentConsecutive => $composableBuilder(
    column: $table.currentConsecutive,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get bestConsecutive => $composableBuilder(
    column: $table.bestConsecutive,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$FocusChainRecordsTableOrderingComposer
    extends Composer<_$PactaDatabase, $FocusChainRecordsTable> {
  $$FocusChainRecordsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get userId => $composableBuilder(
    column: $table.userId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get mode => $composableBuilder(
    column: $table.mode,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get currentConsecutive => $composableBuilder(
    column: $table.currentConsecutive,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get bestConsecutive => $composableBuilder(
    column: $table.bestConsecutive,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$FocusChainRecordsTableAnnotationComposer
    extends Composer<_$PactaDatabase, $FocusChainRecordsTable> {
  $$FocusChainRecordsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get userId =>
      $composableBuilder(column: $table.userId, builder: (column) => column);

  GeneratedColumn<String> get mode =>
      $composableBuilder(column: $table.mode, builder: (column) => column);

  GeneratedColumn<int> get currentConsecutive => $composableBuilder(
    column: $table.currentConsecutive,
    builder: (column) => column,
  );

  GeneratedColumn<int> get bestConsecutive => $composableBuilder(
    column: $table.bestConsecutive,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$FocusChainRecordsTableTableManager
    extends
        RootTableManager<
          _$PactaDatabase,
          $FocusChainRecordsTable,
          FocusChainRecord,
          $$FocusChainRecordsTableFilterComposer,
          $$FocusChainRecordsTableOrderingComposer,
          $$FocusChainRecordsTableAnnotationComposer,
          $$FocusChainRecordsTableCreateCompanionBuilder,
          $$FocusChainRecordsTableUpdateCompanionBuilder,
          (
            FocusChainRecord,
            BaseReferences<
              _$PactaDatabase,
              $FocusChainRecordsTable,
              FocusChainRecord
            >,
          ),
          FocusChainRecord,
          PrefetchHooks Function()
        > {
  $$FocusChainRecordsTableTableManager(
    _$PactaDatabase db,
    $FocusChainRecordsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$FocusChainRecordsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$FocusChainRecordsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$FocusChainRecordsTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> userId = const Value.absent(),
                Value<String> mode = const Value.absent(),
                Value<int> currentConsecutive = const Value.absent(),
                Value<int> bestConsecutive = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => FocusChainRecordsCompanion(
                userId: userId,
                mode: mode,
                currentConsecutive: currentConsecutive,
                bestConsecutive: bestConsecutive,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String userId,
                required String mode,
                Value<int> currentConsecutive = const Value.absent(),
                Value<int> bestConsecutive = const Value.absent(),
                required DateTime updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => FocusChainRecordsCompanion.insert(
                userId: userId,
                mode: mode,
                currentConsecutive: currentConsecutive,
                bestConsecutive: bestConsecutive,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$FocusChainRecordsTable, FocusChainRecord>(table),
                  BaseReferences<
                    _$PactaDatabase,
                    $FocusChainRecordsTable,
                    FocusChainRecord
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$FocusChainRecordsTableProcessedTableManager =
    ProcessedTableManager<
      _$PactaDatabase,
      $FocusChainRecordsTable,
      FocusChainRecord,
      $$FocusChainRecordsTableFilterComposer,
      $$FocusChainRecordsTableOrderingComposer,
      $$FocusChainRecordsTableAnnotationComposer,
      $$FocusChainRecordsTableCreateCompanionBuilder,
      $$FocusChainRecordsTableUpdateCompanionBuilder,
      (
        FocusChainRecord,
        BaseReferences<
          _$PactaDatabase,
          $FocusChainRecordsTable,
          FocusChainRecord
        >,
      ),
      FocusChainRecord,
      PrefetchHooks Function()
    >;
typedef $$FocusPreferencesTableCreateCompanionBuilder =
    FocusPreferencesCompanion Function({
      required String userId,
      required String lastMode,
      Value<String?> displayTimeZoneId,
      Value<int> rowid,
    });
typedef $$FocusPreferencesTableUpdateCompanionBuilder =
    FocusPreferencesCompanion Function({
      Value<String> userId,
      Value<String> lastMode,
      Value<String?> displayTimeZoneId,
      Value<int> rowid,
    });

class $$FocusPreferencesTableFilterComposer
    extends Composer<_$PactaDatabase, $FocusPreferencesTable> {
  $$FocusPreferencesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get userId => $composableBuilder(
    column: $table.userId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get lastMode => $composableBuilder(
    column: $table.lastMode,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get displayTimeZoneId => $composableBuilder(
    column: $table.displayTimeZoneId,
    builder: (column) => ColumnFilters(column),
  );
}

class $$FocusPreferencesTableOrderingComposer
    extends Composer<_$PactaDatabase, $FocusPreferencesTable> {
  $$FocusPreferencesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get userId => $composableBuilder(
    column: $table.userId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get lastMode => $composableBuilder(
    column: $table.lastMode,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get displayTimeZoneId => $composableBuilder(
    column: $table.displayTimeZoneId,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$FocusPreferencesTableAnnotationComposer
    extends Composer<_$PactaDatabase, $FocusPreferencesTable> {
  $$FocusPreferencesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get userId =>
      $composableBuilder(column: $table.userId, builder: (column) => column);

  GeneratedColumn<String> get lastMode =>
      $composableBuilder(column: $table.lastMode, builder: (column) => column);

  GeneratedColumn<String> get displayTimeZoneId => $composableBuilder(
    column: $table.displayTimeZoneId,
    builder: (column) => column,
  );
}

class $$FocusPreferencesTableTableManager
    extends
        RootTableManager<
          _$PactaDatabase,
          $FocusPreferencesTable,
          FocusPreference,
          $$FocusPreferencesTableFilterComposer,
          $$FocusPreferencesTableOrderingComposer,
          $$FocusPreferencesTableAnnotationComposer,
          $$FocusPreferencesTableCreateCompanionBuilder,
          $$FocusPreferencesTableUpdateCompanionBuilder,
          (
            FocusPreference,
            BaseReferences<
              _$PactaDatabase,
              $FocusPreferencesTable,
              FocusPreference
            >,
          ),
          FocusPreference,
          PrefetchHooks Function()
        > {
  $$FocusPreferencesTableTableManager(
    _$PactaDatabase db,
    $FocusPreferencesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$FocusPreferencesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$FocusPreferencesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$FocusPreferencesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> userId = const Value.absent(),
                Value<String> lastMode = const Value.absent(),
                Value<String?> displayTimeZoneId = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => FocusPreferencesCompanion(
                userId: userId,
                lastMode: lastMode,
                displayTimeZoneId: displayTimeZoneId,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String userId,
                required String lastMode,
                Value<String?> displayTimeZoneId = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => FocusPreferencesCompanion.insert(
                userId: userId,
                lastMode: lastMode,
                displayTimeZoneId: displayTimeZoneId,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$FocusPreferencesTable, FocusPreference>(table),
                  BaseReferences<
                    _$PactaDatabase,
                    $FocusPreferencesTable,
                    FocusPreference
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$FocusPreferencesTableProcessedTableManager =
    ProcessedTableManager<
      _$PactaDatabase,
      $FocusPreferencesTable,
      FocusPreference,
      $$FocusPreferencesTableFilterComposer,
      $$FocusPreferencesTableOrderingComposer,
      $$FocusPreferencesTableAnnotationComposer,
      $$FocusPreferencesTableCreateCompanionBuilder,
      $$FocusPreferencesTableUpdateCompanionBuilder,
      (
        FocusPreference,
        BaseReferences<
          _$PactaDatabase,
          $FocusPreferencesTable,
          FocusPreference
        >,
      ),
      FocusPreference,
      PrefetchHooks Function()
    >;
typedef $$ChainSignalsTableCreateCompanionBuilder =
    ChainSignalsCompanion Function({
      required String userId,
      Value<String> appointmentTriggerSignal,
      Value<String> eliteFocusMarker,
      Value<String> regularFocusMarker,
      required DateTime updatedAt,
      Value<int> rowid,
    });
typedef $$ChainSignalsTableUpdateCompanionBuilder =
    ChainSignalsCompanion Function({
      Value<String> userId,
      Value<String> appointmentTriggerSignal,
      Value<String> eliteFocusMarker,
      Value<String> regularFocusMarker,
      Value<DateTime> updatedAt,
      Value<int> rowid,
    });

class $$ChainSignalsTableFilterComposer
    extends Composer<_$PactaDatabase, $ChainSignalsTable> {
  $$ChainSignalsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get userId => $composableBuilder(
    column: $table.userId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get appointmentTriggerSignal => $composableBuilder(
    column: $table.appointmentTriggerSignal,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get eliteFocusMarker => $composableBuilder(
    column: $table.eliteFocusMarker,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get regularFocusMarker => $composableBuilder(
    column: $table.regularFocusMarker,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$ChainSignalsTableOrderingComposer
    extends Composer<_$PactaDatabase, $ChainSignalsTable> {
  $$ChainSignalsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get userId => $composableBuilder(
    column: $table.userId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get appointmentTriggerSignal => $composableBuilder(
    column: $table.appointmentTriggerSignal,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get eliteFocusMarker => $composableBuilder(
    column: $table.eliteFocusMarker,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get regularFocusMarker => $composableBuilder(
    column: $table.regularFocusMarker,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$ChainSignalsTableAnnotationComposer
    extends Composer<_$PactaDatabase, $ChainSignalsTable> {
  $$ChainSignalsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get userId =>
      $composableBuilder(column: $table.userId, builder: (column) => column);

  GeneratedColumn<String> get appointmentTriggerSignal => $composableBuilder(
    column: $table.appointmentTriggerSignal,
    builder: (column) => column,
  );

  GeneratedColumn<String> get eliteFocusMarker => $composableBuilder(
    column: $table.eliteFocusMarker,
    builder: (column) => column,
  );

  GeneratedColumn<String> get regularFocusMarker => $composableBuilder(
    column: $table.regularFocusMarker,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$ChainSignalsTableTableManager
    extends
        RootTableManager<
          _$PactaDatabase,
          $ChainSignalsTable,
          ChainSignal,
          $$ChainSignalsTableFilterComposer,
          $$ChainSignalsTableOrderingComposer,
          $$ChainSignalsTableAnnotationComposer,
          $$ChainSignalsTableCreateCompanionBuilder,
          $$ChainSignalsTableUpdateCompanionBuilder,
          (
            ChainSignal,
            BaseReferences<_$PactaDatabase, $ChainSignalsTable, ChainSignal>,
          ),
          ChainSignal,
          PrefetchHooks Function()
        > {
  $$ChainSignalsTableTableManager(_$PactaDatabase db, $ChainSignalsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ChainSignalsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ChainSignalsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ChainSignalsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> userId = const Value.absent(),
                Value<String> appointmentTriggerSignal = const Value.absent(),
                Value<String> eliteFocusMarker = const Value.absent(),
                Value<String> regularFocusMarker = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ChainSignalsCompanion(
                userId: userId,
                appointmentTriggerSignal: appointmentTriggerSignal,
                eliteFocusMarker: eliteFocusMarker,
                regularFocusMarker: regularFocusMarker,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String userId,
                Value<String> appointmentTriggerSignal = const Value.absent(),
                Value<String> eliteFocusMarker = const Value.absent(),
                Value<String> regularFocusMarker = const Value.absent(),
                required DateTime updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => ChainSignalsCompanion.insert(
                userId: userId,
                appointmentTriggerSignal: appointmentTriggerSignal,
                eliteFocusMarker: eliteFocusMarker,
                regularFocusMarker: regularFocusMarker,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$ChainSignalsTable, ChainSignal>(table),
                  BaseReferences<
                    _$PactaDatabase,
                    $ChainSignalsTable,
                    ChainSignal
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$ChainSignalsTableProcessedTableManager =
    ProcessedTableManager<
      _$PactaDatabase,
      $ChainSignalsTable,
      ChainSignal,
      $$ChainSignalsTableFilterComposer,
      $$ChainSignalsTableOrderingComposer,
      $$ChainSignalsTableAnnotationComposer,
      $$ChainSignalsTableCreateCompanionBuilder,
      $$ChainSignalsTableUpdateCompanionBuilder,
      (
        ChainSignal,
        BaseReferences<_$PactaDatabase, $ChainSignalsTable, ChainSignal>,
      ),
      ChainSignal,
      PrefetchHooks Function()
    >;
typedef $$FocusPrecedentRulesTableCreateCompanionBuilder =
    FocusPrecedentRulesCompanion Function({
      required String userId,
      required String id,
      required String ruleText,
      required DateTime createdAt,
      required DateTime updatedAt,
      Value<DateTime?> deletedAt,
      Value<int> rowid,
    });
typedef $$FocusPrecedentRulesTableUpdateCompanionBuilder =
    FocusPrecedentRulesCompanion Function({
      Value<String> userId,
      Value<String> id,
      Value<String> ruleText,
      Value<DateTime> createdAt,
      Value<DateTime> updatedAt,
      Value<DateTime?> deletedAt,
      Value<int> rowid,
    });

class $$FocusPrecedentRulesTableFilterComposer
    extends Composer<_$PactaDatabase, $FocusPrecedentRulesTable> {
  $$FocusPrecedentRulesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get userId => $composableBuilder(
    column: $table.userId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get ruleText => $composableBuilder(
    column: $table.ruleText,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$FocusPrecedentRulesTableOrderingComposer
    extends Composer<_$PactaDatabase, $FocusPrecedentRulesTable> {
  $$FocusPrecedentRulesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get userId => $composableBuilder(
    column: $table.userId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get ruleText => $composableBuilder(
    column: $table.ruleText,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$FocusPrecedentRulesTableAnnotationComposer
    extends Composer<_$PactaDatabase, $FocusPrecedentRulesTable> {
  $$FocusPrecedentRulesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get userId =>
      $composableBuilder(column: $table.userId, builder: (column) => column);

  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get ruleText =>
      $composableBuilder(column: $table.ruleText, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumn<DateTime> get deletedAt =>
      $composableBuilder(column: $table.deletedAt, builder: (column) => column);
}

class $$FocusPrecedentRulesTableTableManager
    extends
        RootTableManager<
          _$PactaDatabase,
          $FocusPrecedentRulesTable,
          FocusPrecedentRule,
          $$FocusPrecedentRulesTableFilterComposer,
          $$FocusPrecedentRulesTableOrderingComposer,
          $$FocusPrecedentRulesTableAnnotationComposer,
          $$FocusPrecedentRulesTableCreateCompanionBuilder,
          $$FocusPrecedentRulesTableUpdateCompanionBuilder,
          (
            FocusPrecedentRule,
            BaseReferences<
              _$PactaDatabase,
              $FocusPrecedentRulesTable,
              FocusPrecedentRule
            >,
          ),
          FocusPrecedentRule,
          PrefetchHooks Function()
        > {
  $$FocusPrecedentRulesTableTableManager(
    _$PactaDatabase db,
    $FocusPrecedentRulesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$FocusPrecedentRulesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$FocusPrecedentRulesTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$FocusPrecedentRulesTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> userId = const Value.absent(),
                Value<String> id = const Value.absent(),
                Value<String> ruleText = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<DateTime?> deletedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => FocusPrecedentRulesCompanion(
                userId: userId,
                id: id,
                ruleText: ruleText,
                createdAt: createdAt,
                updatedAt: updatedAt,
                deletedAt: deletedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String userId,
                required String id,
                required String ruleText,
                required DateTime createdAt,
                required DateTime updatedAt,
                Value<DateTime?> deletedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => FocusPrecedentRulesCompanion.insert(
                userId: userId,
                id: id,
                ruleText: ruleText,
                createdAt: createdAt,
                updatedAt: updatedAt,
                deletedAt: deletedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$FocusPrecedentRulesTable, FocusPrecedentRule>(
                    table,
                  ),
                  BaseReferences<
                    _$PactaDatabase,
                    $FocusPrecedentRulesTable,
                    FocusPrecedentRule
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$FocusPrecedentRulesTableProcessedTableManager =
    ProcessedTableManager<
      _$PactaDatabase,
      $FocusPrecedentRulesTable,
      FocusPrecedentRule,
      $$FocusPrecedentRulesTableFilterComposer,
      $$FocusPrecedentRulesTableOrderingComposer,
      $$FocusPrecedentRulesTableAnnotationComposer,
      $$FocusPrecedentRulesTableCreateCompanionBuilder,
      $$FocusPrecedentRulesTableUpdateCompanionBuilder,
      (
        FocusPrecedentRule,
        BaseReferences<
          _$PactaDatabase,
          $FocusPrecedentRulesTable,
          FocusPrecedentRule
        >,
      ),
      FocusPrecedentRule,
      PrefetchHooks Function()
    >;
typedef $$FocusAppointmentsTableCreateCompanionBuilder =
    FocusAppointmentsCompanion Function({
      required String userId,
      required String id,
      required String taskId,
      required String mode,
      required int durationSeconds,
      required DateTime startedAt,
      required DateTime endsAt,
      required String status,
      Value<DateTime?> settledAt,
      Value<String?> sessionId,
      Value<String?> failureReason,
      required DateTime updatedAt,
      Value<String> reviewDisposition,
      Value<DateTime?> reviewDispositionUpdatedAt,
      Value<String?> configurationBasisSourceId,
      Value<int?> preparationSeconds,
      Value<int> rowid,
    });
typedef $$FocusAppointmentsTableUpdateCompanionBuilder =
    FocusAppointmentsCompanion Function({
      Value<String> userId,
      Value<String> id,
      Value<String> taskId,
      Value<String> mode,
      Value<int> durationSeconds,
      Value<DateTime> startedAt,
      Value<DateTime> endsAt,
      Value<String> status,
      Value<DateTime?> settledAt,
      Value<String?> sessionId,
      Value<String?> failureReason,
      Value<DateTime> updatedAt,
      Value<String> reviewDisposition,
      Value<DateTime?> reviewDispositionUpdatedAt,
      Value<String?> configurationBasisSourceId,
      Value<int?> preparationSeconds,
      Value<int> rowid,
    });

class $$FocusAppointmentsTableFilterComposer
    extends Composer<_$PactaDatabase, $FocusAppointmentsTable> {
  $$FocusAppointmentsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get userId => $composableBuilder(
    column: $table.userId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get taskId => $composableBuilder(
    column: $table.taskId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get mode => $composableBuilder(
    column: $table.mode,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get durationSeconds => $composableBuilder(
    column: $table.durationSeconds,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get startedAt => $composableBuilder(
    column: $table.startedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get endsAt => $composableBuilder(
    column: $table.endsAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get settledAt => $composableBuilder(
    column: $table.settledAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sessionId => $composableBuilder(
    column: $table.sessionId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get failureReason => $composableBuilder(
    column: $table.failureReason,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get reviewDisposition => $composableBuilder(
    column: $table.reviewDisposition,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get reviewDispositionUpdatedAt => $composableBuilder(
    column: $table.reviewDispositionUpdatedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get configurationBasisSourceId => $composableBuilder(
    column: $table.configurationBasisSourceId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get preparationSeconds => $composableBuilder(
    column: $table.preparationSeconds,
    builder: (column) => ColumnFilters(column),
  );
}

class $$FocusAppointmentsTableOrderingComposer
    extends Composer<_$PactaDatabase, $FocusAppointmentsTable> {
  $$FocusAppointmentsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get userId => $composableBuilder(
    column: $table.userId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get taskId => $composableBuilder(
    column: $table.taskId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get mode => $composableBuilder(
    column: $table.mode,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get durationSeconds => $composableBuilder(
    column: $table.durationSeconds,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get startedAt => $composableBuilder(
    column: $table.startedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get endsAt => $composableBuilder(
    column: $table.endsAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get settledAt => $composableBuilder(
    column: $table.settledAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sessionId => $composableBuilder(
    column: $table.sessionId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get failureReason => $composableBuilder(
    column: $table.failureReason,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get reviewDisposition => $composableBuilder(
    column: $table.reviewDisposition,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get reviewDispositionUpdatedAt =>
      $composableBuilder(
        column: $table.reviewDispositionUpdatedAt,
        builder: (column) => ColumnOrderings(column),
      );

  ColumnOrderings<String> get configurationBasisSourceId => $composableBuilder(
    column: $table.configurationBasisSourceId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get preparationSeconds => $composableBuilder(
    column: $table.preparationSeconds,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$FocusAppointmentsTableAnnotationComposer
    extends Composer<_$PactaDatabase, $FocusAppointmentsTable> {
  $$FocusAppointmentsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get userId =>
      $composableBuilder(column: $table.userId, builder: (column) => column);

  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get taskId =>
      $composableBuilder(column: $table.taskId, builder: (column) => column);

  GeneratedColumn<String> get mode =>
      $composableBuilder(column: $table.mode, builder: (column) => column);

  GeneratedColumn<int> get durationSeconds => $composableBuilder(
    column: $table.durationSeconds,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get startedAt =>
      $composableBuilder(column: $table.startedAt, builder: (column) => column);

  GeneratedColumn<DateTime> get endsAt =>
      $composableBuilder(column: $table.endsAt, builder: (column) => column);

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<DateTime> get settledAt =>
      $composableBuilder(column: $table.settledAt, builder: (column) => column);

  GeneratedColumn<String> get sessionId =>
      $composableBuilder(column: $table.sessionId, builder: (column) => column);

  GeneratedColumn<String> get failureReason => $composableBuilder(
    column: $table.failureReason,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumn<String> get reviewDisposition => $composableBuilder(
    column: $table.reviewDisposition,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get reviewDispositionUpdatedAt =>
      $composableBuilder(
        column: $table.reviewDispositionUpdatedAt,
        builder: (column) => column,
      );

  GeneratedColumn<String> get configurationBasisSourceId => $composableBuilder(
    column: $table.configurationBasisSourceId,
    builder: (column) => column,
  );

  GeneratedColumn<int> get preparationSeconds => $composableBuilder(
    column: $table.preparationSeconds,
    builder: (column) => column,
  );
}

class $$FocusAppointmentsTableTableManager
    extends
        RootTableManager<
          _$PactaDatabase,
          $FocusAppointmentsTable,
          FocusAppointment,
          $$FocusAppointmentsTableFilterComposer,
          $$FocusAppointmentsTableOrderingComposer,
          $$FocusAppointmentsTableAnnotationComposer,
          $$FocusAppointmentsTableCreateCompanionBuilder,
          $$FocusAppointmentsTableUpdateCompanionBuilder,
          (
            FocusAppointment,
            BaseReferences<
              _$PactaDatabase,
              $FocusAppointmentsTable,
              FocusAppointment
            >,
          ),
          FocusAppointment,
          PrefetchHooks Function()
        > {
  $$FocusAppointmentsTableTableManager(
    _$PactaDatabase db,
    $FocusAppointmentsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$FocusAppointmentsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$FocusAppointmentsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$FocusAppointmentsTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> userId = const Value.absent(),
                Value<String> id = const Value.absent(),
                Value<String> taskId = const Value.absent(),
                Value<String> mode = const Value.absent(),
                Value<int> durationSeconds = const Value.absent(),
                Value<DateTime> startedAt = const Value.absent(),
                Value<DateTime> endsAt = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<DateTime?> settledAt = const Value.absent(),
                Value<String?> sessionId = const Value.absent(),
                Value<String?> failureReason = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<String> reviewDisposition = const Value.absent(),
                Value<DateTime?> reviewDispositionUpdatedAt =
                    const Value.absent(),
                Value<String?> configurationBasisSourceId =
                    const Value.absent(),
                Value<int?> preparationSeconds = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => FocusAppointmentsCompanion(
                userId: userId,
                id: id,
                taskId: taskId,
                mode: mode,
                durationSeconds: durationSeconds,
                startedAt: startedAt,
                endsAt: endsAt,
                status: status,
                settledAt: settledAt,
                sessionId: sessionId,
                failureReason: failureReason,
                updatedAt: updatedAt,
                reviewDisposition: reviewDisposition,
                reviewDispositionUpdatedAt: reviewDispositionUpdatedAt,
                configurationBasisSourceId: configurationBasisSourceId,
                preparationSeconds: preparationSeconds,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String userId,
                required String id,
                required String taskId,
                required String mode,
                required int durationSeconds,
                required DateTime startedAt,
                required DateTime endsAt,
                required String status,
                Value<DateTime?> settledAt = const Value.absent(),
                Value<String?> sessionId = const Value.absent(),
                Value<String?> failureReason = const Value.absent(),
                required DateTime updatedAt,
                Value<String> reviewDisposition = const Value.absent(),
                Value<DateTime?> reviewDispositionUpdatedAt =
                    const Value.absent(),
                Value<String?> configurationBasisSourceId =
                    const Value.absent(),
                Value<int?> preparationSeconds = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => FocusAppointmentsCompanion.insert(
                userId: userId,
                id: id,
                taskId: taskId,
                mode: mode,
                durationSeconds: durationSeconds,
                startedAt: startedAt,
                endsAt: endsAt,
                status: status,
                settledAt: settledAt,
                sessionId: sessionId,
                failureReason: failureReason,
                updatedAt: updatedAt,
                reviewDisposition: reviewDisposition,
                reviewDispositionUpdatedAt: reviewDispositionUpdatedAt,
                configurationBasisSourceId: configurationBasisSourceId,
                preparationSeconds: preparationSeconds,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$FocusAppointmentsTable, FocusAppointment>(table),
                  BaseReferences<
                    _$PactaDatabase,
                    $FocusAppointmentsTable,
                    FocusAppointment
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$FocusAppointmentsTableProcessedTableManager =
    ProcessedTableManager<
      _$PactaDatabase,
      $FocusAppointmentsTable,
      FocusAppointment,
      $$FocusAppointmentsTableFilterComposer,
      $$FocusAppointmentsTableOrderingComposer,
      $$FocusAppointmentsTableAnnotationComposer,
      $$FocusAppointmentsTableCreateCompanionBuilder,
      $$FocusAppointmentsTableUpdateCompanionBuilder,
      (
        FocusAppointment,
        BaseReferences<
          _$PactaDatabase,
          $FocusAppointmentsTable,
          FocusAppointment
        >,
      ),
      FocusAppointment,
      PrefetchHooks Function()
    >;
typedef $$AppointmentChainRecordsTableCreateCompanionBuilder =
    AppointmentChainRecordsCompanion Function({
      required String userId,
      Value<int> currentConsecutive,
      Value<int> bestConsecutive,
      required DateTime updatedAt,
      Value<int> rowid,
    });
typedef $$AppointmentChainRecordsTableUpdateCompanionBuilder =
    AppointmentChainRecordsCompanion Function({
      Value<String> userId,
      Value<int> currentConsecutive,
      Value<int> bestConsecutive,
      Value<DateTime> updatedAt,
      Value<int> rowid,
    });

class $$AppointmentChainRecordsTableFilterComposer
    extends Composer<_$PactaDatabase, $AppointmentChainRecordsTable> {
  $$AppointmentChainRecordsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get userId => $composableBuilder(
    column: $table.userId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get currentConsecutive => $composableBuilder(
    column: $table.currentConsecutive,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get bestConsecutive => $composableBuilder(
    column: $table.bestConsecutive,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$AppointmentChainRecordsTableOrderingComposer
    extends Composer<_$PactaDatabase, $AppointmentChainRecordsTable> {
  $$AppointmentChainRecordsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get userId => $composableBuilder(
    column: $table.userId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get currentConsecutive => $composableBuilder(
    column: $table.currentConsecutive,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get bestConsecutive => $composableBuilder(
    column: $table.bestConsecutive,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$AppointmentChainRecordsTableAnnotationComposer
    extends Composer<_$PactaDatabase, $AppointmentChainRecordsTable> {
  $$AppointmentChainRecordsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get userId =>
      $composableBuilder(column: $table.userId, builder: (column) => column);

  GeneratedColumn<int> get currentConsecutive => $composableBuilder(
    column: $table.currentConsecutive,
    builder: (column) => column,
  );

  GeneratedColumn<int> get bestConsecutive => $composableBuilder(
    column: $table.bestConsecutive,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$AppointmentChainRecordsTableTableManager
    extends
        RootTableManager<
          _$PactaDatabase,
          $AppointmentChainRecordsTable,
          AppointmentChainRecord,
          $$AppointmentChainRecordsTableFilterComposer,
          $$AppointmentChainRecordsTableOrderingComposer,
          $$AppointmentChainRecordsTableAnnotationComposer,
          $$AppointmentChainRecordsTableCreateCompanionBuilder,
          $$AppointmentChainRecordsTableUpdateCompanionBuilder,
          (
            AppointmentChainRecord,
            BaseReferences<
              _$PactaDatabase,
              $AppointmentChainRecordsTable,
              AppointmentChainRecord
            >,
          ),
          AppointmentChainRecord,
          PrefetchHooks Function()
        > {
  $$AppointmentChainRecordsTableTableManager(
    _$PactaDatabase db,
    $AppointmentChainRecordsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$AppointmentChainRecordsTableFilterComposer(
                $db: db,
                $table: table,
              ),
          createOrderingComposer: () =>
              $$AppointmentChainRecordsTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$AppointmentChainRecordsTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> userId = const Value.absent(),
                Value<int> currentConsecutive = const Value.absent(),
                Value<int> bestConsecutive = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => AppointmentChainRecordsCompanion(
                userId: userId,
                currentConsecutive: currentConsecutive,
                bestConsecutive: bestConsecutive,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String userId,
                Value<int> currentConsecutive = const Value.absent(),
                Value<int> bestConsecutive = const Value.absent(),
                required DateTime updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => AppointmentChainRecordsCompanion.insert(
                userId: userId,
                currentConsecutive: currentConsecutive,
                bestConsecutive: bestConsecutive,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<
                    $AppointmentChainRecordsTable,
                    AppointmentChainRecord
                  >(table),
                  BaseReferences<
                    _$PactaDatabase,
                    $AppointmentChainRecordsTable,
                    AppointmentChainRecord
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$AppointmentChainRecordsTableProcessedTableManager =
    ProcessedTableManager<
      _$PactaDatabase,
      $AppointmentChainRecordsTable,
      AppointmentChainRecord,
      $$AppointmentChainRecordsTableFilterComposer,
      $$AppointmentChainRecordsTableOrderingComposer,
      $$AppointmentChainRecordsTableAnnotationComposer,
      $$AppointmentChainRecordsTableCreateCompanionBuilder,
      $$AppointmentChainRecordsTableUpdateCompanionBuilder,
      (
        AppointmentChainRecord,
        BaseReferences<
          _$PactaDatabase,
          $AppointmentChainRecordsTable,
          AppointmentChainRecord
        >,
      ),
      AppointmentChainRecord,
      PrefetchHooks Function()
    >;
typedef $$FocusSourceDevicesTableCreateCompanionBuilder =
    FocusSourceDevicesCompanion Function({
      required String userId,
      required String deviceId,
      Value<int> rowid,
    });
typedef $$FocusSourceDevicesTableUpdateCompanionBuilder =
    FocusSourceDevicesCompanion Function({
      Value<String> userId,
      Value<String> deviceId,
      Value<int> rowid,
    });

class $$FocusSourceDevicesTableFilterComposer
    extends Composer<_$PactaDatabase, $FocusSourceDevicesTable> {
  $$FocusSourceDevicesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get userId => $composableBuilder(
    column: $table.userId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get deviceId => $composableBuilder(
    column: $table.deviceId,
    builder: (column) => ColumnFilters(column),
  );
}

class $$FocusSourceDevicesTableOrderingComposer
    extends Composer<_$PactaDatabase, $FocusSourceDevicesTable> {
  $$FocusSourceDevicesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get userId => $composableBuilder(
    column: $table.userId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get deviceId => $composableBuilder(
    column: $table.deviceId,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$FocusSourceDevicesTableAnnotationComposer
    extends Composer<_$PactaDatabase, $FocusSourceDevicesTable> {
  $$FocusSourceDevicesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get userId =>
      $composableBuilder(column: $table.userId, builder: (column) => column);

  GeneratedColumn<String> get deviceId =>
      $composableBuilder(column: $table.deviceId, builder: (column) => column);
}

class $$FocusSourceDevicesTableTableManager
    extends
        RootTableManager<
          _$PactaDatabase,
          $FocusSourceDevicesTable,
          FocusSourceDevice,
          $$FocusSourceDevicesTableFilterComposer,
          $$FocusSourceDevicesTableOrderingComposer,
          $$FocusSourceDevicesTableAnnotationComposer,
          $$FocusSourceDevicesTableCreateCompanionBuilder,
          $$FocusSourceDevicesTableUpdateCompanionBuilder,
          (
            FocusSourceDevice,
            BaseReferences<
              _$PactaDatabase,
              $FocusSourceDevicesTable,
              FocusSourceDevice
            >,
          ),
          FocusSourceDevice,
          PrefetchHooks Function()
        > {
  $$FocusSourceDevicesTableTableManager(
    _$PactaDatabase db,
    $FocusSourceDevicesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$FocusSourceDevicesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$FocusSourceDevicesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$FocusSourceDevicesTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> userId = const Value.absent(),
                Value<String> deviceId = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => FocusSourceDevicesCompanion(
                userId: userId,
                deviceId: deviceId,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String userId,
                required String deviceId,
                Value<int> rowid = const Value.absent(),
              }) => FocusSourceDevicesCompanion.insert(
                userId: userId,
                deviceId: deviceId,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$FocusSourceDevicesTable, FocusSourceDevice>(
                    table,
                  ),
                  BaseReferences<
                    _$PactaDatabase,
                    $FocusSourceDevicesTable,
                    FocusSourceDevice
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$FocusSourceDevicesTableProcessedTableManager =
    ProcessedTableManager<
      _$PactaDatabase,
      $FocusSourceDevicesTable,
      FocusSourceDevice,
      $$FocusSourceDevicesTableFilterComposer,
      $$FocusSourceDevicesTableOrderingComposer,
      $$FocusSourceDevicesTableAnnotationComposer,
      $$FocusSourceDevicesTableCreateCompanionBuilder,
      $$FocusSourceDevicesTableUpdateCompanionBuilder,
      (
        FocusSourceDevice,
        BaseReferences<
          _$PactaDatabase,
          $FocusSourceDevicesTable,
          FocusSourceDevice
        >,
      ),
      FocusSourceDevice,
      PrefetchHooks Function()
    >;
typedef $$FocusSyncSourcesTableCreateCompanionBuilder =
    FocusSyncSourcesCompanion Function({
      required String userId,
      required String sourceId,
      required String deviceId,
      required String entityType,
      required String entityId,
      Value<String?> parentSourceId,
      Value<String> parentSourceIds,
      required DateTime occurredAt,
      required String payload,
      Value<int> rowid,
    });
typedef $$FocusSyncSourcesTableUpdateCompanionBuilder =
    FocusSyncSourcesCompanion Function({
      Value<String> userId,
      Value<String> sourceId,
      Value<String> deviceId,
      Value<String> entityType,
      Value<String> entityId,
      Value<String?> parentSourceId,
      Value<String> parentSourceIds,
      Value<DateTime> occurredAt,
      Value<String> payload,
      Value<int> rowid,
    });

class $$FocusSyncSourcesTableFilterComposer
    extends Composer<_$PactaDatabase, $FocusSyncSourcesTable> {
  $$FocusSyncSourcesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get userId => $composableBuilder(
    column: $table.userId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sourceId => $composableBuilder(
    column: $table.sourceId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get deviceId => $composableBuilder(
    column: $table.deviceId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get entityType => $composableBuilder(
    column: $table.entityType,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get entityId => $composableBuilder(
    column: $table.entityId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get parentSourceId => $composableBuilder(
    column: $table.parentSourceId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get parentSourceIds => $composableBuilder(
    column: $table.parentSourceIds,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get occurredAt => $composableBuilder(
    column: $table.occurredAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get payload => $composableBuilder(
    column: $table.payload,
    builder: (column) => ColumnFilters(column),
  );
}

class $$FocusSyncSourcesTableOrderingComposer
    extends Composer<_$PactaDatabase, $FocusSyncSourcesTable> {
  $$FocusSyncSourcesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get userId => $composableBuilder(
    column: $table.userId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sourceId => $composableBuilder(
    column: $table.sourceId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get deviceId => $composableBuilder(
    column: $table.deviceId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get entityType => $composableBuilder(
    column: $table.entityType,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get entityId => $composableBuilder(
    column: $table.entityId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get parentSourceId => $composableBuilder(
    column: $table.parentSourceId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get parentSourceIds => $composableBuilder(
    column: $table.parentSourceIds,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get occurredAt => $composableBuilder(
    column: $table.occurredAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get payload => $composableBuilder(
    column: $table.payload,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$FocusSyncSourcesTableAnnotationComposer
    extends Composer<_$PactaDatabase, $FocusSyncSourcesTable> {
  $$FocusSyncSourcesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get userId =>
      $composableBuilder(column: $table.userId, builder: (column) => column);

  GeneratedColumn<String> get sourceId =>
      $composableBuilder(column: $table.sourceId, builder: (column) => column);

  GeneratedColumn<String> get deviceId =>
      $composableBuilder(column: $table.deviceId, builder: (column) => column);

  GeneratedColumn<String> get entityType => $composableBuilder(
    column: $table.entityType,
    builder: (column) => column,
  );

  GeneratedColumn<String> get entityId =>
      $composableBuilder(column: $table.entityId, builder: (column) => column);

  GeneratedColumn<String> get parentSourceId => $composableBuilder(
    column: $table.parentSourceId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get parentSourceIds => $composableBuilder(
    column: $table.parentSourceIds,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get occurredAt => $composableBuilder(
    column: $table.occurredAt,
    builder: (column) => column,
  );

  GeneratedColumn<String> get payload =>
      $composableBuilder(column: $table.payload, builder: (column) => column);
}

class $$FocusSyncSourcesTableTableManager
    extends
        RootTableManager<
          _$PactaDatabase,
          $FocusSyncSourcesTable,
          FocusSyncSource,
          $$FocusSyncSourcesTableFilterComposer,
          $$FocusSyncSourcesTableOrderingComposer,
          $$FocusSyncSourcesTableAnnotationComposer,
          $$FocusSyncSourcesTableCreateCompanionBuilder,
          $$FocusSyncSourcesTableUpdateCompanionBuilder,
          (
            FocusSyncSource,
            BaseReferences<
              _$PactaDatabase,
              $FocusSyncSourcesTable,
              FocusSyncSource
            >,
          ),
          FocusSyncSource,
          PrefetchHooks Function()
        > {
  $$FocusSyncSourcesTableTableManager(
    _$PactaDatabase db,
    $FocusSyncSourcesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$FocusSyncSourcesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$FocusSyncSourcesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$FocusSyncSourcesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> userId = const Value.absent(),
                Value<String> sourceId = const Value.absent(),
                Value<String> deviceId = const Value.absent(),
                Value<String> entityType = const Value.absent(),
                Value<String> entityId = const Value.absent(),
                Value<String?> parentSourceId = const Value.absent(),
                Value<String> parentSourceIds = const Value.absent(),
                Value<DateTime> occurredAt = const Value.absent(),
                Value<String> payload = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => FocusSyncSourcesCompanion(
                userId: userId,
                sourceId: sourceId,
                deviceId: deviceId,
                entityType: entityType,
                entityId: entityId,
                parentSourceId: parentSourceId,
                parentSourceIds: parentSourceIds,
                occurredAt: occurredAt,
                payload: payload,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String userId,
                required String sourceId,
                required String deviceId,
                required String entityType,
                required String entityId,
                Value<String?> parentSourceId = const Value.absent(),
                Value<String> parentSourceIds = const Value.absent(),
                required DateTime occurredAt,
                required String payload,
                Value<int> rowid = const Value.absent(),
              }) => FocusSyncSourcesCompanion.insert(
                userId: userId,
                sourceId: sourceId,
                deviceId: deviceId,
                entityType: entityType,
                entityId: entityId,
                parentSourceId: parentSourceId,
                parentSourceIds: parentSourceIds,
                occurredAt: occurredAt,
                payload: payload,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$FocusSyncSourcesTable, FocusSyncSource>(table),
                  BaseReferences<
                    _$PactaDatabase,
                    $FocusSyncSourcesTable,
                    FocusSyncSource
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$FocusSyncSourcesTableProcessedTableManager =
    ProcessedTableManager<
      _$PactaDatabase,
      $FocusSyncSourcesTable,
      FocusSyncSource,
      $$FocusSyncSourcesTableFilterComposer,
      $$FocusSyncSourcesTableOrderingComposer,
      $$FocusSyncSourcesTableAnnotationComposer,
      $$FocusSyncSourcesTableCreateCompanionBuilder,
      $$FocusSyncSourcesTableUpdateCompanionBuilder,
      (
        FocusSyncSource,
        BaseReferences<
          _$PactaDatabase,
          $FocusSyncSourcesTable,
          FocusSyncSource
        >,
      ),
      FocusSyncSource,
      PrefetchHooks Function()
    >;
typedef $$LocalCalendarSourcesTableCreateCompanionBuilder =
    LocalCalendarSourcesCompanion Function({
      required String userId,
      required String sourceId,
      required String displayName,
      required String timeZoneId,
      Value<String?> localCalendarId,
      Value<bool> isSelected,
      Value<bool> isStale,
      Value<bool> isDeleted,
      required DateTime updatedAt,
      Value<int> rowid,
    });
typedef $$LocalCalendarSourcesTableUpdateCompanionBuilder =
    LocalCalendarSourcesCompanion Function({
      Value<String> userId,
      Value<String> sourceId,
      Value<String> displayName,
      Value<String> timeZoneId,
      Value<String?> localCalendarId,
      Value<bool> isSelected,
      Value<bool> isStale,
      Value<bool> isDeleted,
      Value<DateTime> updatedAt,
      Value<int> rowid,
    });

class $$LocalCalendarSourcesTableFilterComposer
    extends Composer<_$PactaDatabase, $LocalCalendarSourcesTable> {
  $$LocalCalendarSourcesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get userId => $composableBuilder(
    column: $table.userId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sourceId => $composableBuilder(
    column: $table.sourceId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get displayName => $composableBuilder(
    column: $table.displayName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get timeZoneId => $composableBuilder(
    column: $table.timeZoneId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get localCalendarId => $composableBuilder(
    column: $table.localCalendarId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isSelected => $composableBuilder(
    column: $table.isSelected,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isStale => $composableBuilder(
    column: $table.isStale,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isDeleted => $composableBuilder(
    column: $table.isDeleted,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$LocalCalendarSourcesTableOrderingComposer
    extends Composer<_$PactaDatabase, $LocalCalendarSourcesTable> {
  $$LocalCalendarSourcesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get userId => $composableBuilder(
    column: $table.userId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sourceId => $composableBuilder(
    column: $table.sourceId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get displayName => $composableBuilder(
    column: $table.displayName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get timeZoneId => $composableBuilder(
    column: $table.timeZoneId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get localCalendarId => $composableBuilder(
    column: $table.localCalendarId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isSelected => $composableBuilder(
    column: $table.isSelected,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isStale => $composableBuilder(
    column: $table.isStale,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isDeleted => $composableBuilder(
    column: $table.isDeleted,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$LocalCalendarSourcesTableAnnotationComposer
    extends Composer<_$PactaDatabase, $LocalCalendarSourcesTable> {
  $$LocalCalendarSourcesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get userId =>
      $composableBuilder(column: $table.userId, builder: (column) => column);

  GeneratedColumn<String> get sourceId =>
      $composableBuilder(column: $table.sourceId, builder: (column) => column);

  GeneratedColumn<String> get displayName => $composableBuilder(
    column: $table.displayName,
    builder: (column) => column,
  );

  GeneratedColumn<String> get timeZoneId => $composableBuilder(
    column: $table.timeZoneId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get localCalendarId => $composableBuilder(
    column: $table.localCalendarId,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get isSelected => $composableBuilder(
    column: $table.isSelected,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get isStale =>
      $composableBuilder(column: $table.isStale, builder: (column) => column);

  GeneratedColumn<bool> get isDeleted =>
      $composableBuilder(column: $table.isDeleted, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$LocalCalendarSourcesTableTableManager
    extends
        RootTableManager<
          _$PactaDatabase,
          $LocalCalendarSourcesTable,
          LocalCalendarSource,
          $$LocalCalendarSourcesTableFilterComposer,
          $$LocalCalendarSourcesTableOrderingComposer,
          $$LocalCalendarSourcesTableAnnotationComposer,
          $$LocalCalendarSourcesTableCreateCompanionBuilder,
          $$LocalCalendarSourcesTableUpdateCompanionBuilder,
          (
            LocalCalendarSource,
            BaseReferences<
              _$PactaDatabase,
              $LocalCalendarSourcesTable,
              LocalCalendarSource
            >,
          ),
          LocalCalendarSource,
          PrefetchHooks Function()
        > {
  $$LocalCalendarSourcesTableTableManager(
    _$PactaDatabase db,
    $LocalCalendarSourcesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$LocalCalendarSourcesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$LocalCalendarSourcesTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$LocalCalendarSourcesTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> userId = const Value.absent(),
                Value<String> sourceId = const Value.absent(),
                Value<String> displayName = const Value.absent(),
                Value<String> timeZoneId = const Value.absent(),
                Value<String?> localCalendarId = const Value.absent(),
                Value<bool> isSelected = const Value.absent(),
                Value<bool> isStale = const Value.absent(),
                Value<bool> isDeleted = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LocalCalendarSourcesCompanion(
                userId: userId,
                sourceId: sourceId,
                displayName: displayName,
                timeZoneId: timeZoneId,
                localCalendarId: localCalendarId,
                isSelected: isSelected,
                isStale: isStale,
                isDeleted: isDeleted,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String userId,
                required String sourceId,
                required String displayName,
                required String timeZoneId,
                Value<String?> localCalendarId = const Value.absent(),
                Value<bool> isSelected = const Value.absent(),
                Value<bool> isStale = const Value.absent(),
                Value<bool> isDeleted = const Value.absent(),
                required DateTime updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => LocalCalendarSourcesCompanion.insert(
                userId: userId,
                sourceId: sourceId,
                displayName: displayName,
                timeZoneId: timeZoneId,
                localCalendarId: localCalendarId,
                isSelected: isSelected,
                isStale: isStale,
                isDeleted: isDeleted,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$LocalCalendarSourcesTable, LocalCalendarSource>(
                    table,
                  ),
                  BaseReferences<
                    _$PactaDatabase,
                    $LocalCalendarSourcesTable,
                    LocalCalendarSource
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$LocalCalendarSourcesTableProcessedTableManager =
    ProcessedTableManager<
      _$PactaDatabase,
      $LocalCalendarSourcesTable,
      LocalCalendarSource,
      $$LocalCalendarSourcesTableFilterComposer,
      $$LocalCalendarSourcesTableOrderingComposer,
      $$LocalCalendarSourcesTableAnnotationComposer,
      $$LocalCalendarSourcesTableCreateCompanionBuilder,
      $$LocalCalendarSourcesTableUpdateCompanionBuilder,
      (
        LocalCalendarSource,
        BaseReferences<
          _$PactaDatabase,
          $LocalCalendarSourcesTable,
          LocalCalendarSource
        >,
      ),
      LocalCalendarSource,
      PrefetchHooks Function()
    >;
typedef $$LocalCalendarBlocksTableCreateCompanionBuilder =
    LocalCalendarBlocksCompanion Function({
      required String userId,
      required String sourceId,
      required String sourceEventId,
      required String occurrenceId,
      required String eventIdentity,
      required String title,
      required DateTime startsAt,
      required DateTime endsAt,
      Value<bool> allDay,
      Value<String?> allDayStartDate,
      Value<String?> allDayEndDateExclusive,
      required String availability,
      required String timeZoneId,
      required DateTime updatedAt,
      Value<int> rowid,
    });
typedef $$LocalCalendarBlocksTableUpdateCompanionBuilder =
    LocalCalendarBlocksCompanion Function({
      Value<String> userId,
      Value<String> sourceId,
      Value<String> sourceEventId,
      Value<String> occurrenceId,
      Value<String> eventIdentity,
      Value<String> title,
      Value<DateTime> startsAt,
      Value<DateTime> endsAt,
      Value<bool> allDay,
      Value<String?> allDayStartDate,
      Value<String?> allDayEndDateExclusive,
      Value<String> availability,
      Value<String> timeZoneId,
      Value<DateTime> updatedAt,
      Value<int> rowid,
    });

class $$LocalCalendarBlocksTableFilterComposer
    extends Composer<_$PactaDatabase, $LocalCalendarBlocksTable> {
  $$LocalCalendarBlocksTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get userId => $composableBuilder(
    column: $table.userId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sourceId => $composableBuilder(
    column: $table.sourceId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sourceEventId => $composableBuilder(
    column: $table.sourceEventId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get occurrenceId => $composableBuilder(
    column: $table.occurrenceId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get eventIdentity => $composableBuilder(
    column: $table.eventIdentity,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get startsAt => $composableBuilder(
    column: $table.startsAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get endsAt => $composableBuilder(
    column: $table.endsAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get allDay => $composableBuilder(
    column: $table.allDay,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get allDayStartDate => $composableBuilder(
    column: $table.allDayStartDate,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get allDayEndDateExclusive => $composableBuilder(
    column: $table.allDayEndDateExclusive,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get availability => $composableBuilder(
    column: $table.availability,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get timeZoneId => $composableBuilder(
    column: $table.timeZoneId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$LocalCalendarBlocksTableOrderingComposer
    extends Composer<_$PactaDatabase, $LocalCalendarBlocksTable> {
  $$LocalCalendarBlocksTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get userId => $composableBuilder(
    column: $table.userId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sourceId => $composableBuilder(
    column: $table.sourceId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sourceEventId => $composableBuilder(
    column: $table.sourceEventId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get occurrenceId => $composableBuilder(
    column: $table.occurrenceId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get eventIdentity => $composableBuilder(
    column: $table.eventIdentity,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get startsAt => $composableBuilder(
    column: $table.startsAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get endsAt => $composableBuilder(
    column: $table.endsAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get allDay => $composableBuilder(
    column: $table.allDay,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get allDayStartDate => $composableBuilder(
    column: $table.allDayStartDate,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get allDayEndDateExclusive => $composableBuilder(
    column: $table.allDayEndDateExclusive,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get availability => $composableBuilder(
    column: $table.availability,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get timeZoneId => $composableBuilder(
    column: $table.timeZoneId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$LocalCalendarBlocksTableAnnotationComposer
    extends Composer<_$PactaDatabase, $LocalCalendarBlocksTable> {
  $$LocalCalendarBlocksTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get userId =>
      $composableBuilder(column: $table.userId, builder: (column) => column);

  GeneratedColumn<String> get sourceId =>
      $composableBuilder(column: $table.sourceId, builder: (column) => column);

  GeneratedColumn<String> get sourceEventId => $composableBuilder(
    column: $table.sourceEventId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get occurrenceId => $composableBuilder(
    column: $table.occurrenceId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get eventIdentity => $composableBuilder(
    column: $table.eventIdentity,
    builder: (column) => column,
  );

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<DateTime> get startsAt =>
      $composableBuilder(column: $table.startsAt, builder: (column) => column);

  GeneratedColumn<DateTime> get endsAt =>
      $composableBuilder(column: $table.endsAt, builder: (column) => column);

  GeneratedColumn<bool> get allDay =>
      $composableBuilder(column: $table.allDay, builder: (column) => column);

  GeneratedColumn<String> get allDayStartDate => $composableBuilder(
    column: $table.allDayStartDate,
    builder: (column) => column,
  );

  GeneratedColumn<String> get allDayEndDateExclusive => $composableBuilder(
    column: $table.allDayEndDateExclusive,
    builder: (column) => column,
  );

  GeneratedColumn<String> get availability => $composableBuilder(
    column: $table.availability,
    builder: (column) => column,
  );

  GeneratedColumn<String> get timeZoneId => $composableBuilder(
    column: $table.timeZoneId,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$LocalCalendarBlocksTableTableManager
    extends
        RootTableManager<
          _$PactaDatabase,
          $LocalCalendarBlocksTable,
          LocalCalendarBlock,
          $$LocalCalendarBlocksTableFilterComposer,
          $$LocalCalendarBlocksTableOrderingComposer,
          $$LocalCalendarBlocksTableAnnotationComposer,
          $$LocalCalendarBlocksTableCreateCompanionBuilder,
          $$LocalCalendarBlocksTableUpdateCompanionBuilder,
          (
            LocalCalendarBlock,
            BaseReferences<
              _$PactaDatabase,
              $LocalCalendarBlocksTable,
              LocalCalendarBlock
            >,
          ),
          LocalCalendarBlock,
          PrefetchHooks Function()
        > {
  $$LocalCalendarBlocksTableTableManager(
    _$PactaDatabase db,
    $LocalCalendarBlocksTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$LocalCalendarBlocksTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$LocalCalendarBlocksTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$LocalCalendarBlocksTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> userId = const Value.absent(),
                Value<String> sourceId = const Value.absent(),
                Value<String> sourceEventId = const Value.absent(),
                Value<String> occurrenceId = const Value.absent(),
                Value<String> eventIdentity = const Value.absent(),
                Value<String> title = const Value.absent(),
                Value<DateTime> startsAt = const Value.absent(),
                Value<DateTime> endsAt = const Value.absent(),
                Value<bool> allDay = const Value.absent(),
                Value<String?> allDayStartDate = const Value.absent(),
                Value<String?> allDayEndDateExclusive = const Value.absent(),
                Value<String> availability = const Value.absent(),
                Value<String> timeZoneId = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LocalCalendarBlocksCompanion(
                userId: userId,
                sourceId: sourceId,
                sourceEventId: sourceEventId,
                occurrenceId: occurrenceId,
                eventIdentity: eventIdentity,
                title: title,
                startsAt: startsAt,
                endsAt: endsAt,
                allDay: allDay,
                allDayStartDate: allDayStartDate,
                allDayEndDateExclusive: allDayEndDateExclusive,
                availability: availability,
                timeZoneId: timeZoneId,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String userId,
                required String sourceId,
                required String sourceEventId,
                required String occurrenceId,
                required String eventIdentity,
                required String title,
                required DateTime startsAt,
                required DateTime endsAt,
                Value<bool> allDay = const Value.absent(),
                Value<String?> allDayStartDate = const Value.absent(),
                Value<String?> allDayEndDateExclusive = const Value.absent(),
                required String availability,
                required String timeZoneId,
                required DateTime updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => LocalCalendarBlocksCompanion.insert(
                userId: userId,
                sourceId: sourceId,
                sourceEventId: sourceEventId,
                occurrenceId: occurrenceId,
                eventIdentity: eventIdentity,
                title: title,
                startsAt: startsAt,
                endsAt: endsAt,
                allDay: allDay,
                allDayStartDate: allDayStartDate,
                allDayEndDateExclusive: allDayEndDateExclusive,
                availability: availability,
                timeZoneId: timeZoneId,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$LocalCalendarBlocksTable, LocalCalendarBlock>(
                    table,
                  ),
                  BaseReferences<
                    _$PactaDatabase,
                    $LocalCalendarBlocksTable,
                    LocalCalendarBlock
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$LocalCalendarBlocksTableProcessedTableManager =
    ProcessedTableManager<
      _$PactaDatabase,
      $LocalCalendarBlocksTable,
      LocalCalendarBlock,
      $$LocalCalendarBlocksTableFilterComposer,
      $$LocalCalendarBlocksTableOrderingComposer,
      $$LocalCalendarBlocksTableAnnotationComposer,
      $$LocalCalendarBlocksTableCreateCompanionBuilder,
      $$LocalCalendarBlocksTableUpdateCompanionBuilder,
      (
        LocalCalendarBlock,
        BaseReferences<
          _$PactaDatabase,
          $LocalCalendarBlocksTable,
          LocalCalendarBlock
        >,
      ),
      LocalCalendarBlock,
      PrefetchHooks Function()
    >;
typedef $$LocalSchedulesTableCreateCompanionBuilder =
    LocalSchedulesCompanion Function({
      required String userId,
      required String id,
      required String title,
      Value<String> notes,
      required DateTime startsAt,
      required DateTime endsAt,
      Value<bool> allDay,
      Value<String?> allDayStartDate,
      Value<String?> allDayEndDateExclusive,
      Value<bool> isCompleted,
      Value<DateTime?> completedAt,
      Value<String?> taskId,
      Value<int?> reminderMinutesBefore,
      Value<String> origin,
      Value<String> sourceIds,
      Value<String> sourceNames,
      Value<String?> sourceEventId,
      Value<String?> occurrenceId,
      Value<String?> eventIdentity,
      Value<String?> recurrenceId,
      Value<String?> recurrenceSeriesId,
      Value<String?> recurrenceDate,
      Value<String?> recurrenceTimeZoneId,
      Value<int?> recurrenceStartMinutes,
      Value<bool> isRecurrenceException,
      Value<bool> isRecurrenceCancelled,
      Value<String?> nationalFocusCardId,
      required DateTime createdAt,
      required DateTime updatedAt,
      Value<int> rowid,
    });
typedef $$LocalSchedulesTableUpdateCompanionBuilder =
    LocalSchedulesCompanion Function({
      Value<String> userId,
      Value<String> id,
      Value<String> title,
      Value<String> notes,
      Value<DateTime> startsAt,
      Value<DateTime> endsAt,
      Value<bool> allDay,
      Value<String?> allDayStartDate,
      Value<String?> allDayEndDateExclusive,
      Value<bool> isCompleted,
      Value<DateTime?> completedAt,
      Value<String?> taskId,
      Value<int?> reminderMinutesBefore,
      Value<String> origin,
      Value<String> sourceIds,
      Value<String> sourceNames,
      Value<String?> sourceEventId,
      Value<String?> occurrenceId,
      Value<String?> eventIdentity,
      Value<String?> recurrenceId,
      Value<String?> recurrenceSeriesId,
      Value<String?> recurrenceDate,
      Value<String?> recurrenceTimeZoneId,
      Value<int?> recurrenceStartMinutes,
      Value<bool> isRecurrenceException,
      Value<bool> isRecurrenceCancelled,
      Value<String?> nationalFocusCardId,
      Value<DateTime> createdAt,
      Value<DateTime> updatedAt,
      Value<int> rowid,
    });

class $$LocalSchedulesTableFilterComposer
    extends Composer<_$PactaDatabase, $LocalSchedulesTable> {
  $$LocalSchedulesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get userId => $composableBuilder(
    column: $table.userId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get notes => $composableBuilder(
    column: $table.notes,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get startsAt => $composableBuilder(
    column: $table.startsAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get endsAt => $composableBuilder(
    column: $table.endsAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get allDay => $composableBuilder(
    column: $table.allDay,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get allDayStartDate => $composableBuilder(
    column: $table.allDayStartDate,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get allDayEndDateExclusive => $composableBuilder(
    column: $table.allDayEndDateExclusive,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isCompleted => $composableBuilder(
    column: $table.isCompleted,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get completedAt => $composableBuilder(
    column: $table.completedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get taskId => $composableBuilder(
    column: $table.taskId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get reminderMinutesBefore => $composableBuilder(
    column: $table.reminderMinutesBefore,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get origin => $composableBuilder(
    column: $table.origin,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sourceIds => $composableBuilder(
    column: $table.sourceIds,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sourceNames => $composableBuilder(
    column: $table.sourceNames,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sourceEventId => $composableBuilder(
    column: $table.sourceEventId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get occurrenceId => $composableBuilder(
    column: $table.occurrenceId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get eventIdentity => $composableBuilder(
    column: $table.eventIdentity,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get recurrenceId => $composableBuilder(
    column: $table.recurrenceId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get recurrenceSeriesId => $composableBuilder(
    column: $table.recurrenceSeriesId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get recurrenceDate => $composableBuilder(
    column: $table.recurrenceDate,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get recurrenceTimeZoneId => $composableBuilder(
    column: $table.recurrenceTimeZoneId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get recurrenceStartMinutes => $composableBuilder(
    column: $table.recurrenceStartMinutes,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isRecurrenceException => $composableBuilder(
    column: $table.isRecurrenceException,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isRecurrenceCancelled => $composableBuilder(
    column: $table.isRecurrenceCancelled,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get nationalFocusCardId => $composableBuilder(
    column: $table.nationalFocusCardId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$LocalSchedulesTableOrderingComposer
    extends Composer<_$PactaDatabase, $LocalSchedulesTable> {
  $$LocalSchedulesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get userId => $composableBuilder(
    column: $table.userId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get notes => $composableBuilder(
    column: $table.notes,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get startsAt => $composableBuilder(
    column: $table.startsAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get endsAt => $composableBuilder(
    column: $table.endsAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get allDay => $composableBuilder(
    column: $table.allDay,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get allDayStartDate => $composableBuilder(
    column: $table.allDayStartDate,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get allDayEndDateExclusive => $composableBuilder(
    column: $table.allDayEndDateExclusive,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isCompleted => $composableBuilder(
    column: $table.isCompleted,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get completedAt => $composableBuilder(
    column: $table.completedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get taskId => $composableBuilder(
    column: $table.taskId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get reminderMinutesBefore => $composableBuilder(
    column: $table.reminderMinutesBefore,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get origin => $composableBuilder(
    column: $table.origin,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sourceIds => $composableBuilder(
    column: $table.sourceIds,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sourceNames => $composableBuilder(
    column: $table.sourceNames,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sourceEventId => $composableBuilder(
    column: $table.sourceEventId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get occurrenceId => $composableBuilder(
    column: $table.occurrenceId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get eventIdentity => $composableBuilder(
    column: $table.eventIdentity,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get recurrenceId => $composableBuilder(
    column: $table.recurrenceId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get recurrenceSeriesId => $composableBuilder(
    column: $table.recurrenceSeriesId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get recurrenceDate => $composableBuilder(
    column: $table.recurrenceDate,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get recurrenceTimeZoneId => $composableBuilder(
    column: $table.recurrenceTimeZoneId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get recurrenceStartMinutes => $composableBuilder(
    column: $table.recurrenceStartMinutes,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isRecurrenceException => $composableBuilder(
    column: $table.isRecurrenceException,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isRecurrenceCancelled => $composableBuilder(
    column: $table.isRecurrenceCancelled,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get nationalFocusCardId => $composableBuilder(
    column: $table.nationalFocusCardId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$LocalSchedulesTableAnnotationComposer
    extends Composer<_$PactaDatabase, $LocalSchedulesTable> {
  $$LocalSchedulesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get userId =>
      $composableBuilder(column: $table.userId, builder: (column) => column);

  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<String> get notes =>
      $composableBuilder(column: $table.notes, builder: (column) => column);

  GeneratedColumn<DateTime> get startsAt =>
      $composableBuilder(column: $table.startsAt, builder: (column) => column);

  GeneratedColumn<DateTime> get endsAt =>
      $composableBuilder(column: $table.endsAt, builder: (column) => column);

  GeneratedColumn<bool> get allDay =>
      $composableBuilder(column: $table.allDay, builder: (column) => column);

  GeneratedColumn<String> get allDayStartDate => $composableBuilder(
    column: $table.allDayStartDate,
    builder: (column) => column,
  );

  GeneratedColumn<String> get allDayEndDateExclusive => $composableBuilder(
    column: $table.allDayEndDateExclusive,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get isCompleted => $composableBuilder(
    column: $table.isCompleted,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get completedAt => $composableBuilder(
    column: $table.completedAt,
    builder: (column) => column,
  );

  GeneratedColumn<String> get taskId =>
      $composableBuilder(column: $table.taskId, builder: (column) => column);

  GeneratedColumn<int> get reminderMinutesBefore => $composableBuilder(
    column: $table.reminderMinutesBefore,
    builder: (column) => column,
  );

  GeneratedColumn<String> get origin =>
      $composableBuilder(column: $table.origin, builder: (column) => column);

  GeneratedColumn<String> get sourceIds =>
      $composableBuilder(column: $table.sourceIds, builder: (column) => column);

  GeneratedColumn<String> get sourceNames => $composableBuilder(
    column: $table.sourceNames,
    builder: (column) => column,
  );

  GeneratedColumn<String> get sourceEventId => $composableBuilder(
    column: $table.sourceEventId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get occurrenceId => $composableBuilder(
    column: $table.occurrenceId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get eventIdentity => $composableBuilder(
    column: $table.eventIdentity,
    builder: (column) => column,
  );

  GeneratedColumn<String> get recurrenceId => $composableBuilder(
    column: $table.recurrenceId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get recurrenceSeriesId => $composableBuilder(
    column: $table.recurrenceSeriesId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get recurrenceDate => $composableBuilder(
    column: $table.recurrenceDate,
    builder: (column) => column,
  );

  GeneratedColumn<String> get recurrenceTimeZoneId => $composableBuilder(
    column: $table.recurrenceTimeZoneId,
    builder: (column) => column,
  );

  GeneratedColumn<int> get recurrenceStartMinutes => $composableBuilder(
    column: $table.recurrenceStartMinutes,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get isRecurrenceException => $composableBuilder(
    column: $table.isRecurrenceException,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get isRecurrenceCancelled => $composableBuilder(
    column: $table.isRecurrenceCancelled,
    builder: (column) => column,
  );

  GeneratedColumn<String> get nationalFocusCardId => $composableBuilder(
    column: $table.nationalFocusCardId,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$LocalSchedulesTableTableManager
    extends
        RootTableManager<
          _$PactaDatabase,
          $LocalSchedulesTable,
          LocalSchedule,
          $$LocalSchedulesTableFilterComposer,
          $$LocalSchedulesTableOrderingComposer,
          $$LocalSchedulesTableAnnotationComposer,
          $$LocalSchedulesTableCreateCompanionBuilder,
          $$LocalSchedulesTableUpdateCompanionBuilder,
          (
            LocalSchedule,
            BaseReferences<
              _$PactaDatabase,
              $LocalSchedulesTable,
              LocalSchedule
            >,
          ),
          LocalSchedule,
          PrefetchHooks Function()
        > {
  $$LocalSchedulesTableTableManager(
    _$PactaDatabase db,
    $LocalSchedulesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$LocalSchedulesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$LocalSchedulesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$LocalSchedulesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> userId = const Value.absent(),
                Value<String> id = const Value.absent(),
                Value<String> title = const Value.absent(),
                Value<String> notes = const Value.absent(),
                Value<DateTime> startsAt = const Value.absent(),
                Value<DateTime> endsAt = const Value.absent(),
                Value<bool> allDay = const Value.absent(),
                Value<String?> allDayStartDate = const Value.absent(),
                Value<String?> allDayEndDateExclusive = const Value.absent(),
                Value<bool> isCompleted = const Value.absent(),
                Value<DateTime?> completedAt = const Value.absent(),
                Value<String?> taskId = const Value.absent(),
                Value<int?> reminderMinutesBefore = const Value.absent(),
                Value<String> origin = const Value.absent(),
                Value<String> sourceIds = const Value.absent(),
                Value<String> sourceNames = const Value.absent(),
                Value<String?> sourceEventId = const Value.absent(),
                Value<String?> occurrenceId = const Value.absent(),
                Value<String?> eventIdentity = const Value.absent(),
                Value<String?> recurrenceId = const Value.absent(),
                Value<String?> recurrenceSeriesId = const Value.absent(),
                Value<String?> recurrenceDate = const Value.absent(),
                Value<String?> recurrenceTimeZoneId = const Value.absent(),
                Value<int?> recurrenceStartMinutes = const Value.absent(),
                Value<bool> isRecurrenceException = const Value.absent(),
                Value<bool> isRecurrenceCancelled = const Value.absent(),
                Value<String?> nationalFocusCardId = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LocalSchedulesCompanion(
                userId: userId,
                id: id,
                title: title,
                notes: notes,
                startsAt: startsAt,
                endsAt: endsAt,
                allDay: allDay,
                allDayStartDate: allDayStartDate,
                allDayEndDateExclusive: allDayEndDateExclusive,
                isCompleted: isCompleted,
                completedAt: completedAt,
                taskId: taskId,
                reminderMinutesBefore: reminderMinutesBefore,
                origin: origin,
                sourceIds: sourceIds,
                sourceNames: sourceNames,
                sourceEventId: sourceEventId,
                occurrenceId: occurrenceId,
                eventIdentity: eventIdentity,
                recurrenceId: recurrenceId,
                recurrenceSeriesId: recurrenceSeriesId,
                recurrenceDate: recurrenceDate,
                recurrenceTimeZoneId: recurrenceTimeZoneId,
                recurrenceStartMinutes: recurrenceStartMinutes,
                isRecurrenceException: isRecurrenceException,
                isRecurrenceCancelled: isRecurrenceCancelled,
                nationalFocusCardId: nationalFocusCardId,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String userId,
                required String id,
                required String title,
                Value<String> notes = const Value.absent(),
                required DateTime startsAt,
                required DateTime endsAt,
                Value<bool> allDay = const Value.absent(),
                Value<String?> allDayStartDate = const Value.absent(),
                Value<String?> allDayEndDateExclusive = const Value.absent(),
                Value<bool> isCompleted = const Value.absent(),
                Value<DateTime?> completedAt = const Value.absent(),
                Value<String?> taskId = const Value.absent(),
                Value<int?> reminderMinutesBefore = const Value.absent(),
                Value<String> origin = const Value.absent(),
                Value<String> sourceIds = const Value.absent(),
                Value<String> sourceNames = const Value.absent(),
                Value<String?> sourceEventId = const Value.absent(),
                Value<String?> occurrenceId = const Value.absent(),
                Value<String?> eventIdentity = const Value.absent(),
                Value<String?> recurrenceId = const Value.absent(),
                Value<String?> recurrenceSeriesId = const Value.absent(),
                Value<String?> recurrenceDate = const Value.absent(),
                Value<String?> recurrenceTimeZoneId = const Value.absent(),
                Value<int?> recurrenceStartMinutes = const Value.absent(),
                Value<bool> isRecurrenceException = const Value.absent(),
                Value<bool> isRecurrenceCancelled = const Value.absent(),
                Value<String?> nationalFocusCardId = const Value.absent(),
                required DateTime createdAt,
                required DateTime updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => LocalSchedulesCompanion.insert(
                userId: userId,
                id: id,
                title: title,
                notes: notes,
                startsAt: startsAt,
                endsAt: endsAt,
                allDay: allDay,
                allDayStartDate: allDayStartDate,
                allDayEndDateExclusive: allDayEndDateExclusive,
                isCompleted: isCompleted,
                completedAt: completedAt,
                taskId: taskId,
                reminderMinutesBefore: reminderMinutesBefore,
                origin: origin,
                sourceIds: sourceIds,
                sourceNames: sourceNames,
                sourceEventId: sourceEventId,
                occurrenceId: occurrenceId,
                eventIdentity: eventIdentity,
                recurrenceId: recurrenceId,
                recurrenceSeriesId: recurrenceSeriesId,
                recurrenceDate: recurrenceDate,
                recurrenceTimeZoneId: recurrenceTimeZoneId,
                recurrenceStartMinutes: recurrenceStartMinutes,
                isRecurrenceException: isRecurrenceException,
                isRecurrenceCancelled: isRecurrenceCancelled,
                nationalFocusCardId: nationalFocusCardId,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$LocalSchedulesTable, LocalSchedule>(table),
                  BaseReferences<
                    _$PactaDatabase,
                    $LocalSchedulesTable,
                    LocalSchedule
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$LocalSchedulesTableProcessedTableManager =
    ProcessedTableManager<
      _$PactaDatabase,
      $LocalSchedulesTable,
      LocalSchedule,
      $$LocalSchedulesTableFilterComposer,
      $$LocalSchedulesTableOrderingComposer,
      $$LocalSchedulesTableAnnotationComposer,
      $$LocalSchedulesTableCreateCompanionBuilder,
      $$LocalSchedulesTableUpdateCompanionBuilder,
      (
        LocalSchedule,
        BaseReferences<_$PactaDatabase, $LocalSchedulesTable, LocalSchedule>,
      ),
      LocalSchedule,
      PrefetchHooks Function()
    >;
typedef $$LocalScheduleRecurrencesTableCreateCompanionBuilder =
    LocalScheduleRecurrencesCompanion Function({
      required String userId,
      required String id,
      required String frequency,
      Value<String> weekdays,
      required String firstDate,
      Value<String?> endDate,
      required String timeZoneId,
      Value<bool> allDay,
      Value<int> startMinutesOfDay,
      Value<int> durationMinutes,
      Value<int> daySpan,
      Value<int> shiftDays,
      Value<String> title,
      Value<String> notes,
      Value<String?> taskId,
      Value<int?> reminderMinutesBefore,
      Value<String?> nationalFocusCardId,
      required DateTime createdAt,
      required DateTime updatedAt,
      Value<int> rowid,
    });
typedef $$LocalScheduleRecurrencesTableUpdateCompanionBuilder =
    LocalScheduleRecurrencesCompanion Function({
      Value<String> userId,
      Value<String> id,
      Value<String> frequency,
      Value<String> weekdays,
      Value<String> firstDate,
      Value<String?> endDate,
      Value<String> timeZoneId,
      Value<bool> allDay,
      Value<int> startMinutesOfDay,
      Value<int> durationMinutes,
      Value<int> daySpan,
      Value<int> shiftDays,
      Value<String> title,
      Value<String> notes,
      Value<String?> taskId,
      Value<int?> reminderMinutesBefore,
      Value<String?> nationalFocusCardId,
      Value<DateTime> createdAt,
      Value<DateTime> updatedAt,
      Value<int> rowid,
    });

class $$LocalScheduleRecurrencesTableFilterComposer
    extends Composer<_$PactaDatabase, $LocalScheduleRecurrencesTable> {
  $$LocalScheduleRecurrencesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get userId => $composableBuilder(
    column: $table.userId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get frequency => $composableBuilder(
    column: $table.frequency,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get weekdays => $composableBuilder(
    column: $table.weekdays,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get firstDate => $composableBuilder(
    column: $table.firstDate,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get endDate => $composableBuilder(
    column: $table.endDate,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get timeZoneId => $composableBuilder(
    column: $table.timeZoneId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get allDay => $composableBuilder(
    column: $table.allDay,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get startMinutesOfDay => $composableBuilder(
    column: $table.startMinutesOfDay,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get durationMinutes => $composableBuilder(
    column: $table.durationMinutes,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get daySpan => $composableBuilder(
    column: $table.daySpan,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get shiftDays => $composableBuilder(
    column: $table.shiftDays,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get notes => $composableBuilder(
    column: $table.notes,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get taskId => $composableBuilder(
    column: $table.taskId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get reminderMinutesBefore => $composableBuilder(
    column: $table.reminderMinutesBefore,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get nationalFocusCardId => $composableBuilder(
    column: $table.nationalFocusCardId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$LocalScheduleRecurrencesTableOrderingComposer
    extends Composer<_$PactaDatabase, $LocalScheduleRecurrencesTable> {
  $$LocalScheduleRecurrencesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get userId => $composableBuilder(
    column: $table.userId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get frequency => $composableBuilder(
    column: $table.frequency,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get weekdays => $composableBuilder(
    column: $table.weekdays,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get firstDate => $composableBuilder(
    column: $table.firstDate,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get endDate => $composableBuilder(
    column: $table.endDate,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get timeZoneId => $composableBuilder(
    column: $table.timeZoneId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get allDay => $composableBuilder(
    column: $table.allDay,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get startMinutesOfDay => $composableBuilder(
    column: $table.startMinutesOfDay,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get durationMinutes => $composableBuilder(
    column: $table.durationMinutes,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get daySpan => $composableBuilder(
    column: $table.daySpan,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get shiftDays => $composableBuilder(
    column: $table.shiftDays,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get notes => $composableBuilder(
    column: $table.notes,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get taskId => $composableBuilder(
    column: $table.taskId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get reminderMinutesBefore => $composableBuilder(
    column: $table.reminderMinutesBefore,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get nationalFocusCardId => $composableBuilder(
    column: $table.nationalFocusCardId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$LocalScheduleRecurrencesTableAnnotationComposer
    extends Composer<_$PactaDatabase, $LocalScheduleRecurrencesTable> {
  $$LocalScheduleRecurrencesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get userId =>
      $composableBuilder(column: $table.userId, builder: (column) => column);

  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get frequency =>
      $composableBuilder(column: $table.frequency, builder: (column) => column);

  GeneratedColumn<String> get weekdays =>
      $composableBuilder(column: $table.weekdays, builder: (column) => column);

  GeneratedColumn<String> get firstDate =>
      $composableBuilder(column: $table.firstDate, builder: (column) => column);

  GeneratedColumn<String> get endDate =>
      $composableBuilder(column: $table.endDate, builder: (column) => column);

  GeneratedColumn<String> get timeZoneId => $composableBuilder(
    column: $table.timeZoneId,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get allDay =>
      $composableBuilder(column: $table.allDay, builder: (column) => column);

  GeneratedColumn<int> get startMinutesOfDay => $composableBuilder(
    column: $table.startMinutesOfDay,
    builder: (column) => column,
  );

  GeneratedColumn<int> get durationMinutes => $composableBuilder(
    column: $table.durationMinutes,
    builder: (column) => column,
  );

  GeneratedColumn<int> get daySpan =>
      $composableBuilder(column: $table.daySpan, builder: (column) => column);

  GeneratedColumn<int> get shiftDays =>
      $composableBuilder(column: $table.shiftDays, builder: (column) => column);

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<String> get notes =>
      $composableBuilder(column: $table.notes, builder: (column) => column);

  GeneratedColumn<String> get taskId =>
      $composableBuilder(column: $table.taskId, builder: (column) => column);

  GeneratedColumn<int> get reminderMinutesBefore => $composableBuilder(
    column: $table.reminderMinutesBefore,
    builder: (column) => column,
  );

  GeneratedColumn<String> get nationalFocusCardId => $composableBuilder(
    column: $table.nationalFocusCardId,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$LocalScheduleRecurrencesTableTableManager
    extends
        RootTableManager<
          _$PactaDatabase,
          $LocalScheduleRecurrencesTable,
          LocalScheduleRecurrence,
          $$LocalScheduleRecurrencesTableFilterComposer,
          $$LocalScheduleRecurrencesTableOrderingComposer,
          $$LocalScheduleRecurrencesTableAnnotationComposer,
          $$LocalScheduleRecurrencesTableCreateCompanionBuilder,
          $$LocalScheduleRecurrencesTableUpdateCompanionBuilder,
          (
            LocalScheduleRecurrence,
            BaseReferences<
              _$PactaDatabase,
              $LocalScheduleRecurrencesTable,
              LocalScheduleRecurrence
            >,
          ),
          LocalScheduleRecurrence,
          PrefetchHooks Function()
        > {
  $$LocalScheduleRecurrencesTableTableManager(
    _$PactaDatabase db,
    $LocalScheduleRecurrencesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$LocalScheduleRecurrencesTableFilterComposer(
                $db: db,
                $table: table,
              ),
          createOrderingComposer: () =>
              $$LocalScheduleRecurrencesTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$LocalScheduleRecurrencesTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> userId = const Value.absent(),
                Value<String> id = const Value.absent(),
                Value<String> frequency = const Value.absent(),
                Value<String> weekdays = const Value.absent(),
                Value<String> firstDate = const Value.absent(),
                Value<String?> endDate = const Value.absent(),
                Value<String> timeZoneId = const Value.absent(),
                Value<bool> allDay = const Value.absent(),
                Value<int> startMinutesOfDay = const Value.absent(),
                Value<int> durationMinutes = const Value.absent(),
                Value<int> daySpan = const Value.absent(),
                Value<int> shiftDays = const Value.absent(),
                Value<String> title = const Value.absent(),
                Value<String> notes = const Value.absent(),
                Value<String?> taskId = const Value.absent(),
                Value<int?> reminderMinutesBefore = const Value.absent(),
                Value<String?> nationalFocusCardId = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LocalScheduleRecurrencesCompanion(
                userId: userId,
                id: id,
                frequency: frequency,
                weekdays: weekdays,
                firstDate: firstDate,
                endDate: endDate,
                timeZoneId: timeZoneId,
                allDay: allDay,
                startMinutesOfDay: startMinutesOfDay,
                durationMinutes: durationMinutes,
                daySpan: daySpan,
                shiftDays: shiftDays,
                title: title,
                notes: notes,
                taskId: taskId,
                reminderMinutesBefore: reminderMinutesBefore,
                nationalFocusCardId: nationalFocusCardId,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String userId,
                required String id,
                required String frequency,
                Value<String> weekdays = const Value.absent(),
                required String firstDate,
                Value<String?> endDate = const Value.absent(),
                required String timeZoneId,
                Value<bool> allDay = const Value.absent(),
                Value<int> startMinutesOfDay = const Value.absent(),
                Value<int> durationMinutes = const Value.absent(),
                Value<int> daySpan = const Value.absent(),
                Value<int> shiftDays = const Value.absent(),
                Value<String> title = const Value.absent(),
                Value<String> notes = const Value.absent(),
                Value<String?> taskId = const Value.absent(),
                Value<int?> reminderMinutesBefore = const Value.absent(),
                Value<String?> nationalFocusCardId = const Value.absent(),
                required DateTime createdAt,
                required DateTime updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => LocalScheduleRecurrencesCompanion.insert(
                userId: userId,
                id: id,
                frequency: frequency,
                weekdays: weekdays,
                firstDate: firstDate,
                endDate: endDate,
                timeZoneId: timeZoneId,
                allDay: allDay,
                startMinutesOfDay: startMinutesOfDay,
                durationMinutes: durationMinutes,
                daySpan: daySpan,
                shiftDays: shiftDays,
                title: title,
                notes: notes,
                taskId: taskId,
                reminderMinutesBefore: reminderMinutesBefore,
                nationalFocusCardId: nationalFocusCardId,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<
                    $LocalScheduleRecurrencesTable,
                    LocalScheduleRecurrence
                  >(table),
                  BaseReferences<
                    _$PactaDatabase,
                    $LocalScheduleRecurrencesTable,
                    LocalScheduleRecurrence
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$LocalScheduleRecurrencesTableProcessedTableManager =
    ProcessedTableManager<
      _$PactaDatabase,
      $LocalScheduleRecurrencesTable,
      LocalScheduleRecurrence,
      $$LocalScheduleRecurrencesTableFilterComposer,
      $$LocalScheduleRecurrencesTableOrderingComposer,
      $$LocalScheduleRecurrencesTableAnnotationComposer,
      $$LocalScheduleRecurrencesTableCreateCompanionBuilder,
      $$LocalScheduleRecurrencesTableUpdateCompanionBuilder,
      (
        LocalScheduleRecurrence,
        BaseReferences<
          _$PactaDatabase,
          $LocalScheduleRecurrencesTable,
          LocalScheduleRecurrence
        >,
      ),
      LocalScheduleRecurrence,
      PrefetchHooks Function()
    >;
typedef $$LocalScheduleMigrationsTableCreateCompanionBuilder =
    LocalScheduleMigrationsCompanion Function({
      required String userId,
      required String migrationId,
      required String status,
      required int sourceBlockCount,
      required int promotedCount,
      Value<String> promotedScheduleIds,
      required String backupPayload,
      required DateTime createdAt,
      required DateTime completedAt,
      Value<DateTime?> rolledBackAt,
      Value<int> rowid,
    });
typedef $$LocalScheduleMigrationsTableUpdateCompanionBuilder =
    LocalScheduleMigrationsCompanion Function({
      Value<String> userId,
      Value<String> migrationId,
      Value<String> status,
      Value<int> sourceBlockCount,
      Value<int> promotedCount,
      Value<String> promotedScheduleIds,
      Value<String> backupPayload,
      Value<DateTime> createdAt,
      Value<DateTime> completedAt,
      Value<DateTime?> rolledBackAt,
      Value<int> rowid,
    });

class $$LocalScheduleMigrationsTableFilterComposer
    extends Composer<_$PactaDatabase, $LocalScheduleMigrationsTable> {
  $$LocalScheduleMigrationsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get userId => $composableBuilder(
    column: $table.userId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get migrationId => $composableBuilder(
    column: $table.migrationId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get sourceBlockCount => $composableBuilder(
    column: $table.sourceBlockCount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get promotedCount => $composableBuilder(
    column: $table.promotedCount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get promotedScheduleIds => $composableBuilder(
    column: $table.promotedScheduleIds,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get backupPayload => $composableBuilder(
    column: $table.backupPayload,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get completedAt => $composableBuilder(
    column: $table.completedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get rolledBackAt => $composableBuilder(
    column: $table.rolledBackAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$LocalScheduleMigrationsTableOrderingComposer
    extends Composer<_$PactaDatabase, $LocalScheduleMigrationsTable> {
  $$LocalScheduleMigrationsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get userId => $composableBuilder(
    column: $table.userId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get migrationId => $composableBuilder(
    column: $table.migrationId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get sourceBlockCount => $composableBuilder(
    column: $table.sourceBlockCount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get promotedCount => $composableBuilder(
    column: $table.promotedCount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get promotedScheduleIds => $composableBuilder(
    column: $table.promotedScheduleIds,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get backupPayload => $composableBuilder(
    column: $table.backupPayload,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get completedAt => $composableBuilder(
    column: $table.completedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get rolledBackAt => $composableBuilder(
    column: $table.rolledBackAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$LocalScheduleMigrationsTableAnnotationComposer
    extends Composer<_$PactaDatabase, $LocalScheduleMigrationsTable> {
  $$LocalScheduleMigrationsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get userId =>
      $composableBuilder(column: $table.userId, builder: (column) => column);

  GeneratedColumn<String> get migrationId => $composableBuilder(
    column: $table.migrationId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<int> get sourceBlockCount => $composableBuilder(
    column: $table.sourceBlockCount,
    builder: (column) => column,
  );

  GeneratedColumn<int> get promotedCount => $composableBuilder(
    column: $table.promotedCount,
    builder: (column) => column,
  );

  GeneratedColumn<String> get promotedScheduleIds => $composableBuilder(
    column: $table.promotedScheduleIds,
    builder: (column) => column,
  );

  GeneratedColumn<String> get backupPayload => $composableBuilder(
    column: $table.backupPayload,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<DateTime> get completedAt => $composableBuilder(
    column: $table.completedAt,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get rolledBackAt => $composableBuilder(
    column: $table.rolledBackAt,
    builder: (column) => column,
  );
}

class $$LocalScheduleMigrationsTableTableManager
    extends
        RootTableManager<
          _$PactaDatabase,
          $LocalScheduleMigrationsTable,
          LocalScheduleMigration,
          $$LocalScheduleMigrationsTableFilterComposer,
          $$LocalScheduleMigrationsTableOrderingComposer,
          $$LocalScheduleMigrationsTableAnnotationComposer,
          $$LocalScheduleMigrationsTableCreateCompanionBuilder,
          $$LocalScheduleMigrationsTableUpdateCompanionBuilder,
          (
            LocalScheduleMigration,
            BaseReferences<
              _$PactaDatabase,
              $LocalScheduleMigrationsTable,
              LocalScheduleMigration
            >,
          ),
          LocalScheduleMigration,
          PrefetchHooks Function()
        > {
  $$LocalScheduleMigrationsTableTableManager(
    _$PactaDatabase db,
    $LocalScheduleMigrationsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$LocalScheduleMigrationsTableFilterComposer(
                $db: db,
                $table: table,
              ),
          createOrderingComposer: () =>
              $$LocalScheduleMigrationsTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$LocalScheduleMigrationsTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> userId = const Value.absent(),
                Value<String> migrationId = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<int> sourceBlockCount = const Value.absent(),
                Value<int> promotedCount = const Value.absent(),
                Value<String> promotedScheduleIds = const Value.absent(),
                Value<String> backupPayload = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<DateTime> completedAt = const Value.absent(),
                Value<DateTime?> rolledBackAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LocalScheduleMigrationsCompanion(
                userId: userId,
                migrationId: migrationId,
                status: status,
                sourceBlockCount: sourceBlockCount,
                promotedCount: promotedCount,
                promotedScheduleIds: promotedScheduleIds,
                backupPayload: backupPayload,
                createdAt: createdAt,
                completedAt: completedAt,
                rolledBackAt: rolledBackAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String userId,
                required String migrationId,
                required String status,
                required int sourceBlockCount,
                required int promotedCount,
                Value<String> promotedScheduleIds = const Value.absent(),
                required String backupPayload,
                required DateTime createdAt,
                required DateTime completedAt,
                Value<DateTime?> rolledBackAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LocalScheduleMigrationsCompanion.insert(
                userId: userId,
                migrationId: migrationId,
                status: status,
                sourceBlockCount: sourceBlockCount,
                promotedCount: promotedCount,
                promotedScheduleIds: promotedScheduleIds,
                backupPayload: backupPayload,
                createdAt: createdAt,
                completedAt: completedAt,
                rolledBackAt: rolledBackAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<
                    $LocalScheduleMigrationsTable,
                    LocalScheduleMigration
                  >(table),
                  BaseReferences<
                    _$PactaDatabase,
                    $LocalScheduleMigrationsTable,
                    LocalScheduleMigration
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$LocalScheduleMigrationsTableProcessedTableManager =
    ProcessedTableManager<
      _$PactaDatabase,
      $LocalScheduleMigrationsTable,
      LocalScheduleMigration,
      $$LocalScheduleMigrationsTableFilterComposer,
      $$LocalScheduleMigrationsTableOrderingComposer,
      $$LocalScheduleMigrationsTableAnnotationComposer,
      $$LocalScheduleMigrationsTableCreateCompanionBuilder,
      $$LocalScheduleMigrationsTableUpdateCompanionBuilder,
      (
        LocalScheduleMigration,
        BaseReferences<
          _$PactaDatabase,
          $LocalScheduleMigrationsTable,
          LocalScheduleMigration
        >,
      ),
      LocalScheduleMigration,
      PrefetchHooks Function()
    >;
typedef $$LocalQuickNotesTableCreateCompanionBuilder =
    LocalQuickNotesCompanion Function({
      required String userId,
      required String id,
      required String dateKey,
      required String noteText,
      Value<String?> tag,
      required DateTime createdAt,
      required DateTime updatedAt,
      Value<int> rowid,
    });
typedef $$LocalQuickNotesTableUpdateCompanionBuilder =
    LocalQuickNotesCompanion Function({
      Value<String> userId,
      Value<String> id,
      Value<String> dateKey,
      Value<String> noteText,
      Value<String?> tag,
      Value<DateTime> createdAt,
      Value<DateTime> updatedAt,
      Value<int> rowid,
    });

class $$LocalQuickNotesTableFilterComposer
    extends Composer<_$PactaDatabase, $LocalQuickNotesTable> {
  $$LocalQuickNotesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get userId => $composableBuilder(
    column: $table.userId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get dateKey => $composableBuilder(
    column: $table.dateKey,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get noteText => $composableBuilder(
    column: $table.noteText,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get tag => $composableBuilder(
    column: $table.tag,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$LocalQuickNotesTableOrderingComposer
    extends Composer<_$PactaDatabase, $LocalQuickNotesTable> {
  $$LocalQuickNotesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get userId => $composableBuilder(
    column: $table.userId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get dateKey => $composableBuilder(
    column: $table.dateKey,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get noteText => $composableBuilder(
    column: $table.noteText,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get tag => $composableBuilder(
    column: $table.tag,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$LocalQuickNotesTableAnnotationComposer
    extends Composer<_$PactaDatabase, $LocalQuickNotesTable> {
  $$LocalQuickNotesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get userId =>
      $composableBuilder(column: $table.userId, builder: (column) => column);

  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get dateKey =>
      $composableBuilder(column: $table.dateKey, builder: (column) => column);

  GeneratedColumn<String> get noteText =>
      $composableBuilder(column: $table.noteText, builder: (column) => column);

  GeneratedColumn<String> get tag =>
      $composableBuilder(column: $table.tag, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$LocalQuickNotesTableTableManager
    extends
        RootTableManager<
          _$PactaDatabase,
          $LocalQuickNotesTable,
          LocalQuickNote,
          $$LocalQuickNotesTableFilterComposer,
          $$LocalQuickNotesTableOrderingComposer,
          $$LocalQuickNotesTableAnnotationComposer,
          $$LocalQuickNotesTableCreateCompanionBuilder,
          $$LocalQuickNotesTableUpdateCompanionBuilder,
          (
            LocalQuickNote,
            BaseReferences<
              _$PactaDatabase,
              $LocalQuickNotesTable,
              LocalQuickNote
            >,
          ),
          LocalQuickNote,
          PrefetchHooks Function()
        > {
  $$LocalQuickNotesTableTableManager(
    _$PactaDatabase db,
    $LocalQuickNotesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$LocalQuickNotesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$LocalQuickNotesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$LocalQuickNotesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> userId = const Value.absent(),
                Value<String> id = const Value.absent(),
                Value<String> dateKey = const Value.absent(),
                Value<String> noteText = const Value.absent(),
                Value<String?> tag = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LocalQuickNotesCompanion(
                userId: userId,
                id: id,
                dateKey: dateKey,
                noteText: noteText,
                tag: tag,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String userId,
                required String id,
                required String dateKey,
                required String noteText,
                Value<String?> tag = const Value.absent(),
                required DateTime createdAt,
                required DateTime updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => LocalQuickNotesCompanion.insert(
                userId: userId,
                id: id,
                dateKey: dateKey,
                noteText: noteText,
                tag: tag,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$LocalQuickNotesTable, LocalQuickNote>(table),
                  BaseReferences<
                    _$PactaDatabase,
                    $LocalQuickNotesTable,
                    LocalQuickNote
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$LocalQuickNotesTableProcessedTableManager =
    ProcessedTableManager<
      _$PactaDatabase,
      $LocalQuickNotesTable,
      LocalQuickNote,
      $$LocalQuickNotesTableFilterComposer,
      $$LocalQuickNotesTableOrderingComposer,
      $$LocalQuickNotesTableAnnotationComposer,
      $$LocalQuickNotesTableCreateCompanionBuilder,
      $$LocalQuickNotesTableUpdateCompanionBuilder,
      (
        LocalQuickNote,
        BaseReferences<_$PactaDatabase, $LocalQuickNotesTable, LocalQuickNote>,
      ),
      LocalQuickNote,
      PrefetchHooks Function()
    >;
typedef $$LocalNationalFocusLightingLogsTableCreateCompanionBuilder =
    LocalNationalFocusLightingLogsCompanion Function({
      required String userId,
      required String id,
      required String cardId,
      required DateTime litAt,
      required String dateKey,
      Value<int> rowid,
    });
typedef $$LocalNationalFocusLightingLogsTableUpdateCompanionBuilder =
    LocalNationalFocusLightingLogsCompanion Function({
      Value<String> userId,
      Value<String> id,
      Value<String> cardId,
      Value<DateTime> litAt,
      Value<String> dateKey,
      Value<int> rowid,
    });

class $$LocalNationalFocusLightingLogsTableFilterComposer
    extends Composer<_$PactaDatabase, $LocalNationalFocusLightingLogsTable> {
  $$LocalNationalFocusLightingLogsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get userId => $composableBuilder(
    column: $table.userId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get cardId => $composableBuilder(
    column: $table.cardId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get litAt => $composableBuilder(
    column: $table.litAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get dateKey => $composableBuilder(
    column: $table.dateKey,
    builder: (column) => ColumnFilters(column),
  );
}

class $$LocalNationalFocusLightingLogsTableOrderingComposer
    extends Composer<_$PactaDatabase, $LocalNationalFocusLightingLogsTable> {
  $$LocalNationalFocusLightingLogsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get userId => $composableBuilder(
    column: $table.userId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get cardId => $composableBuilder(
    column: $table.cardId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get litAt => $composableBuilder(
    column: $table.litAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get dateKey => $composableBuilder(
    column: $table.dateKey,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$LocalNationalFocusLightingLogsTableAnnotationComposer
    extends Composer<_$PactaDatabase, $LocalNationalFocusLightingLogsTable> {
  $$LocalNationalFocusLightingLogsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get userId =>
      $composableBuilder(column: $table.userId, builder: (column) => column);

  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get cardId =>
      $composableBuilder(column: $table.cardId, builder: (column) => column);

  GeneratedColumn<DateTime> get litAt =>
      $composableBuilder(column: $table.litAt, builder: (column) => column);

  GeneratedColumn<String> get dateKey =>
      $composableBuilder(column: $table.dateKey, builder: (column) => column);
}

class $$LocalNationalFocusLightingLogsTableTableManager
    extends
        RootTableManager<
          _$PactaDatabase,
          $LocalNationalFocusLightingLogsTable,
          LocalNationalFocusLightingLog,
          $$LocalNationalFocusLightingLogsTableFilterComposer,
          $$LocalNationalFocusLightingLogsTableOrderingComposer,
          $$LocalNationalFocusLightingLogsTableAnnotationComposer,
          $$LocalNationalFocusLightingLogsTableCreateCompanionBuilder,
          $$LocalNationalFocusLightingLogsTableUpdateCompanionBuilder,
          (
            LocalNationalFocusLightingLog,
            BaseReferences<
              _$PactaDatabase,
              $LocalNationalFocusLightingLogsTable,
              LocalNationalFocusLightingLog
            >,
          ),
          LocalNationalFocusLightingLog,
          PrefetchHooks Function()
        > {
  $$LocalNationalFocusLightingLogsTableTableManager(
    _$PactaDatabase db,
    $LocalNationalFocusLightingLogsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$LocalNationalFocusLightingLogsTableFilterComposer(
                $db: db,
                $table: table,
              ),
          createOrderingComposer: () =>
              $$LocalNationalFocusLightingLogsTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$LocalNationalFocusLightingLogsTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> userId = const Value.absent(),
                Value<String> id = const Value.absent(),
                Value<String> cardId = const Value.absent(),
                Value<DateTime> litAt = const Value.absent(),
                Value<String> dateKey = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LocalNationalFocusLightingLogsCompanion(
                userId: userId,
                id: id,
                cardId: cardId,
                litAt: litAt,
                dateKey: dateKey,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String userId,
                required String id,
                required String cardId,
                required DateTime litAt,
                required String dateKey,
                Value<int> rowid = const Value.absent(),
              }) => LocalNationalFocusLightingLogsCompanion.insert(
                userId: userId,
                id: id,
                cardId: cardId,
                litAt: litAt,
                dateKey: dateKey,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<
                    $LocalNationalFocusLightingLogsTable,
                    LocalNationalFocusLightingLog
                  >(table),
                  BaseReferences<
                    _$PactaDatabase,
                    $LocalNationalFocusLightingLogsTable,
                    LocalNationalFocusLightingLog
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$LocalNationalFocusLightingLogsTableProcessedTableManager =
    ProcessedTableManager<
      _$PactaDatabase,
      $LocalNationalFocusLightingLogsTable,
      LocalNationalFocusLightingLog,
      $$LocalNationalFocusLightingLogsTableFilterComposer,
      $$LocalNationalFocusLightingLogsTableOrderingComposer,
      $$LocalNationalFocusLightingLogsTableAnnotationComposer,
      $$LocalNationalFocusLightingLogsTableCreateCompanionBuilder,
      $$LocalNationalFocusLightingLogsTableUpdateCompanionBuilder,
      (
        LocalNationalFocusLightingLog,
        BaseReferences<
          _$PactaDatabase,
          $LocalNationalFocusLightingLogsTable,
          LocalNationalFocusLightingLog
        >,
      ),
      LocalNationalFocusLightingLog,
      PrefetchHooks Function()
    >;
typedef $$LocalUserLifecycleStatesTableCreateCompanionBuilder =
    LocalUserLifecycleStatesCompanion Function({
      required String userId,
      Value<bool> isSuspended,
      Value<DateTime?> suspendedAt,
      Value<DateTime?> purgeEligibleAt,
      Value<bool> isEligibleForPurge,
      required DateTime checkedAt,
      Value<int> rowid,
    });
typedef $$LocalUserLifecycleStatesTableUpdateCompanionBuilder =
    LocalUserLifecycleStatesCompanion Function({
      Value<String> userId,
      Value<bool> isSuspended,
      Value<DateTime?> suspendedAt,
      Value<DateTime?> purgeEligibleAt,
      Value<bool> isEligibleForPurge,
      Value<DateTime> checkedAt,
      Value<int> rowid,
    });

class $$LocalUserLifecycleStatesTableFilterComposer
    extends Composer<_$PactaDatabase, $LocalUserLifecycleStatesTable> {
  $$LocalUserLifecycleStatesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get userId => $composableBuilder(
    column: $table.userId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isSuspended => $composableBuilder(
    column: $table.isSuspended,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get suspendedAt => $composableBuilder(
    column: $table.suspendedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get purgeEligibleAt => $composableBuilder(
    column: $table.purgeEligibleAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isEligibleForPurge => $composableBuilder(
    column: $table.isEligibleForPurge,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get checkedAt => $composableBuilder(
    column: $table.checkedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$LocalUserLifecycleStatesTableOrderingComposer
    extends Composer<_$PactaDatabase, $LocalUserLifecycleStatesTable> {
  $$LocalUserLifecycleStatesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get userId => $composableBuilder(
    column: $table.userId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isSuspended => $composableBuilder(
    column: $table.isSuspended,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get suspendedAt => $composableBuilder(
    column: $table.suspendedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get purgeEligibleAt => $composableBuilder(
    column: $table.purgeEligibleAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isEligibleForPurge => $composableBuilder(
    column: $table.isEligibleForPurge,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get checkedAt => $composableBuilder(
    column: $table.checkedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$LocalUserLifecycleStatesTableAnnotationComposer
    extends Composer<_$PactaDatabase, $LocalUserLifecycleStatesTable> {
  $$LocalUserLifecycleStatesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get userId =>
      $composableBuilder(column: $table.userId, builder: (column) => column);

  GeneratedColumn<bool> get isSuspended => $composableBuilder(
    column: $table.isSuspended,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get suspendedAt => $composableBuilder(
    column: $table.suspendedAt,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get purgeEligibleAt => $composableBuilder(
    column: $table.purgeEligibleAt,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get isEligibleForPurge => $composableBuilder(
    column: $table.isEligibleForPurge,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get checkedAt =>
      $composableBuilder(column: $table.checkedAt, builder: (column) => column);
}

class $$LocalUserLifecycleStatesTableTableManager
    extends
        RootTableManager<
          _$PactaDatabase,
          $LocalUserLifecycleStatesTable,
          LocalUserLifecycleState,
          $$LocalUserLifecycleStatesTableFilterComposer,
          $$LocalUserLifecycleStatesTableOrderingComposer,
          $$LocalUserLifecycleStatesTableAnnotationComposer,
          $$LocalUserLifecycleStatesTableCreateCompanionBuilder,
          $$LocalUserLifecycleStatesTableUpdateCompanionBuilder,
          (
            LocalUserLifecycleState,
            BaseReferences<
              _$PactaDatabase,
              $LocalUserLifecycleStatesTable,
              LocalUserLifecycleState
            >,
          ),
          LocalUserLifecycleState,
          PrefetchHooks Function()
        > {
  $$LocalUserLifecycleStatesTableTableManager(
    _$PactaDatabase db,
    $LocalUserLifecycleStatesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$LocalUserLifecycleStatesTableFilterComposer(
                $db: db,
                $table: table,
              ),
          createOrderingComposer: () =>
              $$LocalUserLifecycleStatesTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$LocalUserLifecycleStatesTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> userId = const Value.absent(),
                Value<bool> isSuspended = const Value.absent(),
                Value<DateTime?> suspendedAt = const Value.absent(),
                Value<DateTime?> purgeEligibleAt = const Value.absent(),
                Value<bool> isEligibleForPurge = const Value.absent(),
                Value<DateTime> checkedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LocalUserLifecycleStatesCompanion(
                userId: userId,
                isSuspended: isSuspended,
                suspendedAt: suspendedAt,
                purgeEligibleAt: purgeEligibleAt,
                isEligibleForPurge: isEligibleForPurge,
                checkedAt: checkedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String userId,
                Value<bool> isSuspended = const Value.absent(),
                Value<DateTime?> suspendedAt = const Value.absent(),
                Value<DateTime?> purgeEligibleAt = const Value.absent(),
                Value<bool> isEligibleForPurge = const Value.absent(),
                required DateTime checkedAt,
                Value<int> rowid = const Value.absent(),
              }) => LocalUserLifecycleStatesCompanion.insert(
                userId: userId,
                isSuspended: isSuspended,
                suspendedAt: suspendedAt,
                purgeEligibleAt: purgeEligibleAt,
                isEligibleForPurge: isEligibleForPurge,
                checkedAt: checkedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<
                    $LocalUserLifecycleStatesTable,
                    LocalUserLifecycleState
                  >(table),
                  BaseReferences<
                    _$PactaDatabase,
                    $LocalUserLifecycleStatesTable,
                    LocalUserLifecycleState
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$LocalUserLifecycleStatesTableProcessedTableManager =
    ProcessedTableManager<
      _$PactaDatabase,
      $LocalUserLifecycleStatesTable,
      LocalUserLifecycleState,
      $$LocalUserLifecycleStatesTableFilterComposer,
      $$LocalUserLifecycleStatesTableOrderingComposer,
      $$LocalUserLifecycleStatesTableAnnotationComposer,
      $$LocalUserLifecycleStatesTableCreateCompanionBuilder,
      $$LocalUserLifecycleStatesTableUpdateCompanionBuilder,
      (
        LocalUserLifecycleState,
        BaseReferences<
          _$PactaDatabase,
          $LocalUserLifecycleStatesTable,
          LocalUserLifecycleState
        >,
      ),
      LocalUserLifecycleState,
      PrefetchHooks Function()
    >;
typedef $$LocalProfileAccountsTableCreateCompanionBuilder =
    LocalProfileAccountsCompanion Function({
      required String userId,
      Value<String> displayName,
      Value<String?> avatarMimeType,
      Value<Uint8List?> avatarBytes,
      Value<bool> pendingSave,
      Value<String?> syncError,
      required DateTime updatedAt,
      Value<int> editSequence,
      Value<String?> timeZoneId,
      Value<int> timeZoneRevision,
      Value<bool> pendingTimeZoneUpload,
      Value<String> personalSignature,
      Value<int> rowid,
    });
typedef $$LocalProfileAccountsTableUpdateCompanionBuilder =
    LocalProfileAccountsCompanion Function({
      Value<String> userId,
      Value<String> displayName,
      Value<String?> avatarMimeType,
      Value<Uint8List?> avatarBytes,
      Value<bool> pendingSave,
      Value<String?> syncError,
      Value<DateTime> updatedAt,
      Value<int> editSequence,
      Value<String?> timeZoneId,
      Value<int> timeZoneRevision,
      Value<bool> pendingTimeZoneUpload,
      Value<String> personalSignature,
      Value<int> rowid,
    });

class $$LocalProfileAccountsTableFilterComposer
    extends Composer<_$PactaDatabase, $LocalProfileAccountsTable> {
  $$LocalProfileAccountsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get userId => $composableBuilder(
    column: $table.userId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get displayName => $composableBuilder(
    column: $table.displayName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get avatarMimeType => $composableBuilder(
    column: $table.avatarMimeType,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<Uint8List> get avatarBytes => $composableBuilder(
    column: $table.avatarBytes,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get pendingSave => $composableBuilder(
    column: $table.pendingSave,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get syncError => $composableBuilder(
    column: $table.syncError,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get editSequence => $composableBuilder(
    column: $table.editSequence,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get timeZoneId => $composableBuilder(
    column: $table.timeZoneId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get timeZoneRevision => $composableBuilder(
    column: $table.timeZoneRevision,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get pendingTimeZoneUpload => $composableBuilder(
    column: $table.pendingTimeZoneUpload,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get personalSignature => $composableBuilder(
    column: $table.personalSignature,
    builder: (column) => ColumnFilters(column),
  );
}

class $$LocalProfileAccountsTableOrderingComposer
    extends Composer<_$PactaDatabase, $LocalProfileAccountsTable> {
  $$LocalProfileAccountsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get userId => $composableBuilder(
    column: $table.userId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get displayName => $composableBuilder(
    column: $table.displayName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get avatarMimeType => $composableBuilder(
    column: $table.avatarMimeType,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<Uint8List> get avatarBytes => $composableBuilder(
    column: $table.avatarBytes,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get pendingSave => $composableBuilder(
    column: $table.pendingSave,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get syncError => $composableBuilder(
    column: $table.syncError,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get editSequence => $composableBuilder(
    column: $table.editSequence,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get timeZoneId => $composableBuilder(
    column: $table.timeZoneId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get timeZoneRevision => $composableBuilder(
    column: $table.timeZoneRevision,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get pendingTimeZoneUpload => $composableBuilder(
    column: $table.pendingTimeZoneUpload,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get personalSignature => $composableBuilder(
    column: $table.personalSignature,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$LocalProfileAccountsTableAnnotationComposer
    extends Composer<_$PactaDatabase, $LocalProfileAccountsTable> {
  $$LocalProfileAccountsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get userId =>
      $composableBuilder(column: $table.userId, builder: (column) => column);

  GeneratedColumn<String> get displayName => $composableBuilder(
    column: $table.displayName,
    builder: (column) => column,
  );

  GeneratedColumn<String> get avatarMimeType => $composableBuilder(
    column: $table.avatarMimeType,
    builder: (column) => column,
  );

  GeneratedColumn<Uint8List> get avatarBytes => $composableBuilder(
    column: $table.avatarBytes,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get pendingSave => $composableBuilder(
    column: $table.pendingSave,
    builder: (column) => column,
  );

  GeneratedColumn<String> get syncError =>
      $composableBuilder(column: $table.syncError, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumn<int> get editSequence => $composableBuilder(
    column: $table.editSequence,
    builder: (column) => column,
  );

  GeneratedColumn<String> get timeZoneId => $composableBuilder(
    column: $table.timeZoneId,
    builder: (column) => column,
  );

  GeneratedColumn<int> get timeZoneRevision => $composableBuilder(
    column: $table.timeZoneRevision,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get pendingTimeZoneUpload => $composableBuilder(
    column: $table.pendingTimeZoneUpload,
    builder: (column) => column,
  );

  GeneratedColumn<String> get personalSignature => $composableBuilder(
    column: $table.personalSignature,
    builder: (column) => column,
  );
}

class $$LocalProfileAccountsTableTableManager
    extends
        RootTableManager<
          _$PactaDatabase,
          $LocalProfileAccountsTable,
          LocalProfileAccount,
          $$LocalProfileAccountsTableFilterComposer,
          $$LocalProfileAccountsTableOrderingComposer,
          $$LocalProfileAccountsTableAnnotationComposer,
          $$LocalProfileAccountsTableCreateCompanionBuilder,
          $$LocalProfileAccountsTableUpdateCompanionBuilder,
          (
            LocalProfileAccount,
            BaseReferences<
              _$PactaDatabase,
              $LocalProfileAccountsTable,
              LocalProfileAccount
            >,
          ),
          LocalProfileAccount,
          PrefetchHooks Function()
        > {
  $$LocalProfileAccountsTableTableManager(
    _$PactaDatabase db,
    $LocalProfileAccountsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$LocalProfileAccountsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$LocalProfileAccountsTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$LocalProfileAccountsTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> userId = const Value.absent(),
                Value<String> displayName = const Value.absent(),
                Value<String?> avatarMimeType = const Value.absent(),
                Value<Uint8List?> avatarBytes = const Value.absent(),
                Value<bool> pendingSave = const Value.absent(),
                Value<String?> syncError = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<int> editSequence = const Value.absent(),
                Value<String?> timeZoneId = const Value.absent(),
                Value<int> timeZoneRevision = const Value.absent(),
                Value<bool> pendingTimeZoneUpload = const Value.absent(),
                Value<String> personalSignature = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LocalProfileAccountsCompanion(
                userId: userId,
                displayName: displayName,
                avatarMimeType: avatarMimeType,
                avatarBytes: avatarBytes,
                pendingSave: pendingSave,
                syncError: syncError,
                updatedAt: updatedAt,
                editSequence: editSequence,
                timeZoneId: timeZoneId,
                timeZoneRevision: timeZoneRevision,
                pendingTimeZoneUpload: pendingTimeZoneUpload,
                personalSignature: personalSignature,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String userId,
                Value<String> displayName = const Value.absent(),
                Value<String?> avatarMimeType = const Value.absent(),
                Value<Uint8List?> avatarBytes = const Value.absent(),
                Value<bool> pendingSave = const Value.absent(),
                Value<String?> syncError = const Value.absent(),
                required DateTime updatedAt,
                Value<int> editSequence = const Value.absent(),
                Value<String?> timeZoneId = const Value.absent(),
                Value<int> timeZoneRevision = const Value.absent(),
                Value<bool> pendingTimeZoneUpload = const Value.absent(),
                Value<String> personalSignature = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LocalProfileAccountsCompanion.insert(
                userId: userId,
                displayName: displayName,
                avatarMimeType: avatarMimeType,
                avatarBytes: avatarBytes,
                pendingSave: pendingSave,
                syncError: syncError,
                updatedAt: updatedAt,
                editSequence: editSequence,
                timeZoneId: timeZoneId,
                timeZoneRevision: timeZoneRevision,
                pendingTimeZoneUpload: pendingTimeZoneUpload,
                personalSignature: personalSignature,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$LocalProfileAccountsTable, LocalProfileAccount>(
                    table,
                  ),
                  BaseReferences<
                    _$PactaDatabase,
                    $LocalProfileAccountsTable,
                    LocalProfileAccount
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$LocalProfileAccountsTableProcessedTableManager =
    ProcessedTableManager<
      _$PactaDatabase,
      $LocalProfileAccountsTable,
      LocalProfileAccount,
      $$LocalProfileAccountsTableFilterComposer,
      $$LocalProfileAccountsTableOrderingComposer,
      $$LocalProfileAccountsTableAnnotationComposer,
      $$LocalProfileAccountsTableCreateCompanionBuilder,
      $$LocalProfileAccountsTableUpdateCompanionBuilder,
      (
        LocalProfileAccount,
        BaseReferences<
          _$PactaDatabase,
          $LocalProfileAccountsTable,
          LocalProfileAccount
        >,
      ),
      LocalProfileAccount,
      PrefetchHooks Function()
    >;
typedef $$LocalProfileClearMarksTableCreateCompanionBuilder =
    LocalProfileClearMarksCompanion Function({
      required String userId,
      Value<int> generation,
      required DateTime clearedAt,
      Value<int> rowid,
    });
typedef $$LocalProfileClearMarksTableUpdateCompanionBuilder =
    LocalProfileClearMarksCompanion Function({
      Value<String> userId,
      Value<int> generation,
      Value<DateTime> clearedAt,
      Value<int> rowid,
    });

class $$LocalProfileClearMarksTableFilterComposer
    extends Composer<_$PactaDatabase, $LocalProfileClearMarksTable> {
  $$LocalProfileClearMarksTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get userId => $composableBuilder(
    column: $table.userId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get generation => $composableBuilder(
    column: $table.generation,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get clearedAt => $composableBuilder(
    column: $table.clearedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$LocalProfileClearMarksTableOrderingComposer
    extends Composer<_$PactaDatabase, $LocalProfileClearMarksTable> {
  $$LocalProfileClearMarksTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get userId => $composableBuilder(
    column: $table.userId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get generation => $composableBuilder(
    column: $table.generation,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get clearedAt => $composableBuilder(
    column: $table.clearedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$LocalProfileClearMarksTableAnnotationComposer
    extends Composer<_$PactaDatabase, $LocalProfileClearMarksTable> {
  $$LocalProfileClearMarksTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get userId =>
      $composableBuilder(column: $table.userId, builder: (column) => column);

  GeneratedColumn<int> get generation => $composableBuilder(
    column: $table.generation,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get clearedAt =>
      $composableBuilder(column: $table.clearedAt, builder: (column) => column);
}

class $$LocalProfileClearMarksTableTableManager
    extends
        RootTableManager<
          _$PactaDatabase,
          $LocalProfileClearMarksTable,
          LocalProfileClearMark,
          $$LocalProfileClearMarksTableFilterComposer,
          $$LocalProfileClearMarksTableOrderingComposer,
          $$LocalProfileClearMarksTableAnnotationComposer,
          $$LocalProfileClearMarksTableCreateCompanionBuilder,
          $$LocalProfileClearMarksTableUpdateCompanionBuilder,
          (
            LocalProfileClearMark,
            BaseReferences<
              _$PactaDatabase,
              $LocalProfileClearMarksTable,
              LocalProfileClearMark
            >,
          ),
          LocalProfileClearMark,
          PrefetchHooks Function()
        > {
  $$LocalProfileClearMarksTableTableManager(
    _$PactaDatabase db,
    $LocalProfileClearMarksTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$LocalProfileClearMarksTableFilterComposer(
                $db: db,
                $table: table,
              ),
          createOrderingComposer: () =>
              $$LocalProfileClearMarksTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$LocalProfileClearMarksTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> userId = const Value.absent(),
                Value<int> generation = const Value.absent(),
                Value<DateTime> clearedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LocalProfileClearMarksCompanion(
                userId: userId,
                generation: generation,
                clearedAt: clearedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String userId,
                Value<int> generation = const Value.absent(),
                required DateTime clearedAt,
                Value<int> rowid = const Value.absent(),
              }) => LocalProfileClearMarksCompanion.insert(
                userId: userId,
                generation: generation,
                clearedAt: clearedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<
                    $LocalProfileClearMarksTable,
                    LocalProfileClearMark
                  >(table),
                  BaseReferences<
                    _$PactaDatabase,
                    $LocalProfileClearMarksTable,
                    LocalProfileClearMark
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$LocalProfileClearMarksTableProcessedTableManager =
    ProcessedTableManager<
      _$PactaDatabase,
      $LocalProfileClearMarksTable,
      LocalProfileClearMark,
      $$LocalProfileClearMarksTableFilterComposer,
      $$LocalProfileClearMarksTableOrderingComposer,
      $$LocalProfileClearMarksTableAnnotationComposer,
      $$LocalProfileClearMarksTableCreateCompanionBuilder,
      $$LocalProfileClearMarksTableUpdateCompanionBuilder,
      (
        LocalProfileClearMark,
        BaseReferences<
          _$PactaDatabase,
          $LocalProfileClearMarksTable,
          LocalProfileClearMark
        >,
      ),
      LocalProfileClearMark,
      PrefetchHooks Function()
    >;
typedef $$LocalCloudRecoveryPointsTableCreateCompanionBuilder =
    LocalCloudRecoveryPointsCompanion Function({
      required String id,
      required String userId,
      required DateTime createdAt,
      required String reason,
      Value<String?> sourceDeviceName,
      required DateTime dataUpdatedAt,
      required int rowCount,
      required String payload,
      Value<int> rowid,
    });
typedef $$LocalCloudRecoveryPointsTableUpdateCompanionBuilder =
    LocalCloudRecoveryPointsCompanion Function({
      Value<String> id,
      Value<String> userId,
      Value<DateTime> createdAt,
      Value<String> reason,
      Value<String?> sourceDeviceName,
      Value<DateTime> dataUpdatedAt,
      Value<int> rowCount,
      Value<String> payload,
      Value<int> rowid,
    });

class $$LocalCloudRecoveryPointsTableFilterComposer
    extends Composer<_$PactaDatabase, $LocalCloudRecoveryPointsTable> {
  $$LocalCloudRecoveryPointsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get userId => $composableBuilder(
    column: $table.userId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get reason => $composableBuilder(
    column: $table.reason,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sourceDeviceName => $composableBuilder(
    column: $table.sourceDeviceName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get dataUpdatedAt => $composableBuilder(
    column: $table.dataUpdatedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get rowCount => $composableBuilder(
    column: $table.rowCount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get payload => $composableBuilder(
    column: $table.payload,
    builder: (column) => ColumnFilters(column),
  );
}

class $$LocalCloudRecoveryPointsTableOrderingComposer
    extends Composer<_$PactaDatabase, $LocalCloudRecoveryPointsTable> {
  $$LocalCloudRecoveryPointsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get userId => $composableBuilder(
    column: $table.userId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get reason => $composableBuilder(
    column: $table.reason,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sourceDeviceName => $composableBuilder(
    column: $table.sourceDeviceName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get dataUpdatedAt => $composableBuilder(
    column: $table.dataUpdatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get rowCount => $composableBuilder(
    column: $table.rowCount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get payload => $composableBuilder(
    column: $table.payload,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$LocalCloudRecoveryPointsTableAnnotationComposer
    extends Composer<_$PactaDatabase, $LocalCloudRecoveryPointsTable> {
  $$LocalCloudRecoveryPointsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get userId =>
      $composableBuilder(column: $table.userId, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<String> get reason =>
      $composableBuilder(column: $table.reason, builder: (column) => column);

  GeneratedColumn<String> get sourceDeviceName => $composableBuilder(
    column: $table.sourceDeviceName,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get dataUpdatedAt => $composableBuilder(
    column: $table.dataUpdatedAt,
    builder: (column) => column,
  );

  GeneratedColumn<int> get rowCount =>
      $composableBuilder(column: $table.rowCount, builder: (column) => column);

  GeneratedColumn<String> get payload =>
      $composableBuilder(column: $table.payload, builder: (column) => column);
}

class $$LocalCloudRecoveryPointsTableTableManager
    extends
        RootTableManager<
          _$PactaDatabase,
          $LocalCloudRecoveryPointsTable,
          LocalCloudRecoveryPoint,
          $$LocalCloudRecoveryPointsTableFilterComposer,
          $$LocalCloudRecoveryPointsTableOrderingComposer,
          $$LocalCloudRecoveryPointsTableAnnotationComposer,
          $$LocalCloudRecoveryPointsTableCreateCompanionBuilder,
          $$LocalCloudRecoveryPointsTableUpdateCompanionBuilder,
          (
            LocalCloudRecoveryPoint,
            BaseReferences<
              _$PactaDatabase,
              $LocalCloudRecoveryPointsTable,
              LocalCloudRecoveryPoint
            >,
          ),
          LocalCloudRecoveryPoint,
          PrefetchHooks Function()
        > {
  $$LocalCloudRecoveryPointsTableTableManager(
    _$PactaDatabase db,
    $LocalCloudRecoveryPointsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$LocalCloudRecoveryPointsTableFilterComposer(
                $db: db,
                $table: table,
              ),
          createOrderingComposer: () =>
              $$LocalCloudRecoveryPointsTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$LocalCloudRecoveryPointsTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> userId = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<String> reason = const Value.absent(),
                Value<String?> sourceDeviceName = const Value.absent(),
                Value<DateTime> dataUpdatedAt = const Value.absent(),
                Value<int> rowCount = const Value.absent(),
                Value<String> payload = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LocalCloudRecoveryPointsCompanion(
                id: id,
                userId: userId,
                createdAt: createdAt,
                reason: reason,
                sourceDeviceName: sourceDeviceName,
                dataUpdatedAt: dataUpdatedAt,
                rowCount: rowCount,
                payload: payload,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String userId,
                required DateTime createdAt,
                required String reason,
                Value<String?> sourceDeviceName = const Value.absent(),
                required DateTime dataUpdatedAt,
                required int rowCount,
                required String payload,
                Value<int> rowid = const Value.absent(),
              }) => LocalCloudRecoveryPointsCompanion.insert(
                id: id,
                userId: userId,
                createdAt: createdAt,
                reason: reason,
                sourceDeviceName: sourceDeviceName,
                dataUpdatedAt: dataUpdatedAt,
                rowCount: rowCount,
                payload: payload,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<
                    $LocalCloudRecoveryPointsTable,
                    LocalCloudRecoveryPoint
                  >(table),
                  BaseReferences<
                    _$PactaDatabase,
                    $LocalCloudRecoveryPointsTable,
                    LocalCloudRecoveryPoint
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$LocalCloudRecoveryPointsTableProcessedTableManager =
    ProcessedTableManager<
      _$PactaDatabase,
      $LocalCloudRecoveryPointsTable,
      LocalCloudRecoveryPoint,
      $$LocalCloudRecoveryPointsTableFilterComposer,
      $$LocalCloudRecoveryPointsTableOrderingComposer,
      $$LocalCloudRecoveryPointsTableAnnotationComposer,
      $$LocalCloudRecoveryPointsTableCreateCompanionBuilder,
      $$LocalCloudRecoveryPointsTableUpdateCompanionBuilder,
      (
        LocalCloudRecoveryPoint,
        BaseReferences<
          _$PactaDatabase,
          $LocalCloudRecoveryPointsTable,
          LocalCloudRecoveryPoint
        >,
      ),
      LocalCloudRecoveryPoint,
      PrefetchHooks Function()
    >;

class $PactaDatabaseManager {
  final _$PactaDatabase _db;
  $PactaDatabaseManager(this._db);
  $$LocalGoalsTableTableManager get localGoals =>
      $$LocalGoalsTableTableManager(_db, _db.localGoals);
  $$LocalTasksTableTableManager get localTasks =>
      $$LocalTasksTableTableManager(_db, _db.localTasks);
  $$LocalNationalFocusCardsTableTableManager get localNationalFocusCards =>
      $$LocalNationalFocusCardsTableTableManager(
        _db,
        _db.localNationalFocusCards,
      );
  $$LocalNationalFocusGroupsTableTableManager get localNationalFocusGroups =>
      $$LocalNationalFocusGroupsTableTableManager(
        _db,
        _db.localNationalFocusGroups,
      );
  $$LocalNationalFocusStrengtheningLevelsTableTableManager
  get localNationalFocusStrengtheningLevels =>
      $$LocalNationalFocusStrengtheningLevelsTableTableManager(
        _db,
        _db.localNationalFocusStrengtheningLevels,
      );
  $$LocalNationalFocusMaintenanceTableTableManager
  get localNationalFocusMaintenance =>
      $$LocalNationalFocusMaintenanceTableTableManager(
        _db,
        _db.localNationalFocusMaintenance,
      );
  $$LocalNationalFocusFailuresTableTableManager
  get localNationalFocusFailures =>
      $$LocalNationalFocusFailuresTableTableManager(
        _db,
        _db.localNationalFocusFailures,
      );
  $$LocalNationalFocusCardEditsTableTableManager
  get localNationalFocusCardEdits =>
      $$LocalNationalFocusCardEditsTableTableManager(
        _db,
        _db.localNationalFocusCardEdits,
      );
  $$TaskSyncEntriesTableTableManager get taskSyncEntries =>
      $$TaskSyncEntriesTableTableManager(_db, _db.taskSyncEntries);
  $$FocusSessionsTableTableManager get focusSessions =>
      $$FocusSessionsTableTableManager(_db, _db.focusSessions);
  $$FocusNodesTableTableManager get focusNodes =>
      $$FocusNodesTableTableManager(_db, _db.focusNodes);
  $$FocusChainRecordsTableTableManager get focusChainRecords =>
      $$FocusChainRecordsTableTableManager(_db, _db.focusChainRecords);
  $$FocusPreferencesTableTableManager get focusPreferences =>
      $$FocusPreferencesTableTableManager(_db, _db.focusPreferences);
  $$ChainSignalsTableTableManager get chainSignals =>
      $$ChainSignalsTableTableManager(_db, _db.chainSignals);
  $$FocusPrecedentRulesTableTableManager get focusPrecedentRules =>
      $$FocusPrecedentRulesTableTableManager(_db, _db.focusPrecedentRules);
  $$FocusAppointmentsTableTableManager get focusAppointments =>
      $$FocusAppointmentsTableTableManager(_db, _db.focusAppointments);
  $$AppointmentChainRecordsTableTableManager get appointmentChainRecords =>
      $$AppointmentChainRecordsTableTableManager(
        _db,
        _db.appointmentChainRecords,
      );
  $$FocusSourceDevicesTableTableManager get focusSourceDevices =>
      $$FocusSourceDevicesTableTableManager(_db, _db.focusSourceDevices);
  $$FocusSyncSourcesTableTableManager get focusSyncSources =>
      $$FocusSyncSourcesTableTableManager(_db, _db.focusSyncSources);
  $$LocalCalendarSourcesTableTableManager get localCalendarSources =>
      $$LocalCalendarSourcesTableTableManager(_db, _db.localCalendarSources);
  $$LocalCalendarBlocksTableTableManager get localCalendarBlocks =>
      $$LocalCalendarBlocksTableTableManager(_db, _db.localCalendarBlocks);
  $$LocalSchedulesTableTableManager get localSchedules =>
      $$LocalSchedulesTableTableManager(_db, _db.localSchedules);
  $$LocalScheduleRecurrencesTableTableManager get localScheduleRecurrences =>
      $$LocalScheduleRecurrencesTableTableManager(
        _db,
        _db.localScheduleRecurrences,
      );
  $$LocalScheduleMigrationsTableTableManager get localScheduleMigrations =>
      $$LocalScheduleMigrationsTableTableManager(
        _db,
        _db.localScheduleMigrations,
      );
  $$LocalQuickNotesTableTableManager get localQuickNotes =>
      $$LocalQuickNotesTableTableManager(_db, _db.localQuickNotes);
  $$LocalNationalFocusLightingLogsTableTableManager
  get localNationalFocusLightingLogs =>
      $$LocalNationalFocusLightingLogsTableTableManager(
        _db,
        _db.localNationalFocusLightingLogs,
      );
  $$LocalUserLifecycleStatesTableTableManager get localUserLifecycleStates =>
      $$LocalUserLifecycleStatesTableTableManager(
        _db,
        _db.localUserLifecycleStates,
      );
  $$LocalProfileAccountsTableTableManager get localProfileAccounts =>
      $$LocalProfileAccountsTableTableManager(_db, _db.localProfileAccounts);
  $$LocalProfileClearMarksTableTableManager get localProfileClearMarks =>
      $$LocalProfileClearMarksTableTableManager(
        _db,
        _db.localProfileClearMarks,
      );
  $$LocalCloudRecoveryPointsTableTableManager get localCloudRecoveryPoints =>
      $$LocalCloudRecoveryPointsTableTableManager(
        _db,
        _db.localCloudRecoveryPoints,
      );
}
