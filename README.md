# QA Engineer Take-Home Assessment — Algohire Technologies

Submission by Raj Kiran Racha.

## Scope

This repository covers all 7 parts of the assessment plus the bonus automation section,
tested against the hosted bed-and-breakfast practice product
([automationintesting.online](https://automationintesting.online)), the Restful-booker API
([restful-booker.herokuapp.com](https://restful-booker.herokuapp.com)), and the provided
booking dataset (run on dbfiddle, PostgreSQL).

| # | Deliverable | Location |
|---|---|---|
| 1 | README (this file) | `README.md` |
| 2 | Report — Parts 1, 2, 4 (written findings), 6, 7 | [`report/report.pdf`](report/report.pdf) |
| 3 | Test case spreadsheet — Part 3 | [`test-cases/test-cases.csv`](test-cases/test-cases.csv) |
| 4 | API collection — Part 4 | [`api/collection.json`](api/collection.json), [`api/environment.json`](api/environment.json) |
| 5 | SQL file — Part 5 | [`sql/queries.sql`](sql/queries.sql) (write-up: [`report/part5-sql.md`](report/part5-sql.md)) |
| 6 | Evidence | [`evidence/`](evidence/) |
| 7 | Automation (bonus) | [`automation/`](automation/) |
| 8 | Walkthrough video (≤3 min) | _link TBD_ |

## Environment tested on

- **Browser:** Google Chrome 158.0.8127.91 (64-bit)
- **OS:** Windows 11 Home, Version 26H2 (Build 26300.9974)
- **Device:** Dell Inspiron 15 3520 (12th Gen Intel Core i7-1255U, 16 GB RAM)
- **Dates tested:** from 2026-12-06

## AI tool use

I used Claude Code throughout: it drove live browser/API/SQL sessions on my behalf and
drafted write-ups directly from that session's real screenshots, request/response
captures and query output — never invented findings. My own exploratory session
(Screenpresso-recorded) independently surfaced several of the same bugs first (e.g.
BUG-01, BUG-02, BUG-04), later cross-checked against what the tool found in the same
areas. I reviewed every bug, query and test case against its cited evidence before
committing, and can reproduce and explain each one live.

## Video

_Link TBD — Google Drive / Loom, view access._
