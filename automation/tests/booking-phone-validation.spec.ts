import { test, expect } from '@playwright/test';
import { uniqueGuest, futureDateRange } from './helpers';

// Automates NEG-01 from Part 3: "Booking form accepts a real 10-digit phone number."
// This is marked test.fail() on purpose: it documents BUG-03 (report/part6-bugs.md),
// where the form's "size must be between 11 and 21" rule rejects a standard 10-digit
// mobile number. The test encodes the CORRECT expected behaviour (acceptance), so it
// currently fails as expected; if BUG-03 is ever fixed, this test starts passing and
// Playwright will flag that as an unexpected pass, prompting the annotation to be
// removed - exactly the regression-watcher behaviour wanted for a known bug.
test.fail('booking form accepts a standard 10-digit phone number (documents BUG-03)', async ({ page }) => {
  const { checkin, checkout } = futureDateRange(1);
  const guest = uniqueGuest('Phone');
  const tenDigitPhone = '9876543210';

  await page.goto(`/reservation/3?checkin=${checkin}&checkout=${checkout}`); // Suite room

  const reserveButton = page.getByRole('button', { name: 'Reserve Now' });
  await reserveButton.click();

  await page.getByLabel('Firstname').fill(guest.firstname);
  await page.getByLabel('Lastname').fill(guest.lastname);
  await page.getByLabel('Email').fill(guest.email);
  await page.getByLabel('Phone').fill(tenDigitPhone);

  await reserveButton.click();

  await expect(page.getByText('Booking Confirmed')).toBeVisible();
});
