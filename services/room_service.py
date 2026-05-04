"""
services/room_service.py
-------------------------
CRUD service for CinemaRooms. Wraps model functions with validation
and error handling for the Flask API layer.
"""

import mysql.connector
from models import RoomInUse
from models.room import (
    get_all_rooms, get_room_by_id, get_seats_for_room,
    get_booked_seat_ids, add_room as _add,
    update_room as _update, delete_room as _delete,
)


def list_rooms() -> list[dict]:
    return get_all_rooms()


def get_room(room_id: int) -> dict | None:
    return get_room_by_id(room_id)


def get_seats(room_id: int) -> list[dict]:
    return get_seats_for_room(room_id)


def get_booked_seats(screening_id: int) -> list[int]:
    return list(get_booked_seat_ids(screening_id))


def add_room(name: str, capacity: int,
             room_type: str = 'Standard', has_dolby: bool = False) -> int:
    return _add(name, capacity, room_type, has_dolby)


def update_room(room_id: int, name: str, capacity: int,
                room_type: str = 'Standard', has_dolby: bool = False) -> bool:
    return _update(room_id, name, capacity, room_type, has_dolby)


def delete_room(room_id: int) -> bool:
    """Delete a room. Raises RoomInUse if it has future screenings."""
    try:
        return _delete(room_id)
    except mysql.connector.Error as e:
        if e.errno == 1451:
            raise RoomInUse(
                "Cannot delete this room — it has existing screenings."
            ) from e
        raise
