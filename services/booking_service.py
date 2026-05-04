"""
services/booking_service.py
----------------------------
Calls the book_ticket and cancel_ticket stored procedures.
Translates MySQL SIGNAL errors (SQLSTATE 45000) into the application's
custom exception hierarchy so the UI layer never sees raw DB errors.
"""

import mysql.connector
from db.connection import get_staff_connection
from models import (
    SeatAlreadyBooked,
    ScreeningNotFound,
    SeatNotFound,
    NoSeatsAvailable,
    TicketNotFound,
    TicketNotCancellable,
    OverbookingDenied,
)

# Map substrings from SP SIGNAL messages → custom exceptions
_BOOKING_ERROR_MAP = {
    'not found or not available':  ScreeningNotFound,
    'does not belong':             SeatNotFound,
    'already booked':              SeatAlreadyBooked,
    'no seats available':          NoSeatsAvailable,
    'overbooking denied':          OverbookingDenied,
    'ticket not found':            TicketNotFound,
    'not in booked status':        TicketNotCancellable,
}


def _classify_mysql_error(err: mysql.connector.Error):
    """Convert a MySQL SIGNAL error message into a typed application exception."""
    msg = str(err.msg).lower()
    for fragment, exc_class in _BOOKING_ERROR_MAP.items():
        if fragment in msg:
            return exc_class(err.msg)
    # Unknown DB error — re-raise as generic
    return RuntimeError(f"Database error: {err.msg}")


def book_ticket(customer_id: int, screening_id: int,
                seat_id: int, payment_method: str) -> int:
    """
    Call the book_ticket stored procedure.

    Returns:
        int  — the new TicketID on success (> 0)

    Raises:
        ScreeningNotFound    — screening doesn't exist or isn't bookable
        SeatNotFound         — seat doesn't belong to this room
        SeatAlreadyBooked    — seat taken by another customer
        NoSeatsAvailable     — screening is full
        RuntimeError         — unexpected database error
    """
    try:
        with get_staff_connection() as conn:
            cur = conn.cursor()
            result = cur.callproc('book_ticket', [
                customer_id,
                screening_id,
                seat_id,
                payment_method,
                0,              # OUT p_ticket_id placeholder
            ])
            # The OUT parameter is the 5th element in the returned sequence
            ticket_id = result[4] or 0
            
            # Consume any remaining result sets to prevent "Commands out of sync" error
            for _ in cur.stored_results():
                pass
            
            conn.commit()
            return int(ticket_id)
    except mysql.connector.Error as e:
        raise _classify_mysql_error(e) from e


def cancel_ticket(ticket_id: int) -> float:
    """
    Call the cancel_ticket stored procedure.

    Returns:
        float — refund amount

    Raises:
        TicketNotFound       — ticket doesn't exist
        TicketNotCancellable — ticket is already cancelled or used
        RuntimeError         — unexpected database error
    """
    try:
        with get_staff_connection() as conn:
            cur = conn.cursor()
            result = cur.callproc('cancel_ticket', [
                ticket_id,
                0.0,            # OUT p_refund_amt placeholder
            ])
            # The OUT parameter is the 2nd element
            refund = result[1] or 0.0
            
            # Consume any remaining result sets
            for _ in cur.stored_results():
                pass
            
            conn.commit()
            return float(refund)
    except mysql.connector.Error as e:
        raise _classify_mysql_error(e) from e