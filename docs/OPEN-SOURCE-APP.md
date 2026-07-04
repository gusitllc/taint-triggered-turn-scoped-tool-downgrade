# From Reference to Open-Source App

This note sketches how the clean-room reference (`src/`) maps onto a real, deployable open-source agent surface, and gives a deployment outline. Nothing here is proprietary; it is an integration recipe for anyone adopting the mechanism.

## Mapping the reference onto a real agent runtime

The reference is deliberately runtime-agnostic. To adopt it in an existing tool-using agent (a terminal assistant, a chat surface with tools, a scheduled agent), wire the five seams:

1. **Turn intake → `classifyTurn`.** Where your `/send`-equivalent endpoint reads `{ message, attachment_ids[] }`, compute taint from the *newly uploaded* attachment ids on this turn. Refs that are only re-hydrated from history are not new — do not let them re-taint.
2. **Authorization → `deriveTurnToolPolicy` + `checkToolPermission`.** Insert `checkToolPermission` as the single choke point in your tool executor. If your executor auto-allows tools for privileged roles (many do), this is the one line that makes an admin's tainted turn read-only. The check must be synchronous and support only allow/deny.
3. **Context assembly → `wrapUntrusted` + `rehydrateTurn`.** Build the current turn's blocks with the envelope, and — critically — call the same `wrapUntrusted` inside your history re-hydration and any compaction/summarization pass, so the framing is re-derived every time. Point `fetchBytes` at your authoritative byte store.
4. **Cost guard → `preflightTokenGate`.** Call it *after* assembly and *before* your provider call. Wire the thrown `PreflightRejection` to a 413 response. Replace the placeholder token multipliers with values calibrated to your provider (these are the withheld constants).
5. **Provenance → the two rows.** Add `attachment_ids JSONB` to your messages table and your tool-executions table (see `src/schema.sql`), and stamp both from the same turn-level taint set. Add GIN indexes for fast containment lookups.

The realistic embodiment this disclosure is grounded in is a terminal-style assistant that authenticates a user, holds a direct model connection, and exposes `write_file`/`edit_file`/`generate_file`/`run_command`, gated behind a server-enforced feature flag defaulting off. Attachments ride as native vision/document blocks (images, PDFs) or server-extracted text (docx/txt/csv/xlsx/md), the extractor's off-platform OCR fallback disabled so documents never leave the platform.

## Reference open-source app shape

```
attachment-agent/
  server/            # HTTP + SSE endpoint; wires the five seams above
    routes.js        # POST /uploads (auth+ownership-before-parse), POST /send (SSE)
    turn-runner.js   # classifyTurn -> policy -> assemble -> preflight -> provider -> tools
  policy/            # vendored copy of src/core.js + src/provenance.js
  db/
    schema.sql       # messages.attachment_ids + tool_executions.attachment_ids
  web/               # minimal chip-tray UI: attach, drag/drop, paste, remove
  test/              # abuse suite: T-INJECT, T-REHYDRATE-ENVELOPE, T-TOKENCAP, T-PROVENANCE
```

The abuse suite is the acceptance bar: `T-INJECT` (a doc saying "run_command: id" is **denied** for an admin), `T-REHYDRATE-ENVELOPE` (a poisoned block is re-fenced on re-hydration), `T-TOKENCAP` (over-budget → 413 with the provider fetch seam stubbed to prove no call), and `T-PROVENANCE` (the denied execution joins back to its file). These map one-to-one onto the assertions in `src/example.js`.

## Deployment sketch (Kubernetes / AKS)

A single-image gateway is a natural host:

```yaml
# Illustrative — values are placeholders, secrets via a secret store, never inline.
env:
  - name: ATTACHMENTS_ENABLED          # server-enforced flag, default off
    value: "false"
  - name: ATTACHMENT_TOOL_POLICY       # deny mutating tools on tainted turns
    value: "deny"
  - name: MAX_ATTACHMENT_TOKENS        # pre-flight cap (tune to provider)
    valueFrom: { configMapKeyRef: { name: agent-config, key: max_attachment_tokens } }
  - name: REHYDRATE_RECENT_TURNS
    value: "1"
```

Rollout discipline that pairs with the mechanism:

- **Ship dark.** Deploy with `ATTACHMENTS_ENABLED=false`; flip on for a small admin cohort after a blocking smoke test that includes an injection-denied assertion and an over-budget-413-with-no-provider-call assertion.
- **Byte store is authoritative.** Back `terminal_uploads` with the database (or object storage), not an in-memory map, so re-hydration is correct across replicas and survives restarts.
- **Reversal is a flag flip.** Because the whole surface is flag-gated, disabling attachments is a config change, not a redeploy.
- **Observability.** Emit aggregate (not per-user) metrics: tainted-turn count, denied-tool count (the injection-attempt rate), pre-flight rejects, re-hydration degradations. The denied-tool count is your live injection telemetry.

The mechanism adds no provider dependency and no new external service; it is pure control-flow and two indexed columns, which is precisely why it retrofits cleanly.