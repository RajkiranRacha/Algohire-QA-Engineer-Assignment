# Part 6 — Bug Reports

10 issues selected from Parts 2, 4 and 5 — chosen for severity and strength of evidence
over raw count. Mix: 3 from non-obvious/state-based areas (required ≥2), 3 from the API
(required ≥2), 2 from the data (required ≥1). Severity = impact if it happens; Priority
= urgency to fix, independent of severity (e.g. a Low-severity issue can still be P1 if
it's trivial to fix and blocks a release checklist item).

Environment for all website/admin findings: Chrome 158.0.8127.91 (64-bit), Windows 11
Home 26H2 (Build 26300.9974), Dell Inspiron 15 3520, tested 2026-12-06. API findings:
same date, via curl and Postman against the hosted APIs directly (browser-independent).

---

## BUG-01 — Admin "create booking" reports failure while the booking is actually created
**Kind:** Bug (non-obvious — admin/public-site interaction, state-based)
**Severity:** Critical | **Priority:** P0
**Environment:** as above; also reproduced browser-independently via a direct API call.

**Steps to reproduce:**
1. Log into `/admin` (admin/password), go to **Report**.
2. Click any free day on the calendar to open the "create booking" modal; fill
   firstname/lastname/room/deposit-paid/checkin/checkout with any valid values; click **Book**.
3. Observe the result, then check the calendar again.

**Actual result:** A red "Failed to create booking" banner appears every time — reproduced
3 times across rooms 102/103/104 in one session, and a 4th time with different dates.
Despite the error, the booking **is** created: it appears on the calendar under the
submitted guest name immediately afterward. Independently reproduced with a bare API
call: `POST /ui-api/booking` with an admin token and the same fields the modal collects
returns `500 {"errors":["Failed to create booking"]}` — the exact UI text, from a script
with no browser involved at all.

**Expected result:** Either the booking is created and the admin is told it succeeded, or
it genuinely fails and nothing is created. Expectation source: basic UI/data consistency
— an error message is a contract that the action did not happen, and here it's false.

**Why this priority:** An admin seeing "failed" will reasonably retry, book the guest into
a different room, or tell them there's no availability — while the room is already taken
behind the scenes. Direct path to a double booking or a wrongly-turned-away guest.

**Root-cause theory (supported, not proven):** the admin modal doesn't collect email or
phone, but hits the same endpoint the public form uses, which does. The booking write
likely succeeds; a downstream step needing email/phone (plausibly the "You have a new
booking!" notification that appears in Messages every time this happens) throws, and the
error handler reports the whole request as failed.

**Evidence:** `evidence/exploratory/session1-admin-booking/BUG-01-*.png` (3 screenshots:
form, error, calendar showing the booking anyway) and
`evidence/api/website-vs-api-comparison.txt` (the direct API repro).

---

## BUG-10 — A room becomes "unavailable" for unrelated dates once it has any booking
**Kind:** Bug (non-obvious — state-based, confirmed at the backend/API level)
**Severity:** High | **Priority:** P0

**Steps to reproduce:**
1. On the homepage, search availability for **06/12/2026 → 07/12/2026**. Note the room
   list (Single + Double, in this dataset).
2. Book the **Single** room for **20/12/2026 → 21/12/2026** — a date range that does not
   overlap the first search at all.
3. Re-search the *original* dates, 06/12/2026 → 07/12/2026.

**Actual result:** Single has vanished from the results — only Double remains. Confirmed
this is not a UI rendering issue: calling the backend endpoint directly,
`GET /ui-api/room?checkin=2026-12-06&checkout=2026-12-07`, returns only Double in its
JSON. The unfiltered `GET /ui-api/room` (no dates) still lists Single, proving the room
itself wasn't deleted — the date-filtered query is excluding it incorrectly.

**Expected result:** A room should only be excluded from a date-ranged availability query
if it has a booking that overlaps *those specific dates*. Expectation source: the
assessment's own Part 5 instruction ("rooms free for every night... given that a guest
checking out frees the room that day") states the intended overlap semantics explicitly.

**Why this priority:** this compounds. Every booking taken against a room quietly makes
it look fully unavailable for every other date too — left unfixed, inventory would
appear to shrink to near-zero over time, a silent, systemic revenue leak rather than a
one-off glitch.

**Evidence:** `evidence/exploratory/session1-admin-booking/BUG-10-api-evidence.txt`
(before/after UI text plus both raw curl responses).

---

## BUG-02 — One booking shows 4 different date ranges across one flow
**Kind:** Bug (website)
**Severity:** High | **Priority:** P1

**Steps to reproduce:**
1. From the homepage, search 06/12/2026 → 07/12/2026 and open the Single room (this
   carries `?checkin=2026-12-06&checkout=2026-12-07` into the room URL).
2. Observe the room page's own calendar and price summary before booking anything.
3. Complete the booking and read the final confirmation screen.

**Actual result:** Four different date values appear across one transaction: the URL
(Dec 6–7), the room page's calendar ("Selected" only on Dec 2, "Unavailable" on Dec 7),
the price summary ("2 nights", £200), and the final confirmation ("2026-12-02 -
2026-12-04"). Repeating the identical flow on the Suite room immediately after showed
every value agreeing (URL, calendar, price, confirmation all Dec 6–10) — so this looks
state-dependent (stale calendar-widget state carried from a prior page), not universal.

**Expected result:** every screen in one booking flow should show the same dates the
guest actually selected. Expectation source: basic transactional consistency — a guest
cannot sensibly be billed for, and shown confirmation of, dates different from what the
UI told them at each step.

**Why this priority:** a guest could leave believing they booked one set of dates while
a different set was actually recorded — directly causes a guest showing up on the wrong
day, with no easy recovery once it's happened.

**Evidence:** `evidence/exploratory/session1-admin-booking/BUG-02-*.png` (4 screenshots:
the mismatch, the wrong confirmation, and the clean Suite-room run as contrast).

---

## DATA-01 — A real guest was charged twice for the same booking
**Kind:** Data problem
**Severity:** Critical | **Priority:** P0
**Environment:** PostgreSQL 17 via dbfiddle.uk, provided dataset, 2026-12-06.
Permalink: https://dbfiddle.uk/hgeUXAnw

**Query:**
```sql
SELECT booking_id, amount, paid_at, COUNT(*) AS row_count
FROM payments GROUP BY booking_id, amount, paid_at HAVING COUNT(*) > 1;
```

**Output:**
```
booking_id amount paid_at row_count
2 7500 2026-02-03 11:31:00 2
```

**Actual result:** `payments` contains two rows (ids 2 and 3) for booking 2, both
£7500, both captured at the identical second (`2026-02-03 11:31:00`) — not two separate
legitimate charges, but one payment recorded twice.

**Expected result:** one booking should have one capture per actual charge. Expectation
source: ordinary payment-processing correctness — a guest's card should be debited once
per booking unless a second, distinct charge (e.g. an added service) genuinely occurred,
which an identical timestamp and amount rules out here.

**Why this priority:** this is not a cosmetic data issue — it represents a real guest
being overcharged £7500. For a business already handling government skilling/welfare
programme money (per Part 1), a payment double-capture is a compliance and trust problem
on top of the direct financial harm to the guest.

**Likely app bug:** payment capture isn't idempotent — most plausibly a retried or
duplicated webhook/callback, or a double form submission, with no idempotency key to
detect the repeat.

**DB constraint that would have prevented it:** `UNIQUE (booking_id, amount, paid_at)`
as a floor, or properly, a dedicated idempotency-key column with its own `UNIQUE`
constraint so retries are detected regardless of timestamp granularity.

---

## DATA-02 — Two different rooms share the same physical room number
**Kind:** Data problem
**Severity:** High | **Priority:** P1
**Environment:** PostgreSQL 17 via dbfiddle.uk, same dataset/permalink as DATA-01.

**Query:**
```sql
SELECT room_number, array_agg(id ORDER BY id) AS room_ids, array_agg(room_type ORDER BY id) AS types
FROM rooms GROUP BY room_number HAVING COUNT(*) > 1;
```

**Output:**
```
room_number room_ids types
101 {1,6} {Single,Double}
```

**Actual result:** room number "101" is used by two different room records (ids 1 and
6), one a Single at £2500/night, the other a Double at £4000/night.

**Expected result:** a physical room number should map to exactly one room record.
Expectation source: a B&B has one physical room behind each door number; "101" being
simultaneously a Single and a Double is a contradiction, not a valid business state.

**Why this priority:** this isn't just untidy data — it's a plausible root cause for
BUG-10 above. If the live product's availability logic keys off `room_number` anywhere
while bookings key off `room_id`, a booking against one "101" could easily be
misattributed to, or block, the other — exactly the kind of silent cross-wiring that
would produce a room vanishing from search results for unrelated dates.

**Likely app bug:** the admin "create room" form has no uniqueness check on room number
(confirmed in Part 2's Session 1: submitting a duplicate *room id* there returns a raw
"unexpected error" rather than a clean message — a duplicate *room number* on two
different ids may not be checked at all).

**DB constraint that would have prevented it:** `UNIQUE (room_number)`.

---

## API-01 — Auth failure returns HTTP 200, not an error status
**Kind:** Documentation mismatch (API)
**Severity:** Medium | **Priority:** P2
**Environment:** curl against `restful-booker.herokuapp.com`, 2026-12-06.

**Steps to reproduce:** `POST /auth` with a wrong password (or missing password, or an
empty body).

**Actual result:** `HTTP/1.1 200 OK` with body `{"reason":"Bad credentials"}`.

**Expected result:** the documentation (`/apidoc/api_data.json`) only describes a
`Success 200` response with a `token` field for this endpoint — no failure case is
documented at all, and both `username` and `password` are marked required, implying a
distinguishable rejection should exist. Expectation source: the API's own documentation,
plus ordinary REST convention that a failed authentication attempt is not a 200.

**Why this priority:** a client/integration checking only the HTTP status code — a very
common and reasonable pattern — will treat a failed login as a success, since the status
never changes; only the response body shape differs.

**Evidence:** `evidence/api/doc-mismatches.txt` (DOC-MISMATCH-1), with the exact curl
command and response.

---

## API-02 — Missing a required field crashes booking creation with a raw 500
**Kind:** Documentation mismatch (API) / robustness bug
**Severity:** High | **Priority:** P1

**Steps to reproduce:** `POST /booking` with the `firstname` field omitted (or a fully
empty `{}` body).

**Actual result:** `HTTP/1.1 500 Internal Server Error`, plain-text body
`Internal Server Error`.

**Expected result:** the documentation marks all seven body fields required
(`"optional": false`) but documents no error response at all. Expectation source: a
documented-required field that's missing should produce a clean, documented `400`
validation error, not an unhandled server exception — a 500 specifically indicates a
bug in the handler itself (most likely dereferencing the field without a null check),
not merely an undocumented response.

**Why this priority:** this is both a documentation gap and a correctness defect in its
own right — any required-field validation gap that manifests as a 500 is a reliability
risk, not just an API-contract nit.

**Evidence:** `evidence/api/doc-mismatches.txt` (DOC-MISMATCH-2).

---

## API-03 — `totalprice` silently becomes `null` instead of being rejected
**Kind:** Documentation mismatch (API) / data-integrity bug
**Severity:** Medium | **Priority:** P2

**Steps to reproduce:** `POST /booking` with `"totalprice": "one hundred"` (a
non-numeric string) in an otherwise valid body.

**Actual result:** `HTTP/1.1 200 OK`; the created record's `totalprice` field is `null`,
not the string sent and not an error.

**Expected result:** `totalprice` is documented as type `Number`. Expectation source:
the documentation's own type declaration. A type mismatch should be rejected (`400`), or
at minimum not silently corrupted into a different value than what was sent.

**Why this priority:** this is the exact class of problem independently found in the
static dataset (Part 5, room 5's `NULL` price) — direct proof that the live API would
let the same data-integrity problem be created today, not just the supplied sample data.

**Evidence:** `evidence/api/doc-mismatches.txt` (DOC-MISMATCH-3); cross-referenced in
`report/part5-sql.md`'s "From data to API" section.

---

## BUG-03 — Phone validation requires 11–21 characters, rejecting real phone numbers
**Kind:** UX problem (also confirmed as a backend rule, not just client-side)
**Severity:** Medium | **Priority:** P2

**Steps to reproduce:** On the room-booking guest-details form (or the "Send us a
message" contact form), enter a standard 10-digit mobile number, e.g. `9876543210`.

**Actual result:** rejected with "size must be between 11 and 21" (booking form) /
"Phone must be between 11 and 21 characters." (contact form, confirmed server-side via
`POST /ui-api/message` → `400`). A 10-digit number only passes once padded past 11
characters with extra digits that don't correspond to a real number.

**Expected result:** a validation rule should accommodate real phone numbers the
business's own guests would plausibly enter. Expectation source: ordinary field-validity
reasoning — 10 digits is a standard mobile number length in multiple countries (including
India, per the seed data's own guest phone numbers, which are all 10 digits).

**Why this priority:** this is a conversion-killer hiding inside what looks like "just"
a UX nit — a real guest with a real, valid phone number cannot complete a booking or
send a message without entering fabricated digits.

**Evidence:** `evidence/exploratory/session1-admin-booking/BUG-03-*.png`;
`evidence/exploratory/session1-admin-booking/BUG-05-contact-form-validation-confirmed.jpg`.

---

## BUG-06 — Admin login screen shows "Logout" before any login has happened
**Kind:** Bug (UI state)
**Severity:** Low | **Priority:** P3

**Steps to reproduce:** Navigate to `/admin` without being logged in.

**Actual result:** the top-right of the login screen shows a **"Logout"** button.

**Expected result:** before authentication, there is no session to log out of — the
control should either be absent or read something neutral. Expectation source: ordinary
authentication UI convention (a logout action implies an active session).

**Why this priority:** purely cosmetic/confusing, no functional or data impact observed —
low severity, but trivial to fix (almost certainly a default-state bug in the header
component, not touching any business logic), so still worth a place on a punch list.

**Evidence:** `evidence/exploratory/session1-admin-booking/BUG-06-logout-shown-before-login.png`.
