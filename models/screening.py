"""
models/screening.py
-------------------
Data-access functions for the Screenings table.
"""

from db.connection import get_connection


def get_upcoming_screenings() -> list[dict]:
    """Return all scheduled screenings from today onwards via daily_schedule view."""
    with get_connection() as conn:
        cur = conn.cursor(dictionary=True)
        cur.execute("""
            SELECT * FROM daily_schedule
            WHERE  ScreeningDate >= CURDATE()
              AND  Status = 'Scheduled'
            ORDER  BY ScreeningDate, ScreeningTime
        """)
        return cur.fetchall()


def get_all_screenings() -> list[dict]:
    """Return all screenings (past and future) via daily_schedule view."""
    with get_connection() as conn:
        cur = conn.cursor(dictionary=True)
        cur.execute("SELECT * FROM daily_schedule")
        return cur.fetchall()


def get_screening_by_id(screening_id: int) -> dict | None:
    with get_connection() as conn:
        cur = conn.cursor(dictionary=True)
        cur.execute("""
            SELECT * FROM daily_schedule WHERE ScreeningID = %s
        """, (screening_id,))
        return cur.fetchone()


def add_screening(movie_id: int, room_id: int,
                  date: str, time: str, duration: int, price: float) -> int:
    """Schedule a new screening. AvailableSeats is set to room capacity."""
    with get_connection() as conn:
        cur = conn.cursor(dictionary=True)
        # Get room capacity
        cur.execute("SELECT Capacity FROM CinemaRooms WHERE RoomID = %s", (room_id,))
        row = cur.fetchone()
        if not row:
            raise ValueError(f"Room {room_id} not found.")
        capacity = row['Capacity']

        cur2 = conn.cursor()
        cur2.execute("""
            INSERT INTO Screenings
                (MovieID, RoomID, ScreeningDate, ScreeningTime, ScreeningDurationMinutes, Price, AvailableSeats)
            VALUES (%s, %s, %s, %s, %s, %s, %s)
        """, (movie_id, room_id, date, time, duration, price, capacity))
        conn.commit()
        return cur2.lastrowid


def update_screening(screening_id: int, movie_id: int, room_id: int,
                     date: str, time: str, duration: int, price: float) -> bool:
    """Update a screening. Returns True if a row was affected."""
    with get_connection() as conn:
        cur = conn.cursor()
        cur.execute("""
            UPDATE Screenings
            SET    MovieID = %s, RoomID = %s, ScreeningDate = %s,
                   ScreeningTime = %s, ScreeningDurationMinutes = %s, Price = %s
            WHERE  ScreeningID = %s
        """, (movie_id, room_id, date, time, duration, price, screening_id))
        conn.commit()
        return cur.rowcount > 0


def cancel_screening(screening_id: int) -> bool:
    """Set a screening's status to Cancelled. Returns True if affected."""
    with get_connection() as conn:
        cur = conn.cursor()
        cur.execute("""
            UPDATE Screenings SET Status = 'Cancelled'
            WHERE  ScreeningID = %s AND Status = 'Scheduled'
        """, (screening_id,))
        conn.commit()
        return cur.rowcount > 0