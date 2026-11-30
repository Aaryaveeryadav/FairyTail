/*
# Create shared_videos table for watch-together uploads

1. Purpose
   Stores videos/films uploaded by a couple to watch together. The actual
   file bytes live in the private `shared-videos` storage bucket under the
   couple's path; this table stores the metadata + storage path and is
   scoped to couple membership via RLS, so only the two partners can see
   or play each other's uploads.

2. New Table
   - shared_videos:
       id           uuid PK
       couple_id    uuid -> couples (cascade)
       uploader_id  uuid -> auth.users (cascade)
       title        text        (display name, e.g. the film title)
       file_name    text        (original file name, for display)
       storage_path text NOT NULL (path inside the shared-videos bucket)
       size_bytes  bigint       (uploaded size, informational)
       created_at   timestamptz

3. Security
   - RLS enabled; all four policies scoped to authenticated members of the
     same couple (same pattern as messages/memories/etc).
   - The storage bucket is private; playback uses signed URLs, so access
     to the bytes is also couple-scoped (see storage buckets migration).

4. Notes
   - No size limit is enforced by the app: files are uploaded in chunks
     directly to Supabase Storage. The real ceiling is the Supabase project
     storage quota for the chosen plan, not the application.
*/

CREATE TABLE IF NOT EXISTS shared_videos (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  couple_id uuid NOT NULL REFERENCES couples(id) ON DELETE CASCADE,
  uploader_id uuid NOT NULL DEFAULT auth.uid() REFERENCES auth.users(id) ON DELETE CASCADE,
  title text NOT NULL DEFAULT '',
  file_name text NOT NULL DEFAULT '',
  storage_path text NOT NULL,
  size_bytes bigint,
  created_at timestamptz NOT NULL DEFAULT now()
);

ALTER TABLE shared_videos ENABLE ROW LEVEL SECURITY;

CREATE INDEX IF NOT EXISTS idx_shared_videos_couple_created
  ON shared_videos(couple_id, created_at);

DROP POLICY IF EXISTS "select_couple_shared_videos" ON shared_videos;
CREATE POLICY "select_couple_shared_videos" ON shared_videos FOR SELECT
  TO authenticated USING (
    EXISTS (SELECT 1 FROM profiles p WHERE p.couple_id = shared_videos.couple_id AND p.id = auth.uid())
  );

DROP POLICY IF EXISTS "insert_couple_shared_videos" ON shared_videos;
CREATE POLICY "insert_couple_shared_videos" ON shared_videos FOR INSERT
  TO authenticated WITH CHECK (
    EXISTS (SELECT 1 FROM profiles p WHERE p.couple_id = shared_videos.couple_id AND p.id = auth.uid())
  );

DROP POLICY IF EXISTS "update_couple_shared_videos" ON shared_videos;
CREATE POLICY "update_couple_shared_videos" ON shared_videos FOR UPDATE
  TO authenticated USING (
    EXISTS (SELECT 1 FROM profiles p WHERE p.couple_id = shared_videos.couple_id AND p.id = auth.uid())
  ) WITH CHECK (
    EXISTS (SELECT 1 FROM profiles p WHERE p.couple_id = shared_videos.couple_id AND p.id = auth.uid())
  );

DROP POLICY IF EXISTS "delete_couple_shared_videos" ON shared_videos;
CREATE POLICY "delete_couple_shared_videos" ON shared_videos FOR DELETE
  TO authenticated USING (
    EXISTS (SELECT 1 FROM profiles p WHERE p.couple_id = shared_videos.couple_id AND p.id = auth.uid())
  );
