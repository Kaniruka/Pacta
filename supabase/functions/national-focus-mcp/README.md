# National Focus MCP v7 (Scoped Bearer Tokens + Constrained Writes + Card Edit History + Schedule Access + Skills-over-MCP)

This release exposes National Focus snapshot metadata, current tree/library/card details, read-only failure history with frozen trees, **National Focus groups (国策组)**, **hidden card edit history (`list_national_focus_card_edits`)**, **Personal Memory (个人记忆)** guarded by an orthogonal per-connection `memory_access` grant, **opt-in per-connection Lighting Plan schedule access (`schedule_access`)** with `get_national_focus_schedules` / `write_national_focus_lighting_schedules`, **collaborative failure-review writeback (`update_national_focus_failure_review`)**, **Skills-over-MCP** (`initialize.instructions`, `list_skills` / `get_skill`, `resources/list` + `resources/read`, `prompts/list` + `prompts/get`), and constrained National Focus card/tree/group writes (including single-batch `temp_id` creation/mounting) behind Scoped Bearer Tokens.

## Endpoints & Scopes

| Endpoint | Required Token Scope | Capabilities |
| --- | --- | --- |
| `POST .../national-focus-mcp/mcp/readonly` (and `/mcp` alias) | `national_focus:read` or `national_focus:readwrite` | Read metadata, tree (cards + groups), library, card, failure summaries/frozen details, card edit history (`list_national_focus_card_edits`), built-in icons (`list_national_focus_icons`), built-in skills/resources/prompts, schedule reads (`get_national_focus_schedules`) when the grant has schedule access, and — only with `memory_access` `read`/`readwrite` — Personal Memory read tools |
| `POST .../national-focus-mcp/mcp/readwrite` | `national_focus:readwrite` | All read + skill tools, plus constrained card/tree/group write tools (`create`, `update`, `move`, `set_deleted`, `create_national_focus_group`, `update_national_focus_group`, `set_national_focus_group_members`, `disband_national_focus_group`, `batch_mutate_national_focus`), lighting-plan schedule writes (`write_national_focus_lighting_schedules`) when schedule access is on, failure-review writeback (`update_national_focus_failure_review`), plus `mutate_personal_memory` when the grant's `memory_access` is `readwrite` |

Personal Memory and Lighting Plan schedule access are orthogonal to the endpoint mode and the main scope: both come from the grant row and are re-read on every request.

### Personal Memory access (`memory_access`)

`national_focus_mcp_grants.memory_access` (`none` / `read` / `readwrite`) defaults to `none`, is adjustable in place from 「开放能力」 (effective on the next request, without reissuing the token), and is capped at `read` whenever the grant's main scope is `national_focus:read`.

| `memory_access` | Memory tools in `tools/list` | Server-side behavior |
| --- | --- | --- |
| `none` (default) | none | memory tool calls are rejected with HTTP `403 insufficient_scope` |
| `read` | `get_personal_memory_index`, `get_personal_memory_entries` | read-only; writes stay unavailable |
| `readwrite` | both read tools + `mutate_personal_memory` | reads and atomic writes |

Memory content is never exposed through static MCP `resources`; `resources/list` stays limited to skills and built-in icon keys. `personal-memory` skill guidance is appended to `initialize.instructions` only for `read` / `readwrite` grants. `refine_personal_memory` stays available for every grant and, at `none`, starts by asking the user to enable memory access first.

### Lighting Plan schedule access (`schedule_access`)

`national_focus_mcp_grants.schedule_access` (`none` / `lighting_plans_busy` / `lighting_plans_full_read`) defaults to `none`, is **independent of `national_focus:readwrite`**, and is adjustable in place from 「开放能力 → 连接设置」 (effective on the next request, without reissuing the token).

| `schedule_access` | Schedule tools in `tools/list` | Server-side behavior |
| --- | --- | --- |
| `none` (default) | none | schedule tool calls are rejected with HTTP `403 schedule_access_disabled` (PostgreSQL `PT432`) |
| `lighting_plans_busy` | `get_national_focus_schedules`; `write_national_focus_lighting_schedules` on `/mcp/readwrite` | lighting-plan schedules/rules are readable and writable; other schedules expose only anonymized busy windows (start/end/all-day, no titles/notes) |
| `lighting_plans_full_read` | same tools | additionally returns full read-only titles/notes of non-lighting schedules as scheduling reference; non-lighting schedules remain strictly read-only |

Lighting Plans are passive one-way links (`national_focus_card_id != null`, mutually exclusive with `task_id`): schedule writes never light or extinguish a card. `write_national_focus_lighting_schedules` sends the complete desired set of lighting-plan instances and recurring rules; omitted rows are deleted, recurring rule instances are re-derived by the App, non-lighting rows are preserved byte-for-byte server-side, and a provided id that already exists as a non-lighting schedule is refused. Writes keep CAS `expected_revision`, automatic 15-version backups, the no-op revision guard and audit logging.

### Connection management (App-side RPCs)

Active (non-revoked, non-expired) connections can be renamed (`rename_national_focus_mcp_grant`, trimmed 1–80 chars) and have their lease extended in place (`extend_national_focus_mcp_grant_lease`: `+7 days`, `+30 days`, never expires) without rotating the bearer token; revoked or expired grants cannot be revived. Historical `national_focus_mcp_audit_logs.grant_label` stays immutable, and server-stamped cloud snapshot source labels use `grant_label（MCP）` (matching device labels such as `型号（Android）`) instead of the removed middle-dot form.

Legacy OAuth DCR endpoints (`/register`, `/authorize`, `/token`, `/resource-metadata`, `/.well-known/openid-configuration`) are removed.

## Deploy

Apply `supabase/migrations/202612120001_cloud_snapshot_schema_v7.sql`, `supabase/migrations/202612130002_open_capabilities_r4_r5_r6.sql` (connection rename/lease, `schedule_access`, schedule/failure-review write RPCs and the `（MCP）` source label), the Personal Memory migrations (`202612060001_personal_memory.sql`, `202612060002_personal_memory_writes.sql`, `202612070001_personal_memory_audit_separator.sql`), and the per-connection URL query token migration (`202612080001_mcp_opt_in_query_token.sql`) after existing snapshot migrations, regenerate the bundled skill module when `skills/` changes, and deploy:

```powershell
python scripts/sync_mcp_skills.py
supabase db push
supabase secrets set PACTA_MCP_PUBLIC_URL=https://PROJECT.supabase.co/functions/v1/national-focus-mcp
supabase functions deploy national-focus-mcp --no-verify-jwt
```

`PACTA_MCP_PUBLIC_URL` is the canonical HTTPS issuer without trailing `/mcp`. The runtime reads `SUPABASE_URL` and server-only `SUPABASE_SERVICE_ROLE_KEY` (or `SUPABASE_SECRET_KEYS`). Gateway JWT verification is disabled for this function only because clients authenticate with opaque `pacta_mcp_...` Scoped Bearer Tokens validated via SHA-256 hash in PostgreSQL on every request.

### Authentication Transport (`Authorization` Header & Opt-In `?token=`)

- By default, connections require `Authorization: Bearer pacta_mcp_<64hex>` (`allow_query_token = false`).
- Connections created with the **URL 令牌** (`url_token`) preset persist `allow_query_token = true` (immutable after creation) so headerless clients such as Gemini Web can connect via `https://.../mcp/{readonly|readwrite}?token=pacta_mcp_<64hex>` (and `/mcp?token=...`). Opt-in connections still accept `Authorization: Bearer` headers as well.
- Parsing is strict: only the exact `token` query parameter is recognized; multiple `token` parameters return `401 invalid_token`; when an `Authorization` header is present it never falls back to `?token=`, and a conflicting `?token=` returns `401 invalid_token`.
- A valid active grant with `allow_query_token = false` accessed via `?token=` returns HTTP `403 query_token_not_allowed` (PostgreSQL `PT431`), while invalid, expired, revoked, or suspended tokens return `401 invalid_token`. Browser `Origin` headers remain rejected with `403 origin_denied`.

## Connect & Manage Tokens

1. Sign in to Pacta App and open **My → National Focus AI Analysis** (or **National Focus Tree → More → National Focus AI Analysis**).
2. Tap **Create Connection**, select an Agent preset (**Antigravity**, **Claude Code**, **Codex**, **DSH**, **Cursor**, **Generic HTTP MCP**, or **URL 令牌** for headerless clients like Gemini Web), choose **Read-only** or **Read-write**, and pick an expiry (`30m`, `24h`, `7d`, `30d`, **Never expires**, or a custom duration).
3. Copy the one-time generated Bearer token, client configuration, or (for **URL 令牌** connections) the complete `?token=` endpoint URL. Tokens are stored only as SHA-256 hashes and are never shown again; treat URL-token endpoints as secrets and never share or screenshot them.
4. Review recent reads/writes in the audit log section, or revoke one / all active connections at any time. Revocation and user suspension take effect immediately on the next MCP call.

## National Focus Group & Card Edit History Model (Cloud Snapshot v7)

A group is a **pure container**: it stores structure and tolerance only, and every counter below is derived from its member cards on each projection.

- **Flat atomic members (Q1)**: a member is a tree card with `group_id` set, `parent_id = null` and `parent_group_id = null`, and it can hold no child cards and no child groups. A group hangs under at most one parent, either a non-member tree card (`parent_card_id`) or another group (`parent_group_id`).
- **Tolerance (Q3)**: `allowed_failures` defaults to `1` and is clamped to `0..max(0, member_count - 1)`; `min_required_count = member_count - effective_allowed_failures` (`>= 1`). A negative tolerance is refused, not coerced.
- **Derived three-state (Q4)**: `lit` when `lit_count >= min_required_count`; `pending_today_confirmation` when `lit_count + pending_count >= min_required_count`; `extinguished` otherwise. Exceeding tolerance cascades **downstream only** — sibling members never cascade each other, and surviving `lit` siblings still earn normal streaks.
- **Q10 boundary**: an extinguished group (or extinguished parent card/group) may never end up with `lit` or `pending_today_confirmation` cards downstream, including the members of a downstream child group. MCP refuses such a write instead of producing a state the runtime cannot reach.
- **Frozen history**: `local_national_focus_failures.tree_snapshot` is the JSON text `{"cards": [...], "groups": [...]}`; frozen groups carry structure and stored tolerance only, never derived counters.
- **Card edit history**: `local_national_focus_card_edits` records substantive create/rename/edit/strengthening changes (`create_card`, `rename_card`, `edit_card`, `edit_strengthening_level`, `select_strengthening_level`), capped at the latest 50 rows per card. Icon-only changes are excluded, and MCP writes always record `source = 'mcp'`.

Read surfaces:

- `get_national_focus_tree` returns `cards` (with `group_id`, `parent_group_id`, `cascade_source_group_id`) plus `groups` (with `member_card_ids`, `lit_count`, `pending_count`, `extinguished_count`, `min_required_count`, `effective_allowed_failures`, `derived_state`). `read_national_focus_mcp_snapshot` remains strictly 4 tables (excluding edit history so tree reads stay compact).
- `get_national_focus_failure` returns the frozen event with `cards` and `groups` (and keeps `tree_snapshot` as an alias of `cards`).
- `list_national_focus_failures` stays compact: summaries add `frozen_tree_card_count`, `frozen_tree_group_count` and `cascaded_group_ids`, and only include frozen trees when `include_tree_snapshot: true` (`tree_snapshot` + `tree_groups`).
- `list_national_focus_card_edits` (backed by `read_national_focus_mcp_card_edits_snapshot`) returns substantive card edit history newest-first with optional `card_id`, `since`, `until`, `limit` (`1`–`100`, default `20`), `cursor` (`edited_at|id`), and `expected_revision` (returns `unsupported_snapshot` on pre-v7 snapshots).
- Pre-v5 bare-array frozen trees on historical backups still read as cards with no groups.

## Constrained Write Invariants

Write tools (`create_national_focus_card`, `update_national_focus_card`, `move_national_focus_card`, `set_national_focus_card_deleted`, `create_national_focus_group`, `update_national_focus_group`, `set_national_focus_group_members`, `disband_national_focus_group`, `batch_mutate_national_focus`) require a v7 snapshot and a matching `expected_revision`:

- **CAS, No-Op Guard & Backup**: Every write runs under a per-user advisory lock, checks `expected_revision` (`PT409` -> `snapshot_changed` on mismatch), enforces strict `schemaVersion = '7'` (`PT426` otherwise), and applies a **no-op revision guard**: when `p_cards`, `p_groups`, and `p_strengthening_levels` are identical to the stored snapshot and `p_card_edits` is null or empty, it returns the current revision with `no_op: true` without bumping revision, writing snapshot history, or logging an audit entry. Otherwise it updates only `local_national_focus_cards`, `local_national_focus_groups`, `local_national_focus_strengthening_levels`, and appends/trims `local_national_focus_card_edits` (top 50 per card, forcing `source = 'mcp'`), advances the cloud snapshot revision, and archives a version in `cloud_business_snapshot_history` (retaining the latest 15 snapshots). `write_national_focus_mcp_snapshot` takes **8 arguments**: `(p_token_hash, p_expected_revision, p_cards, p_groups, p_strengthening_levels, p_tool_name, p_summary, p_card_edits default null)`; the legacy 7-argument signature is removed.
- **Card edits**: `createCard` always starts in the Library with `group_id`, `parent_group_id` and `cascade_source_group_id` set to `null`. `moveCard` accepts `parent_id` or `parent_group_id` (mutually exclusive), rejects a card that currently sits inside a group, rejects a parent card that is itself a group member, rejects cycles across the mixed card/group graph, and rejects moving a lit/pending branch under an extinguished parent card or group. Moving a branch to the Library takes any descendant groups with it: those group rows are removed and their members are unassigned cleanly.
- **Group edits**: `createGroup` requires 1+ existing non-deleted cards with no children and no current membership; members enter the tree as flat cards and **keep their existing lighting state** (MCP never lights or extinguishes anything). `updateGroup` changes name/icon/tolerance/parent only, clamping tolerance to the member count and re-running the full invariant pass. `setGroupMembers` replaces the member set (at least 1 card), promoting removed members to the group's former parent and auto-clamping tolerance. `disbandGroup` promotes every member and every direct downstream child card and child group to the group's former parent, keeping all states and streaks.
- **Icons**: group `icon_key` must be one of the curated keys from `list_national_focus_icons`; unknown keys are refused before any write.
- **Batch Semantics**: `batch_mutate_national_focus` executes 1–40 `create` / `update` / `move` / `set_deleted` / `create_group` / `update_group` / `set_group_members` / `disband_group` operations in a single CAS write. `create` and `create_group` accept an optional `temp_id` that later operations in the same batch can reference directly, so creating cards and mounting them onto the tree or into a group succeeds in a single atomic batch (newly created cards must still satisfy initial invariants: `extinguished`, zeroed counters, non-deleted, and no cascade attribution).
- **Hard Forbidden Mutations**: Enforced in both TypeScript (`mutations.ts`) and PostgreSQL (`write_national_focus_mcp_snapshot`):
  - Never hard-deletes existing cards.
  - Never alters `state` to `'lit'` or mutates `successful_days`, `current_consecutive_days`, `best_consecutive_days`, `maintenance_cycle_started`, `failure_reason`, `cascade_source_card_id`, `cascade_source_group_id`, `cascade_prior_state`, or `created_at`.
  - Group invariants: every group keeps at least one flat member card, `allowed_failures <= member_count - 1`, group/card parent links stay mutually exclusive and acyclic, and an extinguished group may never keep `lit`/`pending_today_confirmation` downstream cards (Q10).
  - Never alters `local_national_focus_maintenance`, `local_national_focus_failures`, or any non-National-Focus table.
- **Sync Boundary**: Cloud writes update the cloud snapshot; users still perform an explicit manual download in Pacta App to pull changes onto a device.
- **Collaborative failure review**: `update_national_focus_failure_review` (readwrite endpoint) updates **only** `shared_explanation`, `failure_reason` and `reviewed_at` on existing `local_national_focus_failures` rows, addressed by the ids returned from `list_national_focus_failures`, under CAS `expected_revision` and audit logging. The frozen `tree_snapshot`, the original `cause`, `batch_id`, `card_id`, `checkpoint_at`, streaks, `successful_days` and lighting state are immutable to MCP; deleting failure records remains App-only. The `review_national_focus_failures` prompt and the `better-national-focus` skill guide the collaborative review gate (discuss first, write back only after explicit user confirmation).

## Skills-over-MCP & Tool Economy

Allowlisted skills under [`skills/`](../../../skills/) — `better-national-focus` and `personal-memory` (other general skills in `skills/` stay excluded from the MCP bundle) — are synced into `skills_bundle.ts` via `python scripts/sync_mcp_skills.py` (`--check` is enforced in CI).

- `initialize.instructions` summarizes snapshot freshness, revision coherence, pre-write confirmation gates, compact failure queries, `list_national_focus_icons`, the group derived-state model, and progressive skill loading (`get_skill({ "name": "<skill>" })` first, then individual `references/*.md` on demand). Personal Memory guidance is appended only when the connection's `memory_access` is `read` or `readwrite`: read mode points to the bundled skill and index-first loading; `readwrite` mode additionally names the confirmation gate and `mutate_personal_memory` / `memory_changed` recovery. Connections without memory access see neither the tools nor the guidance.
- `list_skills` / `get_skill` (with optional `reference` or `include_references: true`) and `resources/list` / `resources/read` (`pacta://skills/<slug>/...`, `pacta://national-focus/icons`) serve skills and built-in icon keys directly from the MCP server. `personal-memory` is served the same way; its static skill files never carry the user's memory content, and memory data is never exposed as a resource.
- `get_personal_memory_index` returns `memory_revision`, the core summary, a body-free entry directory, deterministic `health_hints`, and `skill_guidance` pointing at the bundled `personal-memory` skill (`skill_uri` + `load_via_tool`).
- `get_national_focus_tree` / `get_national_focus_library` omit redundant `effective_requirements` when `active_strengthening_level` is `null` and return `skill_guidance` pointing to `better-national-focus`.
- `list_national_focus_failures` returns compact summaries by default (without frozen trees; pass `include_tree_snapshot: true` or call `get_national_focus_failure` for frozen cards and groups).
- `prompts/list` / `prompts/get` expose `analyze_national_focus_tree`, `review_national_focus_failures`, `design_or_optimize_national_focus`, and `refine_personal_memory` with embedded `SKILL.md` and relevant reference resources directly in prompt messages. `refine_personal_memory` embeds the whole `personal-memory` skill and takes an optional `focus` argument (`cold_start` default, or `cleanup`) to emphasize a deep grill-me exploration or anti-sediment pruning.
- The standalone skill ZIP remains reproducible via `python scripts/package_national_focus_skill.py` (automatically packaging `SKILL.md` and all `references/*.md`).

### Personal Memory tools

`get_personal_memory_index`, `get_personal_memory_entries` and `mutate_personal_memory` follow the grant's `memory_access`: memory tools are omitted from `tools/list` at `none` and rejected with HTTP `403 insufficient_scope` server-side; `read` sees both read tools; `readwrite` also sees `mutate_personal_memory`. Writes require `expected_memory_revision` (CAS, `409 memory_changed` on conflict) and send the full desired entry set; the audit log stores only redacted action/title/count summaries, never body text.

## Verify

```sh
python scripts/sync_mcp_skills.py --check
node --test supabase/functions/national-focus-mcp/handler.test.ts supabase/functions/national-focus-mcp/history.test.ts supabase/functions/national-focus-mcp/card_edits.test.ts supabase/functions/national-focus-mcp/personal_memory.test.ts supabase/functions/national-focus-mcp/open_capabilities.test.ts
python -m unittest discover -s scripts -p "test_*.py"
python scripts/check_repository_hygiene.py
```

Run `supabase/tests/national_focus_mcp_access.sql`, `national_focus_mcp_content.sql`, `national_focus_mcp_history.sql`, `personal_memory.sql`, `personal_memory_writes.sql`, and the open-capabilities RPC checks (`open_capabilities_r4_r5_r6.sql`) in an isolated test Supabase project (all are rollback-only).
