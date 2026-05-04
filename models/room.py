"""
models/room.py
--------------
Data-access functions for the CinemaRooms and Seats tables.
"""

from db.connection import get_connection


def get_all_rooms() -> list[dict]:
    with get_connection() as conn:
        cur = conn.cursor(dictionary=True)
        cur.execute("""
            SELECT RoomID, RoomName, Capacity, RoomType, HasDolby
            FROM   CinemaRooms
            ORDER  BY RoomID
        """)
        return cur.fetchall()


def get_room_by_id(room_id: int) -> dict | None:
    with get_connection() as conn:
        cur = conn.cursor(dictionary=True)
        cur.execute("SELECT * FROM CinemaRooms WHERE RoomID = %s", (room_id,))
        return cur.fetchone()


def get_seats_for_room(room_id: int) -> list[dict]:
    """Return all seats for a room ordered by row then number."""
    with get_connection() as conn:
        cur = conn.cursor(dictionary=True)
        cur.execute("""
            SELECT SeatID, SeatRow, SeatNumber, SeatType
            FROM   Seats
            WHERE  RoomID = %s
            ORDER  BY SeatRow, SeatNumber
        """, (room_id,))
        return cur.fetchall()


def get_booked_seat_ids(screening_id: int) -> set[int]:
    """Return the set of SeatIDs already booked for a screening."""
    with get_connection() as conn:
        cur = conn.cursor()
        cur.execute("""
            SELECT SeatID FROM Tickets
            WHERE  ScreeningID = %s
              AND  Status <> 'Cancelled'
        """, (screening_id,))
        return {row[0] for row in cur.fetchall()}


def add_room(name: str, capacity: int,
             room_type: str, has_dolby: bool) -> int:
    """Insert a new room and auto-generate its seats. Returns new RoomID."""
    with get_connection() as conn:
        cur = conn.cursor()
        cur.execute("""
            INSERT INTO CinemaRooms (RoomName, Capacity, RoomType, HasDolby)
            VALUES (%s, %s, %s, %s)
        """, (name, capacity, room_type, int(has_dolby)))
        room_id = cur.lastrowid

        # Auto-generate seats: rows A-Z as needed, 10 seats per row
        seats_per_row = 10
        import string
        rows_needed = -(-capacity // seats_per_row)  # ceiling division
        seat_type = 'VIP' if room_type == 'VIP' else 'Standard'

        seat_rows = list(string.ascii_uppercase)[:rows_needed]
        seat_data = []
        seat_count = 0
        for row_letter in seat_rows:
            for seat_num in range(1, seats_per_row + 1):
                if seat_count >= capacity:
                    break
                seat_data.append((room_id, row_letter, seat_num, seat_type))
                seat_count += 1

        cur.executemany("""
            INSERT INTO Seats (RoomID, SeatRow, SeatNumber, SeatType)
            VALUES (%s, %s, %s, %s)
        """, seat_data)
        conn.commit()
        return room_id


def update_room(room_id: int, name: str, capacity: int,
                room_type: str, has_dolby: bool) -> bool:
    """Update a room. Returns True if a row was affected."""
    with get_connection() as conn:
        cur = conn.cursor()
        cur.execute("""
            UPDATE CinemaRooms
            SET    RoomName = %s, Capacity = %s,
                   RoomType = %s, HasDolby = %s
            WHERE  RoomID = %s
        """, (name, capacity, room_type, int(has_dolby), room_id))
        conn.commit()
        return cur.rowcount > 0


def delete_room(room_id: int) -> bool:
    """Delete a room and its seats. Returns True if a row was deleted.
    Will raise IntegrityError if the room has existing screenings."""
    with get_connection() as conn:
        cur = conn.cursor()
        # Delete seats first (child rows), then the room
        cur.execute("DELETE FROM Seats WHERE RoomID = %s", (room_id,))
        cur.execute("DELETE FROM CinemaRooms WHERE RoomID = %s", (room_id,))
        conn.commit()
        return cur.rowcount > 0