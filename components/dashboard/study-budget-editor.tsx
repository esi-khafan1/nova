"use client";
import { useMemo, useState } from "react";
import { useRouter } from "next/navigation";
import { PersianDatePicker } from "@/components/dashboard/persian-date-picker";
import { createPlannerClient } from "@/lib/planner-api-client";
import { addDays, parseIsoDate, persianNumber, toIsoDate } from "@/lib/persian-date";
import {
  budgetMaxDays, budgetMonthName, budgetNoteMax, budgetCourses, budgetMonthRange, budgetSubjectLabel, buildBudgetMonths, daysBetween, gradeName, jalaliFull,
  type BudgetCatalogSubject, type BudgetKind, type StudyBudget,
} from "@/lib/study-budget";

type Row = { key: string; month_index: number; kind: BudgetKind; title: string; subject: string; chapters: string[]; done_chapters: string[]; tests: string; hours: string; course: string; note: string };
const fa = (value: number) => persianNumber.format(value);
const subjectKey = (subject: string, grade: number) => `${grade}|${subject}`;
const splitKey = (key: string) => { const at = key.indexOf("|"); return { grade: Number(key.slice(0, at)), subject: key.slice(at + 1) }; };
const latin = (value: string) => value.replace(/[۰-۹]/g, d => String("۰۱۲۳۴۵۶۷۸۹".indexOf(d))).replace(/[٠-٩]/g, d => String("٠١٢٣٤٥٦٧٨٩".indexOf(d))).replace(/[٫,]/g, ".").trim();
const number = (value: string) => { const n = Number(latin(value || "0")); return Number.isFinite(n) && n >= 0 ? n : NaN; };
let counter = 0;
const newKey = () => `row-${Date.now().toString(36)}-${(counter += 1)}`;

function ChapterPicker({ options, value, onChange, label }: { options: string[]; value: string[]; onChange: (next: string[]) => void; label: string }) {
  return <details className="sb-picker">
    <summary>{value.length ? `${fa(value.length)} فصل انتخاب شده` : "انتخاب فصل‌ها"}</summary>
    {options.length ? <fieldset><legend className="sb-sr-only">{label}</legend>
      <div className="sb-picker-tools"><button type="button" onClick={() => onChange(options)}>همه</button><button type="button" onClick={() => onChange([])}>هیچ‌کدام</button></div>
      {options.map(chapter => <label key={chapter}><input type="checkbox" checked={value.includes(chapter)} onChange={event => onChange(event.target.checked ? options.filter(o => o === chapter || value.includes(o)) : value.filter(v => v !== chapter))}/>{chapter}</label>)}
    </fieldset> : <p>اول درس را انتخاب کن.</p>}
  </details>;
}

export function StudyBudgetEditor({ studentId, studentName, budget, catalog, today }: { studentId: string; studentName: string; budget: StudyBudget | null; catalog: BudgetCatalogSubject[]; today: string }) {
  const router = useRouter();
  const [baseId, setBaseId] = useState<string | null>(budget?.id ?? null);
  const [start, setStart] = useState(budget?.start_date ?? today);
  const [end, setEnd] = useState(budget?.end_date ?? "");
  const [rows, setRows] = useState<Row[]>(() => (budget?.entries ?? []).map(e => ({
    key: e.id, month_index: e.month_index, kind: e.kind, title: e.title ?? "", subject: subjectKey(e.subject, e.grade), chapters: e.chapters,
    done_chapters: e.done_chapters, tests: e.target_tests ? String(e.target_tests) : "", hours: e.target_minutes ? String(Math.round(e.target_minutes / 6) / 10) : "", course: e.course ?? "", note: e.note ?? "",
  })));
  const [monthIndex, setMonthIndex] = useState(0);
  const [saving, setSaving] = useState(false);
  const [message, setMessage] = useState<{ error?: string; success?: string }>({});
  const months = useMemo(() => end ? buildBudgetMonths(start, end) : [], [start, end]);
  const chaptersBy = useMemo(() => new Map(catalog.map(c => [subjectKey(c.subject, c.grade), c.chapters])), [catalog]);
  const grades = useMemo(() => [...new Set(catalog.map(c => c.grade))].sort((a, b) => a - b), [catalog]);
  const month = months[Math.min(monthIndex, Math.max(0, months.length - 1))];
  const orphanRows = rows.filter(r => r.month_index >= months.length);
  const minDate = toIsoDate(addDays(parseIsoDate(today), -365));

  const update = (key: string, patch: Partial<Row>) => { setMessage({}); setRows(previous => previous.map(r => r.key === key ? { ...r, ...patch } : r)); };
  const add = (kind: BudgetKind) => { if (!month) return; setMessage({}); setRows(previous => [...previous, { key: newKey(), month_index: month.index, kind, title: kind === "review" ? `پارت جمع‌بندی ${fa(previous.filter(r => r.kind === "review" && r.month_index === month.index).length + 1)}` : "", subject: "", chapters: [], done_chapters: [], tests: "", hours: "", course: "", note: "" }]); };
  const copyPrevious = () => { if (!month || month.index === 0) return; setMessage({}); setRows(previous => [...previous.filter(r => r.month_index !== month.index), ...previous.filter(r => r.month_index === month.index - 1).map(r => ({ ...r, key: newKey(), month_index: month.index, chapters: [], done_chapters: [] }))]); };

  function validate(): string | null {
    if (!end) return "تاریخ پایان بودجه را انتخاب کن.";
    if (end <= start) return "تاریخ پایان باید بعد از تاریخ شروع باشد.";
    if (daysBetween(start, end) > budgetMaxDays) return "بازهٔ بودجه حداکثر حدود ۱۵ ماه است.";
    if (!months.length) return "بازهٔ تاریخ معتبر نیست.";
    if (orphanRows.length) return `${fa(orphanRows.length)} ردیف در ماه‌هایی است که دیگر در بازه نیستند؛ بازه را بلندتر کن یا آن ردیف‌ها را حذف کن.`;
    const seen = new Set<string>();
    for (const r of rows) {
      const where = `بودجهٔ ${budgetMonthName(months[r.month_index])}`;
      if (!r.subject || !chaptersBy.has(r.subject)) return `در ${where} برای یک ردیف درس انتخاب نشده است.`;
      if (r.note.trim().length > budgetNoteMax) return `در ${where} توضیحات حداکثر ${fa(budgetNoteMax)} نویسه است.`;
      if (r.kind === "review" && !r.title.trim()) return `در ${where} نام پارت جمع‌بندی خالی است.`;
      if (r.kind === "review") { if (!r.chapters.length) return `در ${where} برای «${r.title.trim()}» فصل‌های جمع‌بندی را انتخاب کن.`; continue; }
      const tests = number(r.tests), hours = number(r.hours);
      if (!Number.isInteger(tests) || tests > 100000) return `در ${where} تعداد تست باید عدد صحیح باشد.`;
      if (Number.isNaN(hours) || hours > 1000) return `در ${where} ساعت مطالعه معتبر نیست.`;
      if (!r.chapters.length && !tests && !hours) return `در ${where} برای «${budgetSubjectLabel(splitKey(r.subject).subject, splitKey(r.subject).grade)}» حداقل فصل، تست یا ساعت را وارد کن.`;
      if (r.kind === "subject") {
        // One subject may appear twice in a month only with separate chapters (e.g. «زیست جانوری» on its own row).
        const clash = rows.some(o => o !== r && o.kind === "subject" && o.month_index === r.month_index && o.subject === r.subject && seen.has(o.key)
          && (!r.chapters.length || !o.chapters.length || r.chapters.some(c => o.chapters.includes(c))));
        if (clash) return `در ${where} یک درس دو بار آمده است.`;
        seen.add(r.key);
      }
    }
    return null;
  }

  async function save() {
    const problem = validate();
    if (problem) { setMessage({ error: problem }); return; }
    setSaving(true); setMessage({});
    const payload = {
      start_date: start, end_date: end, months,
      entries: [...rows].sort((a, b) => a.month_index - b.month_index).map(r => {
        const { subject, grade } = splitKey(r.subject);
        return { month_index: r.month_index, kind: r.kind, title: r.kind === "review" ? r.title.trim() : null, subject, grade, chapters: r.chapters,
          done_chapters: r.done_chapters.filter(c => r.chapters.includes(c)), target_tests: r.kind === "review" ? 0 : number(r.tests), target_minutes: r.kind === "review" ? 0 : Math.round(number(r.hours) * 60), note: r.note.trim() || null, course: r.kind === "subject" && r.course ? r.course : null };
      }),
    };
    const { data, error } = await createPlannerClient().rpc("study_budget_save", { target_student: studentId, base_budget: baseId, payload });
    setSaving(false);
    if (error) { setMessage({ error: error.code === "40001" ? "این بودجه در صفحهٔ دیگری تغییر کرده است. صفحه را تازه کن تا آخرین نسخه را ببینی." : "ذخیره انجام نشد؛ درس‌ها و فصل‌ها را بررسی کن و دوباره امتحان کن." }); return; }
    setBaseId(typeof data === "string" ? data : null);
    setMessage({ success: "بودجه ذخیره شد و برای دانش‌آموز نمایش داده می‌شود." });
    router.refresh();
  }

  async function remove() {
    if (!baseId || !window.confirm("کل بودجه با همهٔ ماه‌ها حذف شود؟ هیچ ماهی باقی نمی‌ماند.")) return;
    setSaving(true); setMessage({});
    const { error } = await createPlannerClient().rpc("study_budget_remove", { target_student: studentId, base_budget: baseId });
    setSaving(false);
    if (error) { setMessage({ error: "برداشتن بودجه انجام نشد؛ صفحه را تازه کن و دوباره امتحان کن." }); return; }
    setBaseId(null); setRows([]); setEnd(""); setMessage({ success: "کل بودجه حذف شد." }); router.refresh();
  }

  const renderRow = (r: Row) => {
    const options = chaptersBy.get(r.subject) ?? [];
    const label = r.subject ? budgetSubjectLabel(splitKey(r.subject).subject, splitKey(r.subject).grade) : "درس";
    return <div className={`sb-row${r.kind === "review" ? " sb-review-row" : ""}`} key={r.key}>
      {r.kind === "review" && <label className="sb-wide">نام پارت<input value={r.title} maxLength={80} onChange={e => update(r.key, { title: e.target.value })}/></label>}
      <label className="sb-wide">درس<select value={r.subject} onChange={e => update(r.key, { subject: e.target.value, chapters: [], done_chapters: [] })}>
        <option value="">انتخاب درس</option>
        {grades.map(g => <optgroup key={g} label={`پایهٔ ${gradeName(g)}`}>{catalog.filter(c => c.grade === g).map(c => <option key={subjectKey(c.subject, c.grade)} value={subjectKey(c.subject, c.grade)}>{budgetSubjectLabel(c.subject, c.grade)}</option>)}</optgroup>)}
      </select></label>
      {r.kind === "subject" && <label className="sb-course">دوره · اختیاری<select value={r.course} onChange={e => update(r.key, { course: e.target.value })}>
        <option value="">بدون دوره</option>
        {budgetCourses.map(c => <option key={c} value={c}>{c}</option>)}
        {r.course && !(budgetCourses as readonly string[]).includes(r.course) && <option value={r.course}>{r.course}</option>}
      </select></label>}
      <div className="sb-wide"><span className="sb-field-label">فصل‌ها</span><ChapterPicker label={`فصل‌های ${label}`} options={options} value={r.chapters} onChange={next => update(r.key, { chapters: next })}/></div>
      {r.kind === "subject" && <>
        <label>تست تقریبی<input inputMode="numeric" value={r.tests} placeholder="۰" onChange={e => update(r.key, { tests: e.target.value })}/></label>
        <label>ساعت مطالعه<input inputMode="decimal" value={r.hours} placeholder="۰" onChange={e => update(r.key, { hours: e.target.value })}/></label>
      </>}
      <button type="button" className="sb-remove" onClick={() => { setMessage({}); setRows(previous => previous.filter(x => x.key !== r.key)); }} aria-label={`حذف ردیف ${label}`}>حذف</button>
      <label className="sb-note-field">توضیحات · اختیاری<textarea value={r.note} maxLength={budgetNoteMax} rows={2} placeholder={r.kind === "review" ? "مثلاً: هر فصل یک آزمون ۴۰ تستی زمان‌دار، بعد تحلیل غلط‌ها" : "مثلاً: گفتار ۲ و ۳ را از کتاب درسی بخوان، بعد تست‌های سطح متوسط"} onChange={e => update(r.key, { note: e.target.value })}/></label>
    </div>;
  };

  const monthRows = month ? rows.filter(r => r.month_index === month.index) : [];
  return <section className="portal-card sb-editor" aria-labelledby="budget-editor-title">
    <div className="sb-heading"><div><span className="sb-eyebrow">بودجه‌بندی سالانه</span><h2 id="budget-editor-title">بودجهٔ {studentName || "دانش‌آموز"}</h2>
      <p>ماه‌ها از روز شروع تا همان روز در ماه بعد حساب می‌شوند (مثلاً ۹ آذر تا ۹ دی). روز پایان، مرز آخرین ماه است.</p></div></div>
    <div className="sb-dates">
      <label>شروع بودجه<PersianDatePicker name="budget_start" selectionMode="day" minDate={minDate} todayDate={today} value={start} onChange={value => { setMessage({}); setStart(value); }}/></label>
      <label>پایان بودجه<PersianDatePicker name="budget_end" selectionMode="day" minDate={start} todayDate={today} value={end || start} onChange={value => { setMessage({}); setEnd(value); }}/></label>
      <p>{end && months.length ? `${fa(months.length)} ماه، از ${jalaliFull(start)} تا ${jalaliFull(end)}` : "تاریخ پایان را انتخاب کن تا ماه‌ها ساخته شوند."}</p>
    </div>
    {catalog.length === 0 && <p className="sb-error" role="alert">فهرست درس‌ها برای پایه و رشتهٔ این دانش‌آموز پیدا نشد. اول پایه و رشته را در پروفایل او ثبت کن.</p>}
    {months.length > 0 && <div className="sb-months" role="group" aria-label="ماه‌های بودجه">{months.map(m => {
      const count = rows.filter(r => r.month_index === m.index).length;
      return <button type="button" key={m.index} aria-pressed={m.index === month?.index} onClick={() => setMonthIndex(m.index)}>
        <strong>{budgetMonthName(m)}</strong><small>{budgetMonthRange(m)}</small><small>{count ? `${fa(count)} ردیف` : "بدون هدف"}</small>
      </button>;
    })}</div>}
    {month && <div className="sb-month-editor">
      <div className="sb-month-title"><h3>بودجهٔ {budgetMonthName(month)} <small>{budgetMonthRange(month)}</small></h3>{month.index > 0 && <button type="button" onClick={copyPrevious}>کپی درس‌ها و هدف‌های ماه قبل</button>}</div>
      <h4 className="sb-sub">درس‌ها</h4>
      {monthRows.filter(r => r.kind === "subject").map(renderRow)}
      <button type="button" className="sb-add" onClick={() => add("subject")} disabled={!catalog.length}>+ افزودن درس</button>
      <h4 className="sb-sub">پارت‌های جمع‌بندی</h4>
      <p className="sb-note">جمع‌بندی ساعت و تست جدا ندارد؛ فقط فصل‌ها تیک می‌خورند. ساعت و تستی که دانش‌آموز برای این فصل‌ها گزارش کند، در ردیف همان درس حساب می‌شود.</p>
      {monthRows.filter(r => r.kind === "review").map(renderRow)}
      <button type="button" className="sb-add" onClick={() => add("review")} disabled={!catalog.length}>+ افزودن پارت جمع‌بندی</button>
    </div>}
    {orphanRows.length > 0 && <p className="sb-error">{fa(orphanRows.length)} ردیف در ماه‌هایی است که با تاریخ پایان جدید حذف شده‌اند. <button type="button" className="sb-link-button" onClick={() => setRows(previous => previous.filter(r => r.month_index < months.length))}>حذف این ردیف‌ها</button></p>}
    <div className="sb-actions">
      <button type="button" className="button" onClick={save} disabled={saving || !months.length}>{saving ? "در حال ذخیره…" : "ذخیرهٔ بودجه"}</button>
      {baseId && <button type="button" className="sb-remove" onClick={remove} disabled={saving}>حذف کل بودجه (همهٔ ماه‌ها)</button>}
    </div>
    <div aria-live="polite">{message.error && <p className="sb-error" role="alert">{message.error}</p>}{message.success && <p className="sb-success">{message.success}</p>}</div>
    <p className="sb-note">توضیحات هر ردیف حداکثر {fa(budgetNoteMax)} نویسه است. خالی بماند، برای دانش‌آموز چیزی نشان داده نمی‌شود.</p>
    <p className="sb-note">ماه یا درسی که هدفی برایش ثبت نشود، به دانش‌آموز نشان داده نمی‌شود. اگر هیچ بودجه‌ای ثبت نشود، دانش‌آموز هیچ بخشی از بودجه را نمی‌بیند.</p>
  </section>;
}
