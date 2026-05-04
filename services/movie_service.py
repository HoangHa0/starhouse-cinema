"""
services/movie_service.py
--------------------------
CRUD service for Movies. Wraps model functions with validation and
error handling for the Flask API layer.
"""

import mysql.connector
from models import MovieInUse
from models.movie import (
    get_all_movies, get_movie_by_id, add_movie as _add,
    update_movie as _update, delete_movie as _delete,
)


def list_movies(genre_filter: str = None) -> list[dict]:
    """List all movies, optionally filtered by genre."""
    movies = get_all_movies()
    if genre_filter:
        movies = [m for m in movies if m['Genre'] == genre_filter]
    return movies


def get_movie(movie_id: int) -> dict | None:
    return get_movie_by_id(movie_id)


def add_movie(title: str, genre: str, duration: int,
              director: str = None, year: int = None,
              rating: str = None, description: str = None) -> int:
    return _add(title, genre, duration, director, year, rating, description)


def update_movie(movie_id: int, title: str, genre: str, duration: int,
                 director: str = None, year: int = None,
                 rating: str = None, description: str = None) -> bool:
    return _update(movie_id, title, genre, duration, director, year,
                   rating, description)


def delete_movie(movie_id: int) -> bool:
    """Delete a movie. Raises MovieInUse if it has active screenings."""
    try:
        return _delete(movie_id)
    except mysql.connector.Error as e:
        if e.errno == 1451:  # FK constraint violation
            raise MovieInUse(
                "Cannot delete this movie — it has existing screenings."
            ) from e
        raise
