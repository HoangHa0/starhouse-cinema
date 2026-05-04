-- =============================================================================
-- PROJECT 08: CINEMA & MOVIE ROOM MANAGEMENT SYSTEM
-- File: events.sql
-- Description: Automated status management using MySQL Event Scheduler.
--              Transitions screenings from Scheduled -> Ongoing -> Completed.
--              Includes safety nets for server downtime and Safe Update Mode.
-- Run after: schema.sql, sample_data.sql
-- DBMS: MySQL 8.0+
-- =============================================================================

USE cinema_db;

-- Ensure the event scheduler is enabled at the global level
SET GLOBAL event_scheduler = ON;

-- -----------------------------------------------------------------------------
-- EVENT: ev_update_screening_status
-- Runs every 1 minute to keep the system state synchronized with real time.
-- -----------------------------------------------------------------------------
DROP EVENT IF EXISTS cinema_db.ev_update_screening_status;

CREATE EVENT cinema_db.ev_update_screening_status
ON SCHEDULE EVERY 1 MINUTE
STARTS CURRENT_TIMESTAMP
ON COMPLETION PRESERVE
ENABLE
DO
    UPDATE Screenings
    SET Status = CASE
        -- Completed has priority when end time has passed
        WHEN Status IN ('Scheduled', 'Ongoing')
         AND (TIMESTAMP(ScreeningDate, ScreeningTime) + INTERVAL ScreeningDurationMinutes MINUTE) <= NOW()
            THEN 'Completed'
        WHEN Status = 'Scheduled'
         AND TIMESTAMP(ScreeningDate, ScreeningTime) <= NOW()
            THEN 'Ongoing'
        ELSE Status
    END
    WHERE Status IN ('Scheduled', 'Ongoing')
      AND (
          TIMESTAMP(ScreeningDate, ScreeningTime) <= NOW()
          OR (TIMESTAMP(ScreeningDate, ScreeningTime) + INTERVAL ScreeningDurationMinutes MINUTE) <= NOW()
      );

-- =============================================================================
-- End of events.sql
-- =============================================================================
