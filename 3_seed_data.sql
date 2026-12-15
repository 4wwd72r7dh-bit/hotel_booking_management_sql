USE hotel_reservation_db;

INSERT INTO room_types (type_name, description, max_occupancy, price_per_night) VALUES
('Standard Single', 'Compact room with a single bed and work desk',        1,  80.00),
('Standard Double', 'Double bed, city view, private bathroom',             2, 110.00),
('Deluxe Double',   'Larger room with king bed, sofa and minibar',         3, 160.00),
('Family Room',     'Two double beds, ideal for families of up to four',   4, 200.00),
('Executive Suite', 'Separate living area, king bed, panoramic view',      4, 320.00);

INSERT INTO rooms (room_number, floor_number, room_type_id, status) VALUES
('101', 1, 1, 'active'),        -- id 1  Standard Single
('102', 1, 1, 'active'),        -- id 2  Standard Single
('103', 1, 2, 'active'),        -- id 3  Standard Double
('104', 1, 2, 'active'),        -- id 4  Standard Double
('201', 2, 2, 'active'),        -- id 5  Standard Double
('202', 2, 3, 'active'),        -- id 6  Deluxe Double
('203', 2, 3, 'active'),        -- id 7  Deluxe Double
('204', 2, 4, 'active'),        -- id 8  Family Room
('301', 3, 3, 'maintenance'),   -- id 9  Deluxe Double (being renovated)
('302', 3, 4, 'active'),        -- id 10 Family Room
('401', 4, 5, 'active'),        -- id 11 Executive Suite
('402', 4, 5, 'active');        -- id 12 Executive Suite


INSERT INTO guests (first_name, last_name, email, phone, country, created_at) VALUES
('Mustafa',   'Nasiri', 'mustafa.nasiri@example.com',  '+49 30 5550101',  'Aghanistan',        '2026-06-12 10:00:00'),
('Elias',   'Hassan',  'elias.hassan@example.com',   '+20 2 5550102',   'Egypt',          '2026-09-03 11:15:00'),
('Babu',  'Abhinav',   'babu.abhinav@example.com',   '+39 06 5550103',  'India',          '2026-10-21 09:30:00'),
('Don',  'Carter',  'don.carter@example.com',  '+44 20 5550104',  'United Kingdom', '2026-11-02 16:45:00'),
('Jackie',    'Chan',     'jackie.chan@example.com',       '+86 10 5550105',  'China',          '2026-11-20 08:20:00'),
('Tom',  'Cruise',  'tom.cruise@example.com',  '+33 1 5550106',   'America',         '2026-11-25 19:05:00'),
('Ali',  'Khan',    'ali.khan@example.com',    '+92 21 5550107',  'Pakistan',       '2026-11-26 12:40:00'),
('Cristiano', 'Ronaldo',   'cristiano.ronaldo@example.com',  '+420 2 5550108',  'Portugal', '2026-11-27 14:10:00'),
('Muhammed',  'Ali', 'muhammed.ali@example.com', '+1 212 5550109',  'USA',            '2026-12-01 09:00:00'),
('Khabib', 'Mcgreggor',  'khabib.mcgreggor@example.com', '+351 21 5550110', 'Russia',       '2026-11-28 17:30:00'),
('Tomas',  'Shelby',    'tomas.shelby@example.com',    '+46 8 5550111',   'England',         '2026-12-01 20:00:00');

-- ---------------------------------------------------------------------
-- bookings  (ids 1-14)
-- Booking 11 is cancelled and overlaps booking 7 on the same room (203):
-- this is allowed because cancelled bookings do not block a room.
-- ---------------------------------------------------------------------
INSERT INTO bookings (guest_id, check_in_date, check_out_date, num_guests, status, created_at) VALUES
(1,  '2026-11-10', '2026-11-13', 2, 'checked_out', '2026-10-20 09:12:00'),  -- 1
(2,  '2026-11-15', '2026-11-20', 1, 'checked_out', '2026-11-01 14:30:00'),  -- 2
(3,  '2026-11-22', '2026-11-25', 3, 'checked_out', '2026-11-05 18:45:00'),  -- 3
(4,  '2026-11-28', '2026-12-02', 4, 'checked_out', '2026-11-18 10:05:00'),  -- 4
(5,  '2026-12-03', '2026-12-08', 2, 'checked_in',  '2026-11-25 20:10:00'),  -- 5
(6,  '2026-12-04', '2026-12-07', 5, 'checked_in',  '2026-11-30 08:55:00'),  -- 6 (2 rooms)
(7,  '2026-12-10', '2026-12-14', 2, 'confirmed',   '2026-11-28 12:00:00'),  -- 7
(8,  '2026-12-20', '2026-12-27', 2, 'confirmed',   '2026-12-02 11:20:00'),  -- 8
(9,  '2026-12-24', '2026-12-28', 3, 'confirmed',   '2026-12-04 17:35:00'),  -- 9
(1,  '2027-01-05', '2027-01-08', 1, 'pending',     '2026-12-05 09:40:00'),  -- 10
(3,  '2026-12-12', '2026-12-15', 2, 'cancelled',   '2026-12-01 16:00:00'),  -- 11
(10, '2026-12-31', '2027-01-03', 2, 'confirmed',   '2026-11-29 13:15:00'),  -- 12
(5,  '2027-02-14', '2027-02-17', 2, 'confirmed',   '2026-12-03 19:00:00'),  -- 13
(8,  '2027-03-01', '2027-03-04', 2, 'cancelled',   '2026-12-03 10:10:00');  -- 14

-- ---------------------------------------------------------------------
-- booking_rooms  (booking_id, room_id, rate_per_night)
-- The trigger from 02_triggers.sql validates every row inserted here.
-- ---------------------------------------------------------------------
INSERT INTO booking_rooms (booking_id, room_id, rate_per_night) VALUES
(1,  3,  110.00),   -- room 103
(2,  1,   80.00),   -- room 101
(3,  6,  160.00),   -- room 202
(4,  8,  200.00),   -- room 204
(5,  4,  110.00),   -- room 104
(6,  10, 200.00),   -- room 302  (family room + ...)
(6,  2,   80.00),   -- room 102  (... single room = 5 guests)
(7,  7,  160.00),   -- room 203
(8,  11, 320.00),   -- room 401
(9,  6,  160.00),   -- room 202
(10, 5,  110.00),   -- room 201
(11, 7,  160.00),   -- room 203  (cancelled, overlaps booking 7)
(12, 12, 320.00),   -- room 402
(13, 3,  110.00),   -- room 103
(14, 5,  110.00);   -- room 201  (cancelled)


INSERT INTO payments (booking_id, amount, payment_method, payment_status, payment_date) VALUES
(1,   330.00, 'credit_card',   'completed', '2026-11-13 10:30:00'),
(2,   400.00, 'cash',          'completed', '2026-11-20 09:15:00'),
(3,   480.00, 'paypal',        'completed', '2026-11-25 11:45:00'),
(4,   200.00, 'credit_card',   'completed', '2026-11-20 14:00:00'),  -- deposit
(4,   600.00, 'credit_card',   'completed', '2026-12-02 10:00:00'),  -- balance
(5,   275.00, 'debit_card',    'completed', '2026-12-03 15:20:00'),  -- 50% deposit
(6,   840.00, 'credit_card',   'completed', '2026-12-04 16:10:00'),
(7,   320.00, 'bank_transfer', 'completed', '2026-12-01 09:00:00'),  -- 50% deposit
(8,   500.00, 'credit_card',   'failed',    '2026-12-02 12:00:00'),  -- card declined
(8,  1120.00, 'credit_card',   'completed', '2026-12-03 12:30:00'),  -- retry, 50% deposit
(9,   160.00, 'paypal',        'completed', '2026-12-04 18:00:00'),  -- first-night deposit
(11,  160.00, 'credit_card',   'refunded',  '2026-12-03 09:00:00'),  -- booking cancelled
(12,  480.00, 'credit_card',   'completed', '2026-12-01 13:00:00');  -- 50% deposit