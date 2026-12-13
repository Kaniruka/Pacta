// Shared zero-dependency types and primitives for the National Focus MCP boundary.

export type JsonObject = Record<string, unknown>;

export const READONLY_SCOPE = 'national_focus:read';
export const READWRITE_SCOPE = 'national_focus:readwrite';

export type McpEndpointMode = 'readonly' | 'readwrite';
export type MemoryAccess = 'none' | 'read' | 'readwrite';
export type ScheduleAccess = 'none' | 'lighting_plans_busy' | 'lighting_plans_full_read';

export interface Store {
  rpc(name: string, args: Record<string, unknown>): Promise<unknown>;
}

export class StoreError extends Error {
  code: string;
  constructor(code: string) {
    super('Service operation failed');
    this.code = code;
  }
}

export const isObject = (value: unknown): value is JsonObject =>
  value !== null && typeof value === 'object' && !Array.isArray(value);

/** 字符串长度区间校验；类型守卫只在长度与类型都成立时返回 true。 */
export function isStringLength(
  value: unknown,
  minimum: number,
  maximum: number,
): value is string {
  return typeof value === 'string' && value.length >= minimum && value.length <= maximum;
}

/** 稳定序列化 JSON 值：对象键排序、数组保序，用于内容比较而非传输。 */
export function stableStringify(value: unknown): string {
  if (Array.isArray(value)) return `[${value.map(stableStringify).join(',')}]`;
  if (isObject(value)) {
    return `{${Object.keys(value)
      .sort()
      .map((key) => `${JSON.stringify(key)}:${stableStringify(value[key])}`)
      .join(',')}}`;
  }
  return JSON.stringify(value) ?? 'null';
}

export async function hash(value: string): Promise<string> {
  return Array.from(
    new Uint8Array(await crypto.subtle.digest('SHA-256', new TextEncoder().encode(value))),
    (v) => v.toString(16).padStart(2, '0'),
  ).join('');
}

export type ToolDispatchResult =
  | { kind: 'tool_result'; value: unknown; isError: boolean }
  | { kind: 'invalid_params'; message: string };
