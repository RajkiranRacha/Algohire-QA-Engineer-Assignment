# QA Engineer Take-Home Assessment - Algohire Technologies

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
| 2 | Report - Parts 1, 2, 4 (written findings), 6, 7 | [`report/report.pdf`](report/report.pdf) |
| 3 | Test case spreadsheet - Part 3 | [`test-cases/test-cases.csv`](test-cases/test-cases.csv) |
| 4 | API collection - Part 4 | [`api/collection.json`](api/collection.json), [`api/environment.json`](api/environment.json) |
| 5 | SQL file - Part 5 | [`sql/queries.sql`](sql/queries.sql) (write-up: [`report/part5-sql.md`](report/part5-sql.md)) |
| 6 | Evidence | [`evidence/`](evidence/) |
| 7 | Automation (bonus) | [`automation/`](automation/) |
| 8 | Walkthrough video (3 min or less) |https://www.loom.com/share/42a42e18cb494422b02ad95330ff6a7b|

## Environment tested on

- **Browser:** Google Chrome 158.0.8127.91 (64-bit)
- **OS:** Windows 11 Home, Version 26H2 (Build 26300.9974)
- **Device:** Dell Inspiron 15 3520 (12th Gen Intel Core i7-1255U, 16 GB RAM)
- **Dates tested:** from 2026-12-06

## Tools used

- **Browser testing:** Chrome DevTools (manual exploration, network inspection)
- **API testing:** Postman (`api/collection.json`, `api/environment.json`)
- **SQL:** dbfiddle.uk, PostgreSQL 17
- **Automation (bonus):** Playwright (`automation/`)
- **Accessibility:** _TODO: fill in whichever tool(s) you used for the Part 2 accessibility
  checks (e.g. axe DevTools, WAVE, Lighthouse, manual screen reader/keyboard pass)._

## AI tool use

I primarily used **Claude Code** to assist with structuring the GitHub repository,
writing and validating SQL queries, organizing test cases, generating test
reports, and attaching test execution evidence. I reviewed and validated the generated
test cases, SQL queries, reports, and evidence against the actual application behavior
before including them in the final deliverables. AI-generated outputs were used as
assistance and were not accepted without verification.

## Video

[Walkthrough video](https://www.loom.com/share/42a42e18cb494422b02ad95330ff6a7b)
