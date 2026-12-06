# Part 7 — Test Strategy and Improvements

## Test pyramid and how I'd split effort

```
        /\         Manual exploratory (ongoing, periodic)
       /  \         - targeted at state/admin-public interaction,
      / UI \          exactly where the worst bugs in this assessment lived
     /  E2E \       UI end-to-end (thin)
    /--------\      - a handful of Playwright journeys: guest books a room,
   /   API    \       admin logs in/manages rooms/handles a booking
  /------------\    API / contract tests (thick)
 /    Unit       \  - Postman/Newman in CI against both the product's own API
/__________________\  and Restful-booker; validation, auth, CRUD, chained flows
                    Unit tests (widest, fastest, most numerous)
                    - backend validation logic: date ordering, required fields,
                      type coercion, duplicate-key checks
```

I'd weight this bottom-heavy on purpose, not by default convention: nearly every
serious bug found in this assessment (BUG-01, BUG-10, API-02, API-03, DATA-01, DATA-02)
is a **backend validation or logic defect** that a handful of unit tests on the
request-handling layer would have caught instantly and cheaply — a missing-field check,
an overlap predicate, a uniqueness constraint. API/contract tests come next because they
catch the same class of bug without needing a browser and run in seconds. UI E2E is kept
intentionally thin — a handful of critical journeys only — because it's slow, flaky-prone,
and in this product, the UI layer itself wasn't where the most damaging bugs lived; it
mostly surfaced symptoms of backend problems. Manual exploratory testing isn't part of
the automated pyramid at all, but it's not optional either: it's what actually found
BUG-01, BUG-02, BUG-10 and BUG-06 here — all state-based, multi-step, or admin/public
interaction bugs that a single assertion wouldn't think to check. I'd run it on a
recurring cadence (e.g. a charter or two every sprint), not just once before a release.

## Smoke suite, regression suite, release checklist

**Smoke suite** (~2 minutes, every deploy, blocks the pipeline on failure): homepage
loads and shows rooms; a room can be opened; a booking can be completed end-to-end
(FUNC-01); admin can log in and see Rooms/Report; the Restful-booker chained API flow
(auth → create → read → update → delete → confirm gone) passes; `GET /ping` responds.
This is "is the product fundamentally alive," nothing more.

**Regression suite** (nightly + pre-release, not blocking every commit): the full 35
test cases from Part 3, with particular weight on the 8 marked for automation since
those are direct regression guards for our highest-severity findings (BUG-01, BUG-02,
BUG-10, BUG-03, BUG-08/DATA-02). Every confirmed bug in Part 6 gets a permanent
regression test the moment it's fixed, so it can never silently come back.

**Release checklist:** smoke suite green; no open P0/P1 with no accepted-risk sign-off;
regression suite green or every red item explicitly triaged; if the DB schema changed,
the new constraints from Part 5's audit (FK/UNIQUE/CHECK additions) have a reviewed
migration with a tested rollback; spot-check the specific known defects that were
"fixed" this cycle still look fixed in the release build, not just in a branch; confirm
no test/seed data is reachable in production; confirm monitoring/alerting is live for
the error-rate metric below before, not after, the release goes out.

## Test data and flaky tests in a shared, resetting environment

The public demo resets without warning and other testers are hitting it concurrently —
we hit this directly (another tester's bookings and messages appeared in our own
sessions). Rules I'd apply: **never depend on specific pre-existing rows** — every test
creates whatever data it needs at the start and doesn't assume any seed state will still
be there; **namespace everything created** (e.g. a run-id or timestamp in every
firstname/room-number/email a test writes) so concurrent runs — ours or another
tester's — can never collide or be misattributed, and cleanup can filter by that tag;
**treat timeouts and transient network errors differently from assertion failures** —
retry the former a bounded number of times, never the latter, so a flaky environment
doesn't mask a real regression; **quarantine, don't ignore** a test that's flaky for
reasons unrelated to the code under test, track it explicitly, and fix or remove it
quickly rather than letting the team learn to click "re-run" on red builds. For CI
specifically, I'd run the automated suites against a **self-hosted instance** of the
product (its source is public as restful-booker-platform) rather than the shared public
demo, precisely to remove this whole category of noise from day-to-day pipeline runs —
and reserve the shared public demo for periodic manual exploratory sessions, where
interacting with other testers' leftover data is a feature of the shared environment,
not a bug in the test run.

## The 3 quality measures I'd track first

1. **Recurrence of the specific failure classes found here** (booking-date integrity,
   false-negative error reporting, availability-logic correctness, payment-capture
   duplication) — not a generic bug count. These are the categories with proven direct
   business/financial impact; tracking them by name means a regression in exactly these
   areas gets noticed immediately, rather than drowning in a general defect tally.
2. **5xx error rate per API endpoint**, especially the booking-creation endpoints. We
   found the API throws raw, undocumented 500s on entirely predictable bad input
   (missing required field) — a 5xx-rate dashboard would have surfaced that defect from
   production traffic alone, before any tester had to go looking for it.
3. **Test-suite flake rate / pass-rate trend**, separate from the defect count. A team
   that can't tell "the environment reset mid-run" from "we shipped a regression" will
   eventually stop trusting CI red and start ignoring it — tracking flake rate directly
   protects the value of the other two measures.

## 5 improvements, prioritised

| # | Problem | Change | Effort vs. value |
|---|---|---|---|
| 1 | **BUG-10**: a room with any booking silently vanishes from availability for unrelated dates (confirmed at the API level) | Fix the availability query's overlap predicate to the correct half-open-interval check (exactly as written for Part 5's Q3) | Low effort (one query fix) / **very high value** — this is a direct, compounding revenue leak |
| 2 | **BUG-01**: admin "create booking" reports failure while the write actually succeeds | Decouple the booking write from whatever downstream step is throwing (most likely a notification/email send) so a side-effect failure can't flip the main response to an error | Low–medium effort / **very high value** — removes the single highest risk of a double-booking or wrongly-turned-away guest |
| 3 | **DATA-01**: a real guest was charged twice for one booking | Add an idempotency key to payment capture, enforced with a uniqueness constraint, so a retried/duplicated charge attempt is rejected instead of recorded twice | Medium effort (client + server coordination) / **very high value** — direct financial harm and compliance exposure |
| 4 | **BUG-03**: phone validation (11–21 characters) rejects standard, real phone numbers, killing conversions | Loosen the rule to realistic bounds (e.g. 7–15 digits) with clear, field-specific error messages everywhere it's checked (booking form, contact form, and the shared backend rule both use it) | Low effort / high value — removes a booking-abandonment cause for every international guest |
| 5 | **Shared, resetting test environment causes noisy, hard-to-reproduce CI runs** | Stand up a self-hosted instance of restful-booker-platform (source is public) for automated regression/CI runs; reserve the shared public demo for periodic manual exploratory sessions only | Low–medium effort (one Docker Compose service) / high value — removes cross-tester collisions and unpredictable resets from the pipeline entirely |
