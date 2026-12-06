"use client";

import { ExamStudentPicker, type ExamStudent } from "@/components/dashboard/exam-student-picker";
import { ExamBoxPicker } from "@/components/dashboard/exam-box-picker";
import { boxLabel, type ExamBox } from "@/lib/exam-boxes";
import "@/app/exam-designer.css";
import { useEffect, useId, useRef, useState, type FormEvent } from "react";
import { parseExamStartWindow } from "@/lib/floating-exams";
import { remapBookletKeys } from "@/lib/exam-booklet-editing";
import { countBookletKeys } from "@/lib/exam-key-validation";
import { earliestExamSchedule, tehranDateTime, validWindowEnd, timeAfter } from "@/lib/exam-schedule";
import { examPublicationReadiness } from "@/lib/exam-publication";
import { saveExam } from "@/app/dashboard/exams/actions";
import { ExamPdfUpload } from "@/components/dashboard/exam-pdf-upload";
import { PersianNumberStepper } from "@/components/dashboard/persian-number-stepper";
import { PersianDatePicker } from "@/components/dashboard/persian-date-picker";
import { PersianTimePicker } from "@/components/dashboard/persian-time-picker";
import { allKonkurBookletTitles, konkurBookletPresets } from "@/lib/konkur-presets";
import { toPersianDigits } from "@/lib/persian-date";
import { studyFieldLabels, type StudyField } from "@/lib/study-catalog";
import { SearchCombobox } from "@/components/dashboard/search-combobox";
import { archiveChapters, archiveSubjects } from "@/lib/exam-archive-catalog";
import { ArchiveExtraFields } from "@/components/dashboard/archive-extra-fields";

type BookletItem = { id: string; title: string; pdfUrl: string; explanationPdfUrl: string; questionCount: number; durationMinutes: number; keyAnswers: Record<string, number> };

export type ExamBuilderInitial = {id:string;title:string;description:string|null;examField:StudyField|"";booklets:BookletItem[];students:ExamStudent[];scheduledDate:string;scheduledTime:string;windowEndTime:string|null;boxIds?:string[];status?:string;archiveSubject?:string|null;archiveChapter?:string|null;archiveLevel?:string|null;archiveTopics?:string[]|null;archiveNote?:string|null};
/** An archived exam picked while the form is open: only its content is loaded; students, boxes and times stay. */
export type ExamBuilderLoaded = { nonce: number; title: string; description: string | null; examField: StudyField | ""; booklets: BookletItem[]; takenStudentIds: string[] };
export function ExamBuilder({initial,boxes=[],initialBoxId,takenStudentIds=[],copiedFrom,loaded,archiveHref}:{initial?:ExamBuilderInitial;boxes?:ExamBox[];initialBoxId?:string;takenStudentIds?:string[];copiedFrom?:string;loaded?:ExamBuilderLoaded;archiveHref?:string}) {
  const uid = useId();
  const isArchive = initial?.status === "archived";
  const canArchiveHere = !initial?.id || isArchive;
  const [title, setTitle] = useState(initial?.title ?? "");
  const [description, setDescription] = useState(initial?.description ?? "");
  const [copiedTitle, setCopiedTitle] = useState(copiedFrom);
  const [taken, setTaken] = useState<string[]>(takenStudentIds);
  const [archiveSubject, setArchiveSubject] = useState(initial?.archiveSubject ?? "");
  const [archiveChapter, setArchiveChapter] = useState(initial?.archiveChapter ?? "");
  const [archiveAttempted, setArchiveAttempted] = useState(false);
  const archiveSubjectOptions = archiveSubject && !archiveSubjects.includes(archiveSubject) ? [archiveSubject, ...archiveSubjects] : archiveSubjects;
  const archiveChapterOptions = [...new Set([...(archiveChapter ? [archiveChapter] : []), ...archiveChapters(archiveSubject)])];
  const [publicationAttempted, setPublicationAttempted] = useState(false);
  const publicationPanel = useRef<HTMLElement>(null);
  const [examField, setExamField] = useState<StudyField | "">(initial?.examField??"");
  const [booklets, setBooklets] = useState<BookletItem[]>(initial?.booklets??[{ id: `${uid}-b1`, title: "ریاضی", pdfUrl: "", explanationPdfUrl: "", questionCount: 20, durationMinutes: 30, keyAnswers: {} }]);
  const [students,setStudents]=useState<ExamStudent[]>(initial?.students??[]);
  // Load an archived exam's content in place; students, boxes and schedule are kept.
  useEffect(() => {
    if (!loaded) return;
    setExamField(loaded.examField);
    setBooklets(loaded.booklets);
    setTitle(loaded.title);
    setDescription(loaded.description ?? "");
    setCopiedTitle(loaded.title);
    setTaken(loaded.takenStudentIds);
    setPublicationAttempted(false);
    document.getElementById("exam-builder")?.scrollIntoView({ block: "start", behavior: "smooth" });
  }, [loaded]);
  const [boxIds, setBoxIds] = useState<string[]>(() => {
    const linked = initial?.id
      ? boxes.filter((box) => box.linked_exam_id === initial.id || initial.boxIds?.includes(box.item_id)).map((box) => box.item_id)
      : [];
    const requested = initialBoxId && boxes.some((box) => box.item_id === initialBoxId && !box.linked_exam_id)
      ? [initialBoxId]
      : [];
    return [...new Set([...linked, ...requested])];
  });
  const selectedBoxes = boxes.filter((box) => boxIds.includes(box.item_id));
  const assignedStudentCount = new Set([
    ...students.map((student) => student.id),
    ...selectedBoxes.map((box) => box.student_id),
  ]).size;
  const [clock, setClock] = useState(() => Date.now());
  const scheduleBounds = earliestExamSchedule(new Date(clock));
  const today = scheduleBounds.today;
  const [scheduledDate, setScheduledDate] = useState(initial?.scheduledDate ?? tehranDateTime(new Date(clock + 86400000)).date);
  const [scheduledTime, setScheduledTime] = useState(initial?.scheduledTime??"09:00");
  const [windowEndTime, setWindowEndTime] = useState(initial?.windowEndTime??"12:00");
  // Refresh an open form after time passes or the tab becomes visible again.
  useEffect(() => {
    const refresh = () => setClock(Date.now());
    const timer = window.setInterval(refresh, 15000);
    window.addEventListener("focus", refresh);
    document.addEventListener("visibilitychange", refresh);
    return () => { window.clearInterval(timer); window.removeEventListener("focus", refresh); document.removeEventListener("visibilitychange", refresh); };
  }, []);
  const todayHasTime = scheduleBounds.date === today;
  // Students reached through a planner box start on their own box day; the
  // date field is only for students added by hand without a box.
  const boxStudentIds = new Set(selectedBoxes.map((box) => box.student_id));
  const manualStudentCount = students.filter((student) => !boxStudentIds.has(student.id)).length;
  const boxedPickedCount = students.length - manualStudentCount;
  const boxDays = [...new Set(selectedBoxes.map((box) => box.box_date))].sort();
  const needsManualDate = manualStudentCount > 0;
  const effectiveDate = needsManualDate ? scheduledDate : (boxDays[0] ?? scheduledDate);
  useEffect(() => {
    if (effectiveDate === scheduleBounds.date && scheduledTime < scheduleBounds.time) setScheduledTime(scheduleBounds.time);
  }, [effectiveDate, scheduledTime, scheduleBounds.date, scheduleBounds.time]);
  useEffect(() => {
    setWindowEndTime(previous => validWindowEnd(scheduledTime, previous));
  }, [scheduledTime]);
  const changeScheduledDate = (date: string) => {
    const bounds = earliestExamSchedule(new Date());
    setClock(Date.now());
    setScheduledDate(date);
    if (date === bounds.today && bounds.date === bounds.today) setScheduledTime(bounds.time);
  };
  const scheduleValid = effectiveDate >= scheduleBounds.date && (effectiveDate !== scheduleBounds.date || scheduledTime >= scheduleBounds.time);
  let currentStart = 1;
  const bookletRanges = booklets.map((b) => { const start = currentStart; const count = Math.max(1, Number(b.questionCount) || 1); const end = start + count - 1; currentStart = end + 1; return { start, end, count }; });
  const totalQuestions = bookletRanges.reduce((acc, r) => acc + r.count, 0);
  const totalDuration = booklets.reduce((acc, b) => acc + (Number(b.durationMinutes) || 0), 0);
  const updateBooklet = (index: number, patch: Partial<BookletItem>) => setBooklets((prev) => remapBookletKeys(prev, prev.map((item, idx) => idx === index ? { ...item, ...patch } : item)));
  const setQuestionKey = (bookletIndex: number, questionNumber: number, option: number) => setBooklets((prev) => prev.map((item, idx) => { if (idx !== bookletIndex) return item; const nextKeys = { ...item.keyAnswers }; if (item.keyAnswers[String(questionNumber)] === option) delete nextKeys[String(questionNumber)]; else nextKeys[String(questionNumber)] = option; return { ...item, keyAnswers: nextKeys }; }));
  const titleSuggestions = examField ? konkurBookletPresets[examField].map((item) => item.title) : allKonkurBookletTitles;
  const addBooklet = () => setBooklets((prev) => [...prev, { id: `${uid}-b${Date.now()}`, title: titleSuggestions[0], pdfUrl: "", explanationPdfUrl: "", questionCount: 25, durationMinutes: 35, keyAnswers: {} }]);
  const removeBooklet = (index: number) => { if (booklets.length > 1) setBooklets((prev) => remapBookletKeys(prev, prev.filter((_, idx) => idx !== index))); };
  const applyExamField = (field: StudyField | "") => { setExamField(field); if (!field) setBooklets([{id:`${uid}-custom`,title:"ریاضی",pdfUrl:"",explanationPdfUrl:"",questionCount:20,durationMinutes:30,keyAnswers:{}}]); if (field) setBooklets(konkurBookletPresets[field].map((preset, index) => ({ id: `${uid}-${field}-${index}-${Date.now()}`, title: preset.title, pdfUrl: "", explanationPdfUrl: "", questionCount: preset.questionCount, durationMinutes: preset.durationMinutes, keyAnswers: {} }))); };
  const windowValid = Boolean(parseExamStartWindow(effectiveDate,scheduledTime,windowEndTime));
  const readiness = examPublicationReadiness(booklets, assignedStudentCount, windowValid);
  const { allKeysComplete, durationValid } = readiness;
  const canPublish = readiness.canPublish && scheduleValid;
  const canArchive = readiness.allBookletsHavePdf && allKeysComplete && durationValid && archiveSubject.trim().length > 0;

  const focusPublicationCheck = () => {
    setPublicationAttempted(true);
    publicationPanel.current?.focus({ preventScroll: true });
    publicationPanel.current?.scrollIntoView({ block: "center", behavior: "auto" });
  };
  const checkPublication = (event: FormEvent<HTMLFormElement>) => {
    const submitter = (event.nativeEvent as SubmitEvent).submitter;
    if (submitter?.getAttribute("value") === "published" && !canPublish) {
      event.preventDefault();
      focusPublicationCheck();
    }
    if (submitter?.getAttribute("value") === "archived" && !canArchive) {
      event.preventDefault();
      setArchiveAttempted(true);
    }
  };
  const focusMissingKey = (bookletIndex: number, question: number) => {
    const row = document.getElementById(`${uid}-key-${bookletIndex}-${question}`);
    const accordion = row?.closest("details");
    if (accordion) accordion.open = true;
    row?.scrollIntoView({ block: "center", behavior: "auto" });
    row?.querySelector<HTMLButtonElement>("button")?.focus({ preventScroll: true });
  };

  return <form action={saveExam} onSubmit={checkPublication} className="portal-card exam-builder" id="exam-builder">
    <input type="hidden" name="exam_id" value={initial?.id??""}/><input type="hidden" name="student_ids" value={JSON.stringify(students.map(s=>s.id))}/><input type="hidden" name="box_ids" value={JSON.stringify(boxIds)}/><input type="hidden" name="booklets" value={JSON.stringify(booklets)} /><input type="hidden" name="exam_field" value={examField} /><input type="hidden" name="scheduling_mode" value="floating" />{!needsManualDate && <input type="hidden" name="scheduled_date" value={effectiveDate} />}
    <div className="portal-card-title"><div><span>آزمون کنکوری</span><h2>{isArchive?"ویرایش آزمون بایگانی":copiedTitle?"اختصاص دوبارهٔ آزمون":initial?.id?"ویرایش آزمون دفترچه‌ای":"ساخت آزمون دفترچه‌ای"}</h2></div><div className="exam-summary-pill"><span>{toPersianDigits(booklets.length)} دفترچه</span><span>·</span><span>{toPersianDigits(totalQuestions)} سؤال</span><span>·</span><span>{toPersianDigits(totalDuration)} دقیقه</span></div></div>
    <div className="exam-meta-grid">
      <label>رشته امتحانی (اختیاری)<select style={{ color: "#14263b", backgroundColor: "#fffdf8" }} value={examField} onChange={(event) => applyExamField(event.target.value as StudyField | "")}><option style={{ color: "#14263b", backgroundColor: "#fffdf8" }} value="">بدون الگوی رشته</option>{Object.entries(studyFieldLabels).map(([value, label]) => <option style={{ color: "#14263b", backgroundColor: "#fffdf8" }} key={value} value={value}>{label}</option>)}</select></label>
      <label>عنوان آزمون<input name="title" value={title} onChange={event => setTitle(event.target.value)} required minLength={3} maxLength={160} placeholder="مثلاً شبیه‌ساز کنکور تجربی مرحله ۱" /></label>

      {!isArchive && <>{needsManualDate ? <label>روز آزمون دانش‌آموزان انتخابی<PersianDatePicker name="scheduled_date" value={scheduledDate} onChange={changeScheduledDate} selectionMode="day" minDate={scheduleBounds.date} todayDate={today} /></label> : null}
      <label>ساعت شروع<PersianTimePicker name="scheduled_time" value={scheduledTime} onChange={setScheduledTime} minTime={effectiveDate === scheduleBounds.date ? scheduleBounds.time : undefined} disabled={effectiveDate === today && !todayHasTime} /></label>
      <label>آخرین ساعت شروع<PersianTimePicker name="start_window_end_time" value={windowEndTime} onChange={setWindowEndTime} minTime={timeAfter(scheduledTime, 1) ?? undefined} disabled={!timeAfter(scheduledTime, 1)}/></label></>}
      {!isArchive && <p className="exam-field-wide exam-timing-hint">دانش‌آموز از ساعت شروع تا قبل از آخرین ساعت شروع می‌تواند آزمون را شروع کند و از لحظهٔ شروع، تمام مدت آزمون را دارد. ساعت‌ها به وقت تهران هستند.</p>}
      {!isArchive && boxDays.length > 0 && <p className="exam-field-wide exam-timing-hint" role="status">دانش‌آموزان باکس‌ها آزمون را در روز باکس برنامهٔ خودشان شروع می‌کنند ({boxDays.map(day => boxLabel({ box_date: day } as ExamBox)).join("، ")}).{manualStudentCount > 0 ? ` روز این بخش فقط برای ${toPersianDigits(manualStudentCount)} دانش‌آموزی است که دستی و بدون باکس انتخاب شده‌اند.` : ""}{boxedPickedCount > 0 ? ` ${toPersianDigits(boxedPickedCount)} دانش‌آموزِ انتخابی، باکس انتخاب‌شده هم دارد و روز باکسش حساب می‌شود.` : ""}</p>}
      <label className="exam-field-wide">توضیحات و راهنمای آزمون<textarea value={description} onChange={event => setDescription(event.target.value)} name="description" maxLength={3000} rows={2} placeholder="توضیحات کلی درباره شرایط آزمون، نمره منفی و ترتیب دفترچه‌ها..." /></label>
    </div>
    {!isArchive && effectiveDate === today && <p className="exam-schedule-hint" role="status">{todayHasTime ? `ساعت‌ها به وقت تهران هستند؛ اولین زمان مجاز امروز ${toPersianDigits(scheduleBounds.time)} است (حداقل ۵ دقیقه پس از زمان فعلی).` : "برای امروز زمان مجازی باقی نمانده است؛ روز بعد را انتخاب کن."}</p>}
    {copiedTitle&&!isArchive&&<p className="portal-alert success" role="status">این یک نسخهٔ تازه از «{copiedTitle}» است؛ دفترچه‌ها، کلید و پاسخنامه‌ها آماده‌اند. دانش‌آموزها، باکس‌ها و ساعتی که انتخاب کرده بودی سر جایشان مانده‌اند. نتایج آزمون قبلی جدا می‌ماند.</p>}
    {!isArchive && <><ExamStudentPicker selected={students} onChange={setStudents} takenIds={taken}/>
    <ExamBoxPicker
      boxes={boxes}
      selectedIds={boxIds}
      onChange={setBoxIds}
      examId={initial?.id}
    /></>}
    {examField&&<p className="portal-alert success">الگوی استاندارد کنکور (ساختار تأییدشدهٔ ۱۴۰۴) فعال است؛ تعداد، ترتیب، زمان و بازهٔ دروس ثابت‌اند. فقط PDF و کلید را وارد کن. برای آزمون سفارشی «بدون الگوی رشته» را انتخاب کن.</p>}
    <div className="exam-booklets-section"><div className="exam-booklets-heading"><div><div className="exam-booklets-title-row"><h3>دفترچه‌های آزمون</h3>{archiveHref&&!initial?.id&&<a className="button secondary exam-archive-jump" href={archiveHref}>انتخاب از بایگانی</a>}</div><p>مانند کنکور سراسری، هر دفترچه شامل فایل سؤالات، تعداد سؤال و زمان‌بندی مستقل خود است.</p></div></div><div className="exam-booklets-list">
      {booklets.map((booklet, bIndex) => { const range = bookletRanges[bIndex]; const qList = Array.from({ length: range.count }, (_, i) => range.start + i); return <article key={booklet.id} className="exam-booklet-card">
        <div className="exam-booklet-header"><div className="exam-booklet-header-title"><span className="exam-booklet-badge">دفترچه {toPersianDigits(bIndex + 1)}</span><span className="exam-booklet-range">سؤالات {toPersianDigits(range.start)} تا {toPersianDigits(range.end)}</span><span className="exam-booklet-time">{toPersianDigits(booklet.durationMinutes)} دقیقه</span></div>{!examField && booklets.length > 1 && <button type="button" className="exam-booklet-delete" onClick={() => removeBooklet(bIndex)}>حذف دفترچه</button>}</div>
        {examField ? <div className="exam-template-subjects"><strong>{booklet.title} · {toPersianDigits(booklet.questionCount)} سؤال · {toPersianDigits(booklet.durationMinutes)} دقیقه</strong>{konkurBookletPresets[examField][bIndex]?.subjects.map(subject=><span key={subject.id}>{subject.title}: سؤال {toPersianDigits(subject.start)} تا {toPersianDigits(subject.end)}</span>)}</div> : <>
        <div className="exam-booklet-fields"><label>عنوان دفترچه<select required value={booklet.title} onChange={(e) => updateBooklet(bIndex, { title: e.target.value })}>{titleSuggestions.map((title) => <option key={title} value={title}>{title}</option>)}</select></label><label>تعداد سؤالات این دفترچه<PersianNumberStepper min={1} max={200} value={booklet.questionCount} label={`تعداد سؤالات ${booklet.title}`} onChange={(value) => updateBooklet(bIndex, { questionCount: value })} /></label><label>مدت پاسخگویی این دفترچه (دقیقه)<PersianNumberStepper min={1} max={360} value={booklet.durationMinutes} label={`مدت پاسخگویی ${booklet.title}`} onChange={(value) => updateBooklet(bIndex, { durationMinutes: value })} /></label></div></>}

        <div className="exam-booklet-upload"><ExamPdfUpload purpose="exam-question" value={booklet.pdfUrl} onChange={(url) => updateBooklet(bIndex, { pdfUrl: url })} label={`فایل PDF سؤالات ${booklet.title}`} /><ExamPdfUpload purpose="exam-explanation" value={booklet.explanationPdfUrl} onChange={(url) => updateBooklet(bIndex, { explanationPdfUrl: url })} label={`پاسخنامهٔ تشریحی PDF ${booklet.title} (اختیاری)`} /></div>
        <details className="exam-key-accordion" open><summary><span>کلید سؤالات {toPersianDigits(range.start)} تا {toPersianDigits(range.end)} (تصحیح خودکار)</span><span className="exam-key-count">{toPersianDigits(countBookletKeys(booklet.keyAnswers, range.start, range.count))} از {toPersianDigits(range.count)} تعیین شده</span></summary><div className="exam-key-content"><div className="exam-key-grid">{qList.map((qNum) => { const selected = booklet.keyAnswers[String(qNum)]; return <div key={qNum} id={`${uid}-key-${bIndex}-${qNum}`} className="exam-key-item" data-incomplete={publicationAttempted && countBookletKeys(booklet.keyAnswers, qNum, 1) === 0 || undefined}><span className="exam-key-num">{toPersianDigits(qNum)}</span><div className="exam-key-options">{[1,2,3,4].map((opt) => <button type="button" key={opt} aria-label={`سؤال ${toPersianDigits(qNum)}، گزینهٔ ${toPersianDigits(opt)}`} aria-pressed={selected === opt} className={`exam-key-btn ${selected === opt ? "selected" : ""}`} onClick={() => setQuestionKey(bIndex, qNum, opt)}>{toPersianDigits(opt)}</button>)}</div></div>; })}</div></div></details>
      </article>; })}
    </div>{!examField&&<button type="button" className="button secondary exam-add-booklet-btn" onClick={addBooklet}>+ افزودن درس / دفترچه جدید</button>}</div>
    {!isArchive && <section className={`exam-publication-check${canPublish ? " is-ready" : ""}`} ref={publicationPanel} tabIndex={-1} id={`${uid}-publication`} aria-labelledby={`${uid}-publication-title`}>
      <h3 id={`${uid}-publication-title`}>آمادگی انتشار آزمون</h3>
      {publicationAttempted && !canPublish && <p className="exam-publication-error" role="alert">انتشار انجام نشد؛ موارد زیر را کامل کن. اطلاعات فرم حفظ شده‌اند.</p>}
      <ul className="exam-publication-summary">
        <li data-ready={assignedStudentCount > 0}><span aria-hidden="true">{assignedStudentCount ? "✓" : "!"}</span>{assignedStudentCount ? `${toPersianDigits(assignedStudentCount)} دانش‌آموز انتخاب شده (شامل باکس‌های آزمون)` : "حداقل یک دانش‌آموز یا یک باکس آزمون را انتخاب کن."}</li>
        <li data-ready={readiness.allBookletsHavePdf}><span aria-hidden="true">{readiness.allBookletsHavePdf ? "✓" : "!"}</span>فایل PDF: {toPersianDigits(readiness.progress.filter(item => item.hasPdf).length)} از {toPersianDigits(booklets.length)} دفترچه بارگذاری شده</li>
        <li data-ready={allKeysComplete}><span aria-hidden="true">{allKeysComplete ? "✓" : "!"}</span>کلید پاسخ: {toPersianDigits(readiness.completedKeys)} از {toPersianDigits(readiness.totalQuestions)} سؤال تعیین شده</li>
      </ul>
      {readiness.progress.filter(item => !item.hasPdf).map(item => <p key={`pdf-${item.index}`} className="exam-publication-gap">دفترچه {toPersianDigits(item.index + 1)} ({item.title}): فایل PDF هنوز بارگذاری نشده است.</p>)}
      {readiness.progress.filter(item => item.missing.length > 0).map(item => <div key={item.index} className="exam-publication-gap">
        <p>دفترچه {toPersianDigits(item.index + 1)} ({item.title}): {toPersianDigits(item.missing.length)} سؤال بدون کلید؛ شماره‌ها: {item.missing.slice(0, 12).map(question => toPersianDigits(question)).join("، ")}{item.missing.length > 12 ? ` و ${toPersianDigits(item.missing.length - 12)} سؤال دیگر` : ""}.</p>
        <button type="button" onClick={() => focusMissingKey(item.index, item.missing[0])}>تکمیل کلید دفترچه {toPersianDigits(item.index + 1)}</button>
      </div>)}
      {readiness.progress.filter(item => !item.validCount).map(item => <p key={`count-${item.index}`} className="exam-publication-gap">دفترچه {toPersianDigits(item.index + 1)}: تعداد سؤال باید بین ۱ تا ۲۰۰ باشد.</p>)}
      {!scheduleValid && <p className="exam-publication-gap">زمان شروع باید در آینده باشد. روز و ساعت آزمون را دوباره انتخاب کن؛ ساعت‌ها به وقت تهران هستند.</p>}
      {!windowValid && <p className="exam-publication-gap">پایان بازه باید بعد از شروع بازه و در همان روز باشد.</p>}
      {!durationValid && <p className="exam-publication-gap">زمان هر دفترچه باید بین ۱ تا ۳۶۰ دقیقه و مجموع زمان دفترچه‌ها حداکثر ۶۰۰ دقیقه باشد.</p>}
      {canPublish && <p className="exam-publication-ready" role="status">دانش‌آموزها، PDFها و کلیدها کامل‌اند؛ آزمون آمادهٔ انتشار است.</p>}
    </section>}
    {canArchiveHere && <section className="exam-archive-box" aria-labelledby={`${uid}-archive-title`}>
      <h3 id={`${uid}-archive-title`}>ذخیره در بایگانی</h3>
      <p>آزمون بایگانی تاریخ و دانش‌آموز ندارد و برای کسی منتشر نمی‌شود؛ هر وقت خواستی از «بایگانی» با «اختصاص دوباره» به دانش‌آموزها می‌دهی. PDF و کلید همهٔ سؤال‌ها باید کامل باشد.</p>
      <div className="exam-archive-fields">
        <SearchCombobox label="درس" name="archive_subject" value={archiveSubject} options={archiveSubjectOptions} onChange={value => { setArchiveSubject(value); if (value !== archiveSubject) setArchiveChapter(""); }} placeholder="جست‌وجو و انتخاب درس" />
        <SearchCombobox label="فصل (اختیاری)" name="archive_chapter" value={archiveChapter} options={archiveChapterOptions} onChange={setArchiveChapter} placeholder={archiveSubject ? "جست‌وجو و انتخاب فصل" : "اول درس را انتخاب کن"} emptyLabel="بدون فصل" disabled={!archiveSubject} />
      </div>
      <ArchiveExtraFields subject={archiveSubject} chapter={archiveChapter} initialLevel={initial?.archiveLevel} initialTopics={initial?.archiveTopics} initialNote={initial?.archiveNote} />
      {archiveAttempted && !canArchive && <p className="exam-archive-error" role="alert">{!archiveSubject.trim() ? "درس آزمون را انتخاب کن." : !readiness.allBookletsHavePdf ? "PDF همهٔ دفترچه‌ها باید بارگذاری شود." : !allKeysComplete ? "کلید همهٔ سؤال‌ها باید مشخص شود." : "زمان دفترچه‌ها معتبر نیست."}</p>}
      <button className="button secondary" name="status" value="archived">{isArchive ? "ذخیرهٔ تغییرات" : "ذخیره در بایگانی"}</button>
    </section>}
    {!isArchive && <><p role="status">{!windowValid ? "پایان بازه باید بعد از شروع بازه و در همان روز باشد." : !durationValid ? "مجموع زمان دفترچه‌ها نباید بیشتر از ۶۰۰ دقیقه باشد." : !allKeysComplete && "برای انتشار آزمون، گزینهٔ صحیح تمام سؤال‌ها را مشخص کن. ذخیرهٔ پیش‌نویس با کلید ناقص ممکن است."}</p>
    <div className="exam-actions">
      <button className="button secondary" name="status" value="draft" disabled={!durationValid || !windowValid}>ذخیره پیش‌نویس</button>
      <button className="button" name="status" value="published" aria-describedby={`${uid}-publication`} onClick={event => { if (!canPublish) { event.preventDefault(); focusPublicationCheck(); } }} title={canPublish ? "آزمون آمادهٔ انتشار است" : "موارد باقی‌مانده در بخش آمادگی انتشار نمایش داده می‌شوند"}>انتشار آزمون کنکوری</button>
    </div></>}
  </form>;
}
