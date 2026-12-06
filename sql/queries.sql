-- Run setup.sql first (PostgreSQL). "Now" = 2026-03-01 00:00.
-- ============ PART 5.1 REQUIRED QUERIES ============

-- Q1. Every room with its confirmed-booking count and total booked value, 0 when none.
-- LEFT JOIN with the status filter in ON (not WHERE) keeps rooms with no bookings; LOWER() also counts booking 8 whose status is 'Confirmed'.
SELECT r.id, r.room_number, r.room_type,
       COUNT(b.id) AS confirmed_bookings,
       COALESCE(SUM(b.totalprice),0) AS total_booked_value
FROM rooms r
LEFT JOIN bookings b ON b.room_id = r.id AND LOWER(TRIM(b.status)) = 'confirmed'
GROUP BY r.id, r.room_number, r.room_type
ORDER BY r.id;

-- Q2. Guests with more than one booking (all statuses), via GROUP BY + HAVING.
-- Counts per guest_id; note guests 1 and 4 are the same person (see audit A3), so per-person the count would be higher.
SELECT g.id, g.firstname, g.lastname, COUNT(b.id) AS bookings
FROM guests g JOIN bookings b ON b.guest_id = g.id
GROUP BY g.id, g.firstname, g.lastname
HAVING COUNT(b.id) > 1
ORDER BY g.id;

-- Q3. Rooms free for every night 2026-03-12 .. morning of 2026-03-14 (nights of the 12th and 13th).
-- A room is blocked by a non-cancelled booking when checkin < 03-14 AND checkout > 03-12 (strict >, so a guest checking out on the 12th frees it).
SELECT r.id, r.room_number, r.room_type
FROM rooms r
WHERE NOT EXISTS (
  SELECT 1 FROM bookings b
  WHERE b.room_id = r.id AND LOWER(b.status) <> 'cancelled'
    AND b.checkin < DATE '2026-03-14' AND b.checkout > DATE '2026-03-12')
ORDER BY r.id;

-- Q4. Nights booked per room in March 2026 (non-cancelled, valid date ranges only).
-- The CASE guards rooms with no joined row (GREATEST/LEAST ignore NULLs in Postgres and would otherwise yield 31). Each stay is clipped to [2026-03-01, 2026-04-01) with GREATEST/LEAST; checkout night is not counted; rooms with none show 0. Room 101 (id 1) shows 7 because its two overlapping bookings (A9) are both counted.
SELECT r.id, r.room_number,
       COALESCE(SUM(CASE WHEN b.id IS NULL THEN 0 ELSE GREATEST(LEAST(b.checkout, DATE '2026-04-01') - GREATEST(b.checkin, DATE '2026-03-01'), 0) END),0) AS march_nights
FROM rooms r
LEFT JOIN bookings b ON b.room_id = r.id AND LOWER(b.status) <> 'cancelled' AND b.checkout > b.checkin
GROUP BY r.id, r.room_number
ORDER BY r.id;

-- ============ PART 5.2 DATA AUDIT ============

-- A1. Duplicate room numbers (room_number '101' used by rooms 1 and 6).
SELECT room_number, COUNT(*) AS n, ARRAY_AGG(id ORDER BY id) AS room_ids FROM rooms GROUP BY room_number HAVING COUNT(*) > 1;

-- A2. Rooms with NULL or zero price (rooms 5 and 7) - they would sell for free or break totals.
SELECT id, room_number, price_per_night FROM rooms WHERE price_per_night IS NULL OR price_per_night <= 0;

-- A3. Duplicate guests (same name + phone, emails equal ignoring case: guests 1 and 4).
SELECT LOWER(email) AS email_ci, ARRAY_AGG(id) AS guest_ids FROM guests GROUP BY LOWER(email) HAVING COUNT(*) > 1;

-- A4. Invalid email (guest 5 has no '@').
SELECT id, email FROM guests WHERE email !~ '^[^@\s]+@[^@\s]+\.[^@\s]+$';

-- A5. Missing contact phone (guest 3).
SELECT id, firstname, lastname FROM guests WHERE phone IS NULL OR phone = '';

-- A6. Bookings whose checkout is not after checkin (booking 3 reversed, booking 4 zero nights).
SELECT id, room_id, checkin, checkout, totalprice, (checkout - checkin) AS nights FROM bookings WHERE checkout <= checkin;

-- A7. Orphan foreign keys in bookings (booking 6 -> room 9, booking 7 -> guest 42).
SELECT b.id, b.room_id, b.guest_id,
       (r.id IS NULL) AS room_missing, (g.id IS NULL) AS guest_missing
FROM bookings b LEFT JOIN rooms r ON r.id = b.room_id LEFT JOIN guests g ON g.id = b.guest_id
WHERE r.id IS NULL OR g.id IS NULL;

-- A8. Inconsistent status values (booking 8 'Confirmed' vs 'confirmed').
SELECT status, COUNT(*) FROM bookings GROUP BY status ORDER BY status;

-- A9. Double bookings: two non-cancelled bookings overlapping on the same room (bookings 1 and 2 on room 1, 12-14 Mar).
SELECT a.id AS booking_a, b.id AS booking_b, a.room_id, a.checkin, a.checkout, b.checkin AS b_checkin, b.checkout AS b_checkout
FROM bookings a JOIN bookings b ON a.room_id = b.room_id AND a.id < b.id
 AND a.checkin < b.checkout AND b.checkin < a.checkout
WHERE LOWER(a.status) <> 'cancelled' AND LOWER(b.status) <> 'cancelled';

-- A10. totalprice does not equal nights x room price (booking 4 and 8 and 3).
SELECT b.id, b.totalprice, (b.checkout - b.checkin) * r.price_per_night AS expected
FROM bookings b JOIN rooms r ON r.id = b.room_id
WHERE b.totalprice <> (b.checkout - b.checkin) * r.price_per_night;

-- A11. Duplicate captured charge for the same booking and amount at the same time (payments 2 and 3 -> double charge of 7500).
SELECT booking_id, amount, paid_at, COUNT(*) AS n, ARRAY_AGG(id) AS payment_ids
FROM payments WHERE status = 'captured' GROUP BY booking_id, amount, paid_at HAVING COUNT(*) > 1;

-- A12. Payments pointing at a booking that does not exist (payment 7 -> booking 15).
SELECT p.id, p.booking_id, p.amount FROM payments p LEFT JOIN bookings b ON b.id = p.booking_id WHERE b.id IS NULL;

-- A13. Captured total differs from booking total (booking 2 charged 15000 vs 7500; booking 8 charged 25000 vs 21000).
SELECT b.id, b.totalprice, SUM(p.amount) AS captured
FROM bookings b JOIN payments p ON p.booking_id = b.id AND p.status = 'captured'
GROUP BY b.id, b.totalprice HAVING SUM(p.amount) <> b.totalprice;

-- A14. Cancelled booking still holding captured money with no refund row (booking 9, 7600).
SELECT b.id, b.status, p.id AS payment_id, p.amount FROM bookings b JOIN payments p ON p.booking_id = b.id
WHERE LOWER(b.status) = 'cancelled' AND p.status = 'captured'
  AND NOT EXISTS (SELECT 1 FROM payments r WHERE r.booking_id = b.id AND r.kind = 'refund');

-- A15. depositpaid = TRUE but no captured payment (booking 7 none, booking 11 payment failed).
SELECT b.id, b.depositpaid FROM bookings b
WHERE b.depositpaid AND NOT EXISTS (SELECT 1 FROM payments p WHERE p.booking_id = b.id AND p.status = 'captured');

-- A16. Payment timestamp earlier than the booking creation (payment 9 at 08:40, booking 6 created 08:45).
SELECT p.id, p.booking_id, p.paid_at, b.created_at FROM payments p JOIN bookings b ON b.id = p.booking_id WHERE p.paid_at < b.created_at;

-- A17. Records created before the guest existed (booking 9 and message 4 for guest 8, who joined 2026-02-25).
SELECT 'booking' AS kind, b.id, b.created_at, g.created_at AS guest_created FROM bookings b JOIN guests g ON g.id = b.guest_id WHERE b.created_at::date < g.created_at
UNION ALL
SELECT 'message', m.id, m.created_at, g.created_at FROM messages m JOIN guests g ON g.id = m.guest_id WHERE m.created_at::date < g.created_at;

-- A18. Messages from a guest that does not exist (message 3 'Refund request', guest 99, unread).
SELECT m.id, m.guest_id, m.subject, m.is_read FROM messages m LEFT JOIN guests g ON g.id = m.guest_id WHERE g.id IS NULL;

-- A19. Booking created after the stay had already ended (booking 5: stay 02-10..02-13, created 02-20) - back-dated or imported record.
SELECT id, room_id, checkin, checkout, created_at FROM bookings WHERE created_at::date >= checkout;

-- ============ PART 5.4 (bug report is in report/report.md, BUG-09) ============
-- Evidence query = A9 above.

-- ============ PART 5.3 (data -> API) ============
-- See evidence/api-evidence.md: V02 (checkout before checkin, same as booking 3) and V13 (zero-night stay, same as booking 4) are both accepted by Restful-booker with HTTP 200.
