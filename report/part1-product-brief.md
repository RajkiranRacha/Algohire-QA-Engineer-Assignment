# Part 1 — Product Understanding

**Product:** Shady Meadows B&B (the restful-booker-platform demo), a single-property
bed-and-breakfast site at automationintesting.online, with a public booking site and an
admin area ("Restful Booker Platform Demo").

## Who uses it

**1. Prospective guest (public site, unauthenticated).**
Goal: find a room that fits their dates and budget, and book it with as little friction as
possible. Journey: homepage → "Check Availability" (or browse the 3 room cards directly)
→ room detail page with a calendar and price breakdown → fill in their details → get a
confirmation. They never create an account — the whole flow is anonymous, single-session.

**2. Visitor with a question, not (yet) a booking (public site).**
A distinct goal from #1: before or instead of booking, they want to ask something — late
check-in, parking, a cancellation, a complaint — via "Send us a message." Their success
looks like "the owner saw this and got back to me," which the product can't actually
confirm back to them (no reply mechanism visible on the public side).

**3. Owner / property manager (admin area, authenticated).**
Goal: keep the room inventory, pricing and amenities accurate (Rooms tab); see and manage
who's staying when (Report tab's booking calendar, including creating a booking directly);
and handle guest enquiries (Messages tab) and the site's own public content — name, logo,
description, address, contact details (Branding tab). This is the one role with the power
to change what every guest sees.

*(We saw no evidence of a fourth role — e.g. separate front-desk staff with reduced
permissions from the owner. See Assumptions.)*

## Core flows

```
Guest                                   Owner/Admin
-----                                   -----------
Homepage                                /admin login
  |-> browse 3 room cards                 |-> Rooms: view / create / edit* / delete
  |-> pick dates (home widget             |-> Report: monthly calendar of bookings,
  |    or on room detail page)            |    click a day -> create booking directly
  |-> room detail: calendar + price       |-> Messages: inbox of contact-form submissions
  |-> fill guest details form             |-> Branding: edit site name/logo/description/
  |-> Reserve Now -> confirmation         |    map/contact/address shown on public site
  |
  |-> (separately) "Send us a message"
       on homepage -> lands in admin
       Messages inbox
```

*"Edit" in quotes because clicking a room number only pre-fills the *create* form with
that room's data — there's no distinct update action (see BUG-08).

## Where a bug would hurt most — top 5 risks

1. **A room becomes permanently "unavailable" for every other date once it has any
   booking at all (BUG-10, confirmed at the API level, not just in the UI).** A
   controlled test proved the backend's own availability endpoint — not just the
   screen — drops a room from results for a date range that doesn't overlap its one
   existing booking at all. Left unfixed, this compounds: every booking taken quietly
   shrinks the sellable inventory until most or all rooms look permanently full. This is
   a silent, systemic revenue leak rather than a one-off glitch, which is why it ranks
   above the more dramatic failures below.
2. **Admin bookings that silently succeed while reporting failure (BUG-01).** The admin
   is told "Failed to create booking" and will reasonably act on that — retry, tell a
   guest there's no availability, or manually re-key the stay elsewhere — while the room
   is in fact already taken. This can directly cause a double booking or a guest being
   wrongly turned away, which is about as close to "lost revenue and a furious guest" as
   a bug gets in this domain.
3. **A booking's confirmed dates disagreeing with what the guest actually selected
   (BUG-02).** If a guest leaves the site believing they booked Dec 6–7 and the system
   recorded Dec 2–4, they show up on the wrong day — a guest-facing, money-adjacent
   failure with no easy recovery once it's happened.
4. **Validation rules that reject real guest data (BUG-03/BUG-04/BUG-05).** A 10-digit mobile
   number failing phone validation, or an error list that doesn't clearly say what's
   wrong, pushes a real guest to abandon the booking entirely — this is a conversion-
   killer hiding inside what looks like "just" a UX nit.
5. **Admin-side friction and confusing state (BUG-06/07/08/09).** None of these touch a
   guest directly, but a confusing "Logout" on the login screen, a stale message-count
   badge, a raw error on a duplicate room number, and a branding form that can't be saved
   because of a field nobody touched all erode the owner's trust in the admin tool itself
   — the risk here is operational (the owner stops trusting what the dashboard tells
   them), not transactional.

## Assumptions

- This is a single-property, single-admin-account product — there's no visible
  role-based access control, so "owner" and "any admin user" are treated as the same
  persona here.
- No payment is actually processed; the price breakdown (room rate + cleaning fee +
  service fee) is informational only, consistent with this being a practice/demo product.
- There's no guest-facing account or "my bookings" area — once a guest leaves the
  confirmation screen, the Contact form is their only channel back to the business.
- The publicly known demo admin credentials are intentional for this practice
  environment, not a finding in themselves.

## Questions for the product owner

1. What should the availability rule actually be — hide a room only for dates that
   overlap an existing booking, or something else? (BUG-10 is confirmed at the API
   level; this asks what the *correct* behavior should have been.)
2. When admin tries to create a booking from the Report calendar and it fails validation,
   what's the *intended* behavior — block it cleanly with a specific message, or something
   else? Right now it reports failure and succeeds anyway (BUG-01).
3. Is a single shared admin login by design, or is role separation (e.g. front-desk vs.
   owner) planned?
4. What are the real constraints on guest phone numbers, given the business markets
   itself to international guests, not just one country's number format?
5. Is a guest self-service area (view/cancel own booking) on the roadmap, or is
   "contact the owner" the intended channel for every post-booking request?
