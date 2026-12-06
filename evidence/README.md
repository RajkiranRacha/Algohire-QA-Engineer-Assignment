# Evidence index

Organized by where it was gathered, not by bug ID, since most sessions produced evidence
for several findings at once:

- `evidence/exploratory/session1-admin-booking/` — screenshots from the admin-area and
  booking-flow exploratory session (Part 2, Session 1). Files are prefixed with the bug
  ID they support (e.g. `BUG-01-*.png`), plus two `ENV-*.png` files recording the browser/
  OS versions used for the whole assessment.
- `evidence/exploratory/session2-a11y-publicsite/` — accessibility DOM inspection and
  screenshots (Part 2, Session 2), prefixed `A11Y-01-*`.
- `evidence/exploratory/session3-network-comparison/` — the devtools/network comparison
  transcript (Part 2, Session 3).
- `evidence/api/` — curl request/response evidence for Part 4 (auth behaviour, the full
  chained-flow run, the 3 documentation mismatches, and the website-vs-API comparison).
- `evidence/sql/` — the full output of every Part 5 query.

Each bug report in `report/part6-bugs.md` and each finding in `report/part2-exploratory.md`
and `report/part4-api.md` cites its specific evidence file(s) directly by path.
