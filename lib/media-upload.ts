"use client";
// Uploads go to Nova's own storage in Iran (self-hosted Supabase Storage,
// public bucket "media"). /api/imagekit-auth returns a one-time signed upload
// URL; the file is PUT straight to it. Signature mirrors the old ImageKit call
// so the upload components stay unchanged apart from their import.
type UploadOptions = {
  file: File;
  fileName?: string;
  folder?: string;
  signedUrl?: string;
  publicUrl?: string;
  abortSignal?: AbortSignal;
  onProgress?: (event: ProgressEvent) => void;
  [key: string]: unknown;
};

export async function upload(options: UploadOptions): Promise<{ url: string }> {
  const { file, signedUrl, publicUrl, abortSignal, onProgress } = options;
  if (!signedUrl || !publicUrl) throw new Error("دسترسی آپلود آماده نیست.");
  await new Promise<void>((resolve, reject) => {
    const xhr = new XMLHttpRequest();
    xhr.open("PUT", signedUrl);
    xhr.setRequestHeader("Content-Type", file.type || "application/octet-stream");
    xhr.setRequestHeader("x-upsert", "false");
    if (onProgress) xhr.upload.onprogress = onProgress;
    xhr.onload = () =>
      xhr.status >= 200 && xhr.status < 300 ? resolve() : reject(new Error("بارگذاری انجام نشد. دوباره امتحان کن."));
    xhr.onerror = () => reject(new Error("اتصال برای بارگذاری برقرار نشد."));
    xhr.onabort = () => reject(new Error("بارگذاری لغو شد."));
    if (abortSignal) {
      if (abortSignal.aborted) return xhr.abort();
      abortSignal.addEventListener("abort", () => xhr.abort(), { once: true });
    }
    xhr.send(file);
  });
  return { url: publicUrl };
}
