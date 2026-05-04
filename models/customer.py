"""
models/customer.py
------------------
Data-access functions for the Customers table.
Extracted from ticket.py for clean separation of concerns.
"""

from db.connection import get_connection


def get_all_customers() -> list[dict]:
    """Return all customers ordered by name."""
    with get_connection() as conn:
        cur = conn.cursor(dictionary=True)
        cur.execute("""
            SELECT CustomerID, CustomerName, PhoneNumber, Email, DateOfBirth
            FROM   Customers
            ORDER  BY CustomerID
        """)
        return cur.fetchall()


def get_customer_by_id(customer_id: int) -> dict | None:
    """Return a single customer or None."""
    with get_connection() as conn:
        cur = conn.cursor(dictionary=True)
        cur.execute(
            "SELECT * FROM Customers WHERE CustomerID = %s", (customer_id,))
        return cur.fetchone()


def add_customer(name: str, phone: str, email: str, dob: str = None) -> int:
    """Insert a new customer and return the new CustomerID."""
    with get_connection() as conn:
        cur = conn.cursor()
        cur.execute("""
            INSERT INTO Customers (CustomerName, PhoneNumber, Email, DateOfBirth)
            VALUES (%s, %s, %s, %s)
        """, (name, phone or None, email or None, dob or None))
        conn.commit()
        return cur.lastrowid


def update_customer(customer_id: int, name: str, phone: str,
                    email: str, dob: str = None) -> bool:
    """Update a customer. Returns True if a row was affected."""
    with get_connection() as conn:
        cur = conn.cursor()
        cur.execute("""
            UPDATE Customers
            SET    CustomerName = %s, PhoneNumber = %s,
                   Email = %s, DateOfBirth = %s
            WHERE  CustomerID = %s
        """, (name, phone or None, email or None, dob or None, customer_id))
        conn.commit()
        return cur.rowcount > 0


def delete_customer(customer_id: int) -> bool:
    """Delete a customer. Returns True if a row was deleted.
    Will raise IntegrityError if the customer has existing tickets."""
    with get_connection() as conn:
        cur = conn.cursor()
        cur.execute(
            "DELETE FROM Customers WHERE CustomerID = %s", (customer_id,))
        conn.commit()
        return cur.rowcount > 0


def search_customers(query: str) -> list[dict]:
    """Search customers by partial name or email match."""
    with get_connection() as conn:
        cur = conn.cursor(dictionary=True)
        pattern = f"%{query}%"
        cur.execute("""
            SELECT CustomerID, CustomerName, PhoneNumber, Email, DateOfBirth
            FROM   Customers
            WHERE  CustomerName LIKE %s OR Email LIKE %s
            ORDER  BY CustomerName
        """, (pattern, pattern))
        return cur.fetchall()


def get_customer_bookings(customer_id: int) -> list[dict]:
    """Return all tickets for a customer with screening details."""
    with get_connection() as conn:
        cur = conn.cursor(dictionary=True)
        cur.execute("""
            SELECT  t.TicketID, t.Status, t.BookedAt,
                    m.MovieTitle, sc.ScreeningDate, sc.ScreeningTime,
                    r.RoomName, s.SeatRow, s.SeatNumber, sc.Price
            FROM    Tickets     t
            JOIN    Screenings  sc ON t.ScreeningID = sc.ScreeningID
            JOIN    Movies      m  ON sc.MovieID    = m.MovieID
            JOIN    CinemaRooms r  ON sc.RoomID     = r.RoomID
            JOIN    Seats       s  ON t.SeatID      = s.SeatID
            WHERE   t.CustomerID = %s
            ORDER   BY t.BookedAt DESC
        """, (customer_id,))
        return cur.fetchall()
