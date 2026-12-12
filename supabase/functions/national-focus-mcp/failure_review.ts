/**
 * Constrained collaborative failure-review writeback for the readwrite endpoint (R6).
 *
 * The AI may only revise, after an in-chat user confirmation, the editable human
 * layer of existing failure records: the batch shared_explanation, the per-card
 * failure_reason and the reviewed_at marker. Frozen tree snapshots, causes,
 * streaks, successful_days, lighting state and deletion stay App-only; the SQL
 * function rewrites nothing else.
 */
import { isObject, StoreError, type JsonObject, type Store, type ToolDispatchResult } from './mcp_types.ts';
import { projectNationalFocusHistory, projectNationalFocusMetadata } from './projection.ts';

export const FAILURE_REVIEW_TOOL = {
  name: 'update_national_focus_failure_review',
  description:
    'Record the outcome of a collaborative failure review after the user explicitly confirms it in chat: update the batch shared_explanation, per-card failure_reason and reviewed_at (epoch seconds) on existing failure records under expected_revision CAS. Only ids returned by list_national_focus_failures can be updated; frozen tree snapshots, causes, streaks, successful_days and lighting state are immutable, and deleting failure records remains App-only.',
  inputSchema: {
    type: 'object',
    properties: {
      expected_revision: { type: 'integer', minimum: 1 },
      updates: {
        type: 'array',
        minItems: 1,
        maxItems: 200,
        items: {
          type: 'object',
          properties: {
            id: { type: 'string', minLength: 1, maxLength: 200 },
            shared_explanation: { type: ['string', 'null'], maxLength: 500 },
            failure_reason: { type: ['string', 'null'], maxLength: 500 },
            reviewed_at: { type: ['integer', 'null'], minimum: 0 },
          },
          required: ['id', 'shared_explanation', 'failure_reason', 'reviewed_at'],
          additionalProperties: false,
        },
      },
      summary: { type: 'string', minLength: 1, maxLength: 200 },
    },
    required: ['expected_revision', 'updates', 'summary'],
    additionalProperties: false,
  },
  annotations: { readOnlyHint: false, destructiveHint: false, idempotentHint: false, openWorldHint: false },
};

const REVIEW_KEYS = new Set(['expected_revision', 'updates', 'summary']);
const REVIEW_UPDATE_KEYS = ['id', 'shared_explanation', 'failure_reason', 'reviewed_at'] as const;

const REVIEW_LIMITATIONS =
  'Only the editable human layer is written: batch shared_explanation, per-card failure_reason and reviewed_at. The frozen tree snapshot, the original failure cause, streaks, successful_days and lighting state are never modified, and failure records can only be deleted inside the App.';

export function isFailureReviewTool(name: string): boolean {
  return name === FAILURE_REVIEW_TOOL.name;
}

export function buildFailureReviewInstructions(mode: string): string[] {
  if (mode !== 'readwrite') {
    return [
      'This endpoint is read-only: review failures conversationally and give the user the exact explanation text to paste in Pacta App; failure writeback is unavailable.',
    ];
  }
  return [
    'Collaborative failure review writeback is available: after discussing the records and getting an explicit user confirmation, call update_national_focus_failure_review with expected_revision, the affected failure ids, the confirmed batch shared_explanation, the per-card failure_reason where the user supplied one, and reviewed_at (epoch seconds). Never invent reasons; leave failure_reason null when the user keeps it blank, and never attempt to delete a failure record.',
  ];
}

function isStringLength(value: unknown, minimum: number, maximum: number): value is string {
  return typeof value === 'string' && value.length >= minimum && value.length <= maximum;
}

export function validateFailureReviewArgs(
  args: JsonObject,
):
  | {
      ok: true;
      expectedRevision: number;
      updates: Array<{
        id: string;
        shared_explanation: string | null;
        failure_reason: string | null;
        reviewed_at: number | null;
      }>;
      summary: string;
    }
  | { ok: false; message: string } {
  if (
    Object.keys(args).some((key) => !REVIEW_KEYS.has(key))
    || !Number.isSafeInteger(args.expected_revision)
    || Number(args.expected_revision) < 1
    || !Array.isArray(args.updates)
    || args.updates.length < 1
    || args.updates.length > 200
    || !isStringLength(args.summary, 1, 200)
  ) {
    return { ok: false, message: 'Invalid failure review arguments' };
  }
  const seen = new Set<string>();
  const updates: Array<{
    id: string;
    shared_explanation: string | null;
    failure_reason: string | null;
    reviewed_at: number | null;
  }> = [];
  for (const raw of args.updates) {
    if (!isObject(raw) || Object.keys(raw).length !== REVIEW_UPDATE_KEYS.length) {
      return { ok: false, message: 'Invalid failure review update row' };
    }
    if (Object.keys(raw).some((key) => !(REVIEW_UPDATE_KEYS as readonly string[]).includes(key))) {
      return { ok: false, message: 'Invalid failure review update row' };
    }
    if (!isStringLength(raw.id, 1, 200)) {
      return { ok: false, message: 'Invalid failure review update row' };
    }
    if (
      !(raw.shared_explanation === null || isStringLength(raw.shared_explanation, 1, 500))
      || (typeof raw.shared_explanation === 'string'
        && raw.shared_explanation.trim() !== raw.shared_explanation)
      || !(raw.failure_reason === null || isStringLength(raw.failure_reason, 1, 500))
      || (typeof raw.failure_reason === 'string'
        && raw.failure_reason.trim() !== raw.failure_reason)
      || !(raw.reviewed_at === null
        || (Number.isSafeInteger(raw.reviewed_at) && Number(raw.reviewed_at) >= 0))
    ) {
      return { ok: false, message: 'Invalid failure review update row' };
    }
    if (seen.has(raw.id)) {
      return { ok: false, message: 'Duplicate failure review id' };
    }
    seen.add(raw.id);
    updates.push({
      id: raw.id,
      shared_explanation: raw.shared_explanation as string | null,
      failure_reason: raw.failure_reason as string | null,
      reviewed_at: raw.reviewed_at as number | null,
    });
  }
  return {
    ok: true,
    expectedRevision: Number(args.expected_revision),
    updates,
    summary: args.summary,
  };
}

export async function handleFailureReviewToolCall(params: {
  readonly args: JsonObject;
  readonly tokenHash: string;
  readonly store: Store;
}): Promise<ToolDispatchResult> {
  const { args, tokenHash, store } = params;
  const parsed = validateFailureReviewArgs(args);
  if (!parsed.ok) return { kind: 'invalid_params', message: parsed.message };

  const historyRaw = (await store.rpc('read_national_focus_mcp_history_snapshot', {
    p_token_hash: tokenHash,
    p_expected_revision: parsed.expectedRevision,
  })) as JsonObject;
  const history = projectNationalFocusHistory(historyRaw);
  if (history.metadata.status !== 'available') {
    return {
      kind: 'tool_result',
      isError: true,
      value: {
        metadata: history.metadata,
        error: {
          code: history.metadata.status,
          recovery: 'Ensure a v7 Cloud Data Snapshot is uploaded in Pacta App before reviewing failures.',
        },
      },
    };
  }
  if (history.metadata.revision !== parsed.expectedRevision) {
    return {
      kind: 'tool_result',
      isError: true,
      value: {
        metadata: history.metadata,
        error: {
          code: 'snapshot_changed',
          recovery: 'Read metadata again and restart the failure review against the new revision.',
        },
      },
    };
  }

  const knownIds = new Set(history.events.map((event) => event.id));
  const missing = parsed.updates.filter((update) => !knownIds.has(update.id)).map((update) => update.id);
  if (missing.length > 0) {
    return {
      kind: 'tool_result',
      isError: true,
      value: {
        metadata: history.metadata,
        error: {
          code: 'failure_not_found',
          recovery:
            'Only existing failure record ids can be updated. List failures at this revision and retry with returned ids.',
          missing_ids: missing.slice(0, 20),
        },
      },
    };
  }

  try {
    const writeRaw = (await store.rpc('write_national_focus_mcp_failure_review', {
      p_token_hash: tokenHash,
      p_expected_revision: parsed.expectedRevision,
      p_updates: parsed.updates,
      p_tool_name: FAILURE_REVIEW_TOOL.name,
      p_summary: parsed.summary,
    })) as JsonObject;
    const metadata = projectNationalFocusMetadata(writeRaw);
    return {
      kind: 'tool_result',
      isError: false,
      value: {
        metadata,
        no_op: writeRaw.no_op === true,
        updated_count: Number.isSafeInteger(writeRaw.updated_count) ? writeRaw.updated_count : parsed.updates.length,
        updated_failure_ids: parsed.updates.map((update) => update.id),
        summary: parsed.summary,
        limitations: REVIEW_LIMITATIONS,
        reminder:
          'Cloud snapshot updated with automatic backup. Manually download in Pacta App to apply to a device.',
      },
    };
  } catch (error) {
    if (error instanceof StoreError && error.code === 'PT409') {
      return {
        kind: 'tool_result',
        isError: true,
        value: {
          metadata: history.metadata,
          error: {
            code: 'snapshot_changed',
            recovery: 'Read metadata again and restart the failure review against the new revision.',
          },
        },
      };
    }
    throw error;
  }
}