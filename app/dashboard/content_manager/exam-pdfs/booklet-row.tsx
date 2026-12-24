"use client";
import { useState } from "react";
import { toPersianDigits } from "@/lib/persian-date";

export type KeyCell = { question: number; answer: number | null };

/** One booklet: question PDF, explanation PDF and an answer-key toggle in one row, the key opening under it. */
export function BookletRow({ title, questionCount, pdfUrl, explanationUrl, keyCells }: {
  title: string; questionCount: number; pdfUrl: string | null; explanationUrl: string | null; keyCells: KeyCell[];
}) {
  const [open, setOpen] = useState(false);
  return <>
    <div className="cm-exam-pdf-row">
      <div className="cm-exam-pdf-name"><strong>{title}</strong><span>{toPersianDigits(questionCount)} سؤال</span></div>
      <div className="cm-exam-pdf-actions">
        {pdfUrl && <a className="cm-exam-pdf-main" href={pdfUrl} target="_blank" rel="noreferrer" download>سؤالات PDF</a>}
        {explanationUrl && <a className="cm-exam-pdf-outline" href={explanationUrl} target="_blank" rel="noreferrer" download>پاسخ تشریحی PDF</a>}
        {keyCells.length > 0 && <button type="button" className="cm-exam-pdf-outline" aria-expanded={open} onClick={() => setOpen(value => !value)}>کلید پاسخ</button>}
      </div>
    </div>
    {open && <div className="cm-exam-key-box">
      <strong>کلید پاسخ، {title}</strong>
      <ol>{keyCells.map(cell => <li key={cell.question}><span>{toPersianDigits(cell.question)}</span><b>{cell.answer ? toPersianDigits(cell.answer) : "–"}</b></li>)}</ol>
    </div>}
  </>;
}
