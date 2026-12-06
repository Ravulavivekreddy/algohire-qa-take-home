# QA Engineer Take-home - Report

**Candidate:** Ravula Vivek Reddy · **Role:** QA Engineer (Fresher) · **Date:** 6 Dec 2026 (IST, UTC+5:30)

**Products used:** the hosted website `automationintesting.online` (not run locally), the API `restful-booker.herokuapp.com`, and the provided sample database on PostgreSQL. All test data is made up.

## Test environments (referenced as E1-E5 in every bug report)

| ID | What | OS / device | Tool and version | When (IST) |
|---|---|---|---|---|
| E1 | API exploration, ~70 calls | Windows 11 Home 10.0.26300, laptop | Chromium-based browser (Claude desktop app's built-in browser), JavaScript `fetch()` | 6 Dec 2026, 17:00-18:30 |
| E2 | Manual UI and admin checks | Windows 11 Home, laptop, 1920x1200 | Brave (Chromium) + DevTools Network tab | 6 Dec 2026, evening |
| E3 | Postman collection re-runs | Windows 11 Home, laptop | Postman 12.39.6 Runner; Newman 6; Node 26.13 for `automation/` | 6 Dec 2026, evening |
| E4 | SQL (Part 5) | - | PostgreSQL 16 (local), re-run on PostgreSQL 16.4 (PGlite); OneCompiler PostgreSQL for the video | 6 Dec 2026 |
| E5 | Session 3 (booking form), admin create/edit/delete, wrong-password login | Windows 11 Home, laptop, 800x600 viewport | Chromium-based browser (Claude desktop app's built-in browser), console and network panes | 6 Dec 2026, 18:55-19:31 |

**Honesty note:** anything marked **[NOT RUN]** was designed but not executed. I list it so nothing is presented as tested when it was not.

# Part 1 - Product understanding

Shady Meadows B&B is a small bed-and-breakfast site: a public side where guests see rooms and book, and an admin side where the owner runs rooms, bookings and messages. If the screen, the API and the database disagree, a guest is promised a room that is not really theirs.

## Users and goals
| User | Main goals |
|---|---|
| Guest who books | See rooms, features and price; check dates; book quickly and get a clear confirmation. |
| Guest with a question | Ask the owner before booking (late check-in, parking, cancellation) and get an answer. |
| Guest with accessibility needs | Find an accessible room; use the site with keyboard or screen reader. |
| Owner / admin | Log in; create, edit and remove rooms and prices; see bookings in the report calendar; read and delete messages; edit branding and contact details. |

## Core flows
1. **Browse rooms:** home page calls `GET /api/room` and `GET /api/branding`; cards show type, features, price per night.
2. **Book:** Check Availability (`GET /api/room?checkin=&checkout=`) -> Book now -> `/reservation/{id}` shows a calendar and price summary -> guest form -> **Reserve Now** -> browser posts to `POST /ui-api/booking` (front-end proxy for `/api/booking`) -> "Booking Confirmed".
3. **Contact owner:** contact form -> `POST /api/message` -> appears under admin **Messages**.
4. **Admin:** `/admin` login -> **Rooms** (list, create, delete) / **Report** (booking calendar) / **Branding** / **Messages** -> changes show on the public site.

```
Guest:  Home -> Check availability -> Book now -> Reservation (dates, price) -> Form -> Reserve -> Confirmation
Guest:  Contact form -> POST /api/message -> Admin Messages
Owner:  Admin login -> Rooms | Report | Branding | Messages -> public site updates
```

## Top 5 risks (ranked)
1. **Double booking.** Two guests arrive for one room: refund, compensation, bad reviews. The website API rejects a plain overlap (409, W02), yet the sample data already holds one (BUG-09), so another path lets it through.
2. **Wrong money.** Wrong totals, double charges, no refund on cancel (A10, A11, A13, A14). This loses trust immediately and can be a legal problem.
3. **Invalid bookings accepted, valid ones refused.** Past dates (BUG-06, even through the UI), rooms that do not exist (BUG-07), reversed dates (BUG-01). They corrupt the calendar and the revenue reports. The other way round, the search offers rooms that are taken and the booking page then crashes (BUG-15, BUG-12).
4. **Admin changes not reaching guests.** A price change or room removal not shown publicly means guests book stale offers. Confirmed: a new room never appears on the home page (BUG-16), and a deleted room's bookings move to the next new room (BUG-17).
5. **Lost messages and personal data.** A guest message that never reaches the owner loses a booking. Guest details exposed in error text (BUG-08 shows internal Java text) are a privacy risk.

## Assumptions and questions for the product owner
- Price = nights x price per night, plus the cleaning (GBP 25) and service (GBP 15) fees the reservation page shows. *Q: are fees per stay or per night? Is `depositpaid` only a flag?*
- Checking out frees the room that day. *Q: any turnaround window?*
- Bookings in the past are invalid. *Q: may the owner enter back-dated bookings (e.g. walk-ins)?*
- *Q: what are the name, phone and message limits? (The API hints at 3-18 characters for names.)*
- *Q: what happens to bookings when a room is deleted: block, cancel or move?*
- *Q: cancellation and refund policy: who refunds, and how fast?*

# Part 2 - Exploratory testing

I did not complete three full 45-60 minute sessions, and I will not invent notes. All three were run, but each was shorter (Session 3 about 25 minutes).

### Session 1 - Screen vs API with DevTools
- **Charter:** explore the public booking flow with the Network tab to see whether what the screen shows matches what the API returns, and what the browser sends. **Heuristic:** SFDIPOT (Data, Interfaces, Time). **Env:** E1, E2.
- **What I tried:** compared room cards with `GET /api/room`; searched availability for dates in 2020; completed a booking through the UI for 2020-12-06..07; watched every request; varied the booking body directly against the API.
- **What I saw:** cards match the API (3 rooms, GBP 100/150/225). Availability for 2020 listed every room as free. The reservation page priced the stay (100 x 1 + 25 cleaning + 15 service = GBP 140). Two submits returned 400 from form validation; the third returned **201** and the screen said **"Booking Confirmed 2020-12-06 - 2020-12-07"**.
- **What surprised me:** the UI posts to `/ui-api/booking`, not `/api/booking`. Nothing stops a past stay, in the UI or the API. API validation errors are raw Java text, and 409s have an empty body.
- **Bugs and questions raised:** BUG-06, BUG-07, BUG-08, BUG-11 (room image 404). Q: is `/ui-api` only a proxy, or does it validate anything?
- **Covered:** rooms, branding, availability, reservation page, booking POST. **Skipped on purpose:** map, mobile layout, contact form (time).
- **Evidence:** `evidence/screenshots/S1-01_*`, `BUG-06_*`, `BUG-06_BUG-11_*`.

### Session 2 - Admin area
- **Charter:** explore the admin rooms, report and messages pages for state that does not match the public site. **Heuristic:** CRUD and state-based tours. **Env:** E2.
- **What I tried:** logged in at `/admin` with the demo's documented login; compared the Rooms list with the public site and `GET /api/room`; looked for my 2020 booking in the Report calendar.
- **What I saw:** Rooms 101 Single GBP 100, 102 Double GBP 150, 103 Suite GBP 225, matching public and API. The Messages badge showed 35. December 2020 was **empty**.
- **What surprised me:** the past booking I had just made was gone. The shared demo resets its data, which also removed my earlier API test bookings. A reset that silently drops bookings is something to ask about. It also means tests here must create their own data (Part 7).
- **Covered:** login, rooms list, report calendar, messages count, and the wrong-password login (19:30, typed by hand): `POST /ui-api/auth/login` -> **401** `{"error":"Invalid credentials"}`, a red "Invalid credentials" box (`role="alert"`), password masked, no access, and the message does not say which field was wrong (TC-18 PASS). Note the contrast: the website's login returns a proper 401, but the separate API's `/auth` returns 200 for bad credentials (A03). Side note: the admin `token` cookie is readable from page JavaScript (not HttpOnly), so any script injection could steal it; Q for the team.
- **Evidence:** `S2-01_TC-18_admin-rooms-after-login.png`, `S2-02_admin-report-dec-2020-after-reset.png`, `S2-06_TC-18_wrong-password-invalid-credentials.jpg`.

**Session 2, part 2 - admin create / edit / delete** (E5, 19:21-19:27, about 6 minutes; log: `evidence/admin-crud-log.md`)

- **What I tried:** created room 301 (GBP 90) and checked admin, API and the home page; changed its price to 120 and checked the guest booking page; booked it; deleted a room that had bookings; sent a contact message, then opened and deleted it in admin (TC-19 to TC-22, TC-31, TC-32).
- **What I saw:** create and edit work in admin and the API, and the booking page shows the new GBP 120. But the **home page never lists the new room** (BUG-16). Room 301 then vanished (site reset or another tester) and **its bookings stayed**. The next room I created, 302, **reused id 4 and inherited those bookings**: admin showed old guests in it, their prices recalculated at the new rate, and the public calendar blocked their dates (BUG-17). Deleting a room has no confirmation, leaves orphan bookings, makes `GET /api/room/4` return 500, and the API still accepts new bookings for it. Opening a message marks it read, but **deleting it fails with 500** and no message (BUG-18). New rooms get the broken default image (BUG-11).
- **What surprised me:** the same orphan-booking pattern I found in the sample database (A7, A12) happens live here, and id reuse makes it worse: data from a deleted room silently attaches to a new one.
- **Evidence:** `S2-03_TC-19_*`, `S2-04_BUG-16_*`, `S2-05_BUG-17_*`, `evidence/admin-crud-log.md`.

### Session 3 - Booking form inputs
- **Charter:** explore the reservation form (`/reservation/1`) with boundaries, wrong formats, special characters, a double click, a date clash and a reload mid-flow, to find what the form lets through and how it reports problems. **Heuristic:** boundary values, Goldilocks (too small / too big / just right), interruptions. **Env:** E5. **Cases:** TC-17, TC-23 to TC-26.
- **How:** every case was submitted with the real **Reserve Now** button. To repeat cases quickly, field values were set by a small console helper; the crash (BUG-12) was then reproduced by typing by hand. Requests and responses were read from the network pane. Full table: `evidence/session3-log.md`.
- **What I saw:** the limits are server-side only (no `maxlength`, email is `type="text"`): firstname 3-18, lastname 3-30, phone 11-21 characters. 2 and 19-character firstnames, 2 and 31-character lastnames, 10 and 22-character phones, "nope" and an email with a space were all rejected with 400. An 18-character firstname and a 3-character lastname were accepted, and a 5000-character lastname got a 400, not a 500. Three spaces as firstname -> "Firstname should not be blank". A double click sent **two** POSTs (201, then 409): the button is not disabled, and only the server's overlap check prevents a duplicate. A reload mid-form closes the form and drops what was typed, with no warning.
- **What surprised me:** a **date clash makes the whole page crash** (BUG-12). Reversed dates in the URL price the stay at **GBP -160** (BUG-13). A phone of letters, "abcdefghijk", is **booked** (BUG-14). Error messages are not tied to a field: "size must be between 3 and 18" does not say which field. The calendar always opens on the current month and ignores the dates in the URL. `<script>alert(1)</script>`, `<b>Zoë</b>` and `O'Brien-Ñúñez` were stored as typed (201) and no script ran on the public page. In admin (`/admin/room/1` and `/admin/room/3`, logged in as admin) they show as plain text: no bold, no `<svg>` element, no alert, nothing in the console, so output is escaped (TC-23 PASS). Admin stores the price as nights x room price (GBP 450 for 2 nights in the Suite), while the guest was shown GBP 490 with fees. Q for the PO: where are the fees recorded? Booking ids fell from 10 to 5 mid-session: the data reset ran again. The availability search listed room 102 as free for 26-28 Jan 2027, but the room report shows it blocked from 2027-01-06 to 2028-02-11, so booking it gave 409 and the crash (BUG-15, BUG-12). "a@b" was accepted as an email (Q for the PO).
- **Re-check of BUG-11:** the reservation page now loads `/images/room1.jpg` (200). The broken image did not reproduce at 19:10 for room 1, but it does for any room created in admin (see BUG-11).
- **Covered:** all four fields at both boundaries, wrong formats, blank and whitespace, special characters (public and admin views), double click, date clash, reload. **Skipped:** keyboard-only and screen-reader use, mobile size, very slow network.
- **Evidence:** `S3-01_TC-17_*`, `S3-02_BUG-14_*`, `S3-03_BUG-13_*`, `S3-04_BUG-12_*`, `S3-05_TC-23_*`, `evidence/session3-log.md`.

# Part 4 - API testing

About 70 calls to `restful-booker.herokuapp.com` (E1), then the collection was re-run in Postman and Newman (E3). Collection: `api/collection.json` (25 requests in 3 folders, tokens removed; the environment file has blank username, password and basicToken). Raw log: `evidence/api-evidence.md` (IDs A, C, V, F, W used below).

**Latest run (E3, 6 Dec 2026):** Postman Runner, Chained flow **18/18 checks passed** (`evidence/screenshots/API_chained-flow_postman-18-of-18-passed.png`). Newman, full collection: every request returned. The only failing assertions are the ones named `EXPECTED x, actual y = BUG-nn`, which prove BUG-01, 02, 03, 04, 06 and 07 live.

## Authentication - how I checked each claim
| Claim | How I checked | Result |
|---|---|---|
| Token comes from `POST /auth` | valid demo credentials (A02) | 200 `{"token":"..."}` |
| Wrong or missing credentials are not an HTTP error | wrong password (A03), `{}` (A04), no Content-Type (A05) | **200** `{"reason":"Bad credentials"}`, not 401 |
| Token is accepted only as a cookie | PUT with `Cookie: token=<t>` (C05) vs `Authorization: Bearer <t>` (C08) | 200 vs **403** |
| Basic auth also works | PUT and DELETE with `Authorization: Basic <base64 user:pass>` (C06, C14) | 200 / 201 |
| Missing credentials on write calls | PUT, PATCH, DELETE without auth (C03, C11, C13) | 403 Forbidden |
| Wrong credentials on write calls | bad cookie token (C04), wrong Basic password (C07) | 403 |
| Credentials on the wrong endpoint | `GET /auth` (A06); a cookie token sent to public `GET /booking/1` and `POST /booking` (E3 re-check) | 404; the token is ignored, 200 and 200 |

**Summary:** writes (PUT, PATCH, DELETE) need a **cookie token** or **Basic** auth; reads and create are public. Every auth failure is 403 with no `WWW-Authenticate`, and a failed login is a 200, so clients must check the body, not the status.

## Chained flow (folder "Chained flow", 7 requests)
get token -> create -> read -> PUT -> PATCH -> DELETE -> read after delete. `token` and `bookingId` are collection variables set by test scripts. Assertions: status code on every step; body (token present, echoed booking, read equals created, firstname updated, only lastname changed by PATCH); header (`Content-Type` is JSON); response time under 2000 ms. Result: 200, 200, 200, 200, 200, **201** for DELETE, then 404.

## Documentation vs behaviour (evidence IDs from `evidence/api-evidence.md`)
1. **PATCH example uses the wrong verb.** The docs' PartialUpdateBooking example is `curl -X PUT` with a partial body. Request PUT `{firstname}` only -> **400** (C09); PATCH with the same body -> 200 (C10).
2. **Success code contradicts itself.** The Delete and Ping sections list "Success 200" but the sample shows `201 Created`. Request `DELETE /booking/{id}` (C14) and `GET /ping` (A01) -> **201**.
3. **Undocumented errors.** `GET /booking?checkin=notadate` -> **500** (A09); DELETE or PUT on a deleted id -> **405** (C16, C17); `Accept: text/foo` -> **418** (F03); a failed login -> **200** (A03). None are in the docs.
4. **Basic auth sample is malformed.** The header example drops the `Basic ` prefix before the base64 value.

## Website vs its own API
I booked through the browser (E2), captured the request in DevTools (`POST /ui-api/booking`, body `roomid, firstname, lastname, depositpaid, email, phone, bookingdates{checkin, checkout}`), then replayed and varied that body against `/api/booking`: first with `fetch()` (W01-W09), then in Postman (folder "Website vs its own API", E3).

| Variation | Website UI | API | Finding |
|---|---|---|---|
| Valid future stay (W01, W-1) | allowed | 201 | agree |
| Past dates (W04, W-2) | **allowed** ("Booking Confirmed") | 201 | both wrong: BUG-06 |
| Room 9999, which does not exist (W07, W-3) | impossible: you can only pick listed rooms | **201** | API accepts what the UI never would: BUG-07 |
| Overlap / reversed / same day (W02, W03, W08) | - | 409, empty body | blocked, but no message: BUG-08 |
| Phone "123", email "nope" (W05, W06) | form errors | 400 with raw Java text | BUG-08 |

# Part 6 - Bug reports

Severity is the impact on guests, money or data. Priority is how soon to fix it, given how easy it is to hit. Environments E1-E5 are in the table at the top.

### BUG-09 · Data problem · Two confirmed bookings overlap on room 101 (most serious; also Part 5.4)
- **Environment:** E4. Sample database, "now" = 2026-03-01.
- **Steps:** 1. Run `sql/setup.sql`. 2. Run query A9 from `sql/queries.sql`:
```
SELECT a.id AS booking_a, b.id AS booking_b, a.room_id, a.checkin, a.checkout, b.checkin AS b_checkin, b.checkout AS b_checkout
FROM bookings a JOIN bookings b ON a.room_id = b.room_id AND a.id < b.id
 AND a.checkin < b.checkout AND b.checkin < a.checkout
WHERE LOWER(a.status) <> 'cancelled' AND LOWER(b.status) <> 'cancelled';

 booking_a | booking_b | room_id | checkin    | checkout   | b_checkin  | b_checkout
 1         | 2         | 1       | 2026-03-10 | 2026-03-14 | 2026-03-12 | 2026-03-15
```
- **Actual:** bookings 1 and 2 are both `confirmed` on room 1 for the nights of 12 and 13 March. Both paid (payments 1, 2 and 3).
- **Expected:** at most one non-cancelled booking per room per night. *Source:* the brief's own availability rule (a checkout frees the room that day), and the website API rejects overlaps with 409 (W02).
- **Severity: Critical.** Two paying guests and one room within two weeks: a refund plus compensation for certain. **Priority: P1.** The stay is near and the cause is still live for new bookings.
- **Likely cause:** the availability check and the insert are not atomic (race), or an admin or import path skips the check.
- **Fix / prevention:** `ALTER TABLE bookings ADD CONSTRAINT no_overlap EXCLUDE USING gist (room_id WITH =, daterange(checkin, checkout) WITH &&) WHERE (lower(status) <> 'cancelled');` (needs `btree_gist`). Resolve bookings 1 and 2 with the guests.
- **Evidence:** `evidence/sql-output.txt` (A9), `evidence/screenshots/BUG-09_A9_double-booking-query-result.png`, and the walkthrough video.

### BUG-06 · Bug (website + API) · Past-dated bookings are accepted, even through the UI *(non-obvious: time and state)*
- **Environment:** E2 (UI), E1 and E3 (API).
- **Steps (UI):** 1. On the home page, Check Availability with check-in 06/12/2020 and check-out 07/12/2020. 2. Book now on Single. 3. Fill the form with made-up data. 4. Reserve Now.
- **Steps (API):** `POST /api/booking` with `"bookingdates":{"checkin":"2020-01-01","checkout":"2020-01-03"}` and a valid body.
- **Actual:** rooms are listed as available. The screen shows "Booking Confirmed 2020-12-06 - 2020-12-07" and `POST /ui-api/booking` returns 201. The API returns 201 too (W04; again in Postman W-2).
- **Expected:** dates before today are blocked in the date picker and rejected by the API with 400. *Source:* a B&B cannot sell a night that has passed; the availability search exists to sell future nights.
- **Severity: Major.** It creates phantom bookings and revenue, and corrupts the report calendar. **Priority: P2.** It is easy to hit (no tricks, just a date), but it does not take money from a real guest.
- **Evidence:** `BUG-06_TC-10_01_*`, `BUG-06_BUG-11_02_*`, `BUG-06_TC-28_03_ui-booking-confirmed-201.webp`; W04; Newman W-2.

### BUG-12 · Bug (UI) · The booking page crashes when the dates are already taken *(non-obvious: found in Session 3)*
- **Environment:** E5. Reproduced 5 times: twice with reversed dates, once by booking the same dates twice, and twice on room 102, which the availability search offered as free (BUG-15). One run was typed by hand.
- **Steps:** 1. Book room 1 for 2027-03-10 to 2027-03-12 (succeeds, booking 8). 2. Open `/reservation/1?checkin=2027-03-10&checkout=2027-03-12` again. 3. Reserve Now, fill in valid made-up details, Reserve Now.
- **Actual:** `POST /ui-api/booking` -> **409** `{"error":"Failed to create booking"}`. The console shows `Uncaught TypeError: Cannot read properties of undefined (reading 'length')` and the whole page is replaced by "This page couldn't load". The guest loses what they typed and gets no reason.
- **Expected:** the form stays, with a message such as "Those dates are no longer available, please pick others". *Source:* the 400 path already shows its `errors` list; a 409 is a normal outcome when two guests compete for a room.
- **Likely cause:** the front end reads `response.errors.length`, but the 409 body has `error` (a string), not `errors` (a list).
- **Severity: Major.** It breaks the main revenue flow at the exact moment a guest wants to book, e.g. when availability went stale between search and submit. **Priority: P1.** Easy to hit and a one-line fix.
- **Evidence:** `S3-04_BUG-12_page-crash-after-409.jpg`, console stack trace and request log in `evidence/session3-log.md`.

### BUG-15 · Bug (website) · Availability search offers a room that is already booked
- **Environment:** E5, 19:15. **Steps:** 1. `GET /api/room?checkin=2027-01-26&checkout=2027-01-28` (what Check Availability calls). 2. `GET /api/report/room/2`. 3. Book room 102 for those dates in the UI.
- **Actual:** step 1 lists rooms 101, 102 and 103 as available; step 2 shows room 2 "Unavailable" from 2027-01-06 to 2028-02-11; step 3 returns **409** and the page crashes (BUG-12). Session 1 saw the same thing: every room was "available" for dates in 2020.
- **Expected:** the search lists only rooms with no booking in the range. *Source:* that is the purpose of Check Availability.
- **Severity: Major.** Guests are sent into a booking that cannot succeed. **Priority: P2.** **Evidence:** `evidence/session3-log.md` (S3-21 to S3-23).

### BUG-17 · Bug (data) · Deleting a room leaves its bookings, and a new room inherits them *(non-obvious: state over time)*
- **Environment:** E5, 19:23-19:25 (admin). Log: `evidence/admin-crud-log.md` AD-05 to AD-09.
- **Steps:** 1. Admin: create a room (it got roomid 4) and book it (booking 5, GBP 120 x 2). 2. Remove the room. 3. Create another room, 302 at GBP 95. 4. Open `/admin/room/4` and call `GET /api/booking?roomid=4`.
- **Actual:** after step 2 the bookings stay and `GET /api/room/4` returns **500**. In step 3 the new room **reuses id 4**, so admin lists the old guests under room 302, with Roomtest's price shown as **190** instead of the 240 they were quoted. The public calendar blocks their dates on the new room. After deleting 302 as well (no confirmation), the 3 bookings are still stored, and `POST /api/booking` with `roomid: 4` still returns **201**.
- **Expected:** a room with bookings cannot be deleted, or its bookings are cancelled or moved with notice. Ids are never reused. A booking keeps the price it was sold at. A deleted room returns 404. *Source:* TC-21, TC-32; the same orphan rule as A7 and A12 in the SQL audit.
- **Severity: Critical.** Guests end up attached to the wrong room, prices change after sale, and real dates are blocked or freed by accident. **Priority: P1.** **Evidence:** `S2-05_BUG-17_new-room-302-inherits-old-bookings.jpg`, AD-06 to AD-09.

### BUG-16 · Bug (UI) · A room added in admin never appears on the public home page
- **Environment:** E5, 19:22. **Steps:** 1. Admin: create room 301, GBP 90. 2. Reload `/`.
- **Actual:** the home page lists only Single, Double and Suite (3 cards, links to `/reservation/1..3`). Both `/ui-api/room` and `/api/room` return 4 rooms, and the availability API lists 301 too.
- **Expected:** every room the API returns has a card with Book now. *Source:* TC-31 / TC-32; the admin adds rooms to sell them.
- **Severity: Major.** The owner adds a room that guests cannot find, so it earns nothing. **Priority: P2.** **Evidence:** `S2-04_BUG-16_home-page-lists-only-3-rooms.jpg`, `S2-03_TC-19_admin-room-301-created.jpg`, AD-01 and AD-02.

### BUG-07 · Bug (API, website and API disagree) · Booking for a room that does not exist is accepted *(non-obvious)*
- **Environment:** E1, E3.
- **Steps:** replay the website's booking body to `POST /api/booking` with `"roomid": 9999`.
- **Actual:** **201** and a booking id (W07; again in Postman W-3).
- **Expected:** 400 or 404 and nothing stored. *Source:* the UI only lets you book listed rooms, and a booking must belong to a real room (the same orphan pattern as booking 6 -> room 9 in A7).
- **Severity: Major.** It creates orphan bookings that break reports and can hide real availability. **Priority: P2.** It needs a crafted request, but is trivial for anyone with DevTools.
- **Evidence:** W07, Newman W-3, query A7 for the same problem in the data.

### BUG-01 · Bug (API) · Restful-booker accepts checkout before checkin
- **Environment:** E1, re-confirmed in E3. **Steps:** `POST /booking` with checkin `2026-12-25`, checkout `2026-12-20`.
- **Actual:** 200, stored as sent (V02). **Expected:** 400. *Source:* a stay must end after it starts; the website API itself returns 409 for this (W03).
- **Severity: Major.** Negative-length stays break pricing and availability (booking 3 in the data). **Priority: P2.** **Evidence:** V02; Newman "Create reversed dates (BUG-01)"; `automation/` AUTO-3.

### BUG-02 · Bug (API) · Invalid values are stored silently
- **Environment:** E1. **Steps:** `POST /booking` four times, changing one field each time: `totalprice:-500` (V01), `totalprice:"abc"` (V05), `checkin:"2026-13-45"` (V06), `depositpaid:"maybe"` (V07).
- **Actual:** 200 every time; stored -500, `null`, `"0NaN-aN-aN"` and `true`. **Expected:** 400 naming the bad field. *Source:* the docs type these fields as number, date and boolean.
- **Severity: Major.** Prices and dates are corrupted without any warning. **Priority: P2.** **Evidence:** V01, V05-V07; Newman "Create negative price (BUG-02)".

### BUG-03 · Bug (API) · Server error (500) instead of a validation error
- **Environment:** E1, re-confirmed in E3. **Steps:** 1. `GET /booking?checkin=notadate` (A09). 2. `POST /booking` without `lastname` (V03). 3. `POST /booking` without a Content-Type header (V15).
- **Actual:** 500 Internal Server Error each time. **Expected:** 400 with a message. *Source:* HTTP semantics: bad input is a 4xx; a 5xx sets off alerts and hides real outages.
- **Severity: Minor.** No data harm. **Priority: P3.** **Evidence:** A09, V03, V15; Newman "Filter bad date" and "Create missing lastname".

### BUG-04 · Bug / doc mismatch (API) · 405 instead of 404 for a booking that does not exist
- **Environment:** E1, E3. **Steps:** create a booking, delete it, then `DELETE` (C16) or `PUT` (C17) the same id; also `DELETE /booking/99999999`.
- **Actual:** **405 Method Not Allowed**. **Expected:** 404 Not Found. *Source:* `GET` on the same id already returns 404 (C15), so the API contradicts itself.
- **Severity: Minor.** Clients misread "gone" as "not allowed". **Priority: P3.** **Evidence:** C15-C17; Newman "DELETE missing id".

### BUG-05 · Documentation mismatch (API) · Docs disagree with the real API
- **Environment:** E1. **Steps:** compare `/apidoc/index.html` with the calls listed in Part 4, "Documentation vs behaviour".
- **Actual:** the PATCH example uses PUT (fails with 400, C09); Delete and Ping say 200 but return 201 (C14, A01); 405, 418 and 500 are undocumented; the Basic header sample is malformed. **Expected:** the docs match the API. *Source:* the docs are the contract integrators code against.
- **Severity: Minor.** **Priority: P3.** It costs integrators time. **Evidence:** C09, C10, C14, A01, A09, F03.

### BUG-08 · UX problem (website API) · Rejections give the guest no usable message
- **Environment:** E1. **Steps:** `POST /api/booking` with an overlap (W02), reversed dates (W03), a same-day stay (W08), phone "123" (W05) and email "nope" (W06).
- **Actual:** the 409s have an **empty body**; the 400s return raw Java/Spring validation text with internal class names. **Expected:** a short message per field, such as "Those dates are no longer available", and no internals. *Source:* the UI must tell the guest what to fix; exposing internals is a security-basics issue.
- **Severity: Minor.** **Priority: P3.** Guests lose the booking and do not know why. **Evidence:** W02-W03, W05, W06, W08; TC-06, TC-07.

### BUG-10 · Data problem · The same booking was charged twice
- **Environment:** E4. **Steps:** run queries A11 and A13.
- **Actual:** payments 2 and 3 are identical captured charges of 7500 at `2026-02-03 11:31` for booking 2, so 15000 was captured against a total of 7500. **Expected:** one capture per booking charge. *Source:* the captured total must equal `totalprice`.
- **Severity: Critical.** A guest is overcharged. **Priority: P1.** Refund now and stop it recurring. **Cause:** double submit or retry without an idempotency key. **Prevention:** `UNIQUE (booking_id, kind, idempotency_key)`. **Evidence:** `evidence/sql-output.txt` A11 and A13.

### BUG-11 · Bug (UI) · Room image is broken on the reservation page
- **Environment:** E2. **Steps:** open `/reservation/1?checkin=2020-12-06&checkout=2020-12-07` with DevTools open.
- **Actual:** `GET https://www.mwtestconsultancy.co.uk/img/room1.jpg` -> **404**; the image fails to load (console error). **Expected:** the room photo loads, as it does on the home page. *Source:* consistency with the room card.
- **Severity: Minor**, cosmetic. **Priority: P3.** **Evidence:** `BUG-06_BUG-11_02_reservation-page-2020-and-room-image-404.webp` (Network and console panes).
- **Re-check (E5):** at 19:10 room 1 loads `/images/room1.jpg` (200). At 19:23 a room created in admin got the default image `https://www.mwtestconsultancy.co.uk/img/room1.jpg`, and its booking page showed the same 404. **Cause:** the default image URL for new rooms is dead; the seed rooms were moved to `/images/`.

### BUG-18 · Bug (admin) · A message cannot be deleted (500, no error shown)
- **Environment:** E5, 19:26. **Steps:** 1. Send a contact message (`QA Msgtest`). 2. Admin > Messages: open it (it becomes read). 3. Click its x.
- **Actual:** `DELETE /ui-api/message/22` -> **500** `{"error":"Failed to delete message"}`, twice. The message stays and the screen shows nothing. The message dialog's accessible name is "onRequestClose Example" (leftover sample text that a screen reader would announce).
- **Expected:** the message is removed, or a clear error is shown. *Source:* TC-22.
- **Severity: Minor.** The owner cannot clean the inbox. **Priority: P2.** **Evidence:** `evidence/admin-crud-log.md` AD-10 to AD-12.

### BUG-13 · Bug (UI) · Reversed dates show a negative price
- **Environment:** E5. **Steps:** open `/reservation/1?checkin=2027-06-10&checkout=2027-06-08`.
- **Actual:** the price summary reads **"GBP 100 x -2 nights = GBP -200 ... Total GBP -160"** and Reserve Now is offered. Submitting returns 409 and then crashes the page (BUG-12).
- **Expected:** the page refuses checkout before checkin ("Check-out must be after check-in") and never shows a negative total. *Source:* a stay must end after it starts (BUG-01, W03).
- **Severity: Minor.** The server rejects it, so no wrong booking is stored, but a wrong price is shown to a guest. **Priority: P3.** **Evidence:** `S3-03_BUG-13_negative-price-reversed-dates.jpg`.

### BUG-14 · Bug (UI + API) · A phone number made of letters is accepted
- **Environment:** E5. **Steps:** on `/reservation/1?checkin=2027-03-10&checkout=2027-03-12`, fill in valid details with phone `abcdefghijk` (11 letters), Reserve Now.
- **Actual:** **201**, booking 8 created, "Booking Confirmed 2027-03-10 - 2027-03-12". Only the length (11-21) is checked.
- **Expected:** 400 "Phone must contain digits only (spaces and + allowed)". *Source:* the owner needs a number that can be called.
- **Severity: Minor.** The owner cannot reach the guest about the stay. **Priority: P3.** **Evidence:** `S3-02_BUG-14_letters-as-phone-booking-confirmed.jpg`, `evidence/session3-log.md`.

# Part 7 - Test strategy and improvements

**Pyramid and why.** About 60% unit/service tests (price, overlap and date rules, validation): most bugs here are logic and validation, which are cheapest to catch there. About 25% API tests (auth matrix, validation, status codes, chained CRUD): fast, stable, and they found most of my bugs. About 10% UI end-to-end, for critical journeys only (book a room, contact form, admin login, admin change reaching the public site). About 5% manual exploratory, for new features, usability and admin-to-public interactions that scripts miss.

**Smoke (every deploy, under 5 min):** home lists rooms; availability works; a booking can be made and shows in the admin report; contact form sends; admin login. **Regression:** full API suite (auth, validation, chained flow), overlap and date rules, price totals, admin-to-public propagation, accessibility scan. **Release checklist:** smoke and regression green; no open P0/P1; DB migrations reviewed; constraints present (FK, CHECK, exclusion); rollback plan; alerts on 5xx and failed payments.

**Test data and flaky tests in a shared, resetting environment.** Every test creates its own data with unique made-up values (random future dates and `qa-<timestamp>` names, as in the collection), keeps ids in variables, cleans up after itself, and never relies on existing rows, because the reset (seen in Session 2) removes them. Retry only safe reads, never hide a failure; quarantine a flaky test with an owner and a deadline; run CI against a local `restful-booker-platform` so other testers cannot change your data.

**First 3 quality measures.** (1) Escaped defects per release: what testing misses. (2) Suite pass rate and flake rate: whether the team can trust the suite. (3) Data-integrity violations from a nightly run of the A-queries: this product's core risk is screen, API and database disagreeing.

**Five improvements (priority order).**
1. *Problem:* no database constraints (A1-A19), and the live site shows the same thing: orphan bookings and reused room ids (BUG-17). *Change:* add FK, CHECK, UNIQUE and the overlap exclusion. *Effort:* low-medium. *Value:* very high; it removes whole classes of bug.
2. *Problem:* API validation gaps (BUG-01, 02, 06, 07, 14). *Change:* server-side schema validation returning 400. *Effort:* low. *Value:* high.
3. *Problem:* empty, leaky or inconsistent errors (BUG-08) that crash the booking page (BUG-12) or fail silently (BUG-18). *Change:* one error contract `{code, message, field}` for 400 and 409, handled by the form. *Effort:* low. *Value:* high.
4. *Problem:* wrong status codes and doc drift (BUG-03, 04, 05). *Change:* fix the codes and generate the docs from an OpenAPI spec. *Effort:* medium. *Value:* medium.
5. *Problem:* nothing checks the data continuously. *Change:* run the A-queries nightly and the Postman collection in CI (Newman). *Effort:* medium. *Value:* high.

# Appendix - Part 5 SQL summary (full queries and labelled output: `sql/queries.sql`, `evidence/sql-output.txt`)

**Required queries (Q1-Q4)** use `LOWER(status)`, so booking 8 (`'Confirmed'`) counts; a LEFT JOIN with the filter in `ON` keeps rooms with 0; the free-room check uses `checkin < '03-14' AND checkout > '03-12'`, so a checkout on the 12th frees the room. Q4 clips each stay to March; room 101 shows 7 nights because its two overlapping bookings (BUG-09) are both counted.

**Data audit (A1-A19)** - every problem, its likely application bug, and the constraint that would have stopped it:

| # | Problem (output) | Likely app bug | Prevention |
|---|---|---|---|
| A1 | Room number 101 used twice (rooms 1, 6) | no uniqueness check | `UNIQUE (room_number)` |
| A2 | Room price NULL (5) and 0 (7) | price optional in admin form | `NOT NULL`, `CHECK (price_per_night > 0)` |
| A3 | Same guest twice; emails differ only by case (1, 4) | case-sensitive matching | `UNIQUE (LOWER(email))` |
| A4 | Email without @ (guest 5) | no server-side validation | `CHECK (email ~ '^[^@\s]+@[^@\s]+\.[^@\s]+$')` |
| A5 | Missing phone (guest 3) | phone optional | `NOT NULL` if contact is required |
| A6 | Checkout before or equal to checkin (bookings 3, 4) | no date-range check | `CHECK (checkout > checkin)` |
| A7 | Booking -> room 9 and -> guest 42 that do not exist (6, 7) | no FK; delete without cascade | `FOREIGN KEY` |
| A8 | Status `'Confirmed'` vs `'confirmed'` (booking 8) | free-text status | `CHECK (status IN (...))` or enum |
| A9 | Overlapping confirmed bookings, room 1 (1, 2) | non-atomic availability check | exclusion constraint (BUG-09) |
| A10 | `totalprice` not nights x price (3, 4, 8) | client-side price calculation | compute on the server |
| A11 | Duplicate captured charge (payments 2, 3) | retry without idempotency | unique idempotency key |
| A12 | Payment for booking 15, which does not exist (payment 7) | no FK | `FOREIGN KEY` |
| A13 | Captured differs from total (booking 2: 15000 vs 7500; booking 8: 25000 vs 21000) | overcharge or wrong amount | reconcile `SUM(captured) = totalprice` |
| A14 | Cancelled booking 9 still holds 7600, no refund | cancel flow skips refund | refund required by workflow |
| A15 | `depositpaid` true with no captured payment (7, 11) | flag set before payment confirms | derive the flag from payments |
| A16 | Payment 9 is 5 minutes older than its booking | backfilled or clock skew | ordering check (trigger) |
| A17 | Booking 9 and message 4 predate guest 8 | guest row created late or imported | FK + created_at check |
| A18 | Message from guest 99, who does not exist | no FK | `FOREIGN KEY` |
| A19 | Booking 5 created 2026-02-20, a week **after** its stay ended (02-10..02-13) | back-dated entry or import | `CHECK (created_at::date < checkout)`, or flag back-dated entries |

**Data to API (5.3)**, re-run in E3:

- **Reversed dates (like booking 3):** `POST /booking` `{"firstname":"Testy","lastname":"McQA","totalprice":111,"depositpaid":true,"bookingdates":{"checkin":"2026-12-25","checkout":"2026-12-20"}}` -> **200** `{"bookingid":<id>,"booking":{...,"bookingdates":{"checkin":"2026-12-25","checkout":"2026-12-20"}}}`. Restful-booker lets you create it.
- **Zero-night stay (like booking 4):** the same body with checkin = checkout = 2026-12-20 -> **200**, stored (V13).
- Restful-booker has no rooms or payments, so the orphan and payment problems cannot be recreated there. The website API does accept an orphan room (BUG-07).
