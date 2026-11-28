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

export function BiologyNotesSection({ catalog = null }: { catalog?: BiologyCatalog | null }) {
  const countFor = (g: Grade) => catalog?.items.filter((item) => item.grade === g).length ?? 0;
  const [grade, setGrade] = useState<Grade | null>(null);
  const selected = grades.find((item) => item.value === grade);
  const products = catalog?.items.filter((item) => item.grade === grade) ?? [];
  const shown = catalog ? displayDiscountRemaining(catalog.remaining) : 0;
  const top = useRef<HTMLDivElement>(null);
  function pick(g: Grade | null) { setGrade(g); requestAnimationFrame(() => top.current?.scrollIntoView({ block: "nearest", behavior: "smooth" })); }

  return <section className="biology-notes-section" id="biology-notes" aria-labelledby="biology-notes-title">
    <div className="container biology-notes-container">
      <h2 id="biology-notes-title" className="biology-notes-sr">جزوات زیست‌شناسی نووا</h2>
      <div ref={top} className={`biology-notes-stage${grade === null ? "" : " is-open"}`}>
        <picture className="biology-notes-stage-bg">
          <source media="(max-width: 700px)" srcSet="/biology-notes-banner-sm.webp" />
          <img src="/biology-notes-banner.webp" width={2000} height={668} alt="جزوات زیست‌شناسی نووا؛ تخفیف ۴۰ درصد برای ۱۰۰ نفر اول، خرید از طریق سایت و تلگرام" />
        </picture>
        {grade !== null && <div className="biology-notes-sheet" aria-live="polite">
          <div className="biology-notes-sheet-head">
            <div><h3>جزوه‌های زیست {selected?.label}</h3>{catalog !== null && catalog.items.length > 0 && <p className="biology-notes-left">{shown > 0 ? <>تخفیف ۴۰٪؛ فقط <b>{shown}</b> جای تخفیف از {BIOLOGY_DISPLAY_CAP} باقی مانده</> : "ظرفیت تخفیف تکمیل شده است."}</p>}</div>
            <button type="button" className="biology-notes-close" onClick={() => pick(null)} aria-label="بستن و بازگشت به بنر">✕</button>
          </div>
          {catalog === null ? <div className="biology-notes-empty" role="status">فهرست جزوه‌ها فعلاً در دسترس نیست؛ دوباره تلاش کن.</div>
            : products.length ? <div className="biology-notes-row">{products.map(item => <article className="biology-note-mini" key={item.id}>
              <div className="biology-note-mini-cover">{item.coverUrl ? <img src={item.coverUrl} alt="" loading="lazy" /> : <span>زیست نووا</span>}</div>
              <div className="biology-note-mini-body">
                <h4>{item.title}</h4>
                <div className="biology-note-price">{catalog.remaining > 0 ? <><del>{item.price.toLocaleString("en-US")}</del><strong>{Math.round(item.price * 0.6).toLocaleString("en-US")} <small>تومان</small></strong></> : <strong>{item.price.toLocaleString("en-US")} <small>تومان</small></strong>}</div>
                <Link href={`/dashboard/student/biology-notes/buy?note=${encodeURIComponent(item.id)}`}>مشاهده و خرید ←</Link>
              </div>
            </article>)}</div>
            : <div className="biology-notes-empty">جزوه‌های پایهٔ {selected?.label} به‌زودی منتشر می‌شود.</div>}
        </div>}
        <div className="biology-notes-stage-grades" role="group" aria-label="انتخاب پایه">
          <span>پایه‌ات رو انتخاب کن</span>
          {grades.map((item) => { const c = countFor(item.value); const on = item.value === grade; return <button type="button" key={item.value} aria-pressed={on} className={on ? "is-active" : undefined} onClick={() => pick(item.value)}><b>{item.label}</b><small>{catalog === null ? "\u00a0" : c ? `${c} جزوه` : "به‌زودی"}</small></button>; })}
        </div>
      </div>
    </div>
  </section>;
}
