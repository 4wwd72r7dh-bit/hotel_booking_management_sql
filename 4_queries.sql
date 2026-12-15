USE hotel_reservation_db;
SET @today = '2026-12-15';


-- #####################################################################
-- PART 1 - DATA INSERTION
-- #####################################################################

-- 1.1  Register a new guest
INSERT INTO guests (first_name, last_name, email, phone, country)
VALUES ('Hela', 'Stanikzay', 'hela.stanikzay@example.com', '+49 30 5550112', 'Iran');
SET @new_guest_id = LAST_INSERT_ID();

SELECT * FROM guests WHERE guest_id = @new_guest_id;

-- 1.2  Create a complete reservation as ONE transaction:
--      booking -> room (price copied from room_types) -> deposit payment.
--      If any step fails, nothing is saved.
START TRANSACTION;

INSERT INTO bookings (guest_id, check_in_date, check_out_date, num_guests, status)
VALUES (@new_guest_id, '2027-01-10', '2027-01-13', 1, 'confirmed');
SET @new_booking_id = LAST_INSERT_ID();

INSERT INTO booking_rooms (booking_id, room_id, rate_per_night)
SELECT @new_booking_id, r.room_id, rt.price_per_night
FROM rooms r
JOIN room_types rt ON rt.room_type_id = r.room_type_id
WHERE r.room_number = '101';

INSERT INTO payments (booking_id, amount, payment_method, payment_status, payment_date)
VALUES (@new_booking_id, 80.00, 'credit_card', 'completed', '2026-12-05 15:00:00');

COMMIT;

SELECT * FROM v_booking_financials WHERE booking_id = @new_booking_id;


-- #####################################################################
-- PART 2 - UPDATES
-- #####################################################################

-- 2.1  Confirm a pending booking
UPDATE bookings
SET    status = 'confirmed'
WHERE  booking_id = 10;

-- 2.2  Correct a guest's phone number
UPDATE guests
SET    phone = '+49 30 5559999'
WHERE  email = 'mustafa.nasiri@example.com';

-- 2.3  Raise the price of Deluxe Double rooms by 5 %.
--      Existing bookings keep their old rate (stored in booking_rooms).
UPDATE room_types
SET    price_per_night = ROUND(price_per_night * 1.05, 2)
WHERE  type_name = 'Deluxe Double';

SELECT rt.type_name,
       rt.price_per_night AS new_price,
       br.rate_per_night  AS rate_on_booking_9
FROM   room_types rt
JOIN   rooms r          ON r.room_type_id = rt.room_type_id
JOIN   booking_rooms br ON br.room_id = r.room_id
WHERE  br.booking_id = 9;

-- 2.4  Renovation of room 301 is finished: put it back into service
UPDATE rooms
SET    status = 'active'
WHERE  room_number = '301';


-- #####################################################################
-- PART 3 - DELETIONS
-- #####################################################################

-- 3.1  Remove cancelled bookings that never received any payment.
--      ON DELETE CASCADE removes their rows in booking_rooms automatically.
--      (Booking 11 is cancelled too, but it has a refund record, so it stays.)
SELECT booking_id, status FROM bookings WHERE booking_id IN (11, 14);

DELETE FROM bookings
WHERE  status = 'cancelled'
  AND  NOT EXISTS (SELECT 1 FROM payments p WHERE p.booking_id = bookings.booking_id);

SELECT booking_id, status FROM bookings WHERE booking_id IN (11, 14);
SELECT * FROM booking_rooms WHERE booking_id = 14;      -- empty: cascade worked

-- 3.2  Remove a duplicate guest record that was created by mistake
INSERT INTO guests (first_name, last_name, email, country)
VALUES ('Test', 'Duplicate', 'test.duplicate@example.com', 'Germany');

DELETE FROM guests WHERE email = 'test.duplicate@example.com';


-- #####################################################################
-- PART 4 - AGGREGATIONS
-- #####################################################################

-- 4.1  Number of bookings per status
SELECT status, COUNT(*) AS bookings
FROM   bookings
GROUP  BY status
ORDER  BY bookings DESC;

-- 4.2  Revenue received per month (completed payments only)
SELECT DATE_FORMAT(payment_date, '%Y-%m') AS month,
       COUNT(*)                           AS payments_received,
       SUM(amount)                        AS revenue
FROM   payments
WHERE  payment_status = 'completed'
GROUP  BY month
ORDER  BY month;

-- 4.3  Booked revenue and room-nights per room type
SELECT rt.type_name,
       COUNT(*)                                                         AS rooms_booked,
       SUM(DATEDIFF(b.check_out_date, b.check_in_date))                 AS room_nights_sold,
       SUM(br.rate_per_night * DATEDIFF(b.check_out_date, b.check_in_date)) AS booked_revenue
FROM   booking_rooms br
JOIN   bookings   b  ON b.booking_id    = br.booking_id
JOIN   rooms      r  ON r.room_id       = br.room_id
JOIN   room_types rt ON rt.room_type_id = r.room_type_id
WHERE  b.status <> 'cancelled'
GROUP  BY rt.room_type_id, rt.type_name
ORDER  BY booked_revenue DESC;

-- 4.4  Average stay length and average booking value
SELECT ROUND(AVG(nights), 2)       AS avg_nights,
       ROUND(AVG(total_amount), 2) AS avg_booking_value,
       MAX(total_amount)           AS largest_booking
FROM   v_booking_financials
WHERE  status <> 'cancelled';

-- 4.5  Payment methods: how often used and share of revenue
SELECT payment_method,
       COUNT(*)    AS payments,
       SUM(amount) AS total_amount,
       ROUND(100 * SUM(amount) /
             (SELECT SUM(amount) FROM payments WHERE payment_status = 'completed'), 1) AS pct_of_revenue
FROM   payments
WHERE  payment_status = 'completed'
GROUP  BY payment_method
ORDER  BY total_amount DESC;

-- 4.6  Occupancy rate for December 2026
--      = room-nights sold in the month / (active rooms x days in month)
SET @month_start = STR_TO_DATE('2026-12-01', '%Y-%m-%d');
SET @month_end   = STR_TO_DATE('2027-01-01', '%Y-%m-%d');   -- first day AFTER the month

SELECT SUM(GREATEST(0, DATEDIFF(LEAST(b.check_out_date, @month_end),
                                GREATEST(b.check_in_date, @month_start)))) AS room_nights_sold,
       (SELECT COUNT(*) FROM rooms WHERE status = 'active')
         * DATEDIFF(@month_end, @month_start)                              AS room_nights_available,
       ROUND(100 * SUM(GREATEST(0, DATEDIFF(LEAST(b.check_out_date, @month_end),
                                            GREATEST(b.check_in_date, @month_start))))
             / ((SELECT COUNT(*) FROM rooms WHERE status = 'active')
                * DATEDIFF(@month_end, @month_start)), 1)                  AS occupancy_pct
FROM   booking_rooms br
JOIN   bookings b ON b.booking_id = br.booking_id
WHERE  b.status <> 'cancelled'
  AND  b.check_in_date  < @month_end
  AND  b.check_out_date > @month_start;


-- #####################################################################
-- PART 5 - JOINS
-- #####################################################################

-- 5.1  Full reservation list (INNER JOIN across 5 tables)
SELECT b.booking_id,
       CONCAT(g.first_name, ' ', g.last_name) AS guest,
       r.room_number,
       rt.type_name,
       b.check_in_date,
       b.check_out_date,
       DATEDIFF(b.check_out_date, b.check_in_date)                  AS nights,
       br.rate_per_night,
       br.rate_per_night * DATEDIFF(b.check_out_date, b.check_in_date) AS room_total,
       b.status
FROM   bookings b
JOIN   guests        g  ON g.guest_id      = b.guest_id
JOIN   booking_rooms br ON br.booking_id   = b.booking_id
JOIN   rooms         r  ON r.room_id       = br.room_id
JOIN   room_types    rt ON rt.room_type_id = r.room_type_id
ORDER  BY b.check_in_date, b.booking_id;

-- 5.2  Rooms that are FREE for a requested stay (anti-join with NOT EXISTS)
SET @want_in  = '2026-12-12';
SET @want_out = '2026-12-16';

SELECT r.room_number, rt.type_name, rt.max_occupancy, rt.price_per_night
FROM   rooms r
JOIN   room_types rt ON rt.room_type_id = r.room_type_id
WHERE  r.status = 'active'
  AND  NOT EXISTS (SELECT 1
                   FROM   booking_rooms br
                   JOIN   bookings b ON b.booking_id = br.booking_id
                   WHERE  br.room_id = r.room_id
                     AND  b.status <> 'cancelled'
                     AND  b.check_in_date  < @want_out
                     AND  b.check_out_date > @want_in)
ORDER  BY rt.price_per_night, r.room_number;

-- 5.3  Guests who are registered but have never booked (LEFT JOIN ... IS NULL)
SELECT g.guest_id, g.first_name, g.last_name, g.country
FROM   guests g
LEFT   JOIN bookings b ON b.guest_id = g.guest_id
WHERE  b.booking_id IS NULL;

-- 5.4  Who is in the hotel today, and in which rooms?
SELECT b.booking_id,
       CONCAT(g.first_name, ' ', g.last_name)                          AS guest,
       GROUP_CONCAT(r.room_number ORDER BY r.room_number SEPARATOR ', ') AS rooms,
       b.check_in_date,
       b.check_out_date
FROM   bookings b
JOIN   guests        g  ON g.guest_id    = b.guest_id
JOIN   booking_rooms br ON br.booking_id = b.booking_id
JOIN   rooms         r  ON r.room_id     = br.room_id
WHERE  b.status = 'checked_in'
  AND  b.check_in_date  <= @today
  AND  b.check_out_date >  @today
GROUP  BY b.booking_id, g.first_name, g.last_name, b.check_in_date, b.check_out_date;

-- 5.5  Arrivals in the next 30 days
SET @horizon = DATE_ADD(@today, INTERVAL 30 DAY);

SELECT b.check_in_date,
       b.booking_id,
       CONCAT(g.first_name, ' ', g.last_name)                          AS guest,
       GROUP_CONCAT(r.room_number ORDER BY r.room_number SEPARATOR ', ') AS rooms,
       b.num_guests
FROM   bookings b
JOIN   guests        g  ON g.guest_id    = b.guest_id
JOIN   booking_rooms br ON br.booking_id = b.booking_id
JOIN   rooms         r  ON r.room_id     = br.room_id
WHERE  b.status = 'confirmed'
  AND  b.check_in_date BETWEEN @today AND @horizon
GROUP  BY b.check_in_date, b.booking_id, g.first_name, g.last_name, b.num_guests
ORDER  BY b.check_in_date;

-- 5.6  Outstanding balances (uses the view; cancelled bookings have balance 0)
SELECT booking_id, guest_name, status, check_in_date,
       total_amount, amount_paid, balance_due
FROM   v_booking_financials
WHERE  balance_due > 0
ORDER  BY check_in_date;


-- #####################################################################
-- PART 6 - SUBQUERIES, CTE, WINDOW FUNCTION
-- #####################################################################

-- 6.1  Top guests by money paid, ranked (CTE + RANK() window function)
WITH guest_spend AS (
    SELECT g.guest_id,
           CONCAT(g.first_name, ' ', g.last_name) AS guest_name,
           g.country,
           COALESCE(SUM(p.amount), 0)             AS total_paid
    FROM   guests g
    LEFT   JOIN bookings b ON b.guest_id   = g.guest_id
    LEFT   JOIN payments p ON p.booking_id = b.booking_id
                          AND p.payment_status = 'completed'
    GROUP  BY g.guest_id, g.first_name, g.last_name, g.country
)
SELECT RANK() OVER (ORDER BY total_paid DESC) AS spend_rank,
       guest_name,
       country,
       total_paid
FROM   guest_spend
ORDER  BY spend_rank, guest_name
LIMIT  5;

-- 6.2  Guests who booked more than once (derived table + HAVING)
SELECT g.guest_id, CONCAT(g.first_name, ' ', g.last_name) AS guest_name, t.total_bookings
FROM   guests g
JOIN  (SELECT guest_id, COUNT(*) AS total_bookings
       FROM   bookings
       WHERE  status <> 'cancelled'
       GROUP  BY guest_id
       HAVING COUNT(*) > 1) t ON t.guest_id = g.guest_id;

-- 6.3  Rooms that have never been booked (NOT IN subquery)
SELECT room_number, floor_number, status
FROM   rooms
WHERE  room_id NOT IN (SELECT room_id FROM booking_rooms);

-- 6.4  Bookings whose total is above the average booking total
SELECT booking_id, guest_name, total_amount
FROM   v_booking_financials
WHERE  status <> 'cancelled'
  AND  total_amount > (SELECT AVG(total_amount)
                       FROM   v_booking_financials
                       WHERE  status <> 'cancelled')
ORDER  BY total_amount DESC;
