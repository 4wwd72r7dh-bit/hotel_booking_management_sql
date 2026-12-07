USE hotel_reservation_db;

DROP TRIGGER IF EXISTS trg_booking_rooms_before_insert;
DROP TRIGGER IF EXISTS trg_bookings_before_update;

DELIMITER $$
CREATE TRIGGER trg_booking_rooms_before_insert
BEFORE INSERT ON booking_rooms
FOR EACH ROW
BEGIN
    DECLARE v_check_in     DATE;
    DECLARE v_check_out    DATE;
    DECLARE v_status       VARCHAR(20);
    DECLARE v_room_status  VARCHAR(20);
    DECLARE v_conflicts    INT DEFAULT 0;
    SELECT check_in_date, check_out_date, status
      INTO v_check_in, v_check_out, v_status
      FROM bookings
     WHERE booking_id = NEW.booking_id;

    SELECT status INTO v_room_status
      FROM rooms
     WHERE room_id = NEW.room_id;
    IF v_status <> 'cancelled' THEN

        IF v_room_status <> 'active' THEN
            SIGNAL SQLSTATE '45000'
                SET MESSAGE_TEXT = 'Room is under maintenance and cannot be booked';
        END IF;

        SELECT COUNT(*) INTO v_conflicts
          FROM booking_rooms br
          JOIN bookings b ON b.booking_id = br.booking_id
         WHERE br.room_id        = NEW.room_id
           AND b.status         <> 'cancelled'
           AND b.check_in_date   < v_check_out
           AND b.check_out_date  > v_check_in;

        IF v_conflicts > 0 THEN
            SIGNAL SQLSTATE '45000'
                SET MESSAGE_TEXT = 'Double booking: room is already reserved for these dates';
        END IF;
    END IF;
END$$
CREATE TRIGGER trg_bookings_before_update
BEFORE UPDATE ON bookings
FOR EACH ROW
BEGIN
    DECLARE v_conflicts INT DEFAULT 0;

    IF NEW.status <> 'cancelled'
       AND (NEW.check_in_date  <> OLD.check_in_date
         OR NEW.check_out_date <> OLD.check_out_date
         OR OLD.status = 'cancelled') THEN

        SELECT COUNT(*) INTO v_conflicts
          FROM booking_rooms mine
          JOIN booking_rooms other
            ON other.room_id = mine.room_id
           AND other.booking_id <> mine.booking_id
          JOIN bookings b ON b.booking_id = other.booking_id
         WHERE mine.booking_id   = OLD.booking_id
           AND b.status         <> 'cancelled'
           AND b.check_in_date   < NEW.check_out_date
           AND b.check_out_date  > NEW.check_in_date;
        IF v_conflicts > 0 THEN
            SIGNAL SQLSTATE '45000'
                SET MESSAGE_TEXT = 'Double booking: change would overlap another booking';
        END IF;
    END IF;
END$$
DELIMITER ;