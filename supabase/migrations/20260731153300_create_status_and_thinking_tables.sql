/*
# Create relationship_status and thinking_of_you tables

1. Purpose
   These two tables are used by the app but were missing from the earlier
   feature-tables migration:
   - relationship_status: per-user presence/status row (online/sleeping/
     listening/watching, last_active, is_online). One row per user, keyed by
     user_id (the app upserts with onConflict: 'user_id').
   - thinking_of_you: the "Thinking of You" notification history shown on the
     dashboard. One row per notification.

2. New Tables
   - relationship_status (user_id PK, couple_id, status, is_online,
     last_active, updated_at, created_at)
   - thinking_of_you (couple_id, sender_id, created_at)

3. Security
   - RLS enabled on both; all four policies scoped to authenticated members of
     the same couple, matching the pattern used by the other feature tables.
*/

-- ============ relationship_status ============
CREATE TABLE IF NOT EXISTS relationship_status (
  user_id uuid PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  couple_id uuid NOT NULL REFERENCES couples(id) ON DELETE CASCADE,
  status text NOT NULL DEFAULT 'online',
  is_online boolean NOT NULL DEFAULT true,
  last_active timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  created_at timestamptz NOT NULL DEFAULT now()
);

ALTER TABLE relationship_status ENABLE ROW LEVEL SECURITY;

CREATE INDEX IF NOT EXISTS idx_relationship_status_couple
  ON relationship_status(couple_id);

DROP POLICY IF EXISTS "select_couple_status" ON relationship_status;
CREATE POLICY "select_couple_status" ON relationship_status FOR SELECT
  TO authenticated USING (
    EXISTS (SELECT 1 FROM profiles p WHERE p.couple_id = relationship_status.couple_id AND p.id = auth.uid())
  );

DROP POLICY IF EXISTS "insert_couple_status" ON relationship_status;
CREATE POLICY "insert_couple_status" ON relationship_status FOR INSERT
  TO authenticated WITH CHECK (
    EXISTS (SELECT 1 FROM profiles p WHERE p.couple_id = relationship_status.couple_id AND p.id = auth.uid())
  );

DROP POLICY IF EXISTS "update_couple_status" ON relationship_status;
CREATE POLICY "update_couple_status" ON relationship_status FOR UPDATE
  TO authenticated USING (
    EXISTS (SELECT 1 FROM profiles p WHERE p.couple_id = relationship_status.couple_id AND p.id = auth.uid())
  ) WITH CHECK (
    EXISTS (SELECT 1 FROM profiles p WHERE p.couple_id = relationship_status.couple_id AND p.id = auth.uid())
  );

DROP POLICY IF EXISTS "delete_couple_status" ON relationship_status;
CREATE POLICY "delete_couple_status" ON relationship_status FOR DELETE
  TO authenticated USING (
    EXISTS (SELECT 1 FROM profiles p WHERE p.couple_id = relationship_status.couple_id AND p.id = auth.uid())
  );

-- ============ thinking_of_you ============
CREATE TABLE IF NOT EXISTS thinking_of_you (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  couple_id uuid NOT NULL REFERENCES couples(id) ON DELETE CASCADE,
  sender_id uuid NOT NULL DEFAULT auth.uid() REFERENCES auth.users(id) ON DELETE CASCADE,
  created_at timestamptz NOT NULL DEFAULT now()
);

ALTER TABLE thinking_of_you ENABLE ROW LEVEL SECURITY;

CREATE INDEX IF NOT EXISTS idx_thinking_of_you_couple_created
  ON thinking_of_you(couple_id, created_at);

DROP POLICY IF EXISTS "select_couple_thinking" ON thinking_of_you;
CREATE POLICY "select_couple_thinking" ON thinking_of_you FOR SELECT
  TO authenticated USING (
    EXISTS (SELECT 1 FROM profiles p WHERE p.couple_id = thinking_of_you.couple_id AND p.id = auth.uid())
  );

DROP POLICY IF EXISTS "insert_couple_thinking" ON thinking_of_you;
CREATE POLICY "insert_couple_thinking" ON thinking_of_you FOR INSERT
  TO authenticated WITH CHECK (
    EXISTS (SELECT 1 FROM profiles p WHERE p.couple_id = thinking_of_you.couple_id AND p.id = auth.uid())
  );

DROP POLICY IF EXISTS "update_couple_thinking" ON thinking_of_you;
CREATE POLICY "update_couple_thinking" ON thinking_of_you FOR UPDATE
  TO authenticated USING (
    EXISTS (SELECT 1 FROM profiles p WHERE p.couple_id = thinking_of_you.couple_id AND p.id = auth.uid())
  ) WITH CHECK (
    EXISTS (SELECT 1 FROM profiles p WHERE p.couple_id = thinking_of_you.couple_id AND p.id = auth.uid())
  );

DROP POLICY IF EXISTS "delete_couple_thinking" ON thinking_of_you;
CREATE POLICY "delete_couple_thinking" ON thinking_of_you FOR DELETE
  TO authenticated USING (
    EXISTS (SELECT 1 FROM profiles p WHERE p.couple_id = thinking_of_you.couple_id AND p.id = auth.uid())
  );
