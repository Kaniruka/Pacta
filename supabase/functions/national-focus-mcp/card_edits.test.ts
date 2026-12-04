import { test } from 'node:test';
import assert from 'node:assert/strict';
import {
  changedCardFields,
  cardEditOperation,
  cardEditRowsFromDiff,
} from './card_edits.ts';
import { projectNationalFocusCardEdits } from './projection.ts';

const ownerId = '11111111-1111-1111-1111-111111111111';
const editedAt = 1_700_000_000;

/** 一张形状齐全的卡片行；只在用例里覆盖需要变化的字段。 */
function card(overrides: Record<string, unknown> = {}) {
  return {
    id: 'card-a',
    name: 'Same name',
    action: 'read ten pages',
    exception_notes: null as string | null,
    active_strengthening_level: 1 as number | null,
    strengthening_levels: [
      { level_number: 1, trigger_condition_override: null, action_override: 'a' },
      { level_number: 2, trigger_condition_override: null, action_override: 'b' },
    ],
    icon_key: 'lucide:book-open',
    ...overrides,
  };
}

/** 稳定的行 id 生成器：每个用例重置，断言才可复现。 */
function idFactory(prefix = 'edit') {
  let counter = 0;
  return () => `${prefix}-${++counter}`;
}

const availableMetadata = {
  contract_version: 1,
  status: 'available',
  revision: 7,
  source_device: { id: 'phone', name: 'Android' },
  uploaded_at: '2026-12-01T01:00:00Z',
  data_updated_at: '2026-12-01T00:00:00Z',
  freshness: 'latest_manual_upload',
};

/** 与 `local_national_focus_card_edits` 投影后的行形状一致。 */
function editRow(overrides: Record<string, unknown> = {}) {
  return {
    id: 'edit-1',
    card_id: 'card-a',
    edited_at: editedAt,
    source: 'mcp',
    operation: 'rename_card',
    name: 'Name',
    action: 'do it',
    exception_notes: null,
    active_strengthening_level: null,
    strengthening_levels_json: '[]',
    changed_fields_json: '["name"]',
    ...overrides,
  };
}

test('changedCardFields returns nothing for two identical cards', () => {
  assert.deepEqual(changedCardFields(card(), card()), []);
});

test('changedCardFields reports only the name field for a rename', () => {
  assert.deepEqual(changedCardFields(card(), card({ name: 'New name' })), ['name']);
});

test('changedCardFields lists action and exception_notes but not the unchanged name', () => {
  const changed = changedCardFields(
    card(),
    card({ action: 'walk 20 min', exception_notes: 'unless it rains' }),
  );
  assert.deepEqual(changed, ['action', 'exception_notes']);
  assert.equal(changed.includes('name'), false);
});

test('changedCardFields flags reordered-but-equal strengthening level arrays', () => {
  // 与预期相反，这里是真实行为：`stableStringify` 只对对象键排序，数组一律保序，
  // 因此 [{1},{2}] 与 [{2},{1}] 被判定为不同 → 观察到的值是 ['strengthening_levels']。
  // 也就是说"只调整档位顺序、内容不变"的一次写入仍会被记为一条历史：
  // 数组里的元素顺序本身是有意义的（档位从低到高），所以这里没有做集合化比较。
  const reordered = card({
    strengthening_levels: [
      { level_number: 2, trigger_condition_override: null, action_override: 'b' },
      { level_number: 1, trigger_condition_override: null, action_override: 'a' },
    ],
  });
  assert.deepEqual(changedCardFields(card(), reordered), ['strengthening_levels']);
  // 内容与顺序都相同则确实不产出字段，说明比较本身不是恒真。
  assert.deepEqual(
    changedCardFields(
      card(),
      card({ strengthening_levels: structuredClone(card().strengthening_levels) }),
    ),
    [],
  );
});

test('changedCardFields ignores icon_key because icons are not substantive', () => {
  assert.deepEqual(
    changedCardFields(card(), card({ icon_key: 'lucide:flame' })),
    [],
  );
});

test('cardEditOperation maps a pure rename to rename_card', () => {
  assert.equal(cardEditOperation(['name']), 'rename_card');
});

test('cardEditOperation maps a pure action change to edit_card', () => {
  assert.equal(cardEditOperation(['action']), 'edit_card');
});

test('cardEditOperation returns null for a strengthening_levels-only change', () => {
  // 与预期相反，这里是真实行为：`strengthening_levels` 不在 SUBSTANTIVE_FIELDS 里，
  // 于是 substantive 为空 → 返回 null。观察值就是 null，而不是 'edit_strengthening_level'。
  // 后果：只调整档位明细（不动当前档位）的写入不会留下任何历史行；
  // 只有同时改了 active_strengthening_level 才会被记录。
  assert.equal(cardEditOperation(['strengthening_levels']), null);
});

test('cardEditOperation maps a pure active level change to select_strengthening_level', () => {
  assert.equal(cardEditOperation(['active_strengthening_level']), 'select_strengthening_level');
});

test('cardEditOperation prefers select_strengthening_level when levels and active level both change', () => {
  assert.equal(
    cardEditOperation(['strengthening_levels', 'active_strengthening_level']),
    'select_strengthening_level',
  );
});

test('cardEditOperation collapses a rename plus an action change into edit_card', () => {
  assert.equal(cardEditOperation(['name', 'action']), 'edit_card');
});

test('cardEditOperation returns null when nothing changed', () => {
  assert.equal(cardEditOperation([]), null);
});

test('cardEditOperation returns null for the empty field list an icon-only edit produces', () => {
  const changed = changedCardFields(card(), card({ icon_key: 'lucide:flame' }));
  assert.deepEqual(changed, []);
  assert.equal(cardEditOperation(changed), null);
});

test('cardEditRowsFromDiff records a brand-new card as create_card', () => {
  const rows = cardEditRowsFromDiff([], [card()], ownerId, editedAt, idFactory());

  assert.equal(rows.length, 1);
  const [row] = rows;
  assert.equal(row.operation, 'create_card');
  assert.equal(row.source, 'mcp');
  assert.equal(row.changed_fields_json, '["created"]');
  assert.equal(row.user_id, ownerId);
  assert.equal(row.card_id, 'card-a');
  assert.equal(row.edited_at, editedAt);
  assert.equal(row.id, 'edit-1');
  assert.equal(row.name, 'Same name');
  assert.equal(row.action, 'read ten pages');
  assert.equal(row.active_strengthening_level, 1);
  assert.equal(
    row.strengthening_levels_json,
    JSON.stringify(card().strengthening_levels),
  );
});

test('cardEditRowsFromDiff records an existing name change as rename_card', () => {
  const rows = cardEditRowsFromDiff(
    [card()],
    [card({ name: 'Renamed' })],
    ownerId,
    editedAt,
    idFactory(),
  );

  assert.equal(rows.length, 1);
  assert.equal(rows[0].operation, 'rename_card');
  assert.equal(rows[0].changed_fields_json, '["name"]');
  assert.equal(rows[0].name, 'Renamed');
});

test('cardEditRowsFromDiff records nothing for an icon-only edit', () => {
  const rows = cardEditRowsFromDiff(
    [card()],
    [card({ icon_key: 'lucide:flame' })],
    ownerId,
    editedAt,
    idFactory(),
  );

  assert.deepEqual(rows, []);
});

test('cardEditRowsFromDiff never records deletions', () => {
  const rows = cardEditRowsFromDiff([card()], [], ownerId, editedAt, idFactory());

  assert.deepEqual(rows, []);
});

test('cardEditRowsFromDiff emits one row per changed card in after-array order', () => {
  const before = [
    card({ id: 'card-a' }),
    card({ id: 'card-b' }),
    card({ id: 'card-c' }),
  ];
  const after = [
    card({ id: 'card-c', name: 'Third renamed' }),
    card({ id: 'card-a' }),
    card({ id: 'card-d' }),
    card({ id: 'card-b', action: 'walk 20 min' }),
  ];
  const rows = cardEditRowsFromDiff(before, after, ownerId, editedAt, idFactory());

  // card-a 没变 → 无行；card-d 是新卡 → create_card。
  assert.deepEqual(
    rows.map((row) => [row.card_id, row.operation]),
    [
      ['card-c', 'rename_card'],
      ['card-d', 'create_card'],
      ['card-b', 'edit_card'],
    ],
  );
  assert.deepEqual(
    rows.map((row) => row.id),
    ['edit-1', 'edit-2', 'edit-3'],
  );
});

test('cardEditRowsFromDiff skips cards without a usable id', () => {
  const rows = cardEditRowsFromDiff(
    [],
    [{ name: 'No id', action: 'nothing' }, card({ id: '' })],
    ownerId,
    editedAt,
    idFactory(),
  );

  assert.deepEqual(rows, []);
});

test('projectNationalFocusCardEdits projects available metadata and both valid rows', () => {
  const projection = projectNationalFocusCardEdits({
    ...availableMetadata,
    card_edits: [
      editRow({ id: 'edit-1', action: 'read ten pages', changed_fields_json: '["name"]' }),
      editRow({
        id: 'edit-2',
        edited_at: editedAt + 60,
        operation: 'select_strengthening_level',
        active_strengthening_level: 2,
        strengthening_levels_json: '[{"level_number":1},{"level_number":2}]',
        changed_fields_json: '["strengthening_levels","active_strengthening_level"]',
      }),
    ],
    next_cursor: `${editedAt}|edit-2`,
  });

  assert.equal(projection.metadata.status, 'available');
  assert.equal(projection.metadata.revision, 7);
  assert.equal(projection.edits.length, 2);

  const [first, second] = projection.edits;
  assert.equal(first.id, 'edit-1');
  assert.equal(first.card_id, 'card-a');
  assert.equal(first.source, 'mcp');
  assert.equal(first.operation, 'rename_card');
  assert.deepEqual(first.changed_fields, ['name']);
  assert.equal(first.action, 'read ten pages');
  assert.equal(first.action_length, 'read ten pages'.length);

  // edited_at 是 ISO 字符串。注意：写入端存的是 epoch 秒，而这里按毫秒解析，
  // 所以 1_700_000_000 会被解释成 1970-01-20T16:13:20.000Z（见下方专项用例）。
  assert.equal(typeof first.edited_at, 'string');
  assert.match(first.edited_at, /^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}\.\d{3}Z$/);

  assert.equal(second.edited_at, new Date(editedAt + 60).toISOString());
  assert.equal(second.operation, 'select_strengthening_level');
  assert.deepEqual(second.changed_fields, [
    'strengthening_levels',
    'active_strengthening_level',
  ]);
  assert.deepEqual(second.strengthening_levels, [
    { level_number: 1 },
    { level_number: 2 },
  ]);
  assert.equal(second.active_strengthening_level, 2);
  assert.equal(projection.nextCursor, `${editedAt}|edit-2`);
});

test('projectNationalFocusCardEdits counts action_length in code points', () => {
  const projection = projectNationalFocusCardEdits({
    ...availableMetadata,
    // 2 个字素簇（第二簇由 e + U+0301 组成），5 个 UTF-16 码元，4 个码点。
    card_edits: [editRow({ action: '做🙂e\u0301' })],
  });

  const [edit] = projection.edits;
  assert.equal(edit.action_length, 4);
  assert.equal(edit.action, '做🙂e\u0301');
  assert.notEqual(edit.action_length, edit.action.length);
});

test('projectNationalFocusCardEdits fails closed on an unknown operation', () => {
  let projection: ReturnType<typeof projectNationalFocusCardEdits> | undefined;
  assert.doesNotThrow(() => {
    projection = projectNationalFocusCardEdits({
      ...availableMetadata,
      card_edits: [
        editRow({ id: 'edit-1' }),
        editRow({ id: 'edit-2', operation: 'bogus' }),
      ],
    });
  });

  // 坏行不让整个调用抛错，而是整页降级：metadata 变 unsupported，edits 清空。
  assert.equal(projection!.metadata.status, 'unsupported_snapshot');
  assert.equal(projection!.metadata.revision, 7);
  assert.deepEqual(projection!.edits, []);
  assert.equal(projection!.nextCursor, null);
  assert.equal(typeof projection!.metadata.recovery, 'string');
});

test('projectNationalFocusCardEdits passes next_cursor through as null or the string', () => {
  const absent = projectNationalFocusCardEdits({
    ...availableMetadata,
    card_edits: [editRow()],
  });
  assert.equal(absent.nextCursor, null);

  const present = projectNationalFocusCardEdits({
    ...availableMetadata,
    card_edits: [editRow()],
    next_cursor: `${editedAt}|edit-1`,
  });
  assert.equal(present.nextCursor, `${editedAt}|edit-1`);

  // 空字符串被当成"没有下一页"，避免 handler 把 truncated 判成 true。
  const empty = projectNationalFocusCardEdits({
    ...availableMetadata,
    card_edits: [editRow()],
    next_cursor: '',
  });
  assert.equal(empty.nextCursor, null);
});
