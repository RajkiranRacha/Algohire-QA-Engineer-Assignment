// Shared helpers so each test creates its own unique, namespaced data instead of
// depending on anything pre-existing in the shared, resetting environment
// (see report/part7-strategy.md's "test data and flaky tests" section).

export function uniqueGuest(tag: string) {
  const stamp = Date.now();
  return {
    firstname: `QA${tag}`,
    lastname: `Run${stamp}`,
    email: `qa.${tag.toLowerCase()}.${stamp}@example.test`,
    phone: '98765432100', // 11 digits: passes the app's current (documented-buggy) 11-21 char rule
  };
}

// Picks a date range far enough in the future, and randomised per run, to avoid
// colliding with other testers' bookings on the shared demo environment.
export function futureDateRange(nights = 1) {
  const minDaysOut = 90;
  const maxDaysOut = 300;
  const daysOut = minDaysOut + Math.floor(Math.random() * (maxDaysOut - minDaysOut));

  const checkin = addDays(new Date(), daysOut);
  const checkout = addDays(checkin, nights);

  return { checkin: toISODate(checkin), checkout: toISODate(checkout) };
}

function addDays(date: Date, days: number): Date {
  const d = new Date(date);
  d.setDate(d.getDate() + days);
  return d;
}

function toISODate(date: Date): string {
  return date.toISOString().slice(0, 10); // YYYY-MM-DD
}

// The site displays confirmed dates in plain "YYYY-MM-DD" form (not locale-formatted).
export function formatDisplayDate(isoDate: string): string {
  return isoDate;
}
