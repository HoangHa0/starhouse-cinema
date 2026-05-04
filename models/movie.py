"""
models/movie.py
---------------
Data-access functions for the Movies table.
All functions accept an open connection so they can participate in the
caller's transaction if needed.
"""

from db.connection import get_connection


def get_all_movies() -> list[dict]:
    """Return every movie ordered by title."""
    with get_connection() as conn:
        cur = conn.cursor(dictionary=True)
        cur.execute("""
            SELECT MovieID, MovieTitle, Genre, DurationMinutes,
                   Director, ReleaseYear, Rating
            FROM   Movies
            ORDER  BY MovieID
        """)
        return cur.fetchall()


def get_movie_by_id(movie_id: int) -> dict | None:
    """Return a single movie row or None if not found."""
    with get_connection() as conn:
        cur = conn.cursor(dictionary=True)
        cur.execute("""
            SELECT * FROM Movies WHERE MovieID = %s
        """, (movie_id,))
        return cur.fetchone()


def add_movie(title: str, genre: str, duration: int,
              director: str, year: int, rating: str,
              description: str) -> int:
    """Insert a new movie and return its new MovieID."""
    with get_connection() as conn:
        cur = conn.cursor()
        cur.execute("""
            INSERT INTO Movies
                (MovieTitle, Genre, DurationMinutes, Director,
                 ReleaseYear, Rating, Description)
            VALUES (%s, %s, %s, %s, %s, %s, %s)
        """, (title, genre, duration, director, year, rating, description))
        conn.commit()
        return cur.lastrowid


def update_movie(movie_id: int, title: str, genre: str, duration: int,
                 director: str, year: int, rating: str,
                 description: str) -> bool:
    """Update a movie. Returns True if a row was affected."""
    with get_connection() as conn:
        cur = conn.cursor()
        cur.execute("""
            UPDATE Movies
            SET    MovieTitle = %s, Genre = %s, DurationMinutes = %s,
                   Director = %s, ReleaseYear = %s, Rating = %s,
                   Description = %s
            WHERE  MovieID = %s
        """, (title, genre, duration, director, year, rating,
              description, movie_id))
        conn.commit()
        return cur.rowcount > 0


def delete_movie(movie_id: int) -> bool:
    """Delete a movie. Returns True if a row was deleted.
    Will raise IntegrityError if the movie has existing screenings."""
    with get_connection() as conn:
        cur = conn.cursor()
        cur.execute("DELETE FROM Movies WHERE MovieID = %s", (movie_id,))
        conn.commit()
        return cur.rowcount > 0