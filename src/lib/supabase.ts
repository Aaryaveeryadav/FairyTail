import { createClient } from '@supabase/supabase-js';

const supabaseUrl = (import.meta.env.VITE_SUPABASE_URL as string)
  || (import.meta.env.NEXT_PUBLIC_SUPABASE_URL as string);
const supabaseAnonKey = (import.meta.env.VITE_SUPABASE_ANON_KEY as string)
  || (import.meta.env.NEXT_PUBLIC_SUPABASE_ANON_KEY as string)
  || (import.meta.env.NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY as string);

if (!supabaseUrl || !supabaseAnonKey) {
  throw new Error(
    'Missing Supabase env vars. Please add VITE_SUPABASE_URL and VITE_SUPABASE_ANON_KEY to your .env.local file.'
  );
}

export const supabase = createClient(supabaseUrl, supabaseAnonKey, {
  auth: {
    persistSession: true,
    autoRefreshToken: true,
  },
});

/**
 * Base URL of the Supabase project. Exposed so the storage helper can call
 * the multipart upload REST endpoints directly (the JS storage client has no
 * multipart API), which lets us upload arbitrarily large videos in chunks.
 */
export const SUPABASE_URL = supabaseUrl;