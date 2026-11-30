import { useEffect, useState } from 'react';

import { getSignedUrl } from '@/lib/storage';

interface SignedMediaState {
  url: string | null;
  loading: boolean;
  error: string | null;
}

/**
 * Resolve a short-lived signed URL for a private storage object and refresh
 * it before it expires. Buckets are private, so every <img>/<video>/<audio>
 * must use a signed URL rather than a public URL.
 */
export function useSignedMedia(
  bucket: string | null | undefined,
  path: string | null | undefined,
  expiresIn = 3600,
): SignedMediaState {
  const [state, setState] = useState<SignedMediaState>({
    url: null,
    loading: false,
    error: null,
  });

  useEffect(() => {
    if (!bucket || !path) {
      setState({ url: null, loading: false, error: null });
      return;
    }

    let cancelled = false;

    const load = async () => {
      setState((prev) => ({ ...prev, loading: true, error: null }));
      try {
        const url = await getSignedUrl(bucket, path, expiresIn);
        if (cancelled) return;
        setState({ url, loading: false, error: null });
        // Refresh a little before expiry so playback doesn't break mid-stream.
        const ttl = Math.max(30, expiresIn - 30);
        const timer = setTimeout(load, (ttl - 5) * 1000);
        return () => clearTimeout(timer);
      } catch (error) {
        if (cancelled) return;
        setState({
          url: null,
          loading: false,
          error: error instanceof Error ? error.message : 'Unable to load media',
        });
      }
    };

    const cleanup = load();

    return () => {
      cancelled = true;
      void cleanup;
    };
  }, [bucket, path, expiresIn]);

  return state;
}
