// provenance.js — Attachment-to-Execution Provenance Audit
// ---------------------------------------------------------------------------
// SPDX-License-Identifier: AGPL-3.0-or-later
// The second defensible specific of the disclosure: attachment_ids are
// persisted on BOTH the message row (what the user handed the agent) AND on
// each tool_executions row (what the agent then did). Because both rows carry
// the same attachment_ids, any executed side-effect can be joined back to the
// exact file(s) present in the turn that induced it — an execution<->attachment
// forensic edge that survives after the fact.
//
// This module is a clean-room, in-memory stand-in for the two DB tables (see
// schema.sql). No real database, no credentials. The join is the point.

export class ProvenanceStore {
  constructor() {
    /** @type {Map<string, object>} messageId -> message row */
    this.messages = new Map();
    /** @type {Map<string, object>} executionId -> tool_executions row */
    this.executions = new Map();
    this._seq = 0;
  }

  _id(prefix) {
    this._seq += 1;
    return `${prefix}_${this._seq}`;
  }

  /**
   * Persist a message row. attachmentIds is the taint set for the turn.
   * @returns {string} messageId
   */
  recordMessage({ sessionId, role, text, attachmentIds = [] }) {
    const id = this._id('msg');
    this.messages.set(id, {
      id,
      session_id: sessionId,
      role,
      content: text || '',
      attachment_ids: [...attachmentIds], // <-- provenance anchor #1
      created_at: new Date().toISOString(),
    });
    return id;
  }

  /**
   * Persist a tool execution, stamping the SAME attachment_ids that were on the
   * inducing message. `decision` records allow/deny so denied injection
   * attempts are auditable too (a denied run_command is evidence, not a no-op).
   * @returns {string} executionId
   */
  recordExecution({
    sessionId,
    messageId,
    toolName,
    input,
    decision, // 'allow' | 'deny'
    denyReason,
    attachmentIds = [],
    result,
  }) {
    const id = this._id('exec');
    this.executions.set(id, {
      id,
      session_id: sessionId,
      message_id: messageId, // FK to the inducing message
      tool_name: toolName,
      tool_input: input,
      decision,
      deny_reason: denyReason || null,
      attachment_ids: [...attachmentIds], // <-- provenance anchor #2
      result: result === undefined ? null : result,
      created_at: new Date().toISOString(),
    });
    return id;
  }

  /**
   * The forensic join: given a file id, return every execution whose turn
   * carried that attachment — i.e. everything the agent did while that file
   * was in context, allowed or denied.
   * @param {string} attachmentId
   * @returns {object[]}
   */
  executionsInducedBy(attachmentId) {
    const out = [];
    for (const ex of this.executions.values()) {
      if (ex.attachment_ids.includes(attachmentId)) out.push(ex);
    }
    return out;
  }

  /**
   * Reverse direction: given an execution, the file(s) that may have induced it.
   * @param {string} executionId
   * @returns {string[]}
   */
  attachmentsBehind(executionId) {
    const ex = this.executions.get(executionId);
    return ex ? [...ex.attachment_ids] : [];
  }

  /** Every denied mutating attempt — the injection-attempt ledger. */
  deniedExecutions() {
    return [...this.executions.values()].filter((e) => e.decision === 'deny');
  }
}
