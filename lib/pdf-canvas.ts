// Shared, browser-independent PDF canvas sizing. The uploaded booklet may be
// A4, landscape, or a custom page size; 595pt must never be assumed.
export function fitPdfScale(pageWidth: number, containerWidth: number) {
  if (!Number.isFinite(pageWidth) || pageWidth <= 0 || !Number.isFinite(containerWidth) || containerWidth <= 32) return 1;
  return Math.max(0.25, Math.min(2, (containerWidth - 32) / pageWidth));
}

export function boundedPdfPixelRatio(width: number, height: number, deviceRatio: number) {
  if (width <= 0 || height <= 0) return 1;
  // Oversample (1.5x the screen, up to 4x) so text stays sharp on phones and when pinch-zoomed;
  // bounded to ~6 MP per page because only on-screen pages keep a bitmap.
  const target = Math.min(Math.max(deviceRatio || 1, 1) * 1.5, 4);
  return Math.max(0.1, Math.min(target, Math.sqrt(6_000_000 / (width * height))));
}
