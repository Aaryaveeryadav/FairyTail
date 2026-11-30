import { supabase, SUPABASE_URL } from './supabase';

/**
 * Storage helpers.
 *
 * All media lives in PRIVATE buckets and is stored under a `{couple_id}/...`
 * path. Files are never exposed via public URLs: playback uses short-lived
 * signed URLs, so access is always re-checked against the storage RLS policies
 * (which are scoped to the caller's couple).
 */

/** Build a couple-scoped storage path: `{coupleId}/{filename}`. */
export function mediaPath(coupleId: string, filename: string): string {
  const safe = filename.replace(/[^a-zA-Z0-9._-]+/g, '_');
  return `${coupleId}/${Date.now()}-${safe}`;
}

/** Short-lived signed URL for reading a private object. */
export async function getSignedUrl(
  bucket: string,
  path: string,
  expiresIn = 3600,
): Promise<string> {
  const { data, error } = await supabase.storage
    .from(bucket)
    .createSignedUrl(path, expiresIn);

  if (error || !data?.signedUrl) {
    throw new Error(
      error?.message ?? `Could not create a signed URL for ${bucket}/${path}`,
    );
  }

  return data.signedUrl;
}

export interface UploadProgress {
  /** 0–100 */
  percent: number;
  /** bytes uploaded so far */
  uploaded: number;
  /** total bytes */
  total: number;
}

export interface UploadResult {
  path: string;
  size: number;
}

/**
 * Upload a small file using the storage client. Used for photos/voice notes.
 */
export async function uploadSmall(
  bucket: string,
  coupleId: string,
  file: File,
): Promise<UploadResult> {
  const path = mediaPath(coupleId, file.name);
  const { error } = await supabase.storage.from(bucket).upload(path, file, {
    upsert: false,
  });

  if (error) throw error;

  return { path, size: file.size };
}

/**
 * Upload a large file (video/film) in chunks via Supabase Storage multipart
 * upload. There is NO size limit at the application level: the file is split
 * into parts and streamed part by part, so memory stays bounded no matter how
 * large the file is. The only ceiling is the project's storage quota on the
 * chosen Supabase plan.
 *
 * Implemented against the Storage multipart REST endpoints directly because
 * @supabase/storage-js (v2) exposes no multipart API.
 *
 * Resumable: if a part fails, that part is retried. If the upload is aborted
 * the multipart session is explicitly aborted on the server to avoid leaving
 * orphaned parts.
 */
export async function uploadLarge(
  bucket: string,
  coupleId: string,
  file: File,
  options: {
    onProgress?: (p: UploadProgress) => void;
    signal?: AbortSignal;
  } = {},
): Promise<UploadResult> {
  const path = mediaPath(coupleId, file.name);
  const CHUNK_SIZE = 8 * 1024 * 1024; // 8 MB parts
  const total = file.size;
  let uploaded = 0;

  const session = await getAuthSession();
  const headers: Record<string, string> = {
    Authorization: `Bearer ${session?.access_token ?? ''}`,
  };

  const base = `${SUPABASE_URL}/storage/v1`;
  const url = `${base}/object/${bucket}/${encodeURIComponent(path)}`;

  const throwIfAborted = () => {
    if (options.signal?.aborted) {
      throw new DOMException('Upload aborted', 'AbortError');
    }
  };

  // 1. Start the multipart upload.
  throwIfAborted();
  const startRes = await fetch(`${url}?uploads`, { method: 'POST', headers });
  if (!startRes.ok) {
    throw new Error(`Failed to start upload (${startRes.status})`);
  }
  const startJson = (await startRes.json()) as { uploadId?: string };
  const uploadId = startJson.uploadId;
  if (!uploadId) {
    throw new Error('Storage did not return an uploadId.');
  }

  const abortUpload = async () => {
    try {
      await fetch(`${url}?uploadId=${encodeURIComponent(uploadId)}`, {
        method: 'DELETE',
        headers,
      });
    } catch {
      // best effort
    }
  };

  const parts: Array<{ partNumber: number; etag: string }> = [];
  let partNumber = 1;

  try {
    for (let offset = 0; offset < total || total === 0; offset += CHUNK_SIZE) {
      throwIfAborted();

      const end = Math.min(offset + CHUNK_SIZE, total);
      const chunk = file.slice(offset, end);

      let partRes = await fetch(
        `${url}?partNumber=${partNumber}&uploadId=${encodeURIComponent(uploadId)}`,
        { method: 'PUT', headers, body: chunk as Blob },
      );

      // Retry a single failed part once before giving up.
      if (!partRes.ok && partRes.status !== 413) {
        partRes = await fetch(
          `${url}?partNumber=${partNumber}&uploadId=${encodeURIComponent(uploadId)}`,
          { method: 'PUT', headers, body: chunk as Blob },
        );
      }

      if (!partRes.ok) {
        throw new Error(`Part ${partNumber} failed (${partRes.status})`);
      }

      const etag = partRes.headers.get('etag') ?? '';
      parts.push({ partNumber, etag });
      uploaded = end;

      if (total > 0) {
        options.onProgress?.({ percent: Math.round((uploaded / total) * 100), uploaded, total });
      }

      partNumber += 1;
    }

    // 2. Complete the multipart upload.
    throwIfAborted();
    const completeRes = await fetch(`${url}?uploadId=${encodeURIComponent(uploadId)}`, {
      method: 'POST',
      headers: { ...headers, 'Content-Type': 'application/json' },
      body: JSON.stringify({ parts }),
    });

    if (!completeRes.ok) {
      throw new Error(`Completing upload failed (${completeRes.status})`);
    }

    return { path, size: total };
  } catch (error) {
    if (options.signal?.aborted) {
      await abortUpload();
      throw error;
    }
    await abortUpload();
    throw error;
  }
}

/** Delete an object from a private bucket (couple-scoped by policy). */
export async function deleteObject(bucket: string, path: string): Promise<void> {
  const { error } = await supabase.storage.from(bucket).remove([path]);
  if (error) throw error;
}

async function getAuthSession() {
  const { data } = await supabase.auth.getSession();
  return data.session;
}
