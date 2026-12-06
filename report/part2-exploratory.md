# Part 2 — Exploratory Testing

Environment for all sessions unless noted otherwise: Chrome 158.0.8127.91 (64-bit),
Windows 11 Home 26H2 (Build 26300.9974), Dell Inspiron 15 3520 (i7-1255U, 16GB RAM),
tested 2026-12-06.

## Session 1 — Admin area and booking-flow consistency

**Charter:** As a tester new to the product, explore the public booking flow end-to-end
(browse → book → confirm) and the admin area (Rooms, Report/Bookings, Messages, Branding),
specifically hunting for places where what one screen shows disagrees with what another
screen, or the backend, actually did. Session covers the **admin area** requirement for
this part.

**Heuristic used:** State-based testing (does the system's displayed state match its real
state after a transition?) combined with a light SFDIPOT sweep of the admin Structure
(Rooms/Report/Branding/Messages tabs).

**Duration:** ~21 minutes (12:58 PM – 1:19 PM), continuous session, screen-recorded with
Screenpresso.

### What was tried
1. Loaded the homepage, read the room list (Single £100 / Double £150 / Suite £225),
   used the homepage date widget (check-in 06/12/2026, check-out 07/12/2026) and clicked
   into the Single room.
2. Attempted to submit the room-booking guest form with empty fields, then filled fields
   incrementally (firstname → lastname+email → phone) to isolate which field each
   validation error belonged to, then completed and confirmed the booking.
3. Returned to the homepage, changed the search dates, and opened the Suite room as a
   second, contrasting data point.
4. Logged into `/admin` with the documented demo credentials (admin/password) and explored
   all four tabs: Rooms (viewed existing rooms, created a new room, tried to edit one by
   clicking its room number, submitted a duplicate room number), Report (viewed the booking
   calendar, used the "click a day → create booking" modal twice with different rooms/dates),
   Messages (viewed the inbox, deleted several messages), Branding (viewed the CMS form,
   attempted to save it unchanged).

### What was seen / what was surprising
- **The admin "create booking" dialog said every booking failed, but every one of them
  actually got created.** Three separate attempts (room 103, room 102, room 104 for
  Dec 1–3, then room 102 again for Dec 8–9) each showed a red "Failed to create booking"
  banner — and each time, going back to the calendar view showed the booking had in fact
  been added, under the guest name typed into the form. This is the single most
  surprising and most reproducible finding of the session. → **BUG-01**
- **One full booking flow showed three different date ranges on three different screens
  of the same transaction.** The homepage search carried `checkin=2026-12-06&checkout=
  2026-12-07` into the Single room's URL; that page's own calendar widget showed only a
  single day "Selected" (Dec 2) and marked Dec 7 "Unavailable"; the price summary computed
  "2 nights" (£200); and the final confirmation screen said the booking covered
  **2026-12-02 to 2026-12-04** — a fourth value, matching none of the other three exactly.
  Repeating the same flow on the Suite room afterwards showed fully consistent dates
  everywhere, so this looks state-dependent (e.g. stale calendar-widget state carried over
  from a previous page) rather than universal. → **BUG-02**
- A 10-digit Indian mobile number (`9876543210`) failed the booking form's phone
  validation ("size must be between 11 and 21"); it only passed once padded past 11
  characters. → **BUG-03**
- The validation error list on the booking form is generic and not mapped to fields
  ("must not be empty" ×2 with no field named), and didn't re-evaluate correctly: after
  fixing the Firstname field, the error list still showed "Firstname should not be blank"
  on the next render. → **BUG-04**
- Before any login, the `/admin` login screen's top-right corner shows a **"Logout"**
  button rather than nothing/Login state. → **BUG-06**
- The Messages inbox's unread-count badge doesn't track the actual row count: it read "2"
  while 3 messages were listed, and after deleting 5 of 6 messages it still read "5" with
  only 1 message left in the list. → **BUG-07**
- Clicking an existing room's number pre-filled the "create new room" form with that
  room's exact data — looking like an edit action — but the button still said "Create";
  submitting it (same room number) returned a raw **"An unexpected error occurred"**
  instead of a validation message about the duplicate room number. → **BUG-08**
- The Branding page's seeded Logo field (`/images/rbp-logo.jpg`, a relative path) fails
  the form's own "must be a correct URL format" check, so saving any branding change is
  blocked by a field nobody touched, with its own default value. → **BUG-09**
- The Single room silently disappeared from the homepage's "Our Rooms" list immediately
  after it was booked for Dec 2–4, while the search box still showed unrelated dates
  (06/12–07/12, which don't overlap Dec 2–4 at all) — suggesting the homepage's
  availability filter may hide a room if it has *any* booking, not just one overlapping
  the searched dates. → **BUG-10**, since confirmed with a controlled re-test (below).

### Follow-up confirmations (same day, via Claude in Chrome + direct API calls)

Three items were left open above; all three were re-checked live and confirmed:

- **BUG-11 (new): "Amenities" nav link is dead.** It points to `href="/#amenities"`, but
  no element with that id exists anywhere on the page. A full scroll confirms the real
  section order is Hero → Check Availability → Our Rooms → Our Location → Send Us a
  Message → Footer — there is no distinct Amenities section at all. Matches the original
  observation ("if I click on amenities, it is not getting any results") exactly.
- **BUG-05 confirmed with exact text:** the Contact form's "Send us a message" rejects a
  10-digit phone, a 4-char subject and a 13-char message with precisely-labeled errors:
  *"Message must be between 20 and 2000 characters."* / *"Subject must be between 5 and
  100 characters."* / *"Phone must be between 11 and 21 characters."* (note: message max is
  2000, not 200 as first estimated). The underlying call is `POST /ui-api/message` → `400`,
  confirming this is server-side validation, not just a client-side check. Unlike the
  booking form (BUG-04), these errors *are* correctly labeled per field — a useful
  contrast when writing up BUG-04.
- **BUG-10 upgraded from tentative to confirmed, with the strongest possible evidence.**
  Controlled re-test: queried `Our Rooms` for a fixed baseline (06/12/2026–07/12/2026) →
  Single + Double shown. Booked Single for a *completely different, non-overlapping* range
  (2026-12-20 to 2026-12-21). Re-queried the exact same baseline dates → Single had
  vanished, leaving only Double. Called the underlying endpoint directly to rule out a
  frontend-only bug:
  `curl https://automationintesting.online/ui-api/room?checkin=2026-12-06&checkout=2026-12-07`
  → backend itself returns only Double. The unfiltered `/ui-api/room` (no dates) still
  lists Single. **This is a backend availability bug**, not a UI rendering issue: once a
  room has any booking at all, it appears to become excluded from every other date-ranged
  availability query too, not just overlapping ones. Full evidence (UI text + both curl
  responses) in `evidence/exploratory/session1-admin-booking/BUG-10-api-evidence.txt`.

### Questions raised
- Is "Logged in" state meant to be derived from a token the login page itself shouldn't
  have yet — i.e. is BUG-06 a leftover-session bug rather than a true pre-auth bug?
- Does the admin "create booking" dialog's failure message come from a genuine backend
  error on a response that still 200s, or a front-end bug that misreads a successful
  response as a failure (worth confirming via the Network tab in Session 3)?
- Given BUG-10 is confirmed as a backend logic error, is availability meant to be computed
  per-room-per-night (correct) or is "has this room got any future booking" being used as
  a shortcut proxy for "is this room busy"? This should be asked of the product owner (see
  Part 1) since it is now a confirmed, not hypothetical, defect.

### Covered / consciously skipped
- **Covered:** admin login state, Rooms CRUD (create, attempted edit, delete), Report
  calendar + its booking-creation modal, Messages inbox, Branding form, two independent
  room-booking flows with validation probing, Amenities link, Contact form validation,
  and a controlled before/after re-test of the availability bug including a direct API
  check.
- **Skipped (left for Session 3):** devtools / network inspection comparing the full UI
  flow to its API calls in a structured way (this session only pulled one endpoint
  directly as targeted confirmation) — that is Session 3's explicit charter.
- **Known limitation this session:** screenshot capture via the browser tool started
  timing out partway through the follow-up checks (CDP `Page.captureScreenshot` timeouts,
  3 consecutive failures); the accessibility tree, page-text extraction and network-request
  tools all remained reliable throughout, so the follow-up findings above are backed by
  page-text and raw API evidence rather than new screenshots. Existing findings from
  earlier in the session already have screenshot evidence captured before the issue began.

### Evidence
Screenshots and text evidence referenced above are in
`evidence/exploratory/session1-admin-booking/`, named by bug ID.

---

## Session 2 — _pending_

## Session 3 — devtools / network comparison — _pending_
