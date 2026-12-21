import { containsDay, dayIso, type StudyCompletion, type StudyItem, type StudyPlan } from "@/lib/student-planning";

/** Boxes of other days the focus timer may run on (migration 274: 7 days back to 7 days ahead). */
export type OtherDay = { date: string; offset: number; items: StudyItem[] };
export const OTHER_DAYS_RANGE = 7;

export function otherDayBoxes(plans: StudyPlan[], done: Map<string, StudyCompletion>, today: string): OtherDay[] {
  const days: OtherDay[] = [];
  for (let offset = -OTHER_DAYS_RANGE; offset <= OTHER_DAYS_RANGE; offset++) {
    if (offset === 0) continue;
    const date = dayIso(today, offset);
    const plan = plans.find(candidate => containsDay(candidate, date));
    if (!plan) continue;
    const items = plan.weekly_plan_items
      .filter(item => dayIso(plan.week_start, item.day_of_week) === date)
      .filter(item => !(item.activity_type === "exam" && item.linked_exam_id))
      .filter(item => !done.has(item.id))
      .sort((a, b) => a.sort_order - b.sort_order);
    if (items.length) days.push({ date, offset, items });
  }
  return days;
}

const dayFormat = new Intl.DateTimeFormat("fa-IR-u-ca-persian", { weekday: "long", day: "numeric", month: "long", timeZone: "UTC" });
const weekdayFormat = new Intl.DateTimeFormat("fa-IR-u-ca-persian", { weekday: "long", timeZone: "UTC" });
const noon = (date: string) => new Date(`${date}T12:00:00Z`);

/** «دیروز، یکشنبه ۳۰ آذر», «فردا، ...», otherwise «شنبه ۲۹ آذر». */
export function otherDayHeading(day: Pick<OtherDay, "date" | "offset">) {
  const text = dayFormat.format(noon(day.date));
  return day.offset === -1 ? `دیروز، ${text}` : day.offset === 1 ? `فردا، ${text}` : text;
}

/** The pill on the focus card: «از دیروز», «از فردا» or «از شنبه». */
export function otherDayPill(day: Pick<OtherDay, "date" | "offset">) {
  return day.offset === -1 ? "از دیروز" : day.offset === 1 ? "از فردا" : `از ${weekdayFormat.format(noon(day.date))}`;
}
