import { BIOLOGY_NOTE_COPY, BIOLOGY_TELEGRAM_ADMIN } from "@/lib/biology-notes";

// Discounts were removed on 2026-12-15: notes sell at their full price.
export function BiologyNoteCopy({ id, compact = false }: { id: string; compact?: boolean }) {
  const c = BIOLOGY_NOTE_COPY[id];
  if (!c) return null;
  const tg = `https://t.me/${BIOLOGY_TELEGRAM_ADMIN}`;
  if (compact) return <div className="bn-copy bn-copy--compact">
    <p>{c.summary}</p>
    <ul>
      <li><span>💰 قیمت</span><b>{c.price}</b></li>
    </ul>
    <a className="bn-copy-tg" href={tg} target="_blank" rel="noopener noreferrer">سفارش در تلگرام: <span dir="ltr">@{BIOLOGY_TELEGRAM_ADMIN}</span></a>
  </div>;
  return <div className="bn-copy">
    <p>{c.summary}</p>
    <ul>
      <li><span>💰 قیمت</span><b>{c.price}</b></li>
    </ul>
    <p className="bn-copy-tg">📌 برای ثبت سفارش به آیدی ادمین فروش جزوه در تلگرام پیام بده: <a href={tg} target="_blank" rel="noopener noreferrer" dir="ltr">@{BIOLOGY_TELEGRAM_ADMIN}</a></p>
  </div>;
}
