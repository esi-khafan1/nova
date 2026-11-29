import { BIOLOGY_NOTE_COPY, BIOLOGY_TELEGRAM_ADMIN } from "@/lib/biology-notes";

export function BiologyNoteCopy({ id, compact = false }: { id: string; compact?: boolean }) {
  const c = BIOLOGY_NOTE_COPY[id];
  if (!c) return null;
  const tg = `https://t.me/${BIOLOGY_TELEGRAM_ADMIN}`;
  if (compact) return <div className="bn-copy bn-copy--compact">
    <p>{c.summary}</p>
    <ul>
      <li><span>💰 قیمت اصلی</span><del>{c.original}</del></li>
      <li><span>🔥 ۴۰٪ برای ۱۰۰ نفر اول</span><b>{c.discount40}</b></li>
      <li><span>⭐️ دانش‌آموزان موسسه (۶۰٪)</span><b>{c.discount60}</b></li>
    </ul>
    <a className="bn-copy-tg" href={tg} target="_blank" rel="noopener noreferrer">سفارش در تلگرام: <span dir="ltr">@{BIOLOGY_TELEGRAM_ADMIN}</span></a>
  </div>;
  return <div className="bn-copy">
    <p>{c.summary}</p>
    <p>برای اینکه بتونی با هزینه کمتری به این جزوه دسترسی داشته باشی، تخفیف ویژه‌ای در نظر گرفتیم:</p>
    <ul>
      <li><span>💰 قیمت اصلی</span><del>{c.original}</del></li>
      <li><span>🔥 تخفیف ۴۰ درصدی برای ۱۰۰ نفر اول</span><b>فقط {c.discount40}</b></li>
      <li><span>⭐️ تخفیف ویژه دانش‌آموزان موسسه (۶۰ درصد)</span><b>{c.discount60}</b></li>
    </ul>
    <p className="bn-copy-note">⏳ توجه داشته باش که تخفیف ۴۰ درصدی فقط برای ۱۰۰ خرید اول در نظر گرفته شده.</p>
    <p className="bn-copy-tg">📌 برای ثبت سفارش به آیدی ادمین فروش جزوه در تلگرام پیام بده: <a href={tg} target="_blank" rel="noopener noreferrer" dir="ltr">@{BIOLOGY_TELEGRAM_ADMIN}</a></p>
  </div>;
}
