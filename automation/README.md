# Automation (bonus)

Playwright (TypeScript) automation for 3 of the 8 test cases marked "Automate First" in
`test-cases/test-cases.csv`.

| Test case | File | What it checks |
|---|---|---|
| FUNC-01 | `tests/booking-happy-path.spec.ts` | A guest can book an available room end to end (the single most important path in the product) |
| FUNC-05 | `tests/booking-confirmation-dates.spec.ts` | The confirmation screen shows exactly the dates selected - regression guard for BUG-02 |
| NEG-01 | `tests/booking-phone-validation.spec.ts` | A real 10-digit phone number should be accepted - documents BUG-03. Marked `test.fail()` on purpose: it encodes the *correct* expected behaviour, so it fails today against the live bug, and will flag as an unexpected pass if BUG-03 is ever fixed |

## Design notes

- **Stable locators:** `getByRole('button', { name: ... })` and `getByLabel(...)` (the
  booking form's inputs use `aria-label`, confirmed via DOM inspection in
  `report/part2-exploratory.md` Session 2) - no CSS selectors tied to styling.
- **No shared/pre-existing test data:** every test generates its own unique guest
  (timestamped name/email) and a randomised future date range, so parallel runs - ours or
  another tester's, on the shared public demo - never collide. See
  `tests/helpers.ts` and `report/part7-strategy.md`'s test-data section.
- **Meaningful assertions:** the confirmation-dates test asserts the exact rendered text
  of the date range, not just that *a* confirmation appeared - a transposed or
  substituted date (BUG-02's failure mode) would fail it precisely.

## Setup and running

```bash
cd automation
npm install
npx playwright install chromium   # one-time browser download
cp .env.example .env              # optional - defaults to the live demo site already
npm test
```

`BASE_URL` is read from an environment variable (see `playwright.config.ts`); no
credentials are needed for these 3 tests since none touch the admin area.

Verified result on 2026-12-06: `booking-happy-path` and `booking-confirmation-dates`
pass; `booking-phone-validation` fails as designed (documents BUG-03). Playwright reports
all 3 as accounted-for ("3 passed") because of the `test.fail()` annotation on the third.
