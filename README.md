# QA Engineer take-home - Ravula Vivek Reddy

**Walkthrough video (2:43):** [Google Drive](https://drive.google.com/file/d/1R_qVIJ7sium4TlHsIXwrHgsIETVsVAxG/view?usp=drivesdk) - the Postman chained flow run live with its assertions explained, then the most serious bug (BUG-09, double booking) reproduced in SQL.

## Scope and environment
- **Website:** `automationintesting.online` (the hosted site, not run locally). **API:** `restful-booker.herokuapp.com`. **Data:** the provided sample database on PostgreSQL 16.
- **Machine:** Windows 11 Home (10.0.26300), laptop. **Browsers:** Brave (Chromium) with DevTools for UI and admin checks; a Chromium-based browser with `fetch()` for API exploration. **Tools:** Postman 12.39.6, Newman 6, Node 26.13, PostgreSQL 16 / PGlite 16.4.
- **When:** 6 Dec 2026, IST. Environments E1-E4 are defined at the top of the report and used in every bug report.
- All test data is made up. No tokens or passwords are stored in this repo (`api/environment.json` is blank).

## Index
| # | Deliverable | Path |
|---|---|---|
| 1 | Report: Parts 1, 2, 4, 6, 7 (+ Part 5 summary appendix) | `report/report.pdf` (source `report/report.md`) |
| 2 | 35 test cases (all layer minimums met), 8 marked "Automate first" with reasons, plus a run-result column | `test-cases/test-cases.xlsx` |
| 3 | Postman collection: 25 requests in 3 folders (7-step chained flow, negative/edge/auth, website vs API) | `api/collection.json`, `api/environment.json` |
| 4 | SQL: setup, 4 required queries, 19 audit queries, each with a one-line explanation | `sql/setup.sql`, `sql/queries.sql` |
| 5 | Evidence: API call log and re-runs, labelled SQL output, screenshots named by bug/test ID | `evidence/` |
| 6 | Automation (bonus): 3 API tests in Node, credentials from env vars | `automation/` |
| 7 | 18 bug reports (BUG-01 to BUG-18), BUG-09 (most serious) first | report, Part 6 |

## How to run
- Postman: import `api/collection.json` and `api/environment.json`, fill in the API's documented demo credentials, then run the folder "Chained flow". Tests named `EXPECTED x, actual y = BUG-nn` fail on purpose: they prove a defect.
- Newman: `npx newman run api/collection.json -e api/environment.json --env-var username=<user> --env-var password=<pass> --env-var basicToken=<base64 user:pass>`
- SQL: run `sql/setup.sql`, then `sql/queries.sql`, on PostgreSQL (db-fiddle, dbfiddle.uk or local).

## Limits, stated plainly
All three exploratory sessions were run but were shorter than 45-60 minutes (Session 3, the booking form, took about 25 minutes; log in `evidence/session3-log.md`). The admin create/edit/delete tour was run last (log in `evidence/admin-crud-log.md`). The wrong-password admin login was also run (TC-18 PASS). Items not executed are marked **[NOT RUN]** in the report.

## AI use
I used Claude (AI) to draft documents, run API calls, write the SQL and automation, and edit the video.
I checked its output by re-running the Postman chained flow, Newman, the Node tests and the SQL queries myself, and by reproducing the main bugs by hand.
