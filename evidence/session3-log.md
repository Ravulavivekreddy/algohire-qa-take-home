# Session 3 log - booking form inputs (real runs)
Date: 6 Dec 2026, 18:55-19:20 IST. Environment E5: Windows 11 Home, Chromium-based browser (Claude desktop app's built-in browser), 800x600 viewport, console and network panes.
Page: `https://automationintesting.online/reservation/1?checkin=...&checkout=...` (room 1, Single, GBP 100). All data made up.
Every case was sent with the real **Reserve Now** button (`POST /ui-api/booking`). To repeat cases quickly, field values were set by a console helper; S3-16 was then repeated by typing by hand.
Defaults unless changed: firstname `Testa`, lastname `Tester`, email `qa.s3@example.com`, phone `01234567890` (11 digits).

| ID | Dates | Input changed | Status | Response / screen | Verdict |
|---|---|---|---|---|---|
| S3-01 | 03-10..03-12 2027 | all fields empty | 400 | 7 messages, e.g. "size must be between 3 and 30", "must not be empty" (x2), none tied to a field | limits OK, messages unclear |
| S3-02 | same | firstname `Ab` (2) | 400 | "size must be between 3 and 18" | PASS (boundary) |
| S3-03 | same | firstname 19 x `A` | 400 | "size must be between 3 and 18" | PASS (boundary) |
| S3-04 | same | lastname `Ab` (2) | 400 | "size must be between 3 and 30" | PASS (boundary) |
| S3-05 | same | lastname 31 x `B` | 400 | "size must be between 3 and 30" | PASS (boundary) |
| S3-06 | same | phone `0123456789` (10) | 400 | "size must be between 11 and 21" | PASS (boundary) |
| S3-07 | same | phone 22 x `0` | 400 | "size must be between 11 and 21" | PASS (boundary) |
| S3-08 | same | phone `abcdefghijk` | **201** | bookingid 8, "Booking Confirmed 2027-03-10 - 2027-03-12" | **FAIL: BUG-14** |
| S3-09 | 04-05..04-07 2027 | email `nope` | 400 | "must be a well-formed email address" | PASS |
| S3-10 | same | email `a@b` | 201 | bookingid 9 | accepted; Q for PO (no domain ending) |
| S3-11 | 05-03..05-05 2027 | email `qa s3@example.com` | 400 | "must be a well-formed email address" | PASS |
| S3-12 | same | firstname three spaces | 400 | "Firstname should not be blank" | PASS |
| S3-13 | same | firstname `<b>Zoë</b>`, lastname `O'Brien-Ñúñez`, **double click** | 201 then 409 | bookingid 10 stored as typed; 2 POSTs sent; button not disabled | double submit possible; server 409 saves it |
| S3-14 | 06-10..06-08 2027 (reversed, URL) | none, page only | - | Price summary "GBP 100 x -2 nights, GBP -200, Total GBP -160" | **FAIL: BUG-13** |
| S3-15 | same | submit valid details | 409 | `{"error":"Failed to create booking"}`; page replaced by "This page couldn't load" | **FAIL: BUG-12** |
| S3-16 | same, typed by hand | submit valid details | 409 | same crash, reproduced | **FAIL: BUG-12** |
| S3-17 | 03-10..03-12 2027 (already booked, S3-08) | firstname `Testb`, email `qa.s3b@example.com` | 409 | same crash: a real date clash | **FAIL: BUG-12** |
| S3-18 | 07-12..07-14 2027 | open form, type, then reload | - | form closed, typed values lost, no warning; dates kept in URL | observation |
| S3-19 | 08-02..08-04 2027 | lastname 5000 x `A` | 400 | "size must be between 3 and 30" (no 500) | PASS |
| S3-20 | same | firstname 18 x `F` (upper boundary), lastname `<script>alert(1)</script>` | 201 | bookingid 5, stored as typed; no script ran on the confirmation page | PASS on public side; admin side: see S3-26 |

| S3-21 | room 2, 01-18..01-20 2027 | `<b>Bold</b>` / `<svg onload=console.log(7)>` | 409 | page crash (BUG-12) | dates taken |
| S3-22 | room 2, 01-26..01-28 2027 | same, then plain `Plain Tester` | 409, 409 | page crash both times; so the 409 is about dates, not the name | **FAIL: BUG-12** |
| S3-23 | - | `GET /api/room?checkin=2027-01-26&checkout=2027-01-28` vs `GET /api/report/room/2` | 200, 200 | search lists 101, 102, 103 as available; report shows room 2 Unavailable 2027-01-06..2028-02-11 | **FAIL: BUG-15** |
| S3-24 | room 3, 12-20..12-22 2026 | `<b>Bold</b>` / `<svg onload=console.log(7)>` | 201 | bookingid 10 | stored as typed |
| S3-25 | admin `/admin/room/3` (user logged in) | view booking 10 | - | shown as plain text; no `<b>` or `<svg>` element in the page; no console output; price column 450 (guest saw GBP 490 with fees) | PASS (escaped) |
| S3-26 | admin `/admin/room/1` | view S3-20 booking | - | `<script>alert(1)</script>` shown as text, no alert | PASS (escaped) |

Admin login was typed by hand in the browser; no credentials are stored here. Other testers' bookings visible in admin are not copied here.

Note: S3-20 got bookingid 5 after S3-13 got 10, so the site's data reset ran during the session (same reset as in Session 2).

Console after S3-15/16/17 (same each time):
```
Failed to load resource: the server responded with a status of 409 ()
Uncaught TypeError: Cannot read properties of undefined (reading 'length')
    at h (https://automationintesting.online/_next/static/chunks/35jitr6xfpek7.js:1:20426)
```

Other notes:
- Form inputs have no `maxlength`; email is `type="text"`. All checks are server-side (one round trip per error).
- The calendar always opens on the current month (December 2026), not the month in the URL.
- BUG-11 re-check: the reservation page now loads `/images/room1.jpg` (200).
- Test bookings 8, 9 and 10 (2027 dates) were left for the site's own data reset; there is no public delete.
