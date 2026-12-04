/**
 * C14：从一次 MCP 写入的卡片前后镜像推导编辑历史行。
 *
 * 比起在每个变更函数埋点，比较前后两份 `local_national_focus_cards` 更不容易
 * 漏记：任何一个改动字段都会在差异里出现，新增的卡也天然被覆盖。代价是无法
 * 区分"rename"与"edit"的具体意图，所以这里只按实际变化的字段分类：
 *
 *   * 只有 name 变 → rename_card
 *   * 只有 strengthening_levels / active_strengthening_level 变 → 强化档位操作
 *   * 其余实质字段变 → edit_card
 *   * 只有 icon_key 变 → 不记录（与 App 侧一致：图标不是实质改动）
 *
 * 只读不写；不修改传入的镜像。
 */

type JsonObject = Record<string, unknown>;

const SUBSTANTIVE_FIELDS = [
  'name',
  'action',
  'exception_notes',
  'active_strengthening_level',
] as const;

/// 只影响强化档位定义、不影响当前选中档的字段。
const STRENGTHENING_DEFINITION_FIELDS = ['strengthening_levels'] as const;

const ALL_RECORDED_FIELDS = [
  'name',
  'action',
  'exception_notes',
  'active_strengthening_level',
  'strengthening_levels',
] as const;

const object = (value: unknown): value is JsonObject =>
  value !== null && typeof value === 'object' && !Array.isArray(value);

/** 稳定比较两个 JSON 值：对象按键排序，数组保序。 */
function stableStringify(value: unknown): string {
  if (Array.isArray(value)) {
    return '[' + value.map(stableStringify).join(',') + ']';
  }
  if (object(value)) {
    const keys = Object.keys(value).sort();
    return (
      '{' +
      keys
        .map((key) => JSON.stringify(key) + ':' + stableStringify(value[key]))
        .join(',') +
      '}'
    );
  }
  return JSON.stringify(value) ?? 'null';
}

/** 两张卡之间被改动的字段名，按固定顺序。 */
export function changedCardFields(
  before: JsonObject,
  after: JsonObject,
): string[] {
  const changed: string[] = [];
  for (const field of ALL_RECORDED_FIELDS) {
    if (stableStringify(before[field]) !== stableStringify(after[field])) {
      changed.push(field);
    }
  }
  return changed;
}

/** 只按改动字段决定操作名；返回 null 表示这次改动不该进历史。 */
export function cardEditOperation(changed: string[]): string | null {
  if (changed.length === 0) return null;
  const strengthening = changed.filter((field) =>
    (STRENGTHENING_DEFINITION_FIELDS as readonly string[]).includes(field),
  );
  const substantive = changed.filter((field) =>
    (SUBSTANTIVE_FIELDS as readonly string[]).includes(field),
  );
  if (substantive.length === 0) {
    // 只改了档位定义（动作/触发条件覆盖），没换当前选中的档。
    return strengthening.length > 0 ? 'edit_strengthening_level' : null;
  }
  if (substantive.length === 1 && substantive[0] === 'name') {
    return 'rename_card';
  }
  const onlyStrengthening = substantive.every(
    (field) =>
      field === 'strengthening_levels' ||
      field === 'active_strengthening_level',
  );
  if (onlyStrengthening) {
    return substantive.includes('active_strengthening_level')
      ? 'select_strengthening_level'
      : 'edit_strengthening_level';
  }
  return 'edit_card';
}

export interface CardEditRow {
  user_id: string;
  id: string;
  card_id: string;
  edited_at: number;
  source: 'mcp';
  operation: string;
  name: string;
  action: string;
  exception_notes: string | null;
  active_strengthening_level: number | null;
  strengthening_levels_json: string;
  changed_fields_json: string;
}

/**
 * 比较前后卡片镜像，产出本次写入应追加的编辑历史行。
 *
 * `newId` 用于生成本地行 id；默认用 crypto.randomUUID，测试可注入固定实现。
 */
export function cardEditRowsFromDiff(
  beforeCards: unknown,
  afterCards: unknown,
  ownerId: string,
  editedAt: number,
  newId: () => string = () => crypto.randomUUID(),
): CardEditRow[] {
  const before = Array.isArray(beforeCards) ? beforeCards.filter(object) : [];
  const after = Array.isArray(afterCards) ? afterCards.filter(object) : [];
  const beforeById = new Map<string, JsonObject>();
  for (const card of before) {
    const id = card.id;
    if (typeof id === 'string' && id !== '') beforeById.set(id, card);
  }

  const rows: CardEditRow[] = [];
  for (const card of after) {
    const cardId = card.id;
    if (typeof cardId !== 'string' || cardId === '') continue;
    const previous = beforeById.get(cardId);
    const changed = previous === undefined ? ['created'] : changedCardFields(previous, card);
    const operation = previous === undefined ? 'create_card' : cardEditOperation(changed);
    if (operation === null) continue;
    const levels = Array.isArray(card.strengthening_levels)
      ? card.strengthening_levels
      : [];
    const activeLevel = card.active_strengthening_level;
    rows.push({
      user_id: ownerId,
      id: newId(),
      card_id: cardId,
      edited_at: editedAt,
      source: 'mcp',
      operation,
      name: typeof card.name === 'string' ? card.name : '',
      action: typeof card.action === 'string' ? card.action : '',
      exception_notes:
        typeof card.exception_notes === 'string' ? card.exception_notes : null,
      active_strengthening_level:
        typeof activeLevel === 'number' ? activeLevel : null,
      strengthening_levels_json: JSON.stringify(levels),
      changed_fields_json: JSON.stringify(
        previous === undefined ? ['created'] : changed,
      ),
    });
  }
  return rows;
}
