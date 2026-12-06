# Automation (bonus)
Three API tests in Node 18+ (no dependencies), using `node:test`.
- AUTO-1 booking lifecycle with assertions on status, body, header and response time (TC-11)
- AUTO-2 PUT/DELETE reject missing or bad credentials (TC-35)
- AUTO-3 reversed dates must be rejected (TC-14); marked `todo` because it documents defect BUG-01

Run: `RB_USER=<user> RB_PASS=<pass> node --test automation/` (credentials are read from env vars, never stored; the public credentials are in the Restful-booker docs).
Tests create their own bookings and delete them in `finally`. Status (run 6 Dec 2026): AUTO-1 and AUTO-2 pass; AUTO-3 reports as `todo` and fails with 200 != 400, confirming BUG-01 live.
Also see `api/collection.json` for the Postman/Newman version: `newman run api/collection.json -e api/environment.json --env-var username=<user> --env-var password=<pass> --env-var basicToken=<base64 user:pass>`.
Newman result (6 Dec 2026): "Chained flow" + "Negative, edge and auth" = 22 requests, 35 assertions, 30 pass; the 5 failures are the intentional defect checks (BUG-01, BUG-02, BUG-03 x2, BUG-04), each named "EXPECTED x, actual y". "Website vs its own API" (3 requests) proves BUG-06 and BUG-07 the same way.
