-- Part 5: SQL data verification
-- Schema and seed data exactly as provided in the assessment PDF.
-- Run on PostgreSQL 17 via dbfiddle.uk. "Now" = 2026-03-01 00:00.
-- Full run with all results: https://dbfiddle.uk/hgeUXAnw
--
-- Convention used throughout: a booking only "blocks" a room, counts toward revenue, etc.
-- when its status is 'confirmed' (case-insensitive, see AUDIT-8 for why that matters) -
-- a 'cancelled' booking never blocks or counts. This is stated here once rather than
-- repeated in every query's comment.

-- =========================================================================
-- 1. REQUIRED QUERIES
-- =========================================================================

-- Q1: every room, with its number of confirmed bookings and total booked value,
-- showing 0 for rooms with none (LEFT JOIN + COALESCE so a room with zero bookings
-- still appears instead of being dropped).
SELECT r.id AS room_id, r.room_number, r.room_type,
  COUNT(b.id) FILTER (WHERE LOWER(b.status) = 'confirmed') AS confirmed_bookings,
  COALESCE(SUM(b.totalprice) FILTER (WHERE LOWER(b.status) = 'confirmed'), 0) AS total_booked_value
FROM rooms r LEFT JOIN bookings b ON b.room_id = r.id
GROUP BY r.id, r.room_number, r.room_type ORDER BY r.id;

-- Q2: guests with more than one booking, via GROUP BY + HAVING (an inner JOIN is
-- correct here, not LEFT JOIN, since a guest with zero bookings can never qualify).
SELECT g.id AS guest_id, g.firstname, g.lastname, COUNT(b.id) AS booking_count
FROM guests g JOIN bookings b ON b.guest_id = g.id
GROUP BY g.id, g.firstname, g.lastname HAVING COUNT(b.id) > 1 ORDER BY g.id;

-- Q3: rooms free for every night from 2026-03-12 through the morning of 2026-03-14
-- (i.e. free on the nights of the 12th and 13th). A checkout date frees the room that
-- same day, so a booking occupies the half-open interval [checkin, checkout) - the
-- overlap test below reflects that directly, and only confirmed bookings can block.
SELECT r.id AS room_id, r.room_number, r.room_type
FROM rooms r
WHERE NOT EXISTS (
  SELECT 1 FROM bookings b WHERE b.room_id = r.id AND LOWER(b.status) = 'confirmed'
    AND b.checkin < DATE '2026-03-14' AND b.checkout > DATE '2026-03-12'
) ORDER BY r.id;

-- Q4: nights booked per room in March 2026. Each confirmed booking's span is clipped
-- to the March window with LEAST/GREATEST, then GREATEST(0, ...) guards against a
-- negative result - which also neutralises the reversed-dates bad row (AUDIT-6)
-- harmlessly instead of needing a separate filter for it.
SELECT r.id AS room_id, r.room_number, r.room_type,
  COALESCE(SUM(GREATEST(0, (LEAST(b.checkout, DATE '2026-04-01') - GREATEST(b.checkin, DATE '2026-03-01'))))
    FILTER (WHERE LOWER(b.status) = 'confirmed'), 0) AS nights_booked_march_2026
FROM rooms r LEFT JOIN bookings b ON b.room_id = r.id
GROUP BY r.id, r.room_number, r.room_type ORDER BY r.id;

-- =========================================================================
-- 2. DATA AUDIT - every problem found, with the app bug and DB constraint that
-- would have prevented it. See report/part5-sql.md for the full write-up of each.
-- =========================================================================

-- AUDIT-1: the same real person stored as two different guest rows (ids 1 and 4):
-- identical firstname/lastname/phone, email differs only by letter case.
-- App bug: sign-up/booking form doesn't check for an existing guest before inserting,
-- and/or email uniqueness is checked case-sensitively.
-- DB fix: UNIQUE index on LOWER(email), or dedupe on (firstname, lastname, phone).
SELECT g1.id AS id_a, g2.id AS id_b, g1.firstname, g1.lastname, g1.email AS email_a, g2.email AS email_b, g1.phone
FROM guests g1 JOIN guests g2 ON g1.id < g2.id
  AND g1.firstname = g2.firstname AND g1.lastname = g2.lastname AND g1.phone = g2.phone;

-- AUDIT-2: guest email missing an "@" entirely (id 5).
-- App bug: no email format validation on the form/API that created this guest.
-- DB fix: CHECK (email ~ '^[^@]+@[^@]+\.[^@]+$') or equivalent.
SELECT id, firstname, lastname, email FROM guests WHERE email NOT LIKE '%@%';

-- AUDIT-3: guest with a NULL phone number (id 3).
-- App bug: phone collected as optional even though the booking/contact flow treats
-- it as required elsewhere (see Part 4's phone-length validation).
-- DB fix: NOT NULL on phone, if the business genuinely always needs to reach a guest.
SELECT id, firstname, lastname, phone FROM guests WHERE phone IS NULL;

-- AUDIT-4: booking referencing a room_id that doesn't exist in rooms (booking 6 -> room 9).
-- App bug: booking created/imported without validating the room reference, or the
-- room was deleted afterwards without checking for dependent bookings first.
-- DB fix: FOREIGN KEY (room_id) REFERENCES rooms(id).
SELECT b.id AS booking_id, b.room_id FROM bookings b LEFT JOIN rooms r ON r.id = b.room_id WHERE r.id IS NULL;

-- AUDIT-5: booking referencing a guest_id that doesn't exist in guests (booking 7 -> guest 42).
-- App bug: same class of problem as AUDIT-4, for the guest side of the relationship.
-- DB fix: FOREIGN KEY (guest_id) REFERENCES guests(id).
SELECT b.id AS booking_id, b.guest_id FROM bookings b LEFT JOIN guests g ON g.id = b.guest_id WHERE g.id IS NULL;

-- AUDIT-6: booking with checkout before checkin (booking 3: checkin 03-05, checkout 03-03).
-- App bug: no server-side validation of date order on booking creation - confirmed
-- independently via the Restful-booker API, which accepts the same shape of bad row
-- (see report/part5-sql.md "From data to API" and evidence/api/doc-mismatches.txt).
-- DB fix: CHECK (checkout > checkin).
SELECT id AS booking_id, checkin, checkout FROM bookings WHERE checkout < checkin;

-- AUDIT-7: booking with zero nights, checkin = checkout (booking 4, both 2026-03-20).
-- App bug: same missing date-order validation as AUDIT-6, one boundary case further.
-- DB fix: the same CHECK (checkout > checkin) used for AUDIT-6 also catches this,
-- since it requires strictly greater, not just not-less.
SELECT id AS booking_id, checkin, checkout FROM bookings WHERE checkin = checkout;

-- AUDIT-8: the "same" status stored with inconsistent casing ('confirmed' vs 'Confirmed').
-- App bug: status written from more than one code path (e.g. one that titlecases user
-- input) without normalising first - every query in this file has to use LOWER(status)
-- to treat these as one value, which is fragile and easy to forget.
-- DB fix: CHECK (status = LOWER(status)) to force one case, or better, an ENUM type.
SELECT DISTINCT status FROM bookings;

-- AUDIT-9: room with a NULL nightly price (id 5, Suite).
-- App bug: room created via the admin "create room" form without the price field
-- being required (the admin Rooms UI's Price input has no required-field enforcement
-- observed either - see report/part2-exploratory.md Session 1).
-- DB fix: NOT NULL on price_per_night.
SELECT id AS room_id, room_number, room_type, price_per_night FROM rooms WHERE price_per_night IS NULL;

-- AUDIT-10: room priced at exactly 0 (id 7, Single).
-- App bug: same missing validation as AUDIT-9, zero slipped through where NULL would
-- also slip through - a free room is realistically always a data error, not intent.
-- DB fix: CHECK (price_per_night > 0).
SELECT id AS room_id, room_number, room_type, price_per_night FROM rooms WHERE price_per_night = 0;

-- AUDIT-11: two different room ids (1 and 6) sharing the same physical room_number
-- ('101'), with different types and prices - the single most serious structural
-- problem in this dataset. See the full bug report in report/part5-sql.md.
-- App bug: room_number has no uniqueness check in the admin "create room" flow.
-- DB fix: UNIQUE (room_number).
SELECT room_number, array_agg(id ORDER BY id) AS room_ids, array_agg(room_type ORDER BY id) AS types
FROM rooms GROUP BY room_number HAVING COUNT(*) > 1;

-- AUDIT-12: the exact same payment charged twice for the same booking (booking 2,
-- 7500, identical paid_at timestamp) - a real guest was double-charged.
-- App bug: payment capture not idempotent - likely a retried/duplicated webhook or
-- double form submission with no idempotency key.
-- DB fix: UNIQUE (booking_id, amount, paid_at) at minimum, or better, an idempotency
-- key column with its own UNIQUE constraint.
SELECT booking_id, amount, paid_at, COUNT(*) AS row_count
FROM payments GROUP BY booking_id, amount, paid_at HAVING COUNT(*) > 1;

-- AUDIT-13: payment referencing a booking_id that doesn't exist in bookings
-- (payment 7 -> booking 15).
-- App bug: payment recorded independently of the booking write (or the booking was
-- deleted after the fact) with no referential check.
-- DB fix: FOREIGN KEY (booking_id) REFERENCES bookings(id).
SELECT p.id AS payment_id, p.booking_id, p.amount FROM payments p LEFT JOIN bookings b ON b.id = p.booking_id WHERE b.id IS NULL;

-- AUDIT-14: a captured payment whose amount doesn't match its booking's totalprice
-- (payment 5: 25000 captured against booking 8's totalprice of 21000 - overcharged).
-- App bug: payment amount taken from a different source of truth (e.g. a client-sent
-- value) than the booking's own stored total, with no reconciliation check.
-- DB fix: can't be a simple CHECK across tables in plain SQL - needs an application-
-- level reconciliation job, or a trigger comparing against bookings.totalprice on insert.
SELECT p.id AS payment_id, p.booking_id, p.amount AS payment_amount, b.totalprice AS booking_totalprice
FROM payments p JOIN bookings b ON b.id = p.booking_id
WHERE p.status = 'captured' AND p.amount <> b.totalprice;

-- AUDIT-15: message referencing a guest_id that doesn't exist in guests (message 3 -> guest 99).
-- App bug: contact-form submission stored without validating/attaching a real guest
-- record (possibly a guest who was never otherwise created, e.g. messaged before booking).
-- DB fix: FOREIGN KEY (guest_id) REFERENCES guests(id), or make guest_id nullable by
-- design if anonymous messages are meant to be allowed, with a separate name/email
-- captured directly on the message instead.
SELECT m.id AS message_id, m.guest_id, m.subject FROM messages m LEFT JOIN guests g ON g.id = m.guest_id WHERE g.id IS NULL;

-- AUDIT-16: a captured payment left in place against a booking that was later
-- cancelled, with no refund record anywhere (booking 9, payment 6, 7600 captured).
-- App bug: the cancellation flow updates booking.status but never triggers or
-- records a refund for payments already captured on that booking.
-- DB fix: not enforceable as a simple constraint - needs an application-level
-- cancellation workflow that creates a compensating 'refund' payment row, plus
-- perhaps a CHECK/trigger flagging a cancelled booking with no matching refund.
SELECT b.id AS booking_id, b.status AS booking_status, p.id AS payment_id, p.amount, p.status AS payment_status
FROM bookings b JOIN payments p ON p.booking_id = b.id
WHERE LOWER(b.status) = 'cancelled' AND p.status = 'captured';
