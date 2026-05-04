"""
main.py
-------
Entry point for the Cinema Management System.
Starts the Flask API server and auto-opens the browser.

Usage:
    python main.py
    — or —
    uv run python main.py
"""

import sys
import webbrowser
import threading
from db.connection import get_connection


def _check_db_connection() -> bool:
    """Verify the DB is reachable before launching the server."""
    try:
        with get_connection() as conn:
            cur = conn.cursor()
            cur.execute("SELECT 1")
            cur.fetchone()
        return True
    except ConnectionError as e:
        print(f"\n  ✘  {e}\n")
        return False


def _open_browser():
    """Open the browser after a short delay to let Flask start."""
    import time
    time.sleep(1.5)
    webbrowser.open('http://localhost:5000')


if __name__ == '__main__':
    print("\n  🎬  Cinema Management System  —  starting up...")

    if not _check_db_connection():
        print("  Cannot connect to the database. Exiting.\n")
        sys.exit(1)

    print("  ✔  Database connection OK")
    print("  →  Starting Flask server on http://localhost:5000\n")

    # Auto-open browser in a background thread
    threading.Thread(target=_open_browser, daemon=True).start()

    from app import app
    app.run(host='0.0.0.0', port=5000, debug=False)