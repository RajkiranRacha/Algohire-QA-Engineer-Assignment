# API collection — Part 4

`collection.json` — Postman v2.1 collection for Restful-booker
(https://restful-booker.herokuapp.com), 25 requests across 5 folders, no tokens committed
(the one bearer-style token used during testing is never hardcoded — the chained flow
fetches and stores its own at runtime via `pm.collectionVariables.set`).

`environment.json` — matching environment (`baseUrl`, empty `token`/`bookingId` to be
populated at runtime).

## Folders

- **Auth** (3): valid login, wrong password, missing password — see `report/part4-api.md`
  for the auth behaviour write-up.
- **Booking - Positive** (4): list all bookings, filtered list, create, read-by-id.
- **Booking - Negative & Edge** (5): non-existent id, non-numeric id, missing required
  field, non-numeric `totalprice`, checkout-before-checkin.
- **Booking - Auth & Permission** (6): PUT/PATCH/DELETE with no auth, wrong token, valid
  Cookie auth, valid Basic auth.
- **Chained Flow - Full Lifecycle** (7): token → create → read → full update → partial
  update → delete → confirm gone, each with assertions on status code, response body and
  response time; the auth and create steps also assert on headers.

## Running it

Import both files into Postman (or `newman run collection.json -e environment.json`).
Run folders independently, or the whole collection top-to-bottom — the Chained Flow
folder is self-contained and sets its own `token`/`bookingId` as it runs. The
`Booking - Auth & Permission` folder's two "valid auth" requests reuse whatever
`{{token}}`/`{{bookingId}}` are currently set, so run the Chained Flow folder at least
once first if you want those two to pass against a real existing booking.
