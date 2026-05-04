"""
setup_db.py
-----------
Cross-platform database setup script for the Cinema Management System.
Runs all SQL files in the correct order using mysql-connector-python,
so no shell-specific commands (< / SOURCE / Get-Content) are needed.

Reads DB credentials from the .env file in the same directory — no
passwords on the command line.

Usage (from inside the python/ directory):
    uv run python setup_db.py
    uv run python setup_db.py --reset    # drop and recreate the DB first

Works identically on Windows, macOS, and Linux.
"""

import argparse
import os
import re
import sys
import time

# mysql-connector-python and python-dotenv are project dependencies
try:
    import mysql.connector
    from mysql.connector import Error as MySQLError
except ImportError:
    print("ERROR: mysql-connector-python is not installed.")
    print("       Run:  uv sync")
    sys.exit(1)

try:
    from dotenv import load_dotenv
except ImportError:
    print("ERROR: python-dotenv is not installed.")
    print("       Run:  uv sync")
    sys.exit(1)

# ─── Load .env ────────────────────────────────────────────────────────────────
# .env lives in the same directory as this script (project root)
_ENV_PATH = os.path.join(os.path.dirname(__file__), '.env')
if not os.path.isfile(_ENV_PATH):
    print("ERROR: .env file not found.")
    print(f"       Expected at: {os.path.abspath(_ENV_PATH)}")
    print("       Run:  cp .env.example .env  then fill in your credentials.")
    sys.exit(1)
load_dotenv(dotenv_path=_ENV_PATH)

# ─── SQL files in required run order ─────────────────────────────────────────
SQL_DIR = os.path.join(os.path.dirname(__file__), "sql")

SQL_FILES = [
    ("schema.sql",      "Creating database, tables, indexes and views"),
    ("sample_data.sql", "Inserting sample data"),
    ("views.sql",       "Creating views"),
    ("procedures.sql",  "Creating stored procedures and UDFs"),
    ("triggers.sql",    "Creating triggers"),
    ("security.sql",    "Creating users and applying grants"),
    ("events.sql",      "Creating event scheduler for status updates"),
]

# ─── Helpers ─────────────────────────────────────────────────────────────────

def ok(msg: str):
    print(f"  \033[92m✔\033[0m  {msg}")

def fail(msg: str):
    print(f"  \033[91m✘\033[0m  {msg}")

def info(msg: str):
    print(f"  \033[93m→\033[0m  {msg}")

def hr():
    print("  " + "─" * 56)


def event_exists(conn, schema: str, event_name: str) -> bool:
    # Ensure connection is alive; try to reconnect if it was dropped
    try:
        if not getattr(conn, 'is_connected', lambda: True)() or not conn.is_connected():
            try:
                conn.reconnect(attempts=3, delay=0.5)
            except Exception:
                return False
    except Exception:
        # If conn doesn't implement is_connected or reconnect, fall through
        pass

    check_cursor = conn.cursor(buffered=True)
    try:
        check_cursor.execute(
            "SELECT 1 FROM information_schema.EVENTS "
            f"WHERE EVENT_SCHEMA='{schema}' AND EVENT_NAME='{event_name}'"
        )
        return check_cursor.fetchone() is not None
    finally:
        check_cursor.close()


def wait_for_event(conn, schema: str, event_name: str, attempts: int = 8, delay: float = 0.25) -> bool:
    """Retry a few times for the event to appear in information_schema.

    Some MySQL deployments can exhibit brief metadata propagation delays;
    a short retry loop avoids false negatives immediately after CREATE EVENT.
    """
    for _ in range(attempts):
        try:
            if event_exists(conn, schema, event_name):
                return True
        except MySQLError:
            # If the connection dropped, try reconnecting and retry
            try:
                if hasattr(conn, 'reconnect'):
                    conn.reconnect(attempts=2, delay=0.5)
            except Exception:
                pass
        time.sleep(delay)
    return False


def split_statements(sql: str) -> list[str]:
    """
    Split a SQL file into individual statements, respecting:
      - DELIMITER changes (needed for SPs, UDFs, triggers)
      - single-line comments (--)
      - multi-line comments (/* ... */)
    """
    # Strip block comments
    sql = re.sub(r'/\*.*?\*/', '', sql, flags=re.DOTALL)

    statements = []
    delimiter  = ';'
    current    = []

    for line in sql.splitlines():
        stripped = line.strip()

        # Skip blank lines and single-line comments
        if not stripped or stripped.startswith('--'):
            continue

        # Handle DELIMITER changes (e.g. DELIMITER $$)
        delim_match = re.match(r'^DELIMITER\s+(\S+)', stripped, re.IGNORECASE)
        if delim_match:
            delimiter = delim_match.group(1)
            continue

        current.append(line)

        # Check if this line ends the current statement
        if stripped.endswith(delimiter):
            stmt = '\n'.join(current).strip()
            # Strip the trailing delimiter
            if delimiter != ';':
                stmt = stmt[: stmt.rfind(delimiter)].strip()
            elif stmt.endswith(';'):
                stmt = stmt[:-1].strip()
            if stmt:
                statements.append(stmt)
            current = []

    # Catch any unterminated trailing statement
    if current:
        stmt = '\n'.join(current).strip()
        if stmt and not stmt.startswith('--'):
            statements.append(stmt)

    return statements


def run_sql_file(cursor, conn, filepath: str):
    """Read a SQL file, split it into statements, and execute each one."""
    with open(filepath, encoding='utf-8') as f:
        sql = f.read()

    statements = split_statements(sql)
    executed   = 0

    for stmt in statements:
        if not stmt.strip():
            continue
        try:
            cursor.execute(stmt)
            try:
                cursor.fetchall()
            except Exception:
                pass
            executed += 1
        except MySQLError as e:
            # Already-exists errors are safe to skip (idempotent re-runs)
            if e.errno in (1304, 1305, 1360, 1361):
                pass
            elif e.errno == 1227 and stmt.strip().upper().startswith("SET GLOBAL EVENT_SCHEDULER"):
                info("Skipping SET GLOBAL event_scheduler (insufficient privileges).")
            else:
                raise

    conn.commit()
    return executed


# ─── Main ────────────────────────────────────────────────────────────────────

def main():
    parser = argparse.ArgumentParser(
        description="Set up the cinema_db MySQL database using credentials from .env."
    )
    parser.add_argument(
        '--reset', action='store_true',
        help='Drop cinema_db first (WARNING: deletes all data)'
    )
    args = parser.parse_args()

    print()
    print("  \033[1m🎬  Cinema Management System — Database Setup\033[0m")
    hr()

    # ── Read credentials from .env ────────────────────────────────────────────
    host     = os.getenv('DB_HOST',     'localhost')
    port     = int(os.getenv('DB_PORT', '3306'))
    user     = os.getenv('DB_USER',     'root')
    password = os.getenv('DB_PASSWORD', '')

    info(f"Credentials loaded from .env")
    info(f"Connecting to MySQL at {host}:{port} as '{user}'...")

    # ── Connect (no database selected — schema.sql creates it) ───────────────
    try:
        conn = mysql.connector.connect(
            host       = host,
            port       = port,
            user       = user,
            password   = password,
            charset    = 'utf8mb4',
            autocommit = False,
            use_pure   = True
        )
        cursor = conn.cursor(buffered=True)
        ok("Connected.")
    except MySQLError as e:
        fail(f"Could not connect: {e}")
        fail("Check that MySQL is running and your .env credentials are correct.")
        sys.exit(1)

    # ── Optional reset ────────────────────────────────────────────────────────
    if args.reset:
        confirm = input("\n  WARNING: --reset will DELETE all data in cinema_db.\n"
                        "  Type 'yes' to confirm: ").strip().lower()
        if confirm != 'yes':
            info("Reset cancelled. Exiting.")
            cursor.close()
            conn.close()
            sys.exit(0)
        info("Dropping cinema_db...")
        cursor.execute("DROP DATABASE IF EXISTS cinema_db")
        conn.commit()
        ok("cinema_db dropped.")

    # ── Run SQL files in order ────────────────────────────────────────────────
    print()
    hr()
    all_ok = True

    for filename, description in SQL_FILES:
        filepath = os.path.join(SQL_DIR, filename)
        if not os.path.isfile(filepath):
            fail(f"{filename} not found at {filepath}")
            all_ok = False
            continue

        info(f"[{filename}]  {description}...")
        try:
            count = run_sql_file(cursor, conn, filepath)
            ok(f"Done — {count} statement(s) executed.")
            if filename == "schema.sql":
                try:
                    conn.database = "cinema_db"
                    cursor.execute("USE cinema_db")
                except MySQLError as e:
                    fail(f"Could not select cinema_db: {e}")
                    all_ok = False
                    break
            if filename == "events.sql":
                found = wait_for_event(conn, "cinema_db", "ev_update_screening_status")
                if found:
                    ok("Event ev_update_screening_status created.")
                else:
                    info("Event ev_update_screening_status not visible after setup.")
                    info("If you do not see it, re-run sql/events.sql or check EVENT privilege.")
                    # Try to surface any MySQL warnings to aid debugging
                    try:
                        wcur = conn.cursor(buffered=True)
                        wcur.execute("SHOW WARNINGS")
                        warns = wcur.fetchall()
                        wcur.close()
                        if warns:
                            info("MySQL warnings after events.sql:")
                            for w in warns:
                                info(str(w))
                    except Exception:
                        pass
        except MySQLError as e:
            fail(f"Error in {filename}: {e}")
            try:
                if getattr(conn, 'is_connected', lambda: False)() and conn.is_connected():
                    conn.rollback()
            except Exception as re_err:
                info(f"Could not rollback connection: {re_err}")
            all_ok = False
            break

    try:
        cursor.close()
    except Exception:
        pass
    try:
        conn.close()
    except Exception:
        pass

    # ── Result ────────────────────────────────────────────────────────────────
    hr()
    if all_ok:
        print()
        ok("All SQL files imported successfully.")
        ok("Database cinema_db is ready.")
        print()
        print("  Run the app:")
        print("    uv run python main.py")
        print()
    else:
        print()
        fail("Setup completed with errors. Check messages above.")
        sys.exit(1)


if __name__ == '__main__':
    main()