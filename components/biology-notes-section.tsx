"use client";

import { useRef, useState } from "react";
import Link from "next/link";
import { BIOLOGY_DISPLAY_CAP, displayDiscountRemaining, type BiologyCatalog } from "@/lib/biology-notes";

// Notes are grade 12 only for now, so the grade picker is gone: one button opens the list.
export function BiologyNotesSection({ catalog = null }: { catalog?: BiologyCatalog | null }) {
  const [open, setOpen] = useState(false);
  const items = catalog?.items ?? [];
  const shown = catalog ? displayDiscountRemaining(catalog.remaining) : 0;
  const list = useRef<HTMLDivElement>(null);
  function toggle() {
    const next = !open; setOpen(next);
    if (next) requestAnimationFrame(() => list.current?.scrollIntoView({ block: "nearest", behavior: "smooth" }));
  }

  return <section className="biology-notes-section bn-v6" id="biology-notes" aria-labelledby="biology-notes-title">
    <div className="container biology-notes-container">
      <h2 id="biology-notes-title" className="biology-notes-sr">جزوات زیست‌شناسی نووا</h2>
      <picture className="bn6-banner">
        <source media="(max-width: 700px)" srcSet="/biology-notes-card-sm.webp" />
        <img src="/biology-notes-card.webp" width={1929} height={570} alt="جزوات زیست‌شناسی نووا؛ تخفیف ۴۰ درصد برای ۱۰۰ نفر اول و ۶۰ درصد برای دانش‌آموزان موسسه، خرید از طریق سایت و تلگرام" />
      </picture>
      <div className="bn6-bar">
        <p className="bn6-left">{catalog === null ? "\u00a0" : shown > 0 ? <>تخفیف ۴۰٪ فقط برای <b>{shown.toLocaleString("fa-IR")}</b> نفر دیگر از {BIOLOGY_DISPLAY_CAP.toLocaleString("fa-IR")} نفر</> : "ظرفیت تخفیف ۴۰٪ تکمیل شده است."}</p>
        <button type="button" className="bn6-cta" aria-expanded={open} aria-controls="biology-notes-list" onClick={toggle}>
          {open ? "بستن فهرست" : "مشاهدهٔ جزوه‌ها"}{items.length > 0 && !open && <small>{items.length} جزوه</small>}
        </button>
      </div>
      <div ref={list} id="biology-notes-list" hidden={!open} className="bn6-list" aria-live="polite">
        {catalog === null ? <div className="biology-notes-empty" role="status">فهرست جزوه‌ها فعلاً در دسترس نیست؛ دوباره تلاش کن.</div>
          : items.length ? <div className="bn6-grid">{items.map(item => <article className="bn6-card" key={item.id}>
            <div className="bn6-cover">{item.coverUrl ? <img src={item.coverUrl} alt="" loading="lazy" /> : <span>زیست نووا</span>}</div>
            <div className="bn6-body">
              <h3>{item.title}</h3>
              <p>زیست‌شناسی دوازدهم</p>
              <div className="biology-note-price">{catalog.remaining > 0 ? <><del>{item.price.toLocaleString("en-US")}</del><strong>{Math.round(item.price * 0.6).toLocaleString("en-US")} <small>تومان</small></strong></> : <strong>{item.price.toLocaleString("en-US")} <small>تومان</small></strong>}</div>
              <Link href={`/dashboard/student/biology-notes/buy?note=${encodeURIComponent(item.id)}`}>مشاهده و خرید ←</Link>
            </div>
          </article>)}</div>
          : <div className="biology-notes-empty">جزوه‌ها به‌زودی منتشر می‌شوند.</div>}
      </div>
    </div>
  </section>;
}
