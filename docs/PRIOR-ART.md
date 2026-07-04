# Prior Art & Novelty Delineation

This note situates the disclosure against real, citable prior art and states plainly what is and is not novel. The field is active; the honest reading is that the *ingredients* are known and the *specific composition plus two mechanics* are the defensible, freely-practicable contribution.

## Real references

1. **Debenedetti et al., "CaMeL: Defeating Prompt Injections by Design" (2025).** A privileged planner LLM emits a program in a restricted language; a capability-typed interpreter enforces that untrusted data cannot reach unauthorized sinks. The strongest deterministic defense in the literature — but an architectural rewrite of the executor, not a retrofit.
2. **Willison, "The Dual LLM pattern for building AI assistants that can resist prompt injection" (2023),** and the subsequent quarantine/"privileged vs. quarantined LLM" framing. A privileged model never sees untrusted content; a quarantined model sees it but holds no tools. Effective, doubles inference, re-architects the loop.
3. **Hines et al. (Microsoft), "Defending Against Indirect Prompt Injection Attacks With Spotlighting" (2024).** Delimiting, datamarking, and encoding untrusted spans so the model can distinguish them. A probabilistic, model-layer mitigation. Notably silent on the durability of the marking across compaction and re-hydration.
4. **Greshake et al., "Not what you've signed up for: Compromising Real-World LLM-Integrated Applications with Indirect Prompt Injection" (2023).** The canonical characterization of indirect injection via retrieved/attached untrusted content — establishes the threat this disclosure contains.
5. **OWASP Top 10 for LLM Applications — LLM01 Prompt Injection; LLM07/insecure-tool and excessive-agency entries (2023–2025).** Frames "least privilege for tools" and "human in the loop for high-impact actions" as guidance, without a concrete turn-scoped, taint-keyed, retrofittable tool-authorization mechanism.
6. **Classic taint tracking / information-flow control (Denning 1976; Perl taint mode; Android permission models).** The lineage for "privileges follow the trust of the data." This disclosure applies the idea at *conversational-turn granularity to an LLM tool belt*, which the classic literature does not address.
7. **Simon Willison, "The lethal trifecta" (2025) — private data + untrusted content + exfiltration.** A crisp naming of the exact composition (untrusted input + capable tools) that this mechanism breaks at the tool-authorization layer.

## Delta table

| Property | CaMeL | Dual-LLM | Spotlighting | OWASP guidance | Taint tracking (classic) | **This disclosure** |
|---|---|---|---|---|---|---|
| Deterministic at tool layer | ✅ | ✅ | ❌ | — | ✅ | ✅ |
| Keyed on *input taint* | partial | ✅ | ✅ (marking) | — | ✅ | ✅ |
| **Turn-granular, auto single-turn scope** | ❌ | ❌ | ❌ | ❌ | ❌ | ✅ |
| **Role-independent downgrade (admin included)** | ✅ | ✅ | ❌ | partial | — | ✅ |
| Retrofittable to a synchronous executor | ❌ | ❌ | partial | — | — | ✅ |
| **Re-envelope on every re-hydration** | n/a | n/a | ❌ (marks once) | ❌ | ❌ | ✅ |
| Pre-flight cost/DoS reject (no provider call) | ❌ | ❌ | ❌ | ❌ | ❌ | ✅ |
| **Execution↔attachment provenance join (two rows)** | ❌ | ❌ | ❌ | ❌ | ❌ | ✅ |
| Denied-attempt ledger as injection evidence | ❌ | ❌ | ❌ | partial | ❌ | ✅ |

## The honest novelty nub

Taint-tracking, delimiter marking, least-privilege tools, and audit logging are all individually well-trodden. What is **not** anticipated by the references above, and what this document deliberately places in the public domain, is the tight combination:

- **Turn-granular tool privileges keyed on input taint, with automatic single-turn scope and auto re-enable, applied role-independently** (an admin whose RBAC auto-allows exec is downgraded exactly like a viewer for the tainted turn only).
- **Re-application of the untrusted-content envelope on every history re-hydration**, so poisoned content cannot launder itself trusted through compaction, summarization, or multi-replica replay — the specific gap the spotlighting literature leaves open.
- **The execution↔attachment provenance join** persisted on both the message and the tool-execution rows, yielding bidirectional forensics and a retained denied-attempt ledger.

## Prior-art risk assessment

Medium-high and rising: the agent-security patent race is live, and broad "restrict-agent-actions-by-input-trust" claims are foreseeable. The two mechanics most likely to be independently claimed — **re-enveloping on re-hydration** and the **two-row provenance join** — are exactly the specifics this disclosure dates and enables, to keep them practicable by all. The coarse turn-level predicate (any new untrusted file taints the whole turn) is disclosed as *sufficient for containment*, distinguishing it from the fine-grained per-datum capability analysis of the heavyweight systems.