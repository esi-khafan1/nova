/**
 * A «مرور» (review) box may cover several chapters of one book (Yas, 2026-12-26).
 * They are stored in the single `chapter` column as full names joined by " + "
 * (chapter names themselves contain «،», so a comma cannot separate them).
 * Only review boxes are treated this way; other activities keep their text as is.
 */
export const REVIEW_CHAPTER_SEPARATOR = " + ";
export const CHAPTER_MAX_LENGTH = 160;

export function isMultiChapterReview(chapter: string | null | undefined, activityType: string | null | undefined) {
  return activityType === "review" && Boolean(chapter?.includes(REVIEW_CHAPTER_SEPARATOR));
}

export function splitReviewChapters(chapter: string | null | undefined): string[] {
  if (!chapter) return [];
  return chapter.split(REVIEW_CHAPTER_SEPARATOR).map(part => part.trim()).filter(Boolean);
}

/** Joins the chosen chapters in the book's order; unknown ones (older entries) come last. */
export function joinReviewChapters(chosen: readonly string[], bookOrder: readonly string[]) {
  const set = new Set(chosen);
  const ordered = [...bookOrder.filter(chapter => set.has(chapter)), ...chosen.filter(chapter => !bookOrder.includes(chapter))];
  return [...new Set(ordered)].join(REVIEW_CHAPTER_SEPARATOR);
}

/** Short label for a box: «فصل ۱ + فصل ۲ + فصل ۳» for a multi-chapter review, the text itself otherwise. */
export function chapterLabel(chapter: string | null | undefined, activityType: string | null | undefined) {
  if (!chapter) return "";
  if (!isMultiChapterReview(chapter, activityType)) return chapter;
  return splitReviewChapters(chapter).map(part => part.split(":")[0].trim() || part).join(REVIEW_CHAPTER_SEPARATOR);
}
