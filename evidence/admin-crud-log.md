# Session 2, part 2 - admin create / edit / delete (real runs)
Date: 6 Dec 2026, 19:21-19:31 IST. Environment E5 (Chromium-based built-in browser, network and console panes). Logged in as admin; the login was typed by hand and no credentials are stored here. All data made up. The demo is shared and resets itself, and other testers were active at the same time.

| ID | Time | Action | Result | Verdict |
|---|---|---|---|---|
| AD-01 | 19:21 | Admin > Rooms: create room `301`, Single, not accessible, price `90`, WiFi | Row appears in the admin list; `GET /api/room` returns `{"roomName":"301","roomPrice":90,"roomid":4,...}`; default image is `https://www.mwtestconsultancy.co.uk/img/room1.jpg` | TC-19 PASS (admin + API) |
| AD-02 | 19:22 | Reload public home `/` | "Our Rooms" shows only Single, Double, Suite; 3 cards, 3 "Book now" links (`/reservation/1..3`). `/ui-api/room` and `/api/room` both return 4 rooms; `GET /api/room?checkin=2027-02-15&checkout=2027-02-17` also lists 301 | **FAIL: BUG-16** |
| AD-03 | 19:22 | `/admin/room/4` > Edit > price `90` -> `120` > Update | Admin shows "Room price: 120"; `GET /api/room/4` -> `roomPrice: 120` | TC-20 PASS |
| AD-04 | 19:23 | Guest page `/reservation/4?checkin=2027-02-15&checkout=2027-02-17` | "GBP 120 per night", summary GBP 120 x 2 + 25 + 15 = GBP 280. Room image `mwtestconsultancy.co.uk/img/room1.jpg` -> 404 | TC-31 PASS for the booking page; BUG-11 reproduced |
| AD-05 | 19:23 | Book room 301 as `Roomtest Tester` through the form | 201, bookingid 5 | setup for delete |
| AD-06 | 19:24 | Admin room list | Room 301 already gone (removed by the site reset or another tester, not by me). `GET /api/room/4` -> **500** `Internal Server Error`; `GET /api/booking?roomid=4` still returns bookings 4 (another tester's) and 5 (mine) | **FAIL: BUG-17** (orphans, 500) |
| AD-07 | 19:24 | Create room `302`, price `95` | It gets **roomid 4 again**. `/admin/room/4` shows "Room: 302" with the old bookings `ttt ttt` and `Roomtest Tester`; Roomtest's price now shows **190** (95 x 2), but it was booked at 120 x 2. `GET /api/report/room/4` blocks 2026-12-06..07 and 2027-02-15..17 | **FAIL: BUG-17** |
| AD-08 | 19:25 | Click the x on room 302 | Deleted at once, **no confirmation**. Gone from admin, `/api/room` and the site | TC-32 PASS (listing) |
| AD-09 | 19:25 | After the delete: `GET /api/booking?roomid=4`; `GET /api/room/4`; `POST /api/booking` with `roomid: 4` | 3 bookings still stored for the deleted room; room -> 500; new booking `Ghost Tester` -> **201** | **FAIL: BUG-17** (and BUG-07) |
| AD-10 | 19:26 | Public contact form: name `QA Msgtest`, subject `QA test S3 msg` | 200 `{"success":true}`, "Thanks for getting in touch QA Msgtest!" | PASS |
| AD-11 | 19:26 | Admin > Messages: open my message | Dialog shows all fields correctly; message becomes `read: true`, row no longer bold. The dialog's accessible name is "onRequestClose Example" | TC-22 read PASS; a11y note |
| AD-12 | 19:26 | Click the x on my message (twice) | `DELETE /ui-api/message/22` -> **500** `{"error":"Failed to delete message"}` both times; message stays; no error on screen | **FAIL: BUG-18** |
| AD-13 | 19:30 | Admin login with user `admin` and a made-up wrong password (typed by hand) | `POST /ui-api/auth/login` -> **401** `{"error":"Invalid credentials"}`; red alert box (`role="alert"`), password field masked, stays on login, no access. Message does not reveal which field is wrong. The `token` cookie is readable from JavaScript (not HttpOnly) | TC-18 PASS; security note |

Only my own message was opened and deleted. Other testers' messages and bookings were not touched. Their names are not copied here, apart from `ttt ttt`, which shows in the AD-07 screenshot.
Screenshots: `S2-03_TC-19_admin-room-301-created.jpg`, `S2-04_BUG-16_home-page-lists-only-3-rooms.jpg`, `S2-05_BUG-17_new-room-302-inherits-old-bookings.jpg`, `S2-06_TC-18_wrong-password-invalid-credentials.jpg`.
