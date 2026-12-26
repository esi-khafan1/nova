const assert = require("node:assert/strict");
const { chapterLabel, isMultiChapterReview, joinReviewChapters, splitReviewChapters } = require("../lib/review-chapters.ts");
const book = ["فصل ۱: مولکول‌های اطلاعاتی", "فصل ۲: جریان اطلاعات در یاخته", "فصل ۳: انتقال اطلاعات در نسل‌ها"];
const joined = joinReviewChapters([book[2], book[0]], book);
assert.equal(joined, `${book[0]} + ${book[2]}`);
assert.deepEqual(splitReviewChapters(joined), [book[0], book[2]]);
assert.equal(chapterLabel(joined, "review"), "فصل ۱ + فصل ۳");
assert.equal(chapterLabel(book[0], "review"), book[0]);
assert.equal(isMultiChapterReview(joined, "review"), true);
// Other activities keep their own text, even with a plus sign in it.
assert.equal(isMultiChapterReview("مرور مباحث پایه + ادامه فعل", "offline_class"), false);
assert.equal(chapterLabel("مرور مباحث پایه + ادامه فعل", "offline_class"), "مرور مباحث پایه + ادامه فعل");
assert.equal(chapterLabel("فصل ۱: کیهان، زادگاه الفبای هستی", "review"), "فصل ۱: کیهان، زادگاه الفبای هستی");
console.log("review-chapters ok");
