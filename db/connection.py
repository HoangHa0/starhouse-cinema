"""
db/connection.py
----------------
Provides a context-manager database connection using mysql-connector-python.
Credentials are read from a .env file via python-dotenv — never hardcoded.

Usage:
    from db.connection import get_connection, get_staff_connection, get_readonly_connection

    with get_connection() as conn:
        cursor = conn.cursor(dictionary=True)
        cursor.execute("SELECT * FROM Movies")
        rows = cursor.fetchall()
"""

import os
from contextlib import contextmanager

import mysql.connector
from mysql.connector import Error as MySQLError
from dotenv import load_dotenv

# Load .env from the project root (one level above /db/)
load_dotenv(dotenv_path=os.path.join(os.path.dirname(__file__), '..', '.env'))


def _get_env_value(primary: str, fallback: str, default: str = '') -> str:
    value = os.getenv(primary)
    if value:
        return value
    fallback_value = os.getenv(fallback)
    if fallback_value:
        return fallback_value
    return default


def _get_config(user_env: str = 'DB_USER', password_env: str = 'DB_PASSWORD',
                default_user: str = 'root') -> dict:
    """Read DB credentials from environment variables."""
    return {
        'host':     os.getenv('DB_HOST',     'localhost'),
        'port':     int(os.getenv('DB_PORT', '3306')),
        'database': os.getenv('DB_NAME',     'cinema_db'),
        'user':     _get_env_value(user_env, 'DB_USER', default_user),
        'password': _get_env_value(password_env, 'DB_PASSWORD', ''),
        'charset':  'utf8mb4',
        'autocommit': False,
        'connection_timeout': 10,
    }


def _connect(config: dict):
    try:
        return mysql.connector.connect(**config)
    except MySQLError as e:
        raise ConnectionError(
            f"Could not connect to the database.\n"
            f"  → Check that MySQL is running and your .env credentials are correct.\n"
            f"  → MySQL error: {e}"
        ) from e


@contextmanager
def _open_connection(config: dict):
    conn = _connect(config)
    try:
        yield conn
    finally:
        if conn and conn.is_connected():
            conn.close()


@contextmanager
def get_connection():
    """
    Context manager that yields an open MySQL connection.
    Automatically closes the connection on exit — even on exception.

    Example:
        with get_connection() as conn:
            cur = conn.cursor(dictionary=True)
            cur.execute("SELECT 1")
    """
    with _open_connection(_get_config()) as conn:
        yield conn


@contextmanager
def get_staff_connection():
    """Context manager for booking portal access (cinema_staff)."""
    with _open_connection(_get_config('DB_STAFF_USER', 'DB_STAFF_PASSWORD', 'cinema_staff')) as conn:
        yield conn


@contextmanager
def get_readonly_connection():
    """Context manager for reports access (cinema_readonly)."""
    with _open_connection(_get_config('DB_READONLY_USER', 'DB_READONLY_PASSWORD', 'cinema_readonly')) as conn:
        yield conn