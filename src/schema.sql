-- schema.sql — provenance-carrying tables for the disclosed mechanism.
-- Clean-room, illustrative DDL (PostgreSQL dialect). No proprietary schema.
-- The load-bearing detail is that attachment_ids appears on BOTH tables so an
-- execution can be joined back to the file(s) present in the inducing turn.

-- The authoritative byte store. Bytes live here, not only in an in-memory
-- cache, so re-hydration survives pod restarts and is visible across replicas.
CREATE TABLE IF NOT EXISTS terminal_uploads (
  id             TEXT PRIMARY KEY,
  owner_id       TEXT NOT NULL,                 -- keyed on the principal that owns the session
  session_id     TEXT NOT NULL,
  filename       TEXT,
  mime_type      TEXT,
  size_bytes     BIGINT CHECK (size_bytes > 0),
  ext            TEXT,
  kind           TEXT CHECK (kind IN ('image', 'document')),
  bytes_b64      TEXT,                          -- native vision/document bytes
  extracted_text TEXT,                          -- enveloped downstream, never here
  created_at     TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS idx_uploads_owner_session ON terminal_uploads (owner_id, session_id);
CREATE INDEX IF NOT EXISTS idx_uploads_created_at   ON terminal_uploads (created_at);

-- Provenance anchor #1: the message row carries the taint set for its turn.
-- attachment_ids is the set of NEW untrusted files introduced on this turn.
CREATE TABLE IF NOT EXISTS messages (
  id             TEXT PRIMARY KEY,
  session_id     TEXT NOT NULL,
  role           TEXT NOT NULL,
  content        TEXT NOT NULL,
  attachment_ids JSONB NOT NULL DEFAULT '[]',   -- <-- anchor #1 (what was handed in)
  token_count    INTEGER,
  created_at     TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS idx_messages_session ON messages (session_id);
-- GIN index makes "every message that carried file X" a fast lookup.
CREATE INDEX IF NOT EXISTS idx_messages_attachment_ids ON messages USING GIN (attachment_ids);

-- Provenance anchor #2: each tool execution is stamped with the SAME
-- attachment_ids that were on the inducing message, plus the allow/deny
-- decision (denied injection attempts are retained as evidence).
CREATE TABLE IF NOT EXISTS tool_executions (
  id             TEXT PRIMARY KEY,
  session_id     TEXT NOT NULL,
  message_id     TEXT NOT NULL REFERENCES messages (id) ON DELETE CASCADE,
  tool_name      TEXT NOT NULL,
  tool_input     TEXT,
  decision       TEXT NOT NULL CHECK (decision IN ('allow', 'deny')),
  deny_reason    TEXT,
  attachment_ids JSONB NOT NULL DEFAULT '[]',   -- <-- anchor #2 (what the agent then did)
  result         TEXT,
  created_at     TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS idx_exec_session ON tool_executions (session_id);
CREATE INDEX IF NOT EXISTS idx_exec_attachment_ids ON tool_executions USING GIN (attachment_ids);

-- The forensic join: everything the agent did (or was denied from doing) while
-- a given file was in context.
--
--   SELECT e.*
--     FROM tool_executions e
--    WHERE e.attachment_ids @> to_jsonb(ARRAY['att_poison']::text[]);
--
-- Reverse: the file(s) that may have induced a specific execution.
--
--   SELECT attachment_ids FROM tool_executions WHERE id = 'exec_2';
