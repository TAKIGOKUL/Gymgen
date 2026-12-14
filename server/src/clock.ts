/** Store UTC; decide "which day" in India time (UTC+5:30, no DST). */
const IST_MS = (5 * 60 + 30) * 60 * 1000;

export function istDay(at: Date): string {
  return new Date(at.getTime() + IST_MS).toISOString().slice(0, 10);
}

/** 0 = Monday … 6 = Sunday, in IST. */
export function istWeekday(at: Date): number {
  return (new Date(at.getTime() + IST_MS).getUTCDay() + 6) % 7;
}
