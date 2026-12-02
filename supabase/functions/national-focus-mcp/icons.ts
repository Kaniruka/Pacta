export interface NationalFocusIconEntry {
  readonly key: string;
  readonly label: string;
  readonly category: string;
}

export const SUPPORTED_ICON_PREFIXES = [
  'lucide:',
  'tabler:',
  'material:',
  'cupertino:',
] as const;

// Mirrors the 53 curated Lucide icons in lib/src/national_focus/national_focus_icons.dart.
export const NATIONAL_FOCUS_LUCIDE_ICONS: readonly NationalFocusIconEntry[] = [
  { key: 'lucide:book-open', label: '阅读', category: '学习与专注' },
  { key: 'lucide:sunrise', label: '晨间', category: '晨间与作息' },
  { key: 'lucide:pen-line', label: '写作', category: '学习与专注' },
  { key: 'lucide:notebook-pen', label: '日记', category: '反思与治理' },
  { key: 'lucide:calendar-check', label: '计划', category: '反思与治理' },
  { key: 'lucide:list-checks', label: '待办', category: '反思与治理' },
  { key: 'lucide:target', label: '专注', category: '学习与专注' },
  { key: 'lucide:graduation-cap', label: '学习', category: '学习与专注' },
  { key: 'lucide:brain', label: '记忆', category: '学习与专注' },
  { key: 'lucide:languages', label: '语言', category: '学习与专注' },
  { key: 'lucide:code-xml', label: '编程', category: '学习与专注' },
  { key: 'lucide:calculator', label: '计算', category: '学习与专注' },
  { key: 'lucide:flask-conical', label: '实验', category: '学习与专注' },
  { key: 'lucide:eye', label: '观察', category: '戒断与界限' },
  { key: 'lucide:dumbbell', label: '力量', category: '运动与健康' },
  { key: 'lucide:footprints', label: '跑步', category: '运动与健康' },
  { key: 'lucide:waves', label: '游泳', category: '运动与健康' },
  { key: 'lucide:person-standing', label: '站立', category: '戒断与界限' },
  { key: 'lucide:heart-pulse', label: '健康', category: '运动与健康' },
  { key: 'lucide:moon', label: '睡眠', category: '晨间与作息' },
  { key: 'lucide:alarm-clock', label: '起床', category: '晨间与作息' },
  { key: 'lucide:droplet', label: '喝水', category: '运动与健康' },
  { key: 'lucide:coffee', label: '咖啡', category: '生活与整理' },
  { key: 'lucide:salad', label: '饮食', category: '运动与健康' },
  { key: 'lucide:chef-hat', label: '烹饪', category: '生活与整理' },
  { key: 'lucide:sparkles', label: '整理', category: '生活与整理' },
  { key: 'lucide:spray-can', label: '清洁', category: '生活与整理' },
  { key: 'lucide:washing-machine', label: '洗衣', category: '生活与整理' },
  { key: 'lucide:home', label: '家务', category: '生活与整理' },
  { key: 'lucide:sprout', label: '植物', category: '生活与整理' },
  { key: 'lucide:sun', label: '阳光', category: '晨间与作息' },
  { key: 'lucide:wind', label: '呼吸', category: '戒断与界限' },
  { key: 'lucide:clipboard-check', label: '打卡', category: '反思与治理' },
  { key: 'lucide:refresh-ccw', label: '复盘', category: '反思与治理' },
  { key: 'lucide:flag', label: '目标', category: '反思与治理' },
  { key: 'lucide:flame', label: '坚持', category: '反思与治理' },
  { key: 'lucide:gift', label: '奖励', category: '反思与治理' },
  { key: 'lucide:piggy-bank', label: '储蓄', category: '生活与整理' },
  { key: 'lucide:wallet', label: '理财', category: '生活与整理' },
  { key: 'lucide:phone-off', label: '远离手机', category: '戒断与界限' },
  { key: 'lucide:cigarette-off', label: '戒烟', category: '戒断与界限' },
  { key: 'lucide:candy-off', label: '少糖', category: '戒断与界限' },
  { key: 'lucide:users', label: '家人', category: '社交与休闲' },
  { key: 'lucide:message-circle', label: '沟通', category: '社交与休闲' },
  { key: 'lucide:heart-handshake', label: '感恩', category: '社交与休闲' },
  { key: 'lucide:clock', label: '时间', category: '戒断与界限' },
  { key: 'lucide:music', label: '音乐', category: '社交与休闲' },
  { key: 'lucide:palette', label: '绘画', category: '社交与休闲' },
  { key: 'lucide:film', label: '电影', category: '社交与休闲' },
  { key: 'lucide:trees', label: '自然', category: '社交与休闲' },
  { key: 'lucide:plane', label: '旅行', category: '社交与休闲' },
  { key: 'lucide:bell', label: '提醒', category: '学习与专注' },
  { key: 'lucide:lightbulb', label: '灵感', category: '反思与治理' },
];

/**
 * A group icon is persisted into the shared cloud snapshot, so only curated
 * keys are accepted: an unknown key would render as the default icon on every
 * device and could never be cleaned up from MCP again.
 */
const NATIONAL_FOCUS_ICON_KEYS: ReadonlySet<string> = new Set(
  NATIONAL_FOCUS_LUCIDE_ICONS.map((entry) => entry.key),
);

export function isValidNationalFocusIconKey(value: unknown): boolean {
  if (typeof value !== 'string') return false;
  return NATIONAL_FOCUS_ICON_KEYS.has(value.trim());
}
