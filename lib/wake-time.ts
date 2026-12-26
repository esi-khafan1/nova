/** Wake time helpers (migration 288). Minutes from midnight, Tehran day. */
export function roundWakeMinutes(minutes: number) {
  const clean = Number.isFinite(minutes) ? Math.min(1439, Math.max(0, Math.round(minutes))) : 7 * 60;
  return Math.min(1435, Math.round(clean / 5) * 5);
}

export function splitWakeMinutes(minutes: number) {
  const rounded = roundWakeMinutes(minutes);
  const h24 = Math.floor(rounded / 60);
  return { hour: h24 % 12 === 0 ? 12 : h24 % 12, minute: rounded % 60, pm: h24 >= 12 };
}

export function joinWakeMinutes(hour: number, minute: number, pm: boolean) {
  const h = (hour % 12) + (pm ? 12 : 0);
  return h * 60 + minute;
}

/** Value under a point on the dial: hour 1–12 or minute 0–55 (step 5). dx/dy from the centre, y down. */
export function dialValue(dx: number, dy: number, mode: "hour" | "minute") {
  const degrees = (Math.atan2(dx, -dy) * 180 / Math.PI + 360) % 360;
  const step = Math.round(degrees / 30) % 12;
  return mode === "hour" ? (step === 0 ? 12 : step) : step * 5;
}

export function isWakeMinutes(value: unknown): value is number {
  return typeof value === "number" && Number.isInteger(value) && value >= 0 && value <= 1439;
}

/** The last 7 Tehran days, newest first, as ISO dates. */
export function lastSevenDays(today: string) {
  const start = Date.parse(`${today}T00:00:00Z`);
  return Array.from({ length: 7 }, (_, i) => new Date(start - i * 86400000).toISOString().slice(0, 10));
}
