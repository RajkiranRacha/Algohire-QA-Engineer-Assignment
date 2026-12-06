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

## Session 2 — Public site depth: accessibility, forms, remaining areas

**Charter:** cover the public-site ground Session 1 didn't — Contact/Location, a wider
accessibility pass (labels, focus, programmatic naming), and anything Session 1 flagged
as "skipped" (Amenities, a controlled BUG-10 re-test). SFDIPOT heuristic, light touch on
Structure (DOM-level label wiring) and Function.

**Duration:** ~35 minutes, same-day continuation, Chrome + JavaScript DOM inspection via
Claude in Chrome (screenshots via the extension had been unreliable earlier in the day;
confirmed working again at the start of this session).

### What was tried
1. Re-confirmed the Amenities dead-link finding and the BUG-10 availability bug with a
   controlled before/after test and a direct API call (write-up moved into Session 1's
   follow-up section above, since it directly closed out that session's open items).
2. Inspected every visible form on the public site (homepage date search, room-booking
   guest form, "Send us a message") via `document.querySelectorAll` for `<label for>`
   wiring, `id` attributes, and `aria-label` attributes — not just what's visually shown.
3. Confirmed the Contact form's server-side validation text precisely (feeding directly
   into BUG-05 in Part 6).

### What was seen / what was surprising
- **Three form fields have a visible label that is never actually wired to its input.**
  The homepage's Check In / Check Out date fields have `<label for="checkin">` /
  `<label for="checkout">` in the DOM, but the actual `<input>` elements have **no `id`
  attribute at all** — so the association silently fails. The Contact form's Message
  textarea has `<label for="message">Message</label>`, but the real element's `id` is
  `"description"` — an id/for mismatch, not a missing label. A screen reader user tabbing
  into any of these three fields hears nothing identifying them.
- **Contrast:** the room-booking guest form's Firstname/Lastname/Email/Phone fields *are*
  correctly accessible — via an explicit `aria-label` attribute rather than a `<label
  for>`, a different (less common, but valid) technique. So the product uses two labelling
  approaches inconsistently, and the more common one (`<label for>`) is the one that's
  broken in 2 of the 3 places it appears.
- The Contact form's other four fields (Name/Email/Phone/Subject) are correctly labelled
  and wired — this isn't a wholesale accessibility failure, just a specific, traceable gap.

### Questions raised
- Was the Message textarea's `id` renamed from something else to `"description"` without
  updating its label, or was it always mismatched? Worth asking whoever owns this code,
  since the fix is a one-line `id` or `for` change either way.
- Are the Check In/Check Out fields' labels a template left over from an earlier version
  that used real `<label>`s everywhere, before a switch to `aria-label` on some forms?

### Covered / consciously skipped
- **Covered:** label/id wiring across every public-facing form; closed out Session 1's
  3 open items (Amenities, Contact validation, BUG-10 controlled re-test).
- **Skipped:** full keyboard-only tab-order walkthrough beyond label-wiring (left for a
  future session); mobile-viewport responsive testing was attempted but the available
  `resize_window` tool did not actually change the rendered viewport size in this
  environment (screenshots stayed desktop-width regardless) — flagged as a tooling
  limitation rather than a product finding, not a judgement about the product's actual
  responsiveness.

### Evidence
`evidence/exploratory/session2-a11y-publicsite/` — 2 screenshots (homepage date fields,
Contact form) and `A11Y-01-label-for-id-mismatch.txt` (the full DOM inspection output).

---

## Session 3 — devtools / network comparison

**Charter:** watch the real API calls the website makes (via Claude in Chrome's network
inspector, standing in for the browser's own devtools Network tab) during a booking, then
replay and deliberately vary that same call directly against the API — comparing what the
screen shows against what was actually sent and received. This is the mandatory
devtools/network session for Part 2.

**Duration:** ~25 minutes.

### What was tried
1. Completed a full, clean booking (Suite room, 2026-12-06 → 2026-12-07) through the real
   UI with network capture running, and confirmed the UI's "Booking Confirmed" dates
   matched the request dates exactly (no BUG-02 repro this run — consistent with it being
   state-dependent, not universal, per Session 1).
2. Filtered the captured network log to find the actual creation call:
   `POST /ui-api/booking → 201 Created`.
3. Replayed the same logical request directly via curl, varying the request body shape to
   understand exactly what the endpoint requires (since there is no public API
   documentation for this endpoint, unlike the standalone Restful-booker API).

### What was seen / what was surprising
- A flat-fields request (`{"roomid":1,...,"checkin":"...","checkout":"..."}` — matching
  the visible form fields one-for-one) was rejected every time with
  `500 Internal Server Error`, `{"errors":["Failed to create booking"]}` — tried against
  3 different rooms and 3 different, clearly-free date ranges, ruling out a genuine
  conflict as the cause.
- Nesting the dates as `"bookingdates": {"checkin": "...", "checkout": "..."}` — the same
  shape the standalone Restful-booker API uses — succeeded immediately: `201 Created`,
  with a clean JSON body.
- **The exact same generic error, `{"errors":["Failed to create booking"]}`, is returned
  both for a structurally wrong request (this session) and for whatever causes BUG-01's
  false failures in Part 6** — there is no way to distinguish a malformed request from a
  genuine server-side failure by reading the response. This directly reinforces BUG-01's
  write-up in Part 6: this endpoint's error handling is overloaded across multiple, very
  different failure causes, all collapsed into one unhelpful message.
- Smaller observation: the successful response silently omits `email` and `phone` from
  the echoed booking object, even though both were accepted without error in the request.

### Questions raised
- Is the `/ui-api/booking` request schema intentionally undocumented (internal-only,
  not meant to be called directly), or is a public API reference simply missing? If the
  former, should the endpoint reject an unrecognised shape with a specific `400` instead
  of a generic `500`, to avoid looking like a server crash to any integrator who guesses it?

### Covered / consciously skipped
- **Covered:** the required UI-vs-API comparison, with a deliberately varied replay that
  surfaced a new, concrete finding about the endpoint's real (undocumented) contract.
- **Skipped:** systematically comparing every other UI action's network call (admin
  login, room create/delete, message delete) in the same deliberate way — Session 1 and
  Part 4 already cover representative examples of several of these (the admin
  create-booking endpoint, the contact-message endpoint, the room-availability endpoint).

### Evidence
`evidence/exploratory/session3-network-comparison/network-vs-ui-comparison.txt` — full
request/response transcript for both the clean UI-driven call and all curl replay
variations.
