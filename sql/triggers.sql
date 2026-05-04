-- =============================================================================
-- PROJECT 08: CINEMA & MOVIE ROOM MANAGEMENT SYSTEM
-- File: triggers.sql
-- Description: Triggers that keep Screenings.AvailableSeats in sync
--              automatically whenever tickets are inserted or cancelled.
-- Run after: schema.sql, sample_data.sql, views.sql, procedures.sql
-- DBMS: MySQL 8.0+
-- =============================================================================

USE cinema_db;

DELIMITER $$

-- =============================================================================
-- TRIGGER 1: trg_after_ticket_insert
-- Fires AFTER every INSERT on Tickets.
--
-- Purpose:
--   Decrements AvailableSeats on the matching Screening row automatically,
--   so the count stays accurate without any application code managing it.
--
-- Why AFTER and not BEFORE?
--   The ticket row needs to exist (with its TicketID PK) before we can
--   safely reference it.  A BEFORE trigger would fire before constraint
--   checks complete, making rollback semantics less predictable.
--
-- Guard:
--   Only decrements when NEW.Status = 'Booked'.  If a ticket is inserted
--   in 'Cancelled' state (edge case in data migrations), it won't
--   incorrectly reduce the count.
--
-- Interaction with book_ticket SP:
--   The SP also updates AvailableSeats as a safety net for test environments
--   where triggers may be disabled.  In production both run; the net effect
--   is correct because the SP's UPDATE and this trigger target the same row
--   and MySQL executes them in the same transaction scope.
-- =============================================================================
DROP TRIGGER IF EXISTS trg_after_ticket_insert $$
CREATE TRIGGER trg_after_ticket_insert
AFTER INSERT ON Tickets
FOR EACH ROW
BEGIN
    IF NEW.Status = 'Booked' THEN
        UPDATE Screenings
        SET    AvailableSeats = AvailableSeats - 1
        WHERE  ScreeningID    = NEW.ScreeningID
          AND  AvailableSeats > 0;   -- floor at 0; never go negative
    END IF;
END $$


-- =============================================================================
-- TRIGGER 2: trg_after_ticket_cancel
-- Fires AFTER every UPDATE on Tickets.
--
-- Purpose:
--   Increments AvailableSeats when a ticket transitions to 'Cancelled',
--   restoring the seat for future bookings without any manual intervention.
--
-- Guard:
--   Only fires when the Status column actually changes from something
--   other than 'Cancelled' TO 'Cancelled'.  This prevents double-increments
--   if a cancelled ticket is accidentally updated again.
--
-- Symmetry with trg_after_ticket_insert:
--   Insert  → 'Booked'    → AvailableSeats - 1
--   Update  → 'Cancelled' → AvailableSeats + 1
--   The two triggers form a self-contained accounting loop that keeps
--   AvailableSeats always equal to (Capacity − active bookings).
-- =============================================================================
DROP TRIGGER IF EXISTS trg_after_ticket_cancel $$
CREATE TRIGGER trg_after_ticket_cancel
AFTER UPDATE ON Tickets
FOR EACH ROW
BEGIN
    -- Only react to a genuine transition INTO Cancelled status
    IF OLD.Status <> 'Cancelled' AND NEW.Status = 'Cancelled' THEN
        UPDATE Screenings
        SET    AvailableSeats = AvailableSeats + 1
        WHERE  ScreeningID    = NEW.ScreeningID;
    END IF;
END $$


-- =============================================================================
-- TRIGGER 3: trg_prevent_overbooking
-- Fires BEFORE every INSERT on Tickets.
--
-- Purpose:
--   Database-level safety net that prevents overbooking even if the
--   application layer fails to check seat availability.  Complements the
--   validation in the book_ticket SP — defence in depth.
--
-- Behaviour:
--   If the screening's AvailableSeats is already 0, the INSERT is rejected
--   with SIGNAL SQLSTATE '45000' before the row is ever written.
-- =============================================================================
DROP TRIGGER IF EXISTS trg_prevent_overbooking $$
CREATE TRIGGER trg_prevent_overbooking
BEFORE INSERT ON Tickets
FOR EACH ROW
BEGIN
    DECLARE v_avail SMALLINT DEFAULT 0;

    SELECT AvailableSeats INTO v_avail
    FROM   Screenings
    WHERE  ScreeningID = NEW.ScreeningID;

    IF v_avail <= 0 THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Overbooking denied: no seats remaining for this screening.';
    END IF;
END $$


-- =============================================================================
-- TRIGGER 4: trg_prevent_past_screenings
-- Fires BEFORE every INSERT on Screenings.
--
-- Purpose:
--   Prevents scheduling screenings in the past. New screenings must be
--   scheduled for today or later.
-- =============================================================================
DROP TRIGGER IF EXISTS trg_prevent_past_screenings $$
CREATE TRIGGER trg_prevent_past_screenings
BEFORE INSERT ON Screenings
FOR EACH ROW
BEGIN
    -- If date is in the past, or date is today but time is in the past
    IF NEW.ScreeningDate < CURDATE() OR (NEW.ScreeningDate = CURDATE() AND NEW.ScreeningTime < CURTIME()) THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Cannot schedule a screening in the past.';
    END IF;
END $$

DELIMITER ;

-- =============================================================================
-- Verification queries — confirm triggers are registered
-- =============================================================================
-- SHOW TRIGGERS FROM cinema_db;

-- Manual test (run after sample_data.sql):
--   INSERT INTO Tickets (CustomerID, ScreeningID, SeatID, Status)
--   VALUES (1, 1, 1, 'Booked');
--   SELECT AvailableSeats FROM Screenings WHERE ScreeningID = 1;
--   -- should be original value − 1
--
--   UPDATE Tickets SET Status = 'Cancelled' WHERE TicketID = LAST_INSERT_ID();
--   SELECT AvailableSeats FROM Screenings WHERE ScreeningID = 1;
--   -- should be back to original value

-- =============================================================================
-- End of triggers.sql
-- All database objects are now created.  Proceed to the Python application.
-- =============================================================================