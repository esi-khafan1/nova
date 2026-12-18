"use client";
import { Component, type ReactNode } from "react";

// Keeps a crash in the study planner/focus timer from blanking the whole dashboard
// (2026-12-18: a student saw a white page). The timer itself lives on the server,
// so a reload picks it up where it was.
export class StudyDayBoundary extends Component<{ children: ReactNode }, { error: Error | null }> {
  state: { error: Error | null } = { error: null };
  static getDerivedStateFromError(error: Error) { return { error }; }
  componentDidCatch(error: Error) { console.error("study-day crashed", error); }
  render() {
    if (!this.state.error) return this.props.children;
    return <div className="sd-crash" role="alert">
      <p>تایمر با خطا روبه‌رو شد. زمانِ ثبت‌شده‌ات محفوظ است.</p>
      <button type="button" onClick={() => window.location.reload()}>بارگذاری دوباره</button>
      <small dir="ltr">{String(this.state.error.message || this.state.error).slice(0, 160)}</small>
    </div>;
  }
}
