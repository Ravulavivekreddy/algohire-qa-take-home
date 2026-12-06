# API evidence (real runs)
Date: 6 Dec 2026, ~17:00-18:30 IST. Environment E1: Windows 11 Home, Chromium-based browser (Claude desktop app's built-in browser), `fetch()` same-origin. Tokens redacted. Data made up. Re-runs in Postman/Newman (E3) are listed at the end.
Columns: ID | Method | Request | Status | ms | Result

## restful-booker.herokuapp.com

| ID | Method | Request | Status | ms | Result |
|---|---|---|---|---|---|
| A01 | GET | /ping | 201 | 300 | Created |
| A02 | POST | /auth (valid) | 200 | 228 | {"token":"<redacted>"} |
| A03 | POST | /auth (wrong pw) | 200 | 231 | {"reason":"Bad credentials"} |
| A04 | POST | /auth (empty {}) | 200 | 265 | {"reason":"Bad credentials"} |
| A05 | POST | /auth (no content-type) | 200 | 272 | {"reason":"Bad credentials"} |
| A06 | GET | /auth | 404 | 294 | Not Found |
| A07 | GET | /booking | 200 | 463 | [{"bookingid":1},...] |
| A08 | GET | /booking?firstname=Sally&lastname=Brown | 200 | 326 | [] |
| A09 | GET | /booking?checkin=notadate | 500 | 320 | Internal Server Error |
| A10-12 | GET | /booking/0, /abc, /99999999 | 404 | 238-320 | Not Found |
| C01 | POST | /booking (valid) | 200 | 249 | bookingid + echoed booking |
| C02 | GET | /booking/{id} | 200 | 230 | body equals created |
| C03 | PUT | no auth | 403 | 358 | Forbidden |
| C04 | PUT | bad cookie token | 403 | 272 | Forbidden |
| C05 | PUT | cookie token | 200 | 368 | firstname Updated |
| C06 | PUT | Basic admin | 200 | 266 | firstname ViaBasic |
| C07 | PUT | Basic wrong pw | 403 | 373 | Forbidden |
| C08 | PUT | Authorization: Bearer <token> | 403 | 241 | Forbidden |
| C09 | PUT | partial body {firstname} | 400 | 240 | Bad Request |
| C10 | PATCH | cookie token lastname | 200 | 320 | lastname Patched, others kept |
| C11 | PATCH | no auth | 403 | 321 | Forbidden |
| C13 | DELETE | no auth | 403 | 329 | Forbidden |
| C14 | DELETE | Basic | 201 | 241 | Created |
| C15 | GET | deleted id | 404 | 235 | Not Found |
| C16 | DELETE | deleted id | 405 | 246 | Method Not Allowed (expected 404) |
| C17 | PUT | deleted id | 405 | 261 | Method Not Allowed (expected 404) |
| V01 | POST | totalprice -500 | 200 | 248 | stored -500 |
| V02 | POST | checkin 2026-12-25 checkout 2026-12-20 | 200 | 229 | stored (BUG-01) |
| V03 | POST | missing lastname | 500 | 231 | Internal Server Error |
| V04 | POST | empty firstname/lastname | 200 | 229 | stored empty strings |
| V05 | POST | totalprice "abc" | 200 | 242 | stored totalprice:null |
| V06 | POST | checkin "2026-13-45" | 200 | 245 | stored "0NaN-aN-aN" |
| V07 | POST | depositpaid "maybe" | 200 | 294 | coerced true |
| V08 | POST | extra field isAdmin | 200 | 243 | ignored |
| V09 | POST | firstname 5000 chars | 200 | 232 | stored |
| V10 | POST | malformed JSON | 400 | 229 | Bad Request |
| V11 | POST | XML body text/xml | 200 | 254 | accepted, JSON response |
| V12 | POST | <script> and quote chars in names | 200 | 234 | stored verbatim |
| V13 | POST | checkin = checkout | 200 | 234 | stored zero-night stay |
| V14 | POST | totalprice 99.99 | 200 | 229 | stored 99 (truncated) |
| V15 | POST | no Content-Type | 500 | 238 | Internal Server Error |
| V16 | POST | form-urlencoded | 200 | 236 | accepted |
| F02 | GET | Accept: application/xml | 200 | 238 | XML body |
| F03 | GET | Accept: text/foo | 418 | 242 | I'm a Teapot |
| F04 | OPTIONS | /booking | 200 | 262 | GET, HEAD, POST |

Cleanup: 12 of 13 bookings I created were deleted via DELETE (Basic auth).

## automationintesting.online (hosted platform)
Only the public booking endpoints were used. Note: the browser's booking form posts to `/ui-api/booking` (front-end proxy); these calls replay the same body against `/api/booking`. My test bookings 6, 7 and 8 were later removed by the site's own data reset (checked in the admin Report calendar, screenshot `S2-02`).

| ID | Method | Request | Status | ms | Result |
|---|---|---|---|---|---|
| W01 | POST | /api/booking valid room 3 | 201 | 359 | bookingid 6 |
| W02 | POST | overlap same room | 409 | 282 | (empty body) |
| W03 | POST | checkout before checkin | 409 | 272 | (empty body) |
| W04 | POST | past dates 2020-01-01..03 | 201 | 278 | stored (BUG-06) |
| W05 | POST | phone "123" | 400 | 327 | BAD_REQUEST + Java validation text |
| W06 | POST | email "nope" | 400 | 312 | BAD_REQUEST + Java validation text |
| W07 | POST | roomid 9999 | 201 | 369 | stored (BUG-07) |
| W08 | POST | same-day stay | 409 | 294 | (empty body) |
| W09 | GET | /api/booking/summary?roomid=3 | 200 | 320 | list incl. my test bookings |

## Re-runs, 6 Dec 2026 evening (E3: Postman 12.39.6, Newman 6, Windows 11)

| ID | What | Result |
|---|---|---|
| R1 | Postman Runner, folder "Chained flow" (7 requests) | 18/18 checks passed (screenshot `API_chained-flow_postman-18-of-18-passed.png`) |
| R2 | Newman, folders "Chained flow" + "Negative, edge and auth" (22 requests, 35 assertions) | 30 pass; 5 fail on purpose: BUG-01, BUG-02, BUG-03 x2, BUG-04 |
| R3 | Newman, folder "Website vs its own API" (3 requests) | W-1 valid 201 pass; W-2 past dates 201 (BUG-06); W-3 roomid 9999 201 (BUG-07) |
| R4 | Cookie token sent to public `GET /booking/1` and `POST /booking` | 200 and 200: the token is ignored on public endpoints (test booking deleted afterwards, 201) |
| R5 | `node --test automation/` | AUTO-1 and AUTO-2 pass; AUTO-3 reported as `todo`, fails 200 != 400 (BUG-01) |
