# Part 5 — SQL Data Verification

Run on PostgreSQL 17 via dbfiddle.uk. Full schema, all queries and all results live at
**https://dbfiddle.uk/hgeUXAnw**. The complete, commented `.sql` file is at
`sql/queries.sql`; raw text output for every query is in
`evidence/sql/query-results.txt`. "Now" = 2026-03-01 00:00, as instructed.

## Required queries

All four ran correctly and were cross-checked by hand against the raw seed data before
being accepted (see `evidence/sql/query-results.txt` for every result):

- **Every room's confirmed bookings and total value, 0 for none:** a `LEFT JOIN` with
  `COALESCE` so a room with zero bookings still appears rather than being dropped. Status
  is matched case-insensitively (`LOWER(status) = 'confirmed'`) — see AUDIT-8 below for
  why that's necessary, not optional.
- **Guests with more than one booking:** a plain inner `JOIN` (not `LEFT JOIN` — a guest
  with zero bookings can never satisfy `HAVING COUNT > 1` anyway) with `GROUP BY`/`HAVING`.
- **Rooms free for every night 2026-03-12 through the morning of the 14th:** modelled as
  the half-open interval `[checkin, checkout)`, matching "checking out frees the room
  that day" exactly. The interesting result here is that **room 3 is correctly included**
  as free, even though booking 9 covers precisely this window — because that booking's
  status is `cancelled`, which the query (correctly) doesn't treat as blocking.
- **Nights booked per room in March 2026:** each confirmed booking's span is clipped to
  the March window with `LEAST`/`GREATEST`, then wrapped in `GREATEST(0, ...)` so a
  negative result (from a reversed-date row, see AUDIT-6) resolves harmlessly to zero
  instead of needing a separate exclusion filter.

## Data audit — every problem found

16 distinct problems, each confirmed with its own query (full text and output in
`sql/queries.sql` / `evidence/sql/query-results.txt`). Grouped by table:

| # | Problem | Evidence | Likely app bug | DB constraint that would prevent it |
|---|---|---|---|---|
| 1 | Same person stored as two guest rows (ids 1, 4) — identical name/phone, email differs only by case | `rahul.verma@example.com` vs `Rahul.Verma@example.com` | No duplicate-guest check before insert; email uniqueness checked case-sensitively | `UNIQUE` index on `LOWER(email)` |
| 2 | Guest email with no `@` (id 5) | `fatima.khanexample.com` | No email format validation on creation | `CHECK (email ~ '^[^@]+@[^@]+\.[^@]+$')` |
| 3 | Guest with `NULL` phone (id 3) | — | Phone collected as optional despite being required elsewhere (Part 4's phone-length rule) | `NOT NULL` on `phone` |
| 4 | Booking references a `room_id` that doesn't exist (booking 6 → room 9) | — | No referential check on creation/import, or room deleted without checking dependents | `FOREIGN KEY (room_id) REFERENCES rooms(id)` |
| 5 | Booking references a `guest_id` that doesn't exist (booking 7 → guest 42) | — | Same class as #4, guest side | `FOREIGN KEY (guest_id) REFERENCES guests(id)` |
| 6 | Booking with checkout before checkin (booking 3: 03-05 → 03-03) | Confirmed creatable via the live API too, see below | No server-side date-order validation | `CHECK (checkout > checkin)` |
| 7 | Zero-night booking, checkin = checkout (booking 4, both 03-20) | — | Same missing validation as #6, boundary case | Same `CHECK (checkout > checkin)` catches both |
| 8 | Status stored with inconsistent casing (`confirmed` / `Confirmed`) | `SELECT DISTINCT status` returns 3 rows for 2 real states | Status written from more than one code path without normalising | `CHECK (status = LOWER(status))`, or an `ENUM` |
| 9 | Room with `NULL` price (id 5, Suite) | — | Admin "create room" form doesn't require price (consistent with what was observed live — see Part 2 Session 1) | `NOT NULL` on `price_per_night` |
| 10 | Room priced at exactly 0 (id 7, Single) | — | Same missing validation as #9 | `CHECK (price_per_night > 0)` |
| **11** | **Two different room ids (1, 6) share the same physical `room_number` ('101'), with different types and prices** | — | No uniqueness check on `room_number` in "create room" | `UNIQUE (room_number)` |
| **12** | **The exact same payment charged twice for one booking** (booking 2, £7500, identical timestamp) | — | Payment capture isn't idempotent — likely a retried/duplicated webhook | `UNIQUE (booking_id, amount, paid_at)`, or an idempotency-key column |
| 13 | Payment references a `booking_id` that doesn't exist (payment 7 → booking 15) | — | Payment recorded independently of the booking, or booking deleted after the fact | `FOREIGN KEY (booking_id) REFERENCES bookings(id)` |
| 14 | Captured payment amount doesn't match its booking's `totalprice` (payment 5: £25000 vs booking 8's £21000) | Confirmed creatable via the live API too (totalprice silently nulled), see below | Payment amount taken from a different source of truth than the booking's own total, no reconciliation | Not a simple `CHECK` across tables — needs an app-level reconciliation job or trigger |
| 15 | Message references a `guest_id` that doesn't exist (message 3 → guest 99) | — | Contact-form message stored without a real guest attached | `FOREIGN KEY (guest_id) REFERENCES guests(id)`, or redesign for anonymous messages |
| 16 | Captured payment left on a booking that was later cancelled, no refund anywhere (booking 9, payment 6, £7600) | — | Cancellation flow updates `status` but never triggers/records a refund | Not a simple constraint — needs an app-level cancellation workflow |

#11 and #12 are bolded because they're the two most consequential: #11 means the system
cannot say with certainty which physical room a booking for "room 101" actually refers
to (and plausibly explains the live availability bug found in Part 2's Session 1, BUG-10,
where booking one "101" made a *different* room silently vanish from search results);
#12 means a real guest was charged twice for the same stay.

## From data to API

Picking the two problems most directly testable against the live Restful-booker API
(full curl evidence in `evidence/api/doc-mismatches.txt`, captured during Part 4):

- **#6/#7 (bad date ordering):** `POST /booking` with
  `"bookingdates": {"checkin": "2026-12-20", "checkout": "2026-01-01"}` was accepted with
  `200 OK` and no complaint — the live API would let the exact same checkout-before-checkin
  row be created again today.
- **#9/#10 (price integrity):** `POST /booking` with `"totalprice": "one hundred"` (a
  non-numeric string, the closest live-API analogue to a missing/invalid price) was
  accepted with `200 OK`, silently storing `totalprice: null` — the same category of
  corrupted-price row as room 5's `NULL` `price_per_night`.

Both confirm the data problems found in this static dataset aren't just synthetic —
they're the exact shape of record the real API would currently let anyone create.

## Bug report — most serious data problem

See `report/part6-bugs.md`, **DATA-01**, for the full write-up (title, environment,
steps, severity/priority with reasoning, evidence). Summary: the duplicate payment row
(#12 above) — a real guest, identifiable by `booking_id`, was charged the identical
£7500 amount twice, at the identical timestamp, for one booking. Evidence is the query
and its output, reproduced in that bug report directly.
