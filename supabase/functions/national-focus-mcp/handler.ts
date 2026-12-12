// No external runtime dependencies: this public boundary is tested as HTTP.
import {
  buildInstructions,
  buildResources,
  getPromptResult,
  handleStaticCatalogTool,
  PROMPTS,
  READONLY_TOOLS,
  READWRITE_TOOLS,
  readResourceByUri,
} from "./mcp_catalog.ts";
import {
  hash,
  isObject,
  READONLY_SCOPE,
  READWRITE_SCOPE,
  StoreError,
  type JsonObject,
  type McpEndpointMode,
  type MemoryAccess,
  type Store,
  type ToolDispatchResult,
} from "./mcp_types.ts";
import { dispatchNationalFocusTool } from "./national_focus_tools.ts";
import {
  FAILURE_REVIEW_TOOL,
  handleFailureReviewToolCall,
  isFailureReviewTool,
} from "./failure_review.ts";
import {
  handleScheduleToolCall,
  hasScheduleAccess,
  isScheduleTool,
  parseScheduleAccess,
  SCHEDULE_READ_TOOL,
  SCHEDULE_WRITE_TOOL,
  scheduleToolsForAccess,
} from "./schedule_access.ts";
import {
  handlePersonalMemoryToolCall,
  hasPersonalMemoryAccess,
  isPersonalMemoryTool,
  memoryToolsForAccess,
  parseMemoryAccess,
} from "./personal_memory.ts";

export {
  hash,
  READONLY_SCOPE,
  READWRITE_SCOPE,
  StoreError,
  type McpEndpointMode,
  type MemoryAccess,
  type Store,
};

export interface Config {
  issuer: string;
  store: Store;
  now?: () => Date;
  newCardId?: () => string;
  newGroupId?: () => string;
}

const PROTOCOL_VERSIONS = ["2025-03-26", "2025-06-18", "2025-11-25"] as const;
const RAW_TOKEN_PATTERN = /^pacta_mcp_[a-f0-9]{64}$/;
const BEARER_TOKEN_PATTERN = /^Bearer (pacta_mcp_[a-f0-9]{64})$/;

function reply(
  status: number,
  body: unknown,
  extra: Record<string, string> = {},
): Response {
  return new Response(body === undefined ? null : JSON.stringify(body), {
    status,
    headers: {
      "Content-Type": "application/json",
      "Cache-Control": "no-store",
      "X-Content-Type-Options": "nosniff",
      "Referrer-Policy": "no-referrer",
      ...extra,
    },
  });
}

const unauthorized = () =>
  reply(401, {
    error: "invalid_token",
    recovery:
      "Create or renew a connection token in Pacta App: My -> National Focus AI Analysis.",
  });

const forbiddenScope = () =>
  reply(403, {
    error: "insufficient_scope",
    recovery:
      "This token is read-only. Create a read-write token in Pacta App or connect to /mcp/readonly.",
  });

const forbiddenMemoryScope = () =>
  reply(403, {
    error: "insufficient_scope",
    recovery:
      "This connection has no Personal Memory access. Enable memory access (read or readwrite) for it in Pacta App: Open Capabilities.",
  });

const forbiddenScheduleScope = () =>
  reply(403, {
    error: "schedule_access_disabled",
    recovery:
      "This connection has no Lighting Plan schedule access. Enable schedule access (busy or full read) for it in Pacta App: Open Capabilities, then reconnect or refresh the tool list.",
  });

const forbiddenQueryToken = () =>
  reply(403, {
    error: "query_token_not_allowed",
    recovery:
      "This connection only allows Authorization Bearer headers. Create a URL-token connection in Pacta App: Open Capabilities.",
  });

function extractCredential(
  request: Request,
  url: URL,
): { token: string; viaQuery: boolean } | null {
  const queryTokens = url.searchParams.getAll("token");
  if (queryTokens.length > 1) return null;

  const authHeader = request.headers.get("Authorization");
  if (authHeader !== null) {
    const headerToken = authHeader.match(BEARER_TOKEN_PATTERN)?.[1];
    if (!headerToken) return null;
    if (queryTokens.length === 1 && queryTokens[0] !== headerToken) return null;
    // If the token also appears in ?token=, still require allow_query_token so
    // header-only grants fail fast instead of silently accepting leaked URLs.
    return { token: headerToken, viaQuery: queryTokens.length === 1 };
  }

  if (queryTokens.length === 1 && RAW_TOKEN_PATTERN.test(queryTokens[0])) {
    return { token: queryTokens[0], viaQuery: true };
  }
  return null;
}

function resolveEndpointMode(url: URL, issuer: string): McpEndpointMode | null {
  const fullPrefix = new URL(issuer).pathname;
  const workerPrefix = `/${fullPrefix.split("/").filter(Boolean).at(-1)}`;
  const prefix = [fullPrefix, workerPrefix].find((p) =>
    url.pathname.startsWith(`${p}/`),
  );
  if (!prefix) return null;
  const path = url.pathname.slice(prefix.length);
  if (path === "/mcp" || path === "/mcp/readonly") return "readonly";
  if (path === "/mcp/readwrite") return "readwrite";
  return null;
}

function jsonRpcResult(id: string | number, value: unknown): Response {
  return reply(200, { jsonrpc: "2.0", id, result: value });
}

function jsonRpcError(
  id: string | number,
  code: number,
  message: string,
): Response {
  return reply(200, {
    jsonrpc: "2.0",
    id,
    error: {
      code,
      message,
      data: {
        recovery:
          "Call tools/list for supported tools and schemas. Pass a positive expected_revision for details or mutations.",
      },
    },
  });
}

function toJsonRpcToolResponse(
  id: string | number,
  dispatched: ToolDispatchResult,
): Response {
  if (dispatched.kind === "invalid_params") {
    return jsonRpcError(id, -32602, dispatched.message);
  }
  return jsonRpcResult(id, {
    isError: dispatched.isError,
    content: [{ type: "text", text: JSON.stringify(dispatched.value) }],
    structuredContent: dispatched.value,
  });
}

async function guardSnapshotChanged(
  dispatch: Promise<ToolDispatchResult>,
): Promise<ToolDispatchResult> {
  try {
    return await dispatch;
  } catch (error) {
    if (error instanceof StoreError && error.code === "PT409") {
      return {
        kind: "tool_result",
        isError: true,
        value: {
          error: {
            code: "snapshot_changed",
            recovery:
              "Read metadata again and retry against the new revision.",
          },
        },
      };
    }
    throw error;
  }
}

function mapHttpError(error: unknown): Response {
  if (error instanceof SyntaxError)
    return reply(400, { error: "invalid_request" });
  if (error instanceof StoreError) {
    if (error.code === "PT429")
      return reply(429, { error: "temporarily_unavailable" });
    if (error.code === "28000") return unauthorized();
    if (error.code === "PT431") return forbiddenQueryToken();
    if (error.code === "PT432") return forbiddenScheduleScope();
    if (error.code === "PT403") return forbiddenMemoryScope();
    if (error.code === "42501") return forbiddenScope();
    if (error.code === "PT426") {
      return reply(409, {
        error: "unsupported_snapshot",
        recovery:
          "Update Pacta and manually upload a v7 snapshot before using MCP writes.",
      });
    }
    if (error.code === "22023") return reply(400, { error: "invalid_request" });
  }
  return reply(503, {
    error: "service_unavailable",
    recovery: "Retry later. No business data was changed.",
  });
}

function parseJsonRpcEnvelope(body: unknown): {
  id: string | number | undefined;
  method: string;
  params: unknown;
} | null {
  if (
    !isObject(body) ||
    body.jsonrpc !== "2.0" ||
    typeof body.method !== "string" ||
    (body.id !== undefined &&
      typeof body.id !== "string" &&
      typeof body.id !== "number")
  ) {
    return null;
  }
  return { id: body.id, method: body.method, params: body.params };
}

export function createHandler(
  config: Config,
): (request: Request) => Promise<Response> {
  const { store } = config;
  const now = config.now ?? (() => new Date());
  const newCardId = config.newCardId ?? (() => crypto.randomUUID());
  const newGroupId = config.newGroupId ?? (() => crypto.randomUUID());
  const issuer = config.issuer.replace(/\/$/, "");

  return async (request) => {
    const url = new URL(request.url);
    const origin = request.headers.get("Origin");
    try {
      if (origin) return reply(403, { error: "origin_denied" });

      const mode = resolveEndpointMode(url, issuer);
      if (!mode) return reply(404, { error: "not_found" });

      const credential = extractCredential(request, url);
      if (!credential) return unauthorized();

      const requiredScope =
        mode === "readwrite" ? READWRITE_SCOPE : READONLY_SCOPE;
      const tokenHash = await hash(credential.token);
      const metadata = await store.rpc("read_national_focus_mcp_metadata", {
        p_token_hash: tokenHash,
        p_required_scope: requiredScope,
        p_via_query: credential.viaQuery,
      });
      const memoryAccess = parseMemoryAccess(metadata);
      const scheduleAccess = parseScheduleAccess(metadata);

      if (request.method === "GET" || request.method === "DELETE") {
        return reply(405, { error: "method_not_allowed" }, { Allow: "POST" });
      }
      if (request.method !== "POST") {
        return reply(405, { error: "method_not_allowed" });
      }

      const envelope = parseJsonRpcEnvelope(await request.json());
      if (!envelope) {
        return reply(400, {
          jsonrpc: "2.0",
          id: null,
          error: { code: -32600, message: "Invalid request" },
        });
      }
      if (envelope.id === undefined) return reply(202, undefined);

      const { id, method, params } = envelope;

      if (method === "initialize") {
        const requested = isObject(params) ? params.protocolVersion : undefined;
        const protocolVersion =
          typeof requested === "string" &&
          (PROTOCOL_VERSIONS as readonly string[]).includes(requested)
            ? requested
            : "2025-11-25";
        return jsonRpcResult(id, {
          protocolVersion,
          serverInfo: {
            name: "Pacta-MCP",
            title: "Pacta MCP",
            version: "5.0.0",
            websiteUrl: "https://github.com/Kaniruka/Pacta",
          },
          capabilities: { tools: {}, resources: {}, prompts: {} },
          instructions: buildInstructions(mode, memoryAccess, scheduleAccess),
        });
      }

      if (method === "ping") return jsonRpcResult(id, {});

      const endpointTools =
        mode === "readwrite" ? READWRITE_TOOLS : READONLY_TOOLS;
      // Memory visibility follows the grant's memory_access only, orthogonal to endpoint mode.
      // Schedule visibility follows the grant's schedule_access only; the write
      // tool additionally requires the readwrite endpoint.
      const scheduleTools = [
        ...scheduleToolsForAccess(scheduleAccess),
        ...(mode === "readwrite" && scheduleAccess !== "none"
          ? [SCHEDULE_WRITE_TOOL]
          : []),
      ];
      const activeTools = [
        ...endpointTools,
        ...memoryToolsForAccess(memoryAccess),
        ...scheduleTools,
      ];
      const activeToolNames = new Set(activeTools.map((item) => item.name));

      if (method === "tools/list")
        return jsonRpcResult(id, { tools: activeTools });
      if (method === "resources/list")
        return jsonRpcResult(id, { resources: buildResources() });
      if (method === "resources/read") {
        const uri = isObject(params) ? params.uri : undefined;
        if (typeof uri !== "string" || !uri)
          return jsonRpcError(id, -32602, "Invalid resource uri");
        const content = readResourceByUri(uri);
        if (!content) return jsonRpcError(id, -32602, "Unknown resource uri");
        return jsonRpcResult(id, { contents: [content] });
      }

      if (method === "prompts/list")
        return jsonRpcResult(id, { prompts: PROMPTS });
      if (method === "prompts/get") {
        const promptName = isObject(params) ? params.name : undefined;
        const promptArgs: JsonObject =
          isObject(params) && isObject(params.arguments)
            ? params.arguments
            : {};
        const prompt = getPromptResult(
          promptName,
          promptArgs,
          mode,
          memoryAccess,
        );
        if (!prompt) return jsonRpcError(id, -32602, "Unknown prompt");
        return jsonRpcResult(id, prompt);
      }

      if (method !== "tools/call")
        return jsonRpcError(id, -32601, "Method not found");

      if (
        isObject(params) &&
        typeof params.name === "string" &&
        isPersonalMemoryTool(params.name) &&
        !hasPersonalMemoryAccess(params.name, memoryAccess)
      ) {
        // Hidden from tools/list, and rejected server-side even when a client
        // remembers the name from an earlier grant or a wider access level.
        return forbiddenMemoryScope();
      }
      if (
        isObject(params) &&
        typeof params.name === "string" &&
        isScheduleTool(params.name) &&
        !hasScheduleAccess(params.name, scheduleAccess)
      ) {
        // Hidden from tools/list, and rejected server-side even when a client
        // remembers the name from an earlier grant.
        return forbiddenScheduleScope();
      }
      if (
        !isObject(params) ||
        typeof params.name !== "string" ||
        !activeToolNames.has(params.name)
      ) {
        return jsonRpcError(id, -32602, "Unknown tool");
      }

      const args = params.arguments ?? {};
      if (!isObject(args))
        return jsonRpcError(id, -32602, "Invalid tool arguments");

      if (isPersonalMemoryTool(params.name)) {
        const memoryResult = await handlePersonalMemoryToolCall({
          name: params.name,
          args,
          tokenHash,
          store,
        });
        return toJsonRpcToolResponse(id, memoryResult);
      }

      if (isScheduleTool(params.name)) {
        const scheduleResult = await guardSnapshotChanged(
          handleScheduleToolCall({
            name: params.name,
            args,
            tokenHash,
            store,
            now,
          }),
        );
        return toJsonRpcToolResponse(id, scheduleResult);
      }

      if (isFailureReviewTool(params.name)) {
        const reviewResult = await guardSnapshotChanged(
          handleFailureReviewToolCall({
            args,
            tokenHash,
            store,
          }),
        );
        return toJsonRpcToolResponse(id, reviewResult);
      }

      const staticResult = handleStaticCatalogTool(params.name, args);
      if (staticResult !== null) {
        return toJsonRpcToolResponse(id, staticResult);
      }

      const toolResult = await dispatchNationalFocusTool(
        {
          store,
          tokenHash,
          requiredScope,
          metadata,
          now,
          newCardId,
          newGroupId,
        },
        params.name,
        args,
      );
      return toJsonRpcToolResponse(id, toolResult);
    } catch (error) {
      return mapHttpError(error);
    }
  };
}
