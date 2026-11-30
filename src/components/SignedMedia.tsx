import type { ReactNode } from 'react';

import { useSignedMedia } from '@/hooks/useSignedMedia';

type MediaKind = 'image' | 'video' | 'audio';

interface SignedMediaProps {
  bucket: string;
  /** Either a storage path (`{couple_id}/file.ext`) or a legacy full URL. */
  src: string;
  kind: MediaKind;
  className?: string;
  /** extra props forwarded to the underlying element */
  controls?: boolean;
  alt?: string;
}

/**
 * Renders a private-bucket media object using a short-lived signed URL.
 *
 * Buckets are private, so files can no longer be referenced with public URLs.
 * For backward compatibility with any pre-existing rows whose `file_url` is a
 * full public URL, those are rendered directly.
 */
export function SignedMedia({
  bucket,
  src,
  kind,
  className,
  controls = false,
  alt,
}: SignedMediaProps) {
  // Legacy rows may already hold an absolute URL.
  const isAbsoluteUrl = /^https?:\/\//i.test(src);

  // Hooks must be called unconditionally, so always resolve the signed URL
  // even when the source is already an absolute (legacy) URL.
  const { url, loading, error } = useSignedMedia(bucket, src);

  // For legacy absolute URLs, render directly using the original src.
  if (isAbsoluteUrl) {
    if (kind === 'image') {
      return <img src={src} alt={alt ?? ''} className={className} />;
    }
    if (kind === 'video') {
      return (
        <video src={src} controls={controls} className={className} />
      );
    }
    return <audio src={src} controls className={className} />;
  }

  if (loading) {
    return (
      <div className={className} aria-busy="true" aria-label="Loading media">
        <span className="block h-full w-full animate-pulse-soft bg-cream-200 rounded-xl" />
      </div>
    );
  }

  if (error || !url) {
    return (
      <div className={className}>
        <span className="text-xs text-ink-400">Unavailable media</span>
      </div>
    );
  }

  let content: ReactNode;
  if (kind === 'image') {
    content = <img src={url} alt={alt ?? ''} className={className} />;
  } else if (kind === 'video') {
    content = <video src={url} controls={controls} className={className} />;
  } else {
    content = <audio src={url} controls className={className} />;
  }

  return <>{content}</>;
}
