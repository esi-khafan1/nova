"use client";
import { useState, type ComponentProps } from "react";
import { ExamBuilder, type ExamBuilderLoaded } from "@/components/dashboard/exam-builder";
import { DesignerExamList, type DesignerExamRow } from "@/components/dashboard/designer-exam-list";
import { loadArchivedExam } from "@/app/dashboard/exams/actions";

/** Builder + archive together, so picking an archived exam keeps the students, boxes and times already chosen. */
export function DesignerWorkspace({ builder, exams, examsError }: { builder: ComponentProps<typeof ExamBuilder>; exams: DesignerExamRow[]; examsError: boolean }) {
  const [loaded, setLoaded] = useState<ExamBuilderLoaded | undefined>();
  const [pickingId, setPickingId] = useState<string | null>(null);
  const [pickError, setPickError] = useState("");
  const pick = async (id: string) => {
    setPickingId(id); setPickError("");
    try {
      const result = await loadArchivedExam(id);
      if (!result.exam) setPickError(result.error ?? "اطلاعات آزمون دریافت نشد؛ دوباره تلاش کن.");
      else setLoaded({ nonce: Date.now(), ...result.exam });
    } catch { setPickError("اطلاعات آزمون دریافت نشد؛ دوباره تلاش کن."); }
    finally { setPickingId(null); }
  };
  return <>
    <ExamBuilder {...builder} loaded={loaded} archiveHref="#exam-archive" />
    <section className="portal-card" id="exam-archive">
      <h2>آزمون‌های من</h2>
      {pickError && <p className="portal-alert error" role="alert">{pickError}</p>}
      {examsError ? <p role="alert">دریافت آزمون‌ها انجام نشد.</p> : <DesignerExamList exams={exams} onPick={pick} pickingId={pickingId} />}
    </section>
  </>;
}
