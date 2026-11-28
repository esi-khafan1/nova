"use client";

import { useState } from "react";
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
  const firstWithNotes = grades.find((g) => countFor(g.value) > 0)?.value ?? 10;
  const [grade, setGrade] = useState<Grade>(firstWithNotes);
  const selected = grades.find((item) => item.value === grade);
  const products = catalog?.items.filter((item) => item.grade === grade) ?? [];
  const shown = catalog ? displayDiscountRemaining(catalog.remaining) : 0;

  return <section className="biology-notes-section" id="biology-notes" aria-labelledby="biology-notes-title">
    <div className="container biology-notes-container">
      <h2 id="biology-notes-title" className="biology-notes-sr">جزوات زیست‌شناسی نووا</h2>
      <a href="#biology-notes-shop" className="biology-notes-banner">
        <picture>
          <source media="(max-width: 700px)" srcSet="/biology-notes-banner-sm.webp" />
          <img src="/biology-notes-banner.webp" width={2000} height={668} alt="جزوات زیست‌شناسی نووا؛ تخفیف ۴۰ درصد برای ۱۰۰ نفر اول، خرید از طریق سایت و تلگرام" />
        </picture>
      </a>

      <div className="biology-notes-shop" id="biology-notes-shop">
        <div className="biology-notes-shop-head">
          <div>
            <h3>پایه‌ات رو انتخاب کن</h3>
            <p>جزوه‌های زیست نووا برای هر پایه جدا آماده می‌شوند.</p>
          </div>
          {catalog !== null && catalog.items.length > 0 && <div className="biology-notes-live">
            <strong>{shown > 0 ? <>فقط <b>{shown}</b> جای تخفیف از {BIOLOGY_DISPLAY_CAP} باقی مانده</> : "ظرفیت تخفیف تکمیل شده است"}</strong>
            {shown > 0 && <span className="biology-notes-meter" aria-hidden="true"><i style={{ width: `${Math.max(4, (shown / BIOLOGY_DISPLAY_CAP) * 100)}%` }} /></span>}
          </div>}
        </div>

        <div className="biology-notes-tabs" role="tablist" aria-label="انتخاب پایه">
          {grades.map((item) => { const c = countFor(item.value); return <button type="button" role="tab" aria-selected={item.value === grade} aria-controls="biology-notes-panel" key={item.value} className={item.value === grade ? "is-active" : undefined} onClick={() => setGrade(item.value)}>
            <span>{item.label}</span><small>{catalog === null ? "—" : c ? `${c} جزوه` : "به‌زودی"}</small>
          </button>; })}
        </div>

        <div className="biology-notes-panel" id="biology-notes-panel" role="tabpanel" aria-live="polite" aria-label={`جزوه‌های زیست ${selected?.label ?? ""}`}>
          {catalog === null ? <div className="biology-notes-empty" role="status">فهرست جزوه‌ها فعلاً در دسترس نیست؛ دوباره تلاش کن.</div>
            : products.length ? <div className="biology-notes-products">{products.map(item => <article className="biology-note-card" key={item.id}>
              <div className="biology-note-cover">{item.coverUrl ? <img src={item.coverUrl} alt="" loading="lazy" /> : <span>زیست نووا</span>}</div>
              <h4>{item.title}</h4>
              <div className="biology-note-price">{catalog.remaining > 0 ? <><del>{item.price.toLocaleString("en-US")}</del><strong>{Math.round(item.price * 0.6).toLocaleString("en-US")} <small>تومان</small></strong><em>۴۰٪ تخفیف</em></> : <strong>{item.price.toLocaleString("en-US")} <small>تومان</small></strong>}</div>
              <span className="biology-note-spacer" />
              <Link href={`/dashboard/student/biology-notes/buy?note=${encodeURIComponent(item.id)}`}>مشاهده و خرید ←</Link>
            </article>)}</div>
            : <div className="biology-notes-empty">جزوه‌های پایهٔ {selected?.label} به‌زودی منتشر می‌شود.</div>}
        </div>
      </div>
    </div>
  </section>;
}
