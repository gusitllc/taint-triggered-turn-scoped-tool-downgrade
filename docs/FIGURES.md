# Figures

Mermaid diagrams accompanying the disclosure. Each is self-contained and renders in any Mermaid-aware viewer.

## Figure 1 — The containment loop (per turn)

```mermaid
flowchart TD
  A[Incoming turn:<br/>text + attachment_ids] --> B{New untrusted attachment?}
  B -- yes --> C[TAINTED]
  B -- no --> D[CLEAN]
  C --> E[Tool policy:<br/>subtract mutating tools<br/>regardless of role]
  D --> F[Tool policy:<br/>full role tool set]
  E --> G[Assemble blocks:<br/>envelope current +<br/>re-envelope re-hydrated history]
  F --> G
  G --> H{Pre-flight token gate:<br/>estimate over cap?}
  H -- yes --> R[Reject 413 —<br/>NO provider call]
  H -- no --> I[Persist message row<br/>with attachment_ids]
  I --> J[Provider call]
  J --> K[Route each tool through<br/>checkToolPermission]
  K --> L[Persist tool_executions row:<br/>same attachment_ids + allow/deny]
```

**Caption.** The whole mechanism as a single per-turn loop. The taint of the *current input* — not the caller's role — decides whether mutating tools exist this turn. The pre-flight gate sits before the provider call so an over-budget turn is never billed. Both the message and the tool-execution rows carry the same `attachment_ids`, wiring the provenance join.

## Figure 2 — Single-turn scope and automatic re-enable

```mermaid
stateDiagram-v2
  [*] --> Clean
  Clean --> Tainted: turn introduces NEW untrusted attachment
  Tainted --> Clean: next turn introduces NO new attachment
  Tainted --> Tainted: another new attachment
  state Tainted {
    [*] --> ReadVisionOnly
    ReadVisionOnly: write/edit/generate/run_command DENIED
  }
  state Clean {
    [*] --> FullTools
    FullTools: full role tool set available
  }
```

**Caption.** The privilege reduction is scoped to exactly one turn. There is no sticky "poisoned session" flag and no timeout: a single attachment-free turn restores full tools. This predictability — attach a file and I can only read *this* turn; ask a follow-up and I can act again — is a deliberate usability property, not an accident of implementation.

## Figure 3 — Re-hydration re-enveloping

```mermaid
sequenceDiagram
  participant U as User
  participant R as Turn Runner
  participant S as Byte Store (authoritative)
  participant M as Model
  U->>R: Turn N follow-up (no new file)
  R->>S: fetchBytes(att_poison)
  S-->>R: raw extracted text
  R->>R: wrapUntrusted() — RE-ENVELOPE
  R->>M: [text, untrusted_attachment fence]
  Note over R,M: the envelope is re-derived every time<br/>the poisoned block reappears — compaction<br/>and replay cannot strip its framing
```

**Caption.** The defensible durability specific. Naive spotlighting marks untrusted spans once, at ingestion; a later summarizer or a projection that drops the marking column silently launders a poisoned block into trusted-looking history. Here the framing is re-derived on every appearance from authoritative bytes, so it can never be lost. Missing bytes degrade to a text note rather than throwing.

## Figure 4 — Attachment-to-execution provenance join

```mermaid
flowchart LR
  subgraph Turn
    ATT[att_poison<br/>invoice.docx]
  end
  ATT --> MSG[messages row<br/>attachment_ids = att_poison]
  MSG --> EXE[tool_executions row<br/>tool=run_command<br/>decision=DENY<br/>attachment_ids = att_poison]
  EXE -. forward query .-> Q1[everything done while<br/>att_poison was in context]
  EXE -. reverse query .-> Q2[file behind this execution]
  EXE --> LEDGER[denied-attempt ledger<br/>injection evidence retained]
```

**Caption.** The second defensible specific. The same `attachment_ids` on both the message and the tool-execution rows makes any side-effect joinable to the file present in the inducing turn, in both directions. Denied invocations are retained, so a blocked `run_command` on a tainted turn is auditable evidence of an attack, not a silent no-op.

## Figure 5 — Why deny-then-next-turn, not confirm-prompt

```mermaid
flowchart TD
  T[Model requests run_command on a tainted turn] --> C{Synchronous executor<br/>supports a PROMPT outcome?}
  C -- no, only allow/deny --> P[A PROMPT would collapse to DENY:<br/>no event channel, no suspend/await,<br/>no approval route]
  P --> DENY[Make DENY explicit +<br/>surface the reason to the user]
  DENY --> NEXT[User re-enables tools by sending<br/>a follow-up turn with no new attachment]
  NEXT --> LOOP[The deny-then-next-turn cycle<br/>IS the control loop]
```

**Caption.** The design rationale. In a synchronous tool-executor of the kind being retrofitted, a human-confirmation outcome is not implementable — there is no way to suspend the turn and await an out-of-band answer — so a PROMPT collapses to DENY. The mechanism turns that constraint into the control: an explicit, surfaced denial, with the next attachment-free turn as the deliberate re-enable path. A true asynchronous approval round-trip is a larger, separate build.