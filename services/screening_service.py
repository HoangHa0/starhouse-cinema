"""
services/screening_service.py
-------------------------------
CRUD service for Screenings. Wraps model functions with validation
and error handling for the Flask API layer.
"""

import datetime
from models.screening import (
    get_upcoming_screenings, get_all_screenings, get_screening_by_id,
    add_screening as _add, update_screening as _update,
    cancel_screening as _cancel,
)


def list_screenings(date_filter: str = None, upcoming_only: bool = False) -> list[dict]:
    """List screenings, optionally filtered by date or upcoming only."""
    if upcoming_only:
        rows = get_upcoming_screenings()
    else:
        rows = get_all_screenings()
    if date_filter:
        rows = [r for r in rows if str(r.get('ScreeningDate', '')) == date_filter]
    return rows


def get_screening(screening_id: int) -> dict | None:
    return get_screening_by_id(screening_id)


def _validate_future_date(date_str: str, time_str: str):
    """Raise ValueError if the given date and time are in the past."""
    try:
        # Parse date and time to compare with current moment
        # Handles both HH:MM and HH:MM:SS
        dt_str = f"{date_str} {time_str}"
        fmt = "%Y-%m-%d %H:%M:%S" if len(time_str.split(':')) == 3 else "%Y-%m-%d %H:%M"
        screening_dt = datetime.datetime.strptime(dt_str, fmt)
        if screening_dt < datetime.datetime.now():
            raise ValueError("Cannot schedule a screening in the past.")
    except (ValueError, TypeError) as e:
        if "past" in str(e):
            raise
        # Other parsing errors are ignored here and handled by DB layer constraints


def create_screening(movie_id: int, room_id: int,
                     date: str, time: str, duration: int, price: float) -> int:
    _validate_future_date(date, time)
    return _add(movie_id, room_id, date, time, duration, price)


def update_screening(screening_id: int, movie_id: int, room_id: int,
                     date: str, time: str, duration: int, price: float) -> bool:
    _validate_future_date(date, time)
    return _update(screening_id, movie_id, room_id, date, time, duration, price)


def cancel_screening(screening_id: int) -> bool:
    return _cancel(screening_id)
