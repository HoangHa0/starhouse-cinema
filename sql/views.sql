-- =============================================================================
-- PROJECT 08: CINEMA & MOVIE ROOM MANAGEMENT SYSTEM
-- File: views.sql
-- Description: All database views (standalone file for the /sql repo folder).
--              The same views are embedded in schema.sql for convenience;
--              this file lets you recreate or update them independently.
-- Run after: schema.sql, sample_data.sql
-- DBMS: MySQL 8.0+
-- =============================================================================

USE cinema_db;

-- =============================================================================
-- VIEW 1: daily_schedule
-- Human-readable screening schedule.
-- Joins Movies + CinemaRooms into each Screening row and surfaces:
--   - ticket price, live available-seat count, occupancy %
--   - screening status (Scheduled / Ongoing / Completed / Cancelled)
--
-- Used by: Python CLI → "Browse today's screenings" menu option
--          Report module → occupancy summary table
--
-- Example:
--   SELECT * FROM daily_schedule WHERE ScreeningDate = CURDATE();
--   SELECT * FROM daily_schedule WHERE Status = 'Scheduled' ORDER BY ScreeningTime;
-- =============================================================================
CREATE OR REPLACE VIEW daily_schedule AS
SELECT
    sc.ScreeningID,
    sc.ScreeningDate,
    sc.ScreeningTime,
    m.MovieTitle,
    m.Genre,
    m.DurationMinutes,
    m.Rating,
    r.RoomName,
    r.RoomType,
    r.HasDolby,
    sc.Price,
    sc.AvailableSeats,
    r.Capacity,
    ROUND(
        (r.Capacity - sc.AvailableSeats) / r.Capacity * 100,
    1) AS OccupancyPct,
    sc.Status
FROM  Screenings  sc
JOIN  Movies      m  ON sc.MovieID = m.MovieID
JOIN  CinemaRooms r  ON sc.RoomID  = r.RoomID
ORDER BY sc.ScreeningDate, sc.ScreeningTime;


-- =============================================================================
-- VIEW 2: revenue_by_movie
-- Aggregated revenue per movie across all screenings.
-- Counts only non-cancelled tickets (Status IN 'Booked','Used') and
-- only Payment rows (excludes Refunds) to give net confirmed revenue.
--
-- Calls fn_occupancy_rate per screening cannot be done inside a simple
-- GROUP BY view, so occupancy is omitted here — use daily_schedule for that.
--
-- Used by: Python report module → "Top 5 movies by revenue" report
--          Admin dashboard → revenue overview
--
-- Example:
--   SELECT * FROM revenue_by_movie LIMIT 5;
--   SELECT * FROM revenue_by_movie WHERE Genre = 'Action';
-- =============================================================================
CREATE OR REPLACE VIEW revenue_by_movie AS
SELECT
    m.MovieID,
    m.MovieTitle,
    m.Genre,
    m.Director,
    COUNT(DISTINCT sc.ScreeningID)  AS TotalScreenings,
    COUNT(DISTINCT t.TicketID)      AS TotalTicketsSold,
    SUM(p.Amount)                   AS TotalRevenue,
    AVG(p.Amount)                   AS AvgTicketPrice,
    MAX(p.Amount)                   AS MaxTicketPrice
FROM  Movies      m
JOIN  Screenings  sc ON m.MovieID      = sc.MovieID
JOIN  Tickets     t  ON sc.ScreeningID = t.ScreeningID
                     AND t.Status      IN ('Booked', 'Used')
JOIN  Payments    p  ON t.TicketID     = p.TicketID
                     AND p.PaymentType = 'Payment'
GROUP BY
    m.MovieID, m.MovieTitle, m.Genre, m.Director
ORDER BY TotalRevenue DESC;


-- =============================================================================
-- VIEW 3: room_utilisation  (bonus — not in base spec, shows initiative)
-- Aggregates occupancy across all completed screenings per room.
-- Gives a quick view of which rooms are earning their keep.
--
-- Used by: Python report module → "Room utilisation summary" report (report c)
--
-- Example:
--   SELECT * FROM room_utilisation;
-- =============================================================================
CREATE OR REPLACE VIEW room_utilisation AS
SELECT
    r.RoomID,
    r.RoomName,
    r.RoomType,
    r.Capacity,
    COUNT(DISTINCT sc.ScreeningID)          AS TotalScreenings,
    SUM(r.Capacity - sc.AvailableSeats)     AS TotalSeatsOccupied,
    SUM(r.Capacity)                         AS TotalSeatCapacity,
    ROUND(
        SUM(r.Capacity - sc.AvailableSeats)
        / NULLIF(SUM(r.Capacity), 0) * 100,
    1)                                      AS OverallOccupancyPct,
    COALESCE(SUM(p.Amount), 0)              AS TotalRevenue
FROM  CinemaRooms r
JOIN  Screenings  sc ON r.RoomID       = sc.RoomID
                     AND sc.Status     = 'Completed'
LEFT JOIN Tickets t  ON sc.ScreeningID = t.ScreeningID
                     AND t.Status      IN ('Booked', 'Used')
LEFT JOIN Payments p ON t.TicketID     = p.TicketID
                     AND p.PaymentType = 'Payment'
GROUP BY
    r.RoomID, r.RoomName, r.RoomType, r.Capacity
ORDER BY TotalRevenue DESC;


-- =============================================================================
-- Verify all three views resolve correctly against sample data
-- =============================================================================
-- SELECT * FROM daily_schedule;
-- SELECT * FROM revenue_by_movie;
-- SELECT * FROM room_utilisation;

-- =============================================================================
-- End of views.sql
-- Run next: procedures.sql → triggers.sql
-- =============================================================================