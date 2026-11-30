/*
# Create storage buckets for media

1. Purpose
   Create storage buckets for chat photos, voice notes, memory media
   (photos/videos), and videos/films uploaded for watch-together.
   These are private to each couple.

2. Storage Buckets
   - chat-photos: images shared in chat
   - voice-notes: voice messages (chat and memories)
   - memory-photos: photos in the memory album
   - memory-videos: videos in the memory album
   - shared-videos: films/videos uploaded to watch together

3. Security
   - All buckets are PRIVATE (public = false). Files are NOT served over
     public URLs; the app fetches short-lived signed URLs instead, so
     access is always checked against the database RLS policies.
   - Storage policies are scoped per couple: an authenticated user may only
     read/write objects whose path starts with `{couple_id}/`. The
     caller's couple_id is resolved via public.current_user_couple_id().

4. Notes
   - Objects are always stored under `{couple_id}/{filename}` so the path
     prefix is the isolation layer.
   - public.current_user_couple_id() is SECURITY DEFINER and disables row
     security only for its own internal profile lookup (the established
     pattern in this project) so the recursion through the profiles
     policy is broken.
*/

INSERT INTO storage.buckets (id, name, public) VALUES
  ('chat-photos', 'chat-photos', false),
  ('voice-notes', 'voice-notes', false),
  ('memory-photos', 'memory-photos', false),
  ('memory-videos', 'memory-videos', false),
  ('shared-videos', 'shared-videos', false)
ON CONFLICT (id) DO UPDATE SET public = false;

-- Reusable predicate: the object path must live under the caller's couple.
-- Used by every storage.objects policy so one couple can never touch another.
CREATE OR REPLACE FUNCTION public.storage_in_my_couple()
RETURNS boolean
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  cid uuid;
BEGIN
  -- Resolve the caller's couple without recursing through profiles RLS.
  SELECT couple_id INTO cid FROM public.profiles WHERE id = auth.uid();
  IF cid IS NULL THEN
    RETURN false;
  END IF;
  RETURN (storage.objects.name)::text LIKE (cid::text || '/%');
END;
$$;

REVOKE ALL ON FUNCTION public.storage_in_my_couple() FROM public;
GRANT EXECUTE ON FUNCTION public.storage_in_my_couple() TO authenticated;

-- ============ chat-photos ============
DROP POLICY IF EXISTS "select_couple_chat_photos" ON storage.objects;
CREATE POLICY "select_couple_chat_photos" ON storage.objects FOR SELECT
  TO authenticated USING (bucket_id = 'chat-photos' AND public.storage_in_my_couple());

DROP POLICY IF EXISTS "insert_couple_chat_photos" ON storage.objects;
CREATE POLICY "insert_couple_chat_photos" ON storage.objects FOR INSERT
  TO authenticated WITH CHECK (bucket_id = 'chat-photos' AND public.storage_in_my_couple());

DROP POLICY IF EXISTS "update_couple_chat_photos" ON storage.objects;
CREATE POLICY "update_couple_chat_photos" ON storage.objects FOR UPDATE
  TO authenticated USING (bucket_id = 'chat-photos' AND public.storage_in_my_couple())
  WITH CHECK (bucket_id = 'chat-photos' AND public.storage_in_my_couple());

DROP POLICY IF EXISTS "delete_couple_chat_photos" ON storage.objects;
CREATE POLICY "delete_couple_chat_photos" ON storage.objects FOR DELETE
  TO authenticated USING (bucket_id = 'chat-photos' AND public.storage_in_my_couple());

-- ============ voice-notes ============
DROP POLICY IF EXISTS "select_couple_voice_notes" ON storage.objects;
CREATE POLICY "select_couple_voice_notes" ON storage.objects FOR SELECT
  TO authenticated USING (bucket_id = 'voice-notes' AND public.storage_in_my_couple());

DROP POLICY IF EXISTS "insert_couple_voice_notes" ON storage.objects;
CREATE POLICY "insert_couple_voice_notes" ON storage.objects FOR INSERT
  TO authenticated WITH CHECK (bucket_id = 'voice-notes' AND public.storage_in_my_couple());

DROP POLICY IF EXISTS "update_couple_voice_notes" ON storage.objects;
CREATE POLICY "update_couple_voice_notes" ON storage.objects FOR UPDATE
  TO authenticated USING (bucket_id = 'voice-notes' AND public.storage_in_my_couple())
  WITH CHECK (bucket_id = 'voice-notes' AND public.storage_in_my_couple());

DROP POLICY IF EXISTS "delete_couple_voice_notes" ON storage.objects;
CREATE POLICY "delete_couple_voice_notes" ON storage.objects FOR DELETE
  TO authenticated USING (bucket_id = 'voice-notes' AND public.storage_in_my_couple());

-- ============ memory-photos ============
DROP POLICY IF EXISTS "select_couple_memory_photos" ON storage.objects;
CREATE POLICY "select_couple_memory_photos" ON storage.objects FOR SELECT
  TO authenticated USING (bucket_id = 'memory-photos' AND public.storage_in_my_couple());

DROP POLICY IF EXISTS "insert_couple_memory_photos" ON storage.objects;
CREATE POLICY "insert_couple_memory_photos" ON storage.objects FOR INSERT
  TO authenticated WITH CHECK (bucket_id = 'memory-photos' AND public.storage_in_my_couple());

DROP POLICY IF EXISTS "update_couple_memory_photos" ON storage.objects;
CREATE POLICY "update_couple_memory_photos" ON storage.objects FOR UPDATE
  TO authenticated USING (bucket_id = 'memory-photos' AND public.storage_in_my_couple())
  WITH CHECK (bucket_id = 'memory-photos' AND public.storage_in_my_couple());

DROP POLICY IF EXISTS "delete_couple_memory_photos" ON storage.objects;
CREATE POLICY "delete_couple_memory_photos" ON storage.objects FOR DELETE
  TO authenticated USING (bucket_id = 'memory-photos' AND public.storage_in_my_couple());

-- ============ memory-videos ============
DROP POLICY IF EXISTS "select_couple_memory_videos" ON storage.objects;
CREATE POLICY "select_couple_memory_videos" ON storage.objects FOR SELECT
  TO authenticated USING (bucket_id = 'memory-videos' AND public.storage_in_my_couple());

DROP POLICY IF EXISTS "insert_couple_memory_videos" ON storage.objects;
CREATE POLICY "insert_couple_memory_videos" ON storage.objects FOR INSERT
  TO authenticated WITH CHECK (bucket_id = 'memory-videos' AND public.storage_in_my_couple());

DROP POLICY IF EXISTS "update_couple_memory_videos" ON storage.objects;
CREATE POLICY "update_couple_memory_videos" ON storage.objects FOR UPDATE
  TO authenticated USING (bucket_id = 'memory-videos' AND public.storage_in_my_couple())
  WITH CHECK (bucket_id = 'memory-videos' AND public.storage_in_my_couple());

DROP POLICY IF EXISTS "delete_couple_memory_videos" ON storage.objects;
CREATE POLICY "delete_couple_memory_videos" ON storage.objects FOR DELETE
  TO authenticated USING (bucket_id = 'memory-videos' AND public.storage_in_my_couple());

-- ============ shared-videos (watch together) ============
DROP POLICY IF EXISTS "select_couple_shared_videos" ON storage.objects;
CREATE POLICY "select_couple_shared_videos" ON storage.objects FOR SELECT
  TO authenticated USING (bucket_id = 'shared-videos' AND public.storage_in_my_couple());

DROP POLICY IF EXISTS "insert_couple_shared_videos" ON storage.objects;
CREATE POLICY "insert_couple_shared_videos" ON storage.objects FOR INSERT
  TO authenticated WITH CHECK (bucket_id = 'shared-videos' AND public.storage_in_my_couple());

DROP POLICY IF EXISTS "update_couple_shared_videos" ON storage.objects;
CREATE POLICY "update_couple_shared_videos" ON storage.objects FOR UPDATE
  TO authenticated USING (bucket_id = 'shared-videos' AND public.storage_in_my_couple())
  WITH CHECK (bucket_id = 'shared-videos' AND public.storage_in_my_couple());

DROP POLICY IF EXISTS "delete_couple_shared_videos" ON storage.objects;
CREATE POLICY "delete_couple_shared_videos" ON storage.objects FOR DELETE
  TO authenticated USING (bucket_id = 'shared-videos' AND public.storage_in_my_couple());
