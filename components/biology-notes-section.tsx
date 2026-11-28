"use client";

import { useRef, useState } from "react";
import Link from "next/link";
import { BIOLOGY_DISPLAY_CAP, displayDiscountRemaining, type BiologyCatalog } from "@/lib/biology-notes";

type Grade = 10 | 11 | 12;
const grades: { value: Grade; label: string }[] = [
  { value: 10, label: "دهم" },
  { value: 11, label: "یازدهم" },
  { value: 12, label: "دوازدهم" },
];

/** Initial catalog shell. No products, prices, availability or checkout are
 * invented while the purchasing and entitlement backend is unfinished. */
export function BiologyNotesSection({ catalog = null }: { catalog?: BiologyCatalog | null }) {
  const [grade, setGrade] = useState<Grade | null>(null);
  const firstGrade = useRef<HTMLButtonElement>(null);
  const selected = grades.find((item) => item.value === grade);
  const products = catalog?.items.filter((item) => item.grade === grade) ?? [];

  function goBack() {
    setGrade(null);
    // Focus only after React has restored the grade-selection view.
    requestAnimationFrame(() => firstGrade.current?.focus());
  }

  return <section className="biology-notes-section" id="biology-notes" aria-labelledby="biology-notes-title">
    <div className="container biology-notes-container">
      <div className="biology-notes-heading">
        <span className="biology-notes-eyebrow">یادگیری، ساده‌تر از همیشه</span>
        <h2 id="biology-notes-title">جزوه‌های نووا</h2>
        <p>منابعی برای همراهی با مسیر یادگیری تو</p>
      </div>
      {grade === null ? <div className="biology-notes-feature">
        <div className="biology-notes-copy">
          <span className="biology-notes-pill">مجموعه اختصاصی نووا</span>
          <h3>زیست رو با <em>نووا</em><br />بهتر یاد بگیر</h3>
          <p>جزوه‌های زیست نووا، برای پایه‌ای که تو انتخاب می‌کنی.</p>
          <p className="biology-notes-label">پایه‌ات رو انتخاب کن</p>
          <div className="biology-notes-grades" role="group" aria-label="انتخاب پایه">
            {grades.map((item, index) => <button ref={index === 0 ? firstGrade : undefined} type="button" key={item.value} onClick={() => setGrade(item.value)}>{item.label}</button>)}
          </div>
        </div>
        <div className="biology-notes-visual" aria-hidden="true">
          <div className="biology-notes-orb" />
          <div className="biology-notes-book"><strong>زیست</strong><small>مجموعه جزوه‌های نووا</small>
            <svg viewBox="0 0 100 100" fill="none"><path d="M20 91C32 56 55 31 86 10M29 72C11 67 13 48 16 43c12 1 20 8 21 16M44 52C36 37 43 22 51 18c8 7 9 18 5 27M62 35c2-14 14-19 24-18 0 10-5 20-18 23" stroke="currentColor" strokeWidth="3" strokeLinecap="round" /></svg>
            <span>NOVA</span>
          </div>
          <span className="biology-notes-spark">✳</span>
        </div>
      </div> : <div className="biology-notes-catalog" aria-live="polite">
        <div className="biology-notes-catalog-head"><div><h3>جزوه‌های زیست {selected?.label}</h3><p>جزوه‌های پایه انتخاب‌شده را اینجا ببین.</p></div><button type="button" onClick={goBack}>← تغییر پایه</button></div>
        {catalog === null ? <div className="biology-notes-empty" role="status">فهرست جزوه‌ها فعلاً در دسترس نیست؛ دوباره تلاش کن.</div> : products.length ? <div className="biology-notes-products">{products.map(item => <article className="biology-note-card" key={item.id}>
          <div className="biology-note-cover">{item.coverUrl ? <img src={item.coverUrl} alt="" /> : <span>زیست نووا</span>}</div>
          <h4>{item.title}</h4>
          <div className="biology-note-price">{catalog.remaining > 0 ? <><del>{item.price.toLocaleString("en-US")}</del><strong>{Math.round(item.price * 0.6).toLocaleString("en-US")} <small>تومان</small></strong><em>۴۰٪ تخفیف</em></> : <strong>{item.price.toLocaleString("en-US")} <small>تومان</small></strong>}</div>
          <span className="biology-note-spacer" />
          <Link href={`/dashboard/student/biology-notes/buy?note=${encodeURIComponent(item.id)}`}>مشاهده و خرید ←</Link>
        </article>)}</div> : <div className="biology-notes-empty">هنوز جزوه‌ای برای این پایه منتشر نشده است.</div>}
      </div>}
      {catalog !== null && catalog.items.length > 0 && (() => { const shown = displayDiscountRemaining(catalog.remaining); return <div className="biology-notes-offer"><strong>تخفیف 40٪ برای {BIOLOGY_DISPLAY_CAP} نفر اول</strong>{shown > 0 && <span className="biology-notes-meter" aria-hidden="true"><i style={{ width: `${Math.max(4, (shown / BIOLOGY_DISPLAY_CAP) * 100)}%` }} /></span>}<span>{shown > 0 ? `فقط ${shown} جای تخفیف باقی مانده است؛ مبلغ نهایی در مرحله خرید رزرو می‌شود.` : "ظرفیت تخفیف تکمیل شده است."}</span></div>; })()}
    </div>
  </section>;
}
