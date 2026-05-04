-- =============================================================================
-- PROJECT 08: CINEMA & MOVIE ROOM MANAGEMENT SYSTEM
-- File: procedures.sql
-- Description: Stored Procedures (SPs) and User-Defined Functions (UDFs)
-- Run after: schema.sql, sample_data.sql, views.sql
-- DBMS: MySQL 8.0+
-- =============================================================================

USE cinema_db;

-- Change delimiter so MySQL doesn't interpret internal semicolons as END
DELIMITER $$

-- =============================================================================
-- UDF 1: fn_occupancy_rate
-- Returns the occupancy percentage for a given screening.
-- Formula: (seats booked / room capacity) × 100
-- Used in: revenue view, Python dashboard, report queries.
--
-- Example:
--   SELECT fn_occupancy_rate(3);  -- returns 75.00 if 30/40 seats taken
-- =============================================================================
DROP FUNCTION IF EXISTS fn_occupancy_rate $$
CREATE FUNCTION fn_occupancy_rate (p_screening_id INT)
RETURNS DECIMAL(5,2)
DETERMINISTIC
READS SQL DATA
BEGIN
    DECLARE v_capacity      SMALLINT    DEFAULT 0;
    DECLARE v_available     SMALLINT    DEFAULT 0;
    DECLARE v_booked        SMALLINT    DEFAULT 0;
    DECLARE v_rate          DECIMAL(5,2) DEFAULT 0.00;

    -- Get room capacity and current available seats in one hit
    SELECT cr.Capacity, sc.AvailableSeats
    INTO   v_capacity, v_available
    FROM   Screenings sc
    JOIN   CinemaRooms cr ON sc.RoomID = cr.RoomID
    WHERE  sc.ScreeningID = p_screening_id
    LIMIT  1;

    -- Screening not found → return 0 (safe default)
    IF v_capacity = 0 THEN
        RETURN 0.00;
    END IF;

    SET v_booked = v_capacity - v_available;
    SET v_rate   = ROUND((v_booked / v_capacity) * 100, 2);

    RETURN v_rate;
END $$


-- =============================================================================
-- UDF 2: fn_revenue_per_screening
-- Returns total confirmed payment revenue for a given screening.
-- Counts only PaymentType = 'Payment' (excludes refunds) and
-- Ticket Status = 'Booked' or 'Used' (excludes cancelled tickets).
--
-- Example:
--   SELECT fn_revenue_per_screening(3);  -- returns 1500000.00
-- =============================================================================
DROP FUNCTION IF EXISTS fn_revenue_per_screening $$
CREATE FUNCTION fn_revenue_per_screening (p_screening_id INT)
RETURNS DECIMAL(12,2)
DETERMINISTIC
READS SQL DATA
BEGIN
    DECLARE v_total DECIMAL(12,2) DEFAULT 0.00;

    SELECT COALESCE(SUM(p.Amount), 0.00)
    INTO   v_total
    FROM   Tickets  t
    JOIN   Payments p ON t.TicketID = p.TicketID
    WHERE  t.ScreeningID   = p_screening_id
      AND  t.Status        IN ('Booked', 'Used')
      AND  p.PaymentType   = 'Payment';

    RETURN v_total;
END $$


-- =============================================================================
-- STORED PROCEDURE 1: book_ticket
-- Books one seat for a customer at a screening.
--
-- Parameters:
--   p_customer_id   INT   — must exist in Customers
--   p_screening_id  INT   — must exist in Screenings with Status='Scheduled'
--   p_seat_id       INT   — must belong to the screening's room
--   p_pay_method    ENUM  — payment method string
--
-- Out parameter:
--   p_ticket_id     INT   — the newly created TicketID (0 on failure)
--
-- Error codes (SQLSTATE '45000'):
--   'Screening not found or not available for booking.'
--   'Seat does not belong to this screening room.'
--   'Seat is already booked for this screening.'
--   'No seats available for this screening.'
--
-- Uses START TRANSACTION / ROLLBACK to guarantee atomicity:
-- Ticket insert + Payment insert both succeed or neither does.
--
-- Example:
--   CALL book_ticket(1, 2, 15, 'Cash', @tid);
--   SELECT @tid;
-- =============================================================================
DROP PROCEDURE IF EXISTS book_ticket $$
CREATE PROCEDURE book_ticket (
    IN  p_customer_id   INT,
    IN  p_screening_id  INT,
    IN  p_seat_id       INT,
    IN  p_pay_method    VARCHAR(20),
    OUT p_ticket_id     INT
)
BEGIN
    -- ── local variables ───────────────────────────────────────────────────────
    DECLARE v_room_id       INT             DEFAULT 0;
    DECLARE v_seat_room_id  INT             DEFAULT 0;
    DECLARE v_avail_seats   SMALLINT        DEFAULT 0;
    DECLARE v_price         DECIMAL(10,2)   DEFAULT 0.00;
    DECLARE v_status        VARCHAR(20)     DEFAULT '';
    DECLARE v_already_booked INT            DEFAULT 0;

    -- Initialise OUT param to 0 (signals failure to the caller)
    SET p_ticket_id = 0;

    -- ── 1. Validate screening exists and is bookable ──────────────────────────
    SELECT RoomID, AvailableSeats, Price, Status
    INTO   v_room_id, v_avail_seats, v_price, v_status
    FROM   Screenings
    WHERE  ScreeningID = p_screening_id
    FOR UPDATE;            -- lock row for the duration of this transaction

    IF v_room_id = 0 OR v_status NOT IN ('Scheduled', 'Ongoing') THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Screening not found or not available for booking.';
    END IF;

    -- ── 2. Validate seat belongs to this room ────────────────────────────────
    SELECT RoomID
    INTO   v_seat_room_id
    FROM   Seats
    WHERE  SeatID = p_seat_id;

    IF v_seat_room_id IS NULL OR v_seat_room_id <> v_room_id THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Seat does not belong to this screening room.';
    END IF;

    -- ── 3. Check seat is not already taken for this screening ────────────────
    SELECT COUNT(*)
    INTO   v_already_booked
    FROM   Tickets
    WHERE  ScreeningID = p_screening_id
      AND  SeatID      = p_seat_id
      AND  Status      <> 'Cancelled';

    IF v_already_booked > 0 THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Seat is already booked for this screening.';
    END IF;

    -- ── 4. Check overall seat availability ───────────────────────────────────
    IF v_avail_seats <= 0 THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'No seats available for this screening.';
    END IF;

    -- ── 5. Perform booking inside a transaction ───────────────────────────────
    START TRANSACTION;

    -- Insert the ticket
    INSERT INTO Tickets (CustomerID, ScreeningID, SeatID, Status)
    VALUES (p_customer_id, p_screening_id, p_seat_id, 'Booked');

    SET p_ticket_id = LAST_INSERT_ID();

    -- Insert the payment record
    INSERT INTO Payments (TicketID, Amount, PaymentMethod, PaymentType)
    VALUES (p_ticket_id, v_price, p_pay_method, 'Payment');

    -- AvailableSeats is decremented by trg_after_ticket_insert trigger.
    -- Explicit update is removed to avoid double-decrement.
    /*
    UPDATE Screenings
    SET    AvailableSeats = AvailableSeats - 1
    WHERE  ScreeningID    = p_screening_id;
    */

    COMMIT;

END $$


-- =============================================================================
-- STORED PROCEDURE 2: cancel_ticket
-- Cancels a booked ticket and records a refund in Payments.
--
-- Parameters:
--   p_ticket_id   INT  — TicketID to cancel
--
-- Out parameter:
--   p_refund_amt  DECIMAL(10,2) — amount refunded (0.00 on failure)
--
-- Error codes (SQLSTATE '45000'):
--   'Ticket not found.'
--   'Ticket is not in Booked status and cannot be cancelled.'
--
-- Uses START TRANSACTION / ROLLBACK so status update + refund insert
-- are always atomic — no half-cancelled tickets.
--
-- Example:
--   CALL cancel_ticket(7, @refund);
--   SELECT @refund;
-- =============================================================================
DROP PROCEDURE IF EXISTS cancel_ticket $$
CREATE PROCEDURE cancel_ticket (
    IN  p_ticket_id     INT,
    OUT p_refund_amt    DECIMAL(10,2)
)
BEGIN
    -- ── local variables ───────────────────────────────────────────────────────
    DECLARE v_screening_id  INT             DEFAULT 0;
    DECLARE v_status        VARCHAR(20)     DEFAULT '';
    DECLARE v_orig_amount   DECIMAL(10,2)   DEFAULT 0.00;

    SET p_refund_amt = 0.00;

    -- ── 1. Fetch ticket details ───────────────────────────────────────────────
    SELECT ScreeningID, Status
    INTO   v_screening_id, v_status
    FROM   Tickets
    WHERE  TicketID = p_ticket_id
    FOR UPDATE;

    IF v_screening_id = 0 THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Ticket not found.';
    END IF;

    IF v_status <> 'Booked' THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Ticket is not in Booked status and cannot be cancelled.';
    END IF;

    -- ── 2. Find the original payment amount to refund ────────────────────────
    SELECT Amount
    INTO   v_orig_amount
    FROM   Payments
    WHERE  TicketID     = p_ticket_id
      AND  PaymentType  = 'Payment'
    ORDER BY PaidAt DESC
    LIMIT  1;

    -- ── 3. Cancel atomically ─────────────────────────────────────────────────
    START TRANSACTION;

    -- Mark ticket as cancelled
    UPDATE Tickets
    SET    Status = 'Cancelled'
    WHERE  TicketID = p_ticket_id;

    -- Record refund (trg_after_ticket_cancel will increment AvailableSeats)
    INSERT INTO Payments (TicketID, Amount, PaymentMethod, PaymentType, Note)
    VALUES (
        p_ticket_id,
        v_orig_amount,
        'Cash',                             -- refund is always returned as cash
        'Refund',
        CONCAT('Refund for cancellation of Ticket #', p_ticket_id)
    );

    -- AvailableSeats is incremented by trg_after_ticket_cancel trigger.
    -- Explicit update is removed to avoid double-increment.
    /*
    UPDATE Screenings
    SET    AvailableSeats = AvailableSeats + 1
    WHERE  ScreeningID = v_screening_id;
    */

    COMMIT;

    SET p_refund_amt = v_orig_amount;

END $$

-- Restore default delimiter
DELIMITER ;

-- =============================================================================
-- Quick smoke-test queries (comment out before submitting)
-- =============================================================================
-- SELECT fn_occupancy_rate(1);
-- SELECT fn_revenue_per_screening(1);
-- CALL book_ticket(1, 1, 1, 'Cash', @tid); SELECT @tid;
-- CALL cancel_ticket(@tid, @ref);          SELECT @ref;

-- =============================================================================
-- End of procedures.sql
-- Run next: triggers.sql
-- =============================================================================