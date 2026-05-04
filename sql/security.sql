-- =============================================================================
-- PROJECT 08: CINEMA & MOVIE ROOM MANAGEMENT SYSTEM
-- File: security.sql
-- Description: User accounts and privilege grants for the cinema database.
--              Three roles: admin, staff, readonly.
-- Run after: triggers.sql (all objects must exist before granting on them)
-- DBMS: MySQL 8.0+
-- =============================================================================

USE cinema_db;

-- =============================================================================
-- CLEANUP — drop users if they already exist (safe to re-run)
-- =============================================================================
DROP USER IF EXISTS 'cinema_admin'@'localhost';
DROP USER IF EXISTS 'cinema_staff'@'localhost';
DROP USER IF EXISTS 'cinema_readonly'@'localhost';


-- =============================================================================
-- ROLE 1: cinema_admin
-- Full control over the cinema_db database.
-- Intended for: database administrator / lead developer.
-- Can: create/drop tables, manage users, call any SP, read/write all tables.
-- Cannot: affect other databases or create new MySQL users (no GRANT OPTION).
-- =============================================================================
CREATE USER 'cinema_admin'@'localhost'
    IDENTIFIED BY 'Admin@Cinema2025!'
    PASSWORD EXPIRE INTERVAL 90 DAY
    FAILED_LOGIN_ATTEMPTS 5
    PASSWORD_LOCK_TIME 1;           -- lock 1 day after 5 failed attempts

GRANT ALL PRIVILEGES
    ON cinema_db.*
    TO 'cinema_admin'@'localhost';

-- =============================================================================
-- ROLE 2: cinema_staff
-- Day-to-day operational access.
-- Intended for: box-office staff, booking system backend process.
-- Can:
--   SELECT on Movies, CinemaRooms, Seats, Screenings, Tickets, Payments
--   SELECT, INSERT on Customers (create + look up customers)
--   EXECUTE on stored procedures (book_ticket, cancel_ticket)
--   SELECT on daily_schedule view
-- Cannot: DROP/ALTER tables, DELETE any row, access other databases.
-- =============================================================================
CREATE USER 'cinema_staff'@'localhost'
    IDENTIFIED BY 'Staff@Cinema2025!'
    PASSWORD EXPIRE INTERVAL 180 DAY
    FAILED_LOGIN_ATTEMPTS 5
    PASSWORD_LOCK_TIME 1;

-- Read access for the booking portal
GRANT SELECT
    ON cinema_db.Movies       TO 'cinema_staff'@'localhost';
GRANT SELECT
    ON cinema_db.CinemaRooms  TO 'cinema_staff'@'localhost';
GRANT SELECT
    ON cinema_db.Seats        TO 'cinema_staff'@'localhost';
GRANT SELECT
    ON cinema_db.Screenings   TO 'cinema_staff'@'localhost';
GRANT SELECT
    ON cinema_db.Tickets      TO 'cinema_staff'@'localhost';
GRANT SELECT
    ON cinema_db.Payments     TO 'cinema_staff'@'localhost';

-- Customer management (create new customers, read existing)
GRANT SELECT, INSERT
    ON cinema_db.Customers    TO 'cinema_staff'@'localhost';

-- View access
GRANT SELECT ON cinema_db.daily_schedule    TO 'cinema_staff'@'localhost';

-- Stored procedure execution (book_ticket, cancel_ticket)
GRANT EXECUTE
    ON PROCEDURE cinema_db.book_ticket    TO 'cinema_staff'@'localhost';
GRANT EXECUTE
    ON PROCEDURE cinema_db.cancel_ticket  TO 'cinema_staff'@'localhost';

-- =============================================================================
-- ROLE 3: cinema_readonly
-- Read-only access for reporting tools, analysts, and auditors.
-- Intended for: report generation scripts, management dashboards.
-- Can: SELECT on report tables and views, EXECUTE UDFs (for occupancy/revenue).
-- Cannot: INSERT, UPDATE, DELETE, call SPs, or modify any schema object.
-- =============================================================================
CREATE USER 'cinema_readonly'@'localhost'
    IDENTIFIED BY 'Report@Cinema2025!'
    PASSWORD EXPIRE INTERVAL 365 DAY
    FAILED_LOGIN_ATTEMPTS 5
    PASSWORD_LOCK_TIME 1;

-- Read-only report tables
GRANT SELECT ON cinema_db.Movies       TO 'cinema_readonly'@'localhost';
GRANT SELECT ON cinema_db.CinemaRooms  TO 'cinema_readonly'@'localhost';
GRANT SELECT ON cinema_db.Screenings   TO 'cinema_readonly'@'localhost';
GRANT SELECT ON cinema_db.Tickets      TO 'cinema_readonly'@'localhost';
GRANT SELECT ON cinema_db.Payments     TO 'cinema_readonly'@'localhost';

-- Read all views
GRANT SELECT ON cinema_db.daily_schedule    TO 'cinema_readonly'@'localhost';
GRANT SELECT ON cinema_db.revenue_by_movie  TO 'cinema_readonly'@'localhost';
GRANT SELECT ON cinema_db.room_utilisation  TO 'cinema_readonly'@'localhost';

-- UDFs only (read-only functions, no SPs)
GRANT EXECUTE
    ON FUNCTION cinema_db.fn_occupancy_rate         TO 'cinema_readonly'@'localhost';
GRANT EXECUTE
    ON FUNCTION cinema_db.fn_revenue_per_screening  TO 'cinema_readonly'@'localhost';


-- =============================================================================
-- Apply all privilege changes immediately
-- =============================================================================
FLUSH PRIVILEGES;


-- =============================================================================
-- Verification — run these to confirm users and grants are correct
-- =============================================================================
-- SHOW GRANTS FOR 'cinema_admin'@'localhost';
-- SHOW GRANTS FOR 'cinema_staff'@'localhost';
-- SHOW GRANTS FOR 'cinema_readonly'@'localhost';
--
-- Quick privilege test (run as cinema_staff):
--   mysql -u cinema_staff -p cinema_db
--   SELECT * FROM daily_schedule LIMIT 3;        -- should work
--   DROP TABLE Movies;                           -- should be denied
--
-- Quick privilege test (run as cinema_readonly):
--   mysql -u cinema_readonly -p cinema_db
--   SELECT COUNT(*) FROM Tickets;               -- should work
--   INSERT INTO Movies VALUES (...);             -- should be denied

-- =============================================================================
-- End of security.sql
-- =============================================================================