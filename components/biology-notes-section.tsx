"use client";

import { useRef, useState } from "react";
import Link from "next/link";
import { BiologyNoteCopy } from "@/components/biology-note-copy";
import { BIOLOGY_NOTE_COPY, BIOLOGY_DISPLAY_CAP, displayDiscountRemaining, type BiologyCatalog } from "@/lib/biology-notes";

// Notes are grade 12 only for now, so the grade picker is gone: one button opens the list.
export function BiologyNotesSection({ catalog = null }: { catalog?: BiologyCatalog | null }) {
  const [open, setOpen] = useState(false);
  const items = catalog?.items ?? [];
  const shown = catalog ? displayDiscountRemaining(catalog.remaining) : 0;
  const list = useRef<HTMLDivElement>(null);
  function toggle() {
    const next = !open; setOpen(next);
    requestAnimationFrame(() => list.current?.scrollIntoView({ block: "nearest", behavior: "smooth" }));
  }

  return <section className="biology-notes-section bn-v7" id="biology-notes" aria-labelledby="biology-notes-title">
    <div className="container biology-notes-container">
      <header className="bn7-head">
        <h2 id="biology-notes-title">جزوه‌های زیست‌شناسی نووا</h2>
        <p>جزوه‌های زیست دوازدهم؛ خرید از سایت و دسترسی همیشگی در پنل خودت.</p>
      </header>
      <div ref={list} className={`bn7-box${open ? " is-open" : ""}`}>
        {!open ? <picture className="bn7-banner">
          <source media="(max-width: 700px)" srcSet="/biology-notes-card-sm.webp" />
          <img src="/biology-notes-card.webp" width={1921} height={558} alt="جزوات زیست‌شناسی نووا؛ تخفیف ۴۰ درصد برای ۱۰۰ نفر اول و ۶۰ درصد برای دانش‌آموزان موسسه، خرید از طریق سایت و تلگرام" />
        </picture> : <div className="bn7-sheet" id="biology-notes-list" aria-live="polite">
          <div className="bn7-sheet-head">
            <button type="button" className="bn7-back" onClick={toggle} aria-label="بازگشت به بنر">
              <svg viewBox="0 0 24 24" aria-hidden="true"><path d="M9 6l6 6-6 6" /></svg>
            </button>
            <h3>جزوه‌های زیست دوازدهم</h3>
            {catalog !== null && <span className="bn7-left">{shown > 0 ? <>تخفیف ۴۰٪؛ <b>{shown.toLocaleString("fa-IR")}</b> جای باقی‌مانده</> : "ظرفیت تخفیف ۴۰٪ تکمیل شد"}</span>}
          </div>
          {catalog === null ? <div className="biology-notes-empty" role="status">فهرست جزوه‌ها فعلاً در دسترس نیست؛ دوباره تلاش کن.</div>
            : items.length ? <div className="bn7-row">{items.map(item => <article className="bn7-card" key={item.id}>
              <div className="bn7-cover">{item.coverUrl ? <img src={item.coverUrl} alt="" loading="lazy" /> : <span>زیست نووا</span>}</div>
              <div className="bn7-body">
                <h4>{item.title}</h4>
                <BiologyNoteCopy id={item.id} compact />
                {!BIOLOGY_NOTE_COPY[item.id] && <div className="biology-note-price">{catalog.remaining > 0 ? <><del>{item.price.toLocaleString("en-US")}</del><strong>{Math.round(item.price * 0.6).toLocaleString("en-US")} <small>تومان</small></strong></> : <strong>{item.price.toLocaleString("en-US")} <small>تومان</small></strong>}</div>}
                <Link href={`/dashboard/student/biology-notes/buy?note=${encodeURIComponent(item.id)}`}>مشاهده و خرید ←</Link>
              </div>
            </article>)}</div>
            : <div className="biology-notes-empty">جزوه‌ها به‌زودی منتشر می‌شوند.</div>}
        </div>}
      </div>
      {!open && <div className="bn7-bar">
        <button type="button" className="bn7-cta" aria-expanded={false} aria-controls="biology-notes-list" onClick={toggle}>مشاهدهٔ جزوه‌ها{items.length > 0 && <small>{items.length.toLocaleString("fa-IR")} جزوه</small>}</button>
        {catalog !== null && shown > 0 && <p>تخفیف ۴۰٪ فقط برای <b>{shown.toLocaleString("fa-IR")}</b> نفر دیگر از {BIOLOGY_DISPLAY_CAP.toLocaleString("fa-IR")} نفر</p>}
      </div>}
    </div>
  </section>;
}
