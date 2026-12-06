import { test, expect } from '@playwright/test';
import { uniqueGuest, futureDateRange } from './helpers';

// Automates FUNC-05 from Part 3: "Final booking confirmation shows exactly the
// dates the guest selected" - a regression guard for BUG-02 (report/part6-bugs.md),
// where the confirmation screen was once seen to show different dates than the
// ones actually selected earlier in the same flow.
test('booking confirmation shows the exact dates that were selected', async ({ page }) => {
  const { checkin, checkout } = futureDateRange(3); // a 3-night stay
  const guest = uniqueGuest('Dates');

  await page.goto(`/reservation/2?checkin=${checkin}&checkout=${checkout}`); // Double room

  const reserveButton = page.getByRole('button', { name: 'Reserve Now' });
  await reserveButton.click();

  await page.getByLabel('Firstname').fill(guest.firstname);
  await page.getByLabel('Lastname').fill(guest.lastname);
  await page.getByLabel('Email').fill(guest.email);
  await page.getByLabel('Phone').fill(guest.phone);

  await reserveButton.click();

  await expect(page.getByText('Booking Confirmed')).toBeVisible();

  // Assert on the exact rendered text, not just presence, so a transposed or
  // substituted date (as seen in BUG-02) would fail this check precisely.
  const confirmedRange = page.getByText(/\d{4}-\d{2}-\d{2} - \d{4}-\d{2}-\d{2}/);
  await expect(confirmedRange).toHaveText(`${checkin} - ${checkout}`);
});
