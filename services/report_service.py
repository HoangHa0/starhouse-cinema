"""
services/report_service.py
---------------------------
Generates the three CLI reports.  Queries use the views and UDFs defined
in views.sql / procedures.sql so the SQL stays in the database layer.

Report A — Today's screenings with occupancy %
Report B — Top 5 movies by revenue (this month)
Report C — Room utilisation summary
"""

from db.connection import get_readonly_connection


def report_todays_screenings() -> list[dict]:
    """
    Report A: all screenings today with live occupancy figures.
    Calls fn_occupancy_rate() UDF for each row.
    """
    with get_readonly_connection() as conn:
        cur = conn.cursor(dictionary=True)
        cur.execute("""
            SELECT
                ScreeningID,
                ScreeningTime,
                MovieTitle,
                RoomName,
                RoomType,
                FORMAT(Price, 0)        AS Price,
                AvailableSeats,
                Capacity,
                fn_occupancy_rate(ScreeningID) AS OccupancyPct,
                Status
            FROM daily_schedule
            WHERE ScreeningDate = CURDATE()
            ORDER BY ScreeningTime
        """)
        return cur.fetchall()


def report_top_movies(start_date=None, end_date=None) -> list[dict]:
    """
    Report B: top 5 movies by confirmed revenue.
    If start_date and end_date are provided, filters by date range.
    Defaults to current calendar month if no dates are provided.
    """
    with get_readonly_connection() as conn:
        cur = conn.cursor(dictionary=True)
        sql = """
            SELECT
                m.MovieTitle,
                m.Genre,
                COUNT(DISTINCT sc.ScreeningID)          AS Screenings,
                COUNT(DISTINCT t.TicketID)              AS TicketsSold,
                FORMAT(SUM(p.Amount), 0)                AS Revenue
            FROM   Movies      m
            JOIN   Screenings  sc ON m.MovieID      = sc.MovieID
        """
        params = []
        if start_date:
            sql += " AND sc.ScreeningDate >= %s"
            params.append(start_date)
        if end_date:
            sql += " AND sc.ScreeningDate <= %s"
            params.append(end_date)

        sql += """
            JOIN   Tickets     t  ON sc.ScreeningID = t.ScreeningID
                                  AND t.Status IN ('Booked','Used')
            JOIN   Payments    p  ON t.TicketID     = p.TicketID
                                  AND p.PaymentType = 'Payment'
            GROUP  BY m.MovieID, m.MovieTitle, m.Genre
            ORDER  BY SUM(p.Amount) DESC
            LIMIT  5
        """
        cur.execute(sql, params)
        return cur.fetchall()


def report_room_utilisation(start_date=None, end_date=None) -> list[dict]:
    """
    Report C: room utilisation summary.
    If start_date and end_date are provided, filters screenings by date range.
    Bypasses the view to allow filtering before aggregation.
    """
    with get_readonly_connection() as conn:
        cur = conn.cursor(dictionary=True)
        sql = """
            SELECT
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
                FORMAT(COALESCE(SUM(p.Amount), 0), 0)   AS TotalRevenue
            FROM  CinemaRooms r
            JOIN  Screenings  sc ON r.RoomID       = sc.RoomID
                                 AND sc.Status     = 'Completed'
        """
        params = []
        if start_date:
            sql += " AND sc.ScreeningDate >= %s"
            params.append(start_date)
        if end_date:
            sql += " AND sc.ScreeningDate <= %s"
            params.append(end_date)

        sql += """
            LEFT JOIN Tickets t  ON sc.ScreeningID = t.ScreeningID
                                 AND t.Status      IN ('Booked', 'Used')
            LEFT JOIN Payments p ON t.TicketID     = p.TicketID
                                 AND p.PaymentType = 'Payment'
            GROUP BY
                r.RoomID, r.RoomName, r.RoomType, r.Capacity
            ORDER BY r.RoomName
        """
        cur.execute(sql, params)
        return cur.fetchall()


def report_revenue_per_screening() -> list[dict]:
    """
    Bonus: per-screening revenue using fn_revenue_per_screening() UDF.
    Shown in admin → reports menu.
    """
    with get_readonly_connection() as conn:
        cur = conn.cursor(dictionary=True)
        cur.execute("""
            SELECT
                sc.ScreeningID,
                sc.ScreeningDate,
                sc.ScreeningTime,
                m.MovieTitle,
                r.RoomName,
                FORMAT(fn_revenue_per_screening(sc.ScreeningID), 0) AS Revenue,
                fn_occupancy_rate(sc.ScreeningID)                    AS OccupancyPct
            FROM  Screenings  sc
            JOIN  Movies      m ON sc.MovieID = m.MovieID
            JOIN  CinemaRooms r ON sc.RoomID  = r.RoomID
            WHERE sc.Status = 'Completed'
            ORDER BY sc.ScreeningDate DESC, Revenue DESC
        """)
        return cur.fetchall()