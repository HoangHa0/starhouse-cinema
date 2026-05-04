"""
models/ticket.py
----------------
Data-access functions for the Tickets table.
Customer functions have been moved to customer.py.
"""

from db.connection import get_connection


def get_ticket_by_id(ticket_id: int) -> dict | None:
    with get_connection() as conn:
        cur = conn.cursor(dictionary=True)
        cur.execute("""
            SELECT  t.TicketID, t.Status, t.BookedAt,
                    c.CustomerName, c.Email, c.PhoneNumber,
                    sc.ScreeningDate, sc.ScreeningTime, sc.Price,
                    m.MovieTitle, r.RoomName,
                    s.SeatRow, s.SeatNumber, s.SeatType
            FROM    Tickets     t
            JOIN    Customers   c  ON t.CustomerID   = c.CustomerID
            JOIN    Screenings  sc ON t.ScreeningID  = sc.ScreeningID
            JOIN    Movies      m  ON sc.MovieID     = m.MovieID
            JOIN    CinemaRooms r  ON sc.RoomID      = r.RoomID
            JOIN    Seats       s  ON t.SeatID       = s.SeatID
            WHERE   t.TicketID = %s
        """, (ticket_id,))
        return cur.fetchone()


def get_all_tickets() -> list[dict]:
    with get_connection() as conn:
        cur = conn.cursor(dictionary=True)
        cur.execute("""
            SELECT  t.TicketID, t.Status, t.BookedAt,
                    c.CustomerName,
                    m.MovieTitle,
                    sc.ScreeningDate, sc.ScreeningTime,
                    r.RoomName,
                    s.SeatRow, s.SeatNumber
            FROM    Tickets     t
            JOIN    Customers   c  ON t.CustomerID   = c.CustomerID
            JOIN    Screenings  sc ON t.ScreeningID  = sc.ScreeningID
            JOIN    Movies      m  ON sc.MovieID     = m.MovieID
            JOIN    CinemaRooms r  ON sc.RoomID      = r.RoomID
            JOIN    Seats       s  ON t.SeatID       = s.SeatID
            ORDER   BY t.BookedAt DESC
        """)
        return cur.fetchall()