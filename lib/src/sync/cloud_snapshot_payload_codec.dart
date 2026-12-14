import 'dart:convert';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:drift/drift.dart' as drift;
import 'package:flutter/foundation.dart' show visibleForTesting;

import '../tasks/task_database.dart';
import '../tasks/task_models.dart';
import 'cloud_snapshot_reference_rules.dart';

/// 业务整份快照的载荷版本。
///
/// 版本 5 在 v4（完整 core 2 + 重复日程规则表 + 卡片自定义图标键）之上加入
/// 国策组：`local_national_focus_groups` 整表随快照跨端同步，
/// `local_national_focus_cards` 新增 `group_id` / `parent_group_id` /
/// `cascade_source_group_id`，失败记录的 `tree_snapshot` 升级为
/// `{"cards": [...], "groups": [...]}` 对象。
///
/// 版本 6（Wave 2 Stage 1）在 v5 之上加入：`local_national_focus_card_edits`
/// 整表（第 20 张业务表，纯追加的编辑历史）、日程与重复规则上的
/// `national_focus_card_id`（可空，与 `task_id` 互斥）。账号签名
/// `personal_signature` 属于账号资料，不进入业务快照。
///
/// 版本 7（v0.7）在 v6 之上加入两张业务表：`local_quick_notes`（随手记，
/// 账号显示时区公民日 + 一句短句 + 可选单枚标签）与
/// `local_national_focus_lighting_logs`（国策手动点亮日志）。分类字段同步
/// 收窄为 `elite` / `regular`：任何来源的旧 `both` 在导入时直接归一为
/// `regular`，不做兼容读取分支。
///
/// 客户端与读取侧都只走这一版：v7 是严格当前形状，缺表缺列整体拒绝；旧版
/// v1–v6 载荷不再被接受，客户端也不写出任何旧版形状。
const int cloudSnapshotSchemaVersion = 7;

/// Whole-account snapshot payload: exports the current shape, validates a
/// downloaded one, and computes change fingerprints.
///
/// The codec owns every PRAGMA result cache for the repository instance, so
/// opening the sync modal pays for table metadata once rather than per call.
class CloudSnapshotPayloadCodec {
  CloudSnapshotPayloadCodec({required this.database, required this.userId});

  final PactaDatabase database;
  final String userId;

  /// 同一 repository 实例的表元数据缓存。
  ///
  /// 同步弹层每次打开都会导出/校验同一批业务表；PRAGMA 结果在连接生命周期
  /// 内不会变化，缓存后一次点开同步只付一次读取成本，而不是 38 次。
  final Map<String, List<String>> _tableColumnsCache = {};
  final Map<String, Map<String, Map<String, Object?>>> _tableColumnInfoCache =
      {};
  final Map<String, String> _primaryKeyCache = {};

  late final _references = CloudSnapshotReferenceRules();

  /// Calendar source columns tied to one physical device are deliberately
  /// omitted. A download reuses this device's matching source mapping when one
  /// exists; otherwise the restored source remains unselected.
  static const _calendarSourceExcluded = {'local_calendar_id', 'is_selected'};

  /// Keep this table list explicit. It excludes per-device preferences,
  /// lifecycle state, device identity, and the legacy upload queue.
  static const businessTables = <String>[
    'local_goals',
    'local_tasks',
    // 组先于卡片：导出的顺序就是恢复写入的顺序，组是卡片 group_id /
    // parent_group_id 的引用目标。
    'local_national_focus_groups',
    'local_national_focus_cards',
    // v7 的点亮日志紧跟卡片：导入按本列表顺序写入，引用目标（卡片）必须先
    // 于引用它的行落地。
    'local_national_focus_lighting_logs',
    'local_national_focus_strengthening_levels',
    // v6 的卡片编辑历史。紧跟强化等级、位于卡片之后：导入按本列表顺序写入，
    // 引用目标（卡片）必须先于引用它的行落地。
    'local_national_focus_card_edits',
    'local_national_focus_maintenance',
    'local_national_focus_failures',
    'focus_precedent_rules',
    'focus_appointments',
    'focus_sessions',
    'focus_nodes',
    'focus_chain_records',
    'appointment_chain_records',
    'chain_signals',
    'focus_sync_sources',
    'local_calendar_sources',
    'local_calendar_blocks',
    'local_schedules',
    'local_schedule_recurrences',
    // v7 的随手记：不引用任何业务对象，放在清单末尾即可。
    'local_quick_notes',
  ];

  Future<Map<String, dynamic>> exportPayload() async {
    final registeredTables = database.allTables
        .map((table) => table.actualTableName)
        .toSet();
    for (final table in businessTables) {
      if (!registeredTables.contains(table)) {
        throw StateError('Snapshot table is not registered in Drift: $table');
      }
    }
    final tables = <String, List<Map<String, dynamic>>>{};
    for (final table in businessTables) {
      final allColumns = await tableColumns(table);
      final columns = allColumns
          .where(
            (column) =>
                table != 'local_calendar_sources' ||
                !_calendarSourceExcluded.contains(column),
          )
          .toList();
      final orderBy = await primaryKey(table, allColumns);
      final rows = await database
          .customSelect(
            'SELECT ${columns.map((column) => '"${quoteIdentifier(column)}"').join(',')} '
            'FROM "${quoteIdentifier(table)}" WHERE user_id = '
            '? ORDER BY $orderBy',
            variables: [drift.Variable<String>(userId)],
          )
          .get();
      tables[table] = [
        for (final row in rows)
          {for (final column in columns) column: jsonValue(row.data[column])},
      ];
    }
    return {
      'schemaVersion': cloudSnapshotSchemaVersion,
      'userId': userId,
      'tables': tables,
    };
  }

  Future<Map<String, List<Map<String, Object?>>>> validatePayload(
    Map<String, dynamic> payload,
  ) async {
    final schemaVersion = payload['schemaVersion'];
    if (schemaVersion != cloudSnapshotSchemaVersion) {
      throw StateError('云端快照版本不受支持：$schemaVersion。');
    }
    if (payload['userId'] != userId) {
      throw StateError('Snapshot version or user identity is invalid.');
    }
    final sourceTables = payload['tables'];
    final rawTables = sourceTables is Map<String, dynamic>
        ? Map<String, dynamic>.from(sourceTables)
        : sourceTables;
    if (rawTables is! Map<String, dynamic>) {
      throw StateError('Snapshot table set is invalid.');
    }
    if (rawTables['local_schedules'] is! List) {
      throw StateError('快照缺少日程表，已整体拒绝；请重新上传完整快照。');
    }
    final appointmentRows = rawTables['focus_appointments'];
    if (appointmentRows is List) {
      for (final row in appointmentRows) {
        if (row is Map && !row.containsKey('preparation_seconds')) {
          throw StateError('快照缺少预约准备时长，已整体拒绝；请重新上传完整快照。');
        }
      }
    }
    if (rawTables['local_schedule_recurrences'] is! List) {
      throw StateError('快照缺少重复规则表，已整体拒绝；请重新上传完整快照。');
    }
    // v5：国策组整表随快照同步。卡片行里的 group_id / parent_group_id 都
    // 指向它，缺表就无法判断这些引用是“顶层”还是“组不存在”。
    if (rawTables['local_national_focus_groups'] is! List) {
      throw StateError('快照缺少国策组表，已整体拒绝；请重新上传完整快照。');
    }
    // v6：卡片编辑历史整表随快照同步。缺表就分不清"这棵树没有编辑历史"
    // 与"这一端没带编辑历史"，按严格当前形状整体拒绝。
    if (rawTables['local_national_focus_card_edits'] is! List) {
      throw StateError('快照缺少国策卡编辑历史表，已整体拒绝；请重新上传完整快照。');
    }
    // v7：随手记与国策点亮日志整表随快照同步。缺表就分不清"没有记录"与
    // "这一端没带表"，与 v5/v6 一样按严格当前形状整体拒绝。
    if (rawTables['local_quick_notes'] is! List) {
      throw StateError('快照缺少随手记表，已整体拒绝；请重新上传完整快照。');
    }
    if (rawTables['local_national_focus_lighting_logs'] is! List) {
      throw StateError('快照缺少国策点亮日志表，已整体拒绝；请重新上传完整快照。');
    }
    const expectedTables = businessTables;
    if (rawTables.keys.length != expectedTables.length ||
        !expectedTables.every(rawTables.containsKey)) {
      throw StateError('Snapshot table set is invalid.');
    }
    final registeredTables = database.allTables
        .map((table) => table.actualTableName)
        .toSet();
    final result = <String, List<Map<String, Object?>>>{};
    for (final table in expectedTables) {
      if (!registeredTables.contains(table)) {
        throw StateError('Snapshot table is not registered in Drift: $table');
      }
      final localColumns = await tableColumns(table);
      final expectedColumns = localColumns
          .where(
            (column) =>
                table != 'local_calendar_sources' ||
                !_calendarSourceExcluded.contains(column),
          )
          .toSet();
      final columnInfo = await tableColumnInfo(table);
      final rawRows = rawTables[table];
      if (rawRows is! List) throw StateError('Invalid rows for $table.');
      final rows = <Map<String, Object?>>[];
      for (final item in rawRows) {
        if (item is! Map<String, dynamic>) {
          throw StateError('Invalid columns or user ownership in $table.');
        }
        final sourceRow = item;
        if (sourceRow.keys.length != expectedColumns.length ||
            !expectedColumns.every(sourceRow.containsKey) ||
            sourceRow['user_id'] != userId) {
          throw StateError('Invalid columns or user ownership in $table.');
        }
        for (final column in expectedColumns) {
          if (!isValidSqliteValue(sourceRow[column], columnInfo[column]!)) {
            throw StateError('Invalid value type in $table.$column.');
          }
        }
        final row = <String, Object?>{
          for (final column in expectedColumns)
            column: sqliteValue(sourceRow[column]),
        };
        // 旧多端核对流程已废除：任何来源的残留裁定都直接归一到正常记录，
        // 读取侧不再出现待核对或重复状态。
        if (expectedColumns.contains('review_disposition')) {
          row['review_disposition'] = 'accepted';
        }
        if (const {'local_goals', 'local_tasks'}.contains(table)) {
          try {
            row['description'] = normalizeDescription(
              row['description'] as String,
            );
          } on ArgumentError {
            throw StateError('Invalid value in $table.description.');
          }
          // v7：分类只允许 elite / regular；旧 both 直接归一为 regular，
          // 不做兼容读取分支。
          if (row['classification'] == 'both') {
            row['classification'] = 'regular';
          }
        }
        rows.add(row);
      }
      result[table] = rows;
    }
    await _references.validateReferences(result);
    return result;
  }

  Future<Map<String, Map<String, Object?>>> tableColumnInfo(
    String table,
  ) async {
    final cached = _tableColumnInfoCache[table];
    if (cached != null) return cached;
    final rows = await database
        .customSelect('PRAGMA table_info("${quoteIdentifier(table)}")')
        .get();
    final info = {
      for (final row in rows)
        row.read<String>('name'): {
          'type': row.read<String>('type').toUpperCase(),
          'notnull': row.read<int>('notnull') == 1,
          'pk': row.read<int>('pk') > 0,
        },
    };
    _tableColumnInfoCache[table] = info;
    return info;
  }

  bool isValidSqliteValue(Object? value, Map<String, Object?> column) {
    if (value == null) return column['notnull'] != true && column['pk'] != true;
    final type = column['type'] as String;
    if (type.contains('INT')) return value is int;
    if (type.contains('CHAR') ||
        type.contains('CLOB') ||
        type.contains('TEXT')) {
      return value is String;
    }
    if (type.contains('REAL') ||
        type.contains('FLOA') ||
        type.contains('DOUB')) {
      return value is num;
    }
    if (type.contains('BLOB')) return value is String;
    return value is num || value is String;
  }

  Future<List<String>> tableColumns(String table) async {
    final cached = _tableColumnsCache[table];
    if (cached != null) return cached;
    final result = await database
        .customSelect('PRAGMA table_info("${quoteIdentifier(table)}")')
        .get();
    final columns = result.map((row) => row.read<String>('name')).toList();
    if (!columns.contains('user_id')) {
      throw StateError('Snapshot table has no user ownership column: $table');
    }
    _tableColumnsCache[table] = columns;
    return columns;
  }

  Future<String> primaryKey(String table, List<String> columns) async {
    final cached = _primaryKeyCache[table];
    if (cached != null) return cached;
    final info = await database
        .customSelect('PRAGMA table_info("${quoteIdentifier(table)}")')
        .get();
    final primaryKeyColumns = [
      for (final row in info)
        if (row.read<int>('pk') > 0)
          (position: row.read<int>('pk'), name: row.read<String>('name')),
    ]..sort((left, right) => left.position.compareTo(right.position));
    if (primaryKeyColumns.isEmpty ||
        primaryKeyColumns.any((entry) => !columns.contains(entry.name))) {
      throw StateError('Snapshot table has no supported primary key: $table');
    }
    final key = primaryKeyColumns
        .map((entry) => '"${quoteIdentifier(entry.name)}"')
        .join(',');
    _primaryKeyCache[table] = key;
    return key;
  }

  DateTime? latestDataTimestamp(Map<String, dynamic> payload) {
    const timestampKeys = {
      'updated_at',
      'occurred_at',
      'created_at',
      'started_at',
      'completed_at',
      'settled_at',
      'paused_at',
      'deleted_at',
      'review_disposition_updated_at',
      'effective_from',
      'checkpoint_at',
      'last_settled_checkpoint_at',
      'edited_at',
      'lit_at',
    };
    DateTime? latest;
    final tables = payload['tables'] as Map<String, dynamic>;
    for (final rows in tables.values.cast<List<dynamic>>()) {
      for (final raw in rows.cast<Map<String, dynamic>>()) {
        for (final key in raw.keys.where(timestampKeys.contains)) {
          final value = raw[key];
          if (value is int) {
            final timestamp = DateTime.fromMillisecondsSinceEpoch(
              value * 1000,
              isUtc: true,
            );
            if (latest == null || timestamp.isAfter(latest)) latest = timestamp;
          } else if (value is String) {
            final timestamp = DateTime.tryParse(value)?.toUtc();
            if (timestamp != null &&
                (latest == null || timestamp.isAfter(latest))) {
              latest = timestamp;
            }
          }
        }
      }
    }
    return latest;
  }

  Object? jsonValue(Object? value) => switch (value) {
    DateTime dateTime => dateTime.toUtc().millisecondsSinceEpoch ~/ 1000,
    Uint8List bytes => base64Encode(bytes),
    _ => value,
  };

  Object? sqliteValue(Object? value) => value;

  String fingerprint(Map<String, dynamic> payload) =>
      _fingerprintDigest(normalizeFingerprintPayload(payload));

  /// 指纹归一化只做必要的浅拷贝。
  ///
  /// 以前整包 jsonDecode(jsonEncode(payload)) 深拷贝一次、归一化后再整包
  /// 编码一次：对几万行快照就是两次全量序列化。业务数据在指纹计算里只读，
  /// 因此只重建 tables 映射和真正需要改写的 focus_sessions 行，其余表与行
  /// 直接复用原对象；输出字节与旧实现逐字一致（v2:<16-hex> 不变）。
  Map<String, dynamic> normalizeFingerprintPayload(
    Map<String, dynamic> payload,
  ) {
    // 指纹也用于校验恢复点读回内容，因此对畸形载荷必须保持全函数：缺表或缺
    // 字段时只跳过归一化，不抛类型错误。
    final tables = payload['tables'];
    if (tables is! Map) return payload;
    final normalizedTables = <String, dynamic>{};
    for (final entry in tables.entries) {
      final key = entry.key;
      final value = entry.value;
      // 畸形 Map 可能带非字符串键；jsonEncode 本来也不接受这样的键。这里
      // 跳过而不是强转，保证恢复点校验对坏载荷始终是全函数。
      if (key is! String) continue;
      if (key != 'focus_sessions' || value is! List) {
        normalizedTables[key] = value;
        continue;
      }
      normalizedTables[key] = [
        for (final row in value) normalizeFingerprintSessionRow(row),
      ];
    }
    return {...payload, 'tables': normalizedTables};
  }

  Object? normalizeFingerprintSessionRow(Object? row) {
    if (row is! Map<String, dynamic>) return row;
    final encoded = row['effective_intervals'];
    if (encoded is! String) return row;
    final Object? decoded;
    try {
      decoded = jsonDecode(encoded);
    } on FormatException {
      // 畸形的恢复点区间文本原样保留，不因指纹计算而拒绝整份载荷。
      return row;
    }
    if (decoded is! List) return row;
    for (final interval in decoded) {
      if (interval is! Map<String, dynamic>) continue;
      interval
        ..remove('monotonic_checkpoint_microseconds')
        ..remove('last_observed_wall_time');
    }
    // 与旧实现一致：能解码的 effective_intervals 一律重新编码（即使没有
    // 需要剔除的键），保证指纹字节与历史基线完全相同。
    return {...row, 'effective_intervals': jsonEncode(decoded)};
  }

  String quoteIdentifier(String identifier) => identifier.replaceAll('"', '""');

  /// 测试替换点：widget 测试的假时钟无法等待真实 isolate 返回，测试配置
  /// 可改为同步实现；生产运行期保持 null，始终走 [Isolate.run]。
  @visibleForTesting
  static Future<String> Function(Map<String, dynamic> normalized)?
  fingerprintRunnerOverride;

  /// 与后台 isolate 相同的同步摘要，供测试配置复用。
  @visibleForTesting
  static String fingerprintDigestForTest(Map<String, dynamic> normalized) =>
      _fingerprintDigest(normalized);

  /// Captures the exportable payload and its fingerprint in one pass.
  ///
  /// 重度的归一化 + JSON 编码 + FNV-1a 始终放到后台 isolate：只有在用户
  /// 主动上传 / 下载时才会调用本方法，主线程不承担整库指纹计算。
  Future<
    ({
      Map<String, dynamic> payload,
      int rowCount,
      String fingerprint,
      DateTime? dataUpdatedAt,
    })
  >
  capturePayload() async {
    final payload = await exportPayload();
    final rowCount = (payload['tables'] as Map<String, dynamic>).values
        .cast<List<dynamic>>()
        .fold<int>(0, (total, rows) => total + rows.length);
    final normalized = normalizeFingerprintPayload(payload);
    final runner = fingerprintRunnerOverride;
    final fingerprint = runner == null
        ? await Isolate.run(() => _fingerprintDigest(normalized))
        : await runner(normalized);
    return (
      payload: payload,
      rowCount: rowCount,
      fingerprint: fingerprint,
      dataUpdatedAt: latestDataTimestamp(payload),
    );
  }
}

/// FNV-1a 变更指纹；只在本地做变更检测，从不当完整性边界。
///
/// 顶层函数而不是实例方法：它要作为 [Isolate.run] 的任务体在后台 isolate
/// 里执行，闭包只捕获可发送的归一化载荷。
String _fingerprintDigest(Map<String, dynamic> normalized) {
  final value = jsonEncode(normalized);
  var hash = 0xcbf29ce484222325;
  for (final byte in utf8.encode(value)) {
    hash ^= byte;
    hash = (hash * 0x100000001b3) & 0xffffffffffffffff;
  }
  return 'v2:${hash.toRadixString(16).padLeft(16, '0')}';
}
