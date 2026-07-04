# Reference Implementation — Illustrative, Clean-Room

**SPDX-License-Identifier: AGPL-3.0-or-later** · commercial license available from Gus IT LLC (gus@gusit.de).

## Notice

This directory contains a **clean-room, illustrative** reference implementation of the mechanism disclosed in [`../DEFENSIVE-PUBLICATION.md`](../DEFENSIVE-PUBLICATION.md). It exists to make the disclosure **enabling** — i.e. to show that a competent engineer can build the mechanism from the text — not to be a production library.

- **No proprietary code.** Nothing here is copied from any production system. It is written from the public description of the mechanism.
- **No secrets, no credentials, no network.** There are no API keys, tokens, or provider endpoints. Every provider, tool, and storage effect is an **injected stub**, so the code runs fully offline.
- **Dependency-free ESM.** Runs on Node.js ≥ 18 with no `npm install`. Run it with `node example.js` from this directory.
- **Empirically-tuned constants are withheld.** The token-cost multipliers, budget cap, retention window, and cache ceiling used in production are calibrated to a live provider and are marked `[WITHHELD — trade secret]`. The reference substitutes conservative, obviously-untuned placeholders; the mechanism is invariant to their exact values.

## What it demonstrates

Running `node example.js` exercises the full containment loop and asserts each disclosed invariant:

- a poisoned-document turn **hard-denies `run_command` for an admin** (role ignored);
- the next attachment-free turn **re-enables** the mutating tools automatically;
- re-hydrating the poisoned turn **re-applies the taint envelope**;
- an over-budget turn is **rejected (413) before any provider call**;
- the provenance join **traces the denied execution back to the exact file**.

The script exits non-zero if any invariant is violated, so it doubles as a conformance check.

## Files

| File | Purpose |
|---|---|
| `core.js` | The mechanism: `classifyTurn`, `deriveTurnToolPolicy`, `checkToolPermission`, `wrapUntrusted`, `rehydrateTurn`, `estimateTokens`, `preflightTokenGate` |
| `provenance.js` | In-memory stand-in for the two provenance-carrying tables; the forward/reverse join and the denied-attempt ledger |
| `example.js` | Offline end-to-end demonstration with injected stubs; asserts every invariant |
| `schema.sql` | Illustrative PostgreSQL DDL showing `attachment_ids` on both `messages` and `tool_executions`, with GIN indexes and the join queries |

## How to adopt

See [`../docs/OPEN-SOURCE-APP.md`](../docs/OPEN-SOURCE-APP.md) for the five integration seams that wire this reference onto a real agent runtime.