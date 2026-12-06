import { test, expect } from '@playwright/test';
import { uniqueGuest, futureDateRange } from './helpers';

// Automates FUNC-01 from Part 3 (test-cases/test-cases.csv):
// "Guest can successfully book an available room" - the single most important
// happy path in the product.
test('guest can book an available room end to end', async ({ page }) => {
  const { checkin, checkout } = futureDateRange(1);
  const guest = uniqueGuest('Happy');

  // Navigate straight to the Single room with an explicit, unique date range -
  // avoids the homepage's date widget and any stale calendar-widget state
  // (see report/part2-exploratory.md's BUG-02 note on why that matters).
  await page.goto(`/reservation/1?checkin=${checkin}&checkout=${checkout}`);

  await expect(page.getByRole('heading', { name: 'Single Room' })).toBeVisible();

  // First click reveals the guest-details form.
  const reserveButton = page.getByRole('button', { name: 'Reserve Now' });
  await reserveButton.click();

  await page.getByLabel('Firstname').fill(guest.firstname);
  await page.getByLabel('Lastname').fill(guest.lastname);
  await page.getByLabel('Email').fill(guest.email);
  await page.getByLabel('Phone').fill(guest.phone);

  // Second click submits the booking.
  await reserveButton.click();

  await expect(page.getByText('Booking Confirmed')).toBeVisible();
  await expect(page.getByText(`${checkin} - ${checkout}`)).toBeVisible();
});
