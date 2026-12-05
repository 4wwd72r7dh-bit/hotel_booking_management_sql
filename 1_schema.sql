-- =====================================================================
-- HOTEL RESERVATION SYSTEM  |  01_schema.sql
-- Tables (6):
--   1. guests         - people who book rooms
--   2. room_types     - categories of room with capacity and nightly price
--   3. rooms          - the physical rooms of the hotel
--   4. bookings       - one reservation made by one guest for a date range
--   5. booking_rooms  - junction table: which rooms belong to which booking
--   6. payments       - money received (or refunded) for a booking
-- =====================================================================

DROP DATABASE IF EXISTS hotel_reservation_db;
CREATE DATABASE hotel_reservation_db
    CHARACTER SET utf8mb4
    COLLATE utf8mb4_unicode_ci;
USE hotel_reservation_db;

-- ---------------------------------------------------------------------
-- 1. GUESTS
-- ---------------------------------------------------------------------
CREATE TABLE guests (
    guest_id    INT AUTO_INCREMENT PRIMARY KEY,
    first_name  VARCHAR(50)  NOT NULL,
    last_name   VARCHAR(50)  NOT NULL,
    email       VARCHAR(100) NOT NULL,
    phone       VARCHAR(25),
    country     VARCHAR(60)  NOT NULL,
    created_at  DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT uq_guests_email  UNIQUE (email),
    CONSTRAINT chk_guests_email CHECK (email LIKE '%_@_%._%')
);

-- ---------------------------------------------------------------------
-- 2. ROOM_TYPES  (price and capacity live here, not in rooms -> 3NF)
-- ---------------------------------------------------------------------
CREATE TABLE room_types (
    room_type_id     INT AUTO_INCREMENT PRIMARY KEY,
    type_name        VARCHAR(40)  NOT NULL,
    description      VARCHAR(255),
    max_occupancy    TINYINT      NOT NULL,
    price_per_night  DECIMAL(8,2) NOT NULL,
    CONSTRAINT uq_room_types_name  UNIQUE (type_name),
    CONSTRAINT chk_room_types_occ  CHECK (max_occupancy > 0),
    CONSTRAINT chk_room_types_price CHECK (price_per_night > 0)
);

-- ---------------------------------------------------------------------
-- 3. ROOMS
-- ---------------------------------------------------------------------
CREATE TABLE rooms (
    room_id       INT AUTO_INCREMENT PRIMARY KEY,
    room_number   VARCHAR(10) NOT NULL,
    floor_number  TINYINT     NOT NULL,
    room_type_id  INT         NOT NULL,
    status        VARCHAR(20) NOT NULL DEFAULT 'active',
    CONSTRAINT uq_rooms_number UNIQUE (room_number),
    CONSTRAINT chk_rooms_status CHECK (status IN ('active', 'maintenance')),
    CONSTRAINT fk_rooms_room_type
        FOREIGN KEY (room_type_id) REFERENCES room_types (room_type_id)
        ON UPDATE CASCADE ON DELETE RESTRICT
);

-- ---------------------------------------------------------------------
-- 4. BOOKINGS
-- ---------------------------------------------------------------------
CREATE TABLE bookings (
    booking_id      INT AUTO_INCREMENT PRIMARY KEY,
    guest_id        INT         NOT NULL,
    check_in_date   DATE        NOT NULL,
    check_out_date  DATE        NOT NULL,
    num_guests      TINYINT     NOT NULL,
    status          VARCHAR(20) NOT NULL DEFAULT 'pending',
    created_at      DATETIME    NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT chk_bookings_dates  CHECK (check_out_date > check_in_date),
    CONSTRAINT chk_bookings_guests CHECK (num_guests > 0),
    CONSTRAINT chk_bookings_status CHECK (status IN
        ('pending', 'confirmed', 'checked_in', 'checked_out', 'cancelled')),
    CONSTRAINT fk_bookings_guest
        FOREIGN KEY (guest_id) REFERENCES guests (guest_id)
        ON UPDATE CASCADE ON DELETE RESTRICT
);

-- ---------------------------------------------------------------------
-- 5. BOOKING_ROOMS  (many-to-many between bookings and rooms)
--    rate_per_night is a SNAPSHOT of the price when the booking was made,
--    so later price changes in room_types never alter past bookings.
-- ---------------------------------------------------------------------
CREATE TABLE booking_rooms (
    booking_id      INT          NOT NULL,
    room_id         INT          NOT NULL,
    rate_per_night  DECIMAL(8,2) NOT NULL,
    PRIMARY KEY (booking_id, room_id),
    CONSTRAINT chk_booking_rooms_rate CHECK (rate_per_night > 0),
    CONSTRAINT fk_booking_rooms_booking
        FOREIGN KEY (booking_id) REFERENCES bookings (booking_id)
        ON UPDATE CASCADE ON DELETE CASCADE,
    CONSTRAINT fk_booking_rooms_room
        FOREIGN KEY (room_id) REFERENCES rooms (room_id)
        ON UPDATE CASCADE ON DELETE RESTRICT
);

-- ---------------------------------------------------------------------
-- 6. PAYMENTS
--    A booking can have several payments (deposit + balance, retries,
--    refunds), so this is a one-to-many relationship.
-- ---------------------------------------------------------------------
CREATE TABLE payments (
    payment_id      INT AUTO_INCREMENT PRIMARY KEY,
    booking_id      INT           NOT NULL,
    amount          DECIMAL(10,2) NOT NULL,
    payment_method  VARCHAR(20)   NOT NULL,
    payment_status  VARCHAR(20)   NOT NULL DEFAULT 'completed',
    payment_date    DATETIME      NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT chk_payments_amount CHECK (amount > 0),
    CONSTRAINT chk_payments_method CHECK (payment_method IN
        ('credit_card', 'debit_card', 'paypal', 'bank_transfer', 'cash')),
    CONSTRAINT chk_payments_status CHECK (payment_status IN
        ('pending', 'completed', 'failed', 'refunded')),
    CONSTRAINT fk_payments_booking
        FOREIGN KEY (booking_id) REFERENCES bookings (booking_id)
        ON UPDATE CASCADE ON DELETE RESTRICT
);

-- ---------------------------------------------------------------------
-- INDEXES (foreign-key columns are indexed automatically by InnoDB)
-- ---------------------------------------------------------------------
CREATE INDEX idx_bookings_dates  ON bookings (check_in_date, check_out_date);
CREATE INDEX idx_bookings_status ON bookings (status);
CREATE INDEX idx_payments_date   ON payments (payment_date);

-- ---------------------------------------------------------------------
-- VIEW: one row per booking with its total, amount paid and balance.
-- Totals and payments are summed in separate sub-queries on purpose:
-- joining booking_rooms and payments directly would multiply rows.
-- ---------------------------------------------------------------------
CREATE VIEW v_booking_financials AS
SELECT  b.booking_id,
        CONCAT(g.first_name, ' ', g.last_name)                 AS guest_name,
        b.status,
        b.check_in_date,
        b.check_out_date,
        DATEDIFF(b.check_out_date, b.check_in_date)            AS nights,
        t.total_amount,
        COALESCE(p.amount_paid, 0)                             AS amount_paid,
        CASE WHEN b.status = 'cancelled' THEN 0
             ELSE t.total_amount - COALESCE(p.amount_paid, 0)
        END                                                    AS balance_due
FROM bookings b
JOIN guests g ON g.guest_id = b.guest_id
JOIN (SELECT br.booking_id,
             SUM(br.rate_per_night *
                 DATEDIFF(b2.check_out_date, b2.check_in_date)) AS total_amount
      FROM booking_rooms br
      JOIN bookings b2 ON b2.booking_id = br.booking_id
      GROUP BY br.booking_id) t ON t.booking_id = b.booking_id
LEFT JOIN (SELECT booking_id, SUM(amount) AS amount_paid
           FROM payments
           WHERE payment_status = 'completed'
           GROUP BY booking_id) p ON p.booking_id = b.booking_id;