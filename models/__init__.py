"""
models/__init__.py
------------------
Custom exception hierarchy for the Cinema Management System.
All application-level errors inherit from CinemaError so callers
can catch the broad type or the specific subtype as needed.
"""


class CinemaError(Exception):
    """Base exception for all cinema application errors."""


class ScreeningNotFound(CinemaError):
    """Raised when a requested ScreeningID does not exist."""


class SeatNotFound(CinemaError):
    """Raised when a SeatID does not exist or does not belong to the room."""


class SeatAlreadyBooked(CinemaError):
    """Raised when a seat is already taken for the requested screening."""


class NoSeatsAvailable(CinemaError):
    """Raised when a screening has no remaining available seats."""


class TicketNotFound(CinemaError):
    """Raised when a requested TicketID does not exist."""


class TicketNotCancellable(CinemaError):
    """Raised when a ticket cannot be cancelled (already cancelled / used)."""


class CustomerNotFound(CinemaError):
    """Raised when a CustomerID does not exist."""


class OverbookingDenied(CinemaError):
    """Raised when a booking is rejected because the screening has no seats left."""


class MovieInUse(CinemaError):
    """Raised when trying to delete a movie that has active screenings."""


class RoomInUse(CinemaError):
    """Raised when trying to delete a room that has future screenings."""


class CustomerInUse(CinemaError):
    """Raised when trying to delete a customer that has active tickets."""