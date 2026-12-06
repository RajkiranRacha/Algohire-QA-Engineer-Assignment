# Part 4 — API Testing (written findings)

Tested 2026-12-06 against `https://restful-booker.herokuapp.com`
(docs: `/apidoc/index.html`, backed by `/apidoc/api_data.json`), using curl for
exploration and a Postman collection (`api/collection.json`, 27 requests across 5
folders) for the final, repeatable suite. Raw request/response evidence for everything
below is in `evidence/api/`.

## The collection

27 requests total — well over the 15 minimum — split into: Auth (3), Booking - Positive
(4), Booking - Negative & Edge (5), Booking - Auth & Permission (8, including 2
self-contained setup requests so it never depends on another folder's run order), and a
7-request Chained Flow. See `api/README.md` for the full breakdown and how to run it.

## Authentication

The API accepts credentials two ways on the three protected endpoints (`PUT`, `PATCH`,
`DELETE /booking/{id}`), and either is sufficient on its own:

- **Cookie header:** `Cookie: token=<token>`, where `<token>` comes from `POST /auth`
  with `{"username":"admin","password":"password123"}`.
- **Basic auth header:** `Authorization: Basic YWRtaW46cGFzc3dvcmQxMjM=` (the base64 of
  `admin:password123`), used directly with no separate token step.

Both were verified independently to succeed (200) on the same booking, and both are
correctly and consistently rejected (403 Forbidden) when absent or wrong — confirmed
across all three protected verbs. Full before/after evidence, including the booking
staying unchanged after two separate failed attempts, is in
`evidence/api/auth-behavior.txt`.

The one place authentication behaves surprisingly is at `/auth` itself: wrong, missing,
or entirely absent credentials all return **HTTP 200**, not an error status — the only
way to tell success from failure is the response body shape (`{"token":...}` vs.
`{"reason":"Bad credentials"}`). This is checked explicitly in the collection's Auth
folder and written up as the first documentation mismatch below.

Sending a token/credential on an endpoint that doesn't need one (`GET`, `POST /booking`)
was also checked — it's silently ignored, no unexpected side effects either way.

## Differences between documented and actual behaviour

Full evidence (exact curl commands and raw responses) for all of these is in
`evidence/api/doc-mismatches.txt`. Summary:

1. **Auth failure returns 200, not an error status.** The docs only describe a
   `Success 200` response for `POST /auth`; no failure case is documented at all. In
   practice, bad/missing credentials return 200 with a `{"reason":...}` body instead of
   `{"token":...}` — a client checking status code alone would misread a failed login as
   successful.
2. **Missing a required field crashes `POST /booking` with a raw 500**, not a clean
   validation error. All seven body fields are marked required in the docs, but omitting
   one (or sending `{}`) returns `500 Internal Server Error` with a plain-text body — a
   genuine robustness defect (an unhandled exception), not just an undocumented response.
3. **`totalprice` silently becomes `null` instead of being rejected** when sent as a
   non-numeric string, despite being documented as type `Number`. The request succeeds
   (200) and creates a real record with a corrupted price field — directly relevant to the
   data-integrity problems found in Part 5.

A fourth, related but not separately counted observation: there is no server-side check
that `checkout` is after `checkin` — a booking with checkout before checkin is accepted
without complaint. This isn't a documentation contradiction (nothing claims otherwise),
but it's the exact class of bad row the Part 5 dataset already contains, so it's
significant for that section rather than this one.

(One near-miss that is *not* counted as a mismatch: `DELETE`'s success response is
genuinely documented as `201 Created`, and the live API matches that exactly — the only
oddity is that the doc's own field label says "Success 200" right above an example
showing 201, which is a documentation copy-paste inconsistency, not a behavioural one.)

## Website vs. its own API

Full evidence in `evidence/api/website-vs-api-comparison.txt`. Two comparisons:

- **The admin "create booking" bug (BUG-01 in Part 6) reproduces from a bare API call.**
  Posting directly to `automationintesting.online`'s own `POST /ui-api/booking` with an
  admin token and the same fields the admin UI's modal collects (no email/phone — that
  modal doesn't have those fields) returns the exact UI error text,
  `{"errors":["Failed to create booking"]}`, with status 500 — independent of the browser
  entirely. This both confirms the defect is server-side and supports a concrete
  root-cause theory: the booking write itself likely succeeds, but a downstream step that
  needs an email/phone (most plausibly a confirmation notification, since the admin
  Messages inbox gains a "You have a new booking!" entry each time) throws afterwards,
  and the error handler reports the whole request as failed despite the write having
  already committed.
- **Contrast case:** the public booking form's phone-length rule
  (`size must be between 11 and 21`) is enforced the same way when posted directly to the
  API with no browser involved at all — so not every UI-visible rule is UI-only. This is
  included deliberately as the required contrast to the finding above: the API is not
  uniformly more permissive than the website, just permissive in the one place that
  matters most (silently accepting what it itself claims to reject).

## Chained flow (7 requests, token → create → read → update → partial update → delete →
confirm gone)

Ran clean end-to-end with no surprises: `POST /auth` → `POST /booking` → `GET
/booking/{id}` → `PUT` (full replace) → `PATCH` (confirmed partial — only the one patched
field changed) → `DELETE` → `GET` (404, confirmed gone). All seven steps completed in
under one second each; no anomalous latency. Full request/response/timing evidence in
`evidence/api/chained-flow.txt`; the same flow is encoded as runnable Postman tests in
`api/collection.json`'s "Chained Flow" folder, with assertions on status code, response
body, response time on every step, and response headers on the first two steps.
