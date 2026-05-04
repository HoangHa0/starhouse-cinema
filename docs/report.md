# Project Report: Starhouse Cinema Management System
### Project 08 — Movie and Cinema Room Management System
**Course:** Introduction to Databases  
**Instructor:** hung.tran@neu.edu.vn

---

## Table of Contents

1. [Project Overview](#1-project-overview)
2. [Database Design](#2-database-design)
   - 2.1 Entity-Relationship Model
   - 2.2 Relational Schema & Table Structures
   - 2.3 Constraints and Normalization
   - 2.4 Advanced Database Objects
3. [System Implementation](#3-system-implementation)
   - 3.1 System Architecture
   - 3.2 Python Application Layer
   - 3.3 REST API Design
   - 3.4 Database Security & Access Control
   - 3.5 Backup and Recovery
4. [Interface & Features](#4-interface--features)
   - 4.1 Box Office Portal
   - 4.2 Admin Dashboard
   - 4.3 Reports Portal
5. [End-to-End Booking Walkthrough](#5-end-to-end-booking-walkthrough)
6. [Design Decisions & Justifications](#6-design-decisions--justifications)
7. [Conclusion & Recommendations](#7-conclusion--recommendations)
8. [References](#8-references)

---

## 1. Project Overview

### 1.1 Introduction

The **Starhouse Cinema Management System** is a full-stack database-driven application developed to fulfill the requirements of Project 08: Movie and Cinema Room Management System. The system manages the complete operational workflow of a modern cinema — from managing its movie catalogue and room configurations to scheduling screenings, processing customer ticket bookings, and generating business intelligence reports.

The project was built with a clear emphasis on **demonstrating core database engineering skills**: a well-normalized relational schema, advanced SQL objects (indexes, views, stored procedures, user-defined functions, and triggers), role-based database security, and automated backup and recovery procedures. These database capabilities are complemented by a Python/Flask application server and a browser-based user interface, forming a production-quality three-tier application.

### 1.2 System Objectives

The system is designed to achieve the following operational objectives:

- Allow cinema **staff** to browse upcoming screenings, book specific seats for customers on an interactive seat map, cancel tickets with automatic refund recording, and look up existing bookings.
- Allow **administrators** to perform full create, read, update, and delete (CRUD) operations on movies, cinema rooms, screening schedules, and customer records.
- Allow **analysts** to view read-only business reports covering daily occupancy, revenue by movie, and room utilization — without exposure to any administrative tools.
- Ensure **data integrity** is maintained automatically by the database itself through triggers and constraints, even if the application layer behaves unexpectedly.
- Enforce **database security** through three separate role-based MySQL user accounts, each holding the minimum privileges required for their function.

### 1.3 Technology Stack

| Layer | Technology |
|---|---|
| Database | MySQL 8.0 |
| Application Server | Python 3.x with Flask |
| DB Driver | mysql-connector-python |
| Frontend | HTML5 + Vanilla JavaScript (fetch API) |
| Environment Config | python-dotenv |
| Dependency Management | uv / pyproject.toml |
| Backup | Bash + mysqldump |

---

## 2. Database Design

### 2.1 Entity-Relationship Model

The database is designed around seven core entities. Their relationships reflect the real-world operations of a cinema: movies are shown in rooms, screenings tie a movie to a room at a specific time, customers purchase tickets for specific seats at specific screenings, and every ticket has a corresponding payment record.

> **[IMAGE PLACEHOLDER — ER Diagram]**
> *Insert the Entity-Relationship Diagram here. The diagram (`erd.png`) is located in the project's `docs/` directory. It should be rendered at full width. The diagram shows the seven entities — Movies, CinemaRooms, Seats, Screenings, Customers, Tickets, and Payments — and the relationships between them, including cardinalities (one-to-many, many-to-one).*

The high-level entity relationships are summarized as follows:

- **Movies** to **Screenings**: One-to-Many. A single movie can be scheduled for many screenings.
- **CinemaRooms** to **Screenings**: One-to-Many. A single room can host many screenings (at different times).
- **CinemaRooms** to **Seats**: One-to-Many. A room contains many physical seats.
- **Screenings** to **Tickets**: One-to-Many. A single screening generates many tickets.
- **Customers** to **Tickets**: One-to-Many. A customer can hold many tickets.
- **Seats** to **Tickets**: One-to-Many. A seat record can appear in many tickets across different screenings (but only one non-cancelled ticket per screening, enforced by a unique constraint).
- **Tickets** to **Payments**: One-to-Many. A ticket can have up to two payment records — an initial payment and a subsequent refund.

### 2.2 Relational Schema & Table Structures

The database, named `cinema_db`, uses the `utf8mb4` character set and `utf8mb4_unicode_ci` collation to support international characters. It comprises exactly **seven tables**.

---

#### Table 1: `Movies`

Stores the cinema's film catalogue. Movie information is independent of scheduling.

| Column | Type | Constraints | Description |
|---|---|---|---|
| `MovieID` | INT | PK, AUTO_INCREMENT | Unique movie identifier |
| `MovieTitle` | VARCHAR(200) | NOT NULL | Title of the film |
| `Genre` | ENUM | NOT NULL | Controlled vocabulary: Action, Comedy, Drama, Horror, Romance, Sci-Fi, Thriller, Animation, Documentary, Fantasy |
| `DurationMinutes` | SMALLINT | NOT NULL, CHECK (> 0 AND ≤ 600) | Runtime in minutes |
| `Director` | VARCHAR(150) | NULL | Director name |
| `ReleaseYear` | YEAR | CHECK (≥ 1888) | Year of theatrical release |
| `Rating` | ENUM | NULL | Content rating: G, PG, PG-13, R, NC-17 |
| `Description` | TEXT | NULL | Plot summary |
| `CreatedAt` | DATETIME | DEFAULT CURRENT_TIMESTAMP | Record creation timestamp |

**Key design choice:** `Genre` and `Rating` are defined as `ENUM` columns rather than free-text `VARCHAR`. This enforces a controlled vocabulary at the database level, preventing data-entry errors (e.g., "Acton" instead of "Action") and enabling fast, index-friendly filtering.

---

#### Table 2: `CinemaRooms`

Represents the physical screening rooms inside the building.

| Column | Type | Constraints | Description |
|---|---|---|---|
| `RoomID` | INT | PK, AUTO_INCREMENT | Unique room identifier |
| `RoomName` | VARCHAR(100) | NOT NULL, UNIQUE | Descriptive name (e.g., "Room 3 - IMAX") |
| `Capacity` | SMALLINT | NOT NULL, CHECK (> 0 AND ≤ 1000) | Total seat count |
| `RoomType` | ENUM | NOT NULL, DEFAULT 'Standard' | Type: Standard, IMAX, 4DX, VIP |
| `HasDolby` | TINYINT(1) | NOT NULL, DEFAULT 0 | Boolean flag for Dolby audio |
| `CreatedAt` | DATETIME | DEFAULT CURRENT_TIMESTAMP | Record creation timestamp |

**Key constraint:** `UNIQUE (RoomName)` ensures no two rooms can share the same name.

---

#### Table 3: `Seats`

Stores every individual physical seat in every room. This is a deliberate design choice: by representing seats as individual rows rather than a number on a ticket, the schema enables SQL-level queries ("find all wheelchair seats in Room 3"), supports different seat types, and provides the foreign key anchor required for the double-booking prevention constraint.

| Column | Type | Constraints | Description |
|---|---|---|---|
| `SeatID` | INT | PK, AUTO_INCREMENT | Unique seat identifier |
| `RoomID` | INT | FK → CinemaRooms, NOT NULL | The room this seat belongs to |
| `SeatRow` | CHAR(2) | NOT NULL | Row label (A, B, … F) |
| `SeatNumber` | TINYINT | NOT NULL | Seat number within the row (1–10) |
| `SeatType` | ENUM | NOT NULL, DEFAULT 'Standard' | Standard, VIP, or Wheelchair |

**Key constraint:** `UNIQUE (RoomID, SeatRow, SeatNumber)` — no duplicate seat positions within a room.

---

#### Table 4: `Screenings`

The pivotal scheduling table. Links one movie to one room at a specific date and time.

| Column | Type | Constraints | Description |
|---|---|---|---|
| `ScreeningID` | INT | PK, AUTO_INCREMENT | Unique screening identifier |
| `MovieID` | INT | FK → Movies, NOT NULL | The film being shown |
| `RoomID` | INT | FK → CinemaRooms, NOT NULL | The room it plays in |
| `ScreeningDate` | DATE | NOT NULL | Calendar date of the screening |
| `ScreeningTime` | TIME | NOT NULL | Start time |
| `ScreeningDurationMinutes` | SMALLINT | NOT NULL, CHECK (> 0 AND ≤ 600) | Total duration including ads |
| `Price` | DECIMAL(10,2) | NOT NULL, CHECK (≥ 0) | Ticket price in VND |
| `AvailableSeats` | SMALLINT | NOT NULL, CHECK (≥ 0) | Remaining seats; auto-managed by triggers |
| `Status` | ENUM | NOT NULL, DEFAULT 'Scheduled' | Scheduled, Ongoing, Completed, Cancelled |
| `CreatedAt` | DATETIME | DEFAULT CURRENT_TIMESTAMP | Record creation timestamp |

**Key constraint:** `UNIQUE (RoomID, ScreeningDate, ScreeningTime)` — a room cannot screen two films simultaneously.

**`AvailableSeats`** is the most behaviorally significant column in this table. Rather than computing seat availability on every query (which would require a `COUNT` across the Tickets table), this column is stored redundantly and kept accurate by database triggers. This is a deliberate denormalization trade-off: it sacrifices a small amount of storage to achieve significantly faster read performance on the most common query pattern.

**`Status` automation:** A MySQL Event Scheduler runs on a one-minute interval, automatically transitioning screening statuses. It is designed to handle server downtime gracefully: it first marks any screening whose end time has passed as `Completed` (regardless of whether it was previously `Scheduled` or `Ongoing`), then marks any remaining screenings whose start time has passed as `Ongoing`. This two-step approach ensures that screenings which started and ended while the server was offline are resolved correctly.

---

#### Table 5: `Customers`

Stores registered cinema customers — people who purchase tickets.

| Column | Type | Constraints | Description |
|---|---|---|---|
| `CustomerID` | INT | PK, AUTO_INCREMENT | Unique customer identifier |
| `CustomerName` | VARCHAR(150) | NOT NULL | Full name |
| `PhoneNumber` | VARCHAR(20) | UNIQUE | Phone number (no two accounts for the same number) |
| `Email` | VARCHAR(200) | UNIQUE, CHECK (LIKE '%@%.%') | Email address |
| `DateOfBirth` | DATE | NULL | Date of birth |
| `CreatedAt` | DATETIME | DEFAULT CURRENT_TIMESTAMP | Record creation timestamp |

**Constraint:** The `CHECK (Email LIKE '%@%.%')` constraint means the database itself rejects syntactically invalid email addresses before they ever reach the application.

---

#### Table 6: `Tickets`

The core transactional table. Each row represents exactly one seat booked by one customer at one screening.

| Column | Type | Constraints | Description |
|---|---|---|---|
| `TicketID` | INT | PK, AUTO_INCREMENT | Unique ticket identifier |
| `CustomerID` | INT | FK → Customers, NOT NULL | The purchasing customer |
| `ScreeningID` | INT | FK → Screenings, NOT NULL | The screening being attended |
| `SeatID` | INT | FK → Seats, NOT NULL | The specific seat reserved |
| `Status` | ENUM | NOT NULL, DEFAULT 'Booked' | Booked, Cancelled, or Used |
| `BookedAt` | DATETIME | DEFAULT CURRENT_TIMESTAMP | Time of booking |
| `UpdatedAt` | DATETIME | ON UPDATE CURRENT_TIMESTAMP | Last modification timestamp |

**The most critical constraint in the entire schema:** `UNIQUE (ScreeningID, SeatID)`. This database-level guarantee ensures that no two customers can hold the same seat at the same screening — even if a concurrency bug in the application attempts to book it twice simultaneously. The constraint works in tandem with the `trg_prevent_overbooking` trigger to form a two-layer defense against double-booking.

---

#### Table 7: `Payments`

Records every financial transaction — both initial charges and subsequent refunds — linked to a ticket.

| Column | Type | Constraints | Description |
|---|---|---|---|
| `PaymentID` | INT | PK, AUTO_INCREMENT | Unique payment identifier |
| `TicketID` | INT | FK → Tickets, NOT NULL | The ticket this payment is for |
| `Amount` | DECIMAL(10,2) | NOT NULL, CHECK (≥ 0) | Transaction amount in VND |
| `PaymentMethod` | ENUM | NOT NULL, DEFAULT 'Cash' | Cash, Credit Card, Debit Card, E-Wallet, Online |
| `PaymentType` | ENUM | NOT NULL, DEFAULT 'Payment' | Payment or Refund |
| `PaidAt` | DATETIME | DEFAULT CURRENT_TIMESTAMP | Transaction timestamp |
| `Note` | VARCHAR(255) | NULL | Optional notes |

**Why separate Payments from Tickets?** A single ticket can generate two payment records: an initial `Payment` and a later `Refund`. By keeping them as separate rows with a `PaymentType` discriminator, revenue reporting is accurate and unambiguous. Gross revenue is computed by summing only `PaymentType = 'Payment'` rows; net revenue by subtracting `Refund` rows.

---

### 2.3 Constraints and Normalization

**Foreign Key Strategy:** All foreign key constraints are defined with `ON DELETE RESTRICT` and `ON UPDATE CASCADE`. The `RESTRICT` policy means the database will refuse to delete a parent record (e.g., a Movie) if child records referencing it exist (e.g., Screenings). This prevents orphaned records and ensures referential integrity. The application's service layer catches these database errors and translates them into user-friendly messages such as: *"Cannot delete this movie — it has existing screenings."*

**Normalization:** The schema adheres to Third Normal Form (3NF). Each table stores attributes that describe only one entity; no derived or transitionally-dependent data is stored directly. The one deliberate exception — the `AvailableSeats` column in `Screenings` — is a justified denormalization for performance, kept consistent by triggers rather than application code.

**Check Constraints:** Multiple `CHECK` constraints enforce domain logic at the lowest possible layer. Examples include: `DurationMinutes > 0 AND DurationMinutes <= 600`, `Price >= 0`, `Amount >= 0`, `ReleaseYear >= 1888`, and the email format check.

**Unique Constraints:** Beyond primary keys, nine `UNIQUE` constraints enforce business rules directly in the schema: no duplicate room names, no duplicate email addresses or phone numbers, no seat appearing twice in a room, no room scheduled for two films at the same time, and — crucially — no seat double-booked for the same screening.

---

### 2.4 Advanced Database Objects

#### Indexes

Nine indexes are created beyond the default primary key indexes. Each targets a specific, frequently-executed query pattern.

| Index | Table(s) | Columns | Purpose |
|---|---|---|---|
| `idx_screenings_date_room` | Screenings | `ScreeningDate, RoomID` | "Show screenings on a specific date for a room" — the most common query pattern |
| `idx_screenings_movie` | Screenings | `MovieID` | "Show all screenings for movie X" (Now Showing page) |
| `idx_tickets_screening` | Tickets | `ScreeningID` | Occupancy lookups: "how many tickets does this screening have?" |
| `idx_tickets_customer` | Tickets | `CustomerID` | Customer booking history |
| `idx_tickets_status` | Tickets | `Status` | Filtering active vs. cancelled tickets |
| `idx_movies_genre` | Movies | `Genre` | Genre-based movie filtering |
| `idx_seats_room` | Seats | `RoomID` | Seat map rendering: "get all seats for Room 3" |
| `idx_payments_paid_at` | Payments | `PaidAt` | Revenue reports grouped by payment date |
| `idx_payments_type` | Payments | `PaymentType` | Separating payment rows from refund rows |

The composite index `idx_screenings_date_room (ScreeningDate, RoomID)` is particularly impactful. It is designed to serve the daily schedule query — one of the most frequent read operations in a cinema system — by enabling MySQL to jump directly to rows matching a specific date without a full table scan.

#### Views

Three views are defined to abstract complex multi-table JOIN queries into reusable, named objects.

**View 1: `daily_schedule`**

The most important view, used across the entire application for scheduling queries. It joins `Screenings`, `Movies`, and `CinemaRooms` and computes an `OccupancyPct` column automatically.

```sql
SELECT
    sc.ScreeningID, sc.ScreeningDate, sc.ScreeningTime,
    m.MovieTitle, m.Genre, m.DurationMinutes, m.Rating,
    r.RoomName, r.RoomType, r.HasDolby,
    sc.Price, sc.AvailableSeats, r.Capacity,
    ROUND((r.Capacity - sc.AvailableSeats) / r.Capacity * 100, 1) AS OccupancyPct,
    sc.Status
FROM Screenings sc
JOIN Movies m      ON sc.MovieID = m.MovieID
JOIN CinemaRooms r ON sc.RoomID  = r.RoomID
ORDER BY sc.ScreeningDate, sc.ScreeningTime;
```

**View 2: `revenue_by_movie`**

Aggregates confirmed revenue per movie. Crucially, it only counts tickets with `Status = 'Booked'` (or `'Used'` in service-layer queries) and payments with `PaymentType = 'Payment'`, which ensures cancelled tickets and refunds are excluded from revenue figures.

**View 3: `room_utilisation`**

Aggregates occupancy and revenue performance per room, restricted to `Completed` screenings only. It calculates an `OverallOccupancyPct` using `NULLIF` to safely handle rooms with no completed screenings (avoiding division-by-zero). The application's `report_service.py` layer can bypass this view and query base tables directly when a user requests a specific date-range analysis, enabling dynamic temporal filtering.

#### Stored Procedures

**Procedure 1: `book_ticket`**

This stored procedure encapsulates the entire ticket booking workflow as a single, atomic database operation. Its signature is:

```sql
CALL book_ticket(
    p_customer_id   INT,
    p_screening_id  INT,
    p_seat_id       INT,
    p_pay_method    VARCHAR,
    OUT p_ticket_id INT
);
```

The procedure executes the following steps:

1. **Locks** the target `Screenings` row using `SELECT ... FOR UPDATE`, preventing race conditions where two simultaneous bookings compete for the last available seat.
2. **Validates** that the screening exists and its status is `'Scheduled'` or `'Ongoing'`.
3. **Validates** that the requested seat belongs to the room assigned to this screening.
4. **Checks** that the seat is not already booked for this screening.
5. **Checks** that `AvailableSeats > 0`.
6. **Executes** a `START TRANSACTION` that inserts a row into `Tickets` and a row into `Payments`, then `COMMIT`s. If either insert fails, the entire transaction is rolled back.
7. **Returns** the newly created `TicketID` via the `OUT` parameter.

The use of `START TRANSACTION` ensures **atomicity**: it is impossible for a ticket to exist without a corresponding payment record, or vice versa. The application layer leverages this by calling the procedure multiple times within its own logic or by passing multiple seat IDs to the API, enabling multi-seat bookings in a single user action.

**Procedure 2: `cancel_ticket`**

Handles ticket cancellation and refund recording atomically.

```sql
CALL cancel_ticket(
    p_ticket_id     INT,
    OUT p_refund_amt DECIMAL
);
```

The procedure fetches the ticket with a `FOR UPDATE` lock, validates it is currently `'Booked'`, then within a single transaction: updates the ticket status to `'Cancelled'`, inserts a `Refund` row into `Payments`, and increments `AvailableSeats` on the corresponding screening. It returns the refund amount via the `OUT` parameter.

#### User-Defined Functions (UDFs)

**UDF 1: `fn_occupancy_rate(p_screening_id)`**

Returns the real-time percentage of seats occupied for a given screening. Formula: `ROUND((Capacity - AvailableSeats) / Capacity * 100, 2)`. By centralizing this calculation in a UDF, any change to the occupancy formula (e.g., excluding wheelchair seats from the denominator) requires only a single update in the database, and all reports immediately reflect the change.

**UDF 2: `fn_revenue_per_screening(p_screening_id)`**

Returns the total confirmed revenue for a single screening by summing `Payments.Amount` where `PaymentType = 'Payment'` and the associated ticket is `'Booked'` or `'Used'`. This UDF is used in the Admin's per-screening revenue report.

#### Triggers

Four triggers are defined, working together as a comprehensive data integrity system.

**Trigger 1: `trg_after_ticket_insert` (AFTER INSERT on Tickets)**

Fires after every new ticket insertion. If the new ticket has `Status = 'Booked'`, it decrements `AvailableSeats` in the corresponding `Screenings` row by 1. A floor guard (`AND AvailableSeats > 0`) ensures the counter never goes negative.

**Trigger 2: `trg_after_ticket_cancel` (AFTER UPDATE on Tickets)**

Fires after every ticket update. If a ticket's status changes from any non-cancelled state to `'Cancelled'`, it increments `AvailableSeats` by 1. The guard `OLD.Status <> 'Cancelled'` prevents a double-increment if a cancelled ticket is somehow updated again.

**Trigger 3: `trg_prevent_overbooking` (BEFORE INSERT on Tickets)**

The most important trigger — the last line of defense against overbooking. It fires before every ticket insertion and raises a `SQLSTATE '45000'` error if `AvailableSeats <= 0`. This trigger cannot be bypassed by the application layer, a direct SQL connection, or a concurrent race condition. This is the principle of **defence in depth**: even if every other check fails, this trigger will block overbooking at the database level.

**Trigger 4: `trg_prevent_past_screenings` (BEFORE INSERT on Screenings)**

Fires before any new screening is created. If `ScreeningDate < CURDATE()` or it is today but the `ScreeningTime < CURTIME()`, the insert is rejected. This prevents the creation of screenings in the past, which would skew reports and potentially allow bookings for dates that have already passed. This trigger is installed after the sample data is loaded, preserving historical seed records while protecting future data integrity.

The triggers form two functional groups:

```
--- Seat Accounting Loop (on Tickets table) ---
Book ticket   → trg_prevent_overbooking (BEFORE INSERT: block if full)
              → ticket inserted
              → trg_after_ticket_insert (AFTER INSERT: AvailableSeats - 1)

Cancel ticket → ticket updated to 'Cancelled'
              → trg_after_ticket_cancel (AFTER UPDATE: AvailableSeats + 1)

--- Scheduling Gatekeeper (on Screenings table) ---
Create Screening → trg_prevent_past_screenings (BEFORE INSERT: block if past date)
```

> **[IMAGE PLACEHOLDER — Trigger Flow Diagram]**
> *Insert a diagram here illustrating the "Seat Accounting Loop" and how the three Tickets-table triggers interact with a booking and cancellation event. The diagram should show: (1) a booking event flowing through `trg_prevent_overbooking` → INSERT → `trg_after_ticket_insert`; (2) a cancellation event flowing through UPDATE → `trg_after_ticket_cancel`.*

---

## 3. System Implementation

### 3.1 System Architecture

The Starhouse Cinema Management System follows a classic **three-tier (N-Tier) architecture**, where each layer has a single, well-defined responsibility and communicates only with adjacent layers.

```
┌─────────────────────────────────────────────┐
│   PRESENTATION LAYER (Browser)              │
│   HTML + JavaScript (fetch API)             │
│   Box Office Portal | Admin | Reports       │
└───────────────┬─────────────────────────────┘
                │  HTTP / JSON
                ▼
┌─────────────────────────────────────────────┐
│   APPLICATION LAYER (Flask + Python)        │
│   app.py → services/ → models/              │
└───────────────┬─────────────────────────────┘
                │  mysql-connector-python
                ▼
┌─────────────────────────────────────────────┐
│   DATA LAYER (MySQL 8.0)                    │
│   7 Tables, 4 Triggers, 3 Views,            │
│   2 Stored Procedures, 2 UDFs, 9 Indexes    │
└─────────────────────────────────────────────┘
```

**Tier 1 — Presentation Layer:** Pure HTML and JavaScript files (`cinema_booking_ui.html`, `cinema_admin_ui.html`, `cinema_reports_ui.html`). The UI never accesses the database directly. All data communication is via asynchronous `fetch()` calls to the API, which return JSON. The pages update dynamically without full reloads.

**Tier 2 — Application Layer:** A Flask server (`app.py`) acts as the API gateway. It receives HTTP requests, delegates to the **services layer** (`services/`) for business logic validation, which in turn calls the **models layer** (`models/`) to execute raw SQL queries. The server returns JSON responses.

**Tier 3 — Data Layer:** MySQL 8.0 holds all persistent data. The database layer is not passive — it actively enforces rules through triggers, stored procedures, and constraints that function independently of the application layer.

**The two-layer internal structure of Tier 2 (Models vs. Services) is a key design decision:**

| `models/` (Data Access) | `services/` (Business Logic) |
|---|---|
| Knows SQL; does not know business rules | Knows business rules; does not know SQL |
| e.g., `get_all_movies()` runs a `SELECT` | e.g., `list_movies(genre)` filters by genre |
| Returns raw Python dictionaries | Translates DB errors into friendly typed exceptions |

This separation means switching the database engine from MySQL to PostgreSQL would require changing only the `models/` layer — all services, routes, and UI code would be unaffected.

### 3.2 Python Application Layer

#### Database Connection (`db/connection.py`)

The connection module uses two Python patterns to manage database connections safely:

- **python-dotenv**: Database credentials (host, port, username, password) are loaded from a `.env` file at runtime. Passwords are never hardcoded in source files. The repository contains only `.env.example` with placeholder values; the `.env` file itself is excluded by `.gitignore`.

- **Context Manager (`@contextmanager`)**: The connection is wrapped in a Python context manager. This guarantees the connection is always closed and resources are released — even if an exception occurs mid-operation — preventing connection leaks.

The module exposes three role-specific factory functions, each opening a connection using a different database user account:

```python
get_connection()          # Admin CRUD — uses cinema_admin
get_staff_connection()    # Booking operations — uses cinema_staff
get_readonly_connection() # Reports — uses cinema_readonly
```

#### Custom Exception Hierarchy (`models/__init__.py`)

Rather than allowing raw MySQL error messages to surface to the user interface, the application defines a hierarchy of domain-specific exceptions:

```
CinemaError (base)
├── ScreeningNotFound
├── SeatNotFound
├── SeatAlreadyBooked
├── NoSeatsAvailable
├── OverbookingDenied
├── TicketNotFound
├── TicketNotCancellable
├── CustomerNotFound
├── MovieInUse
├── RoomInUse
└── CustomerInUse
```

When MySQL raises a `SQLSTATE '45000'` error with a message like `"Seat is already booked for this screening"`, the `booking_service._classify_mysql_error()` method parses the message, raises `SeatAlreadyBooked`, and Flask's error handler maps that exception to an HTTP `409 Conflict` response with a structured JSON error body. The UI consistently receives clean, actionable error messages.

#### SQL Injection Prevention

All database queries use **parameterized queries** (`%s` placeholder with a tuple of values). String concatenation to build SQL queries is never used anywhere in the codebase:

```python
# SAFE — used throughout the project
cursor.execute("SELECT * FROM Movies WHERE MovieID = %s", (movie_id,))

# UNSAFE — never used
cursor.execute(f"SELECT * FROM Movies WHERE MovieID = {movie_id}")
```

This approach completely prevents SQL injection attacks, as user-supplied input is never interpreted as SQL syntax.

### 3.3 REST API Design

The API follows REST conventions: resource names are nouns in the URL path, and HTTP verbs (`GET`, `POST`, `PUT`, `DELETE`) indicate the intended action.

| Method | URL | Action |
|---|---|---|
| `GET` | `/api/movies` | List all movies |
| `GET` | `/api/movies/{id}` | Get single movie |
| `POST` | `/api/movies` | Create a movie |
| `PUT` | `/api/movies/{id}` | Update a movie |
| `DELETE` | `/api/movies/{id}` | Delete a movie |
| `GET` | `/api/screenings?upcoming=true` | List upcoming screenings |
| `GET` | `/api/screenings/{id}/seats` | Get seat availability map |
| `POST` | `/api/customers` | Create or fetch a customer |
| `POST` | `/api/bookings` | Book one or more seats in one action |
| `POST` | `/api/bookings/cancel` | Cancel a ticket |
| `GET` | `/api/reports/today` | Today's occupancy report |
| `GET` | `/api/reports/revenue` | Revenue by movie report |
| `GET` | `/api/reports/rooms` | Room utilisation report |

The API uses standard HTTP status codes to communicate outcomes: `200 OK` for successful reads, `201 Created` for successful resource creation, `400 Bad Request` for invalid input, `404 Not Found` for missing resources, `409 Conflict` for business rule violations (seat already booked, overbooking denied), and `500 Internal Server Error` for unexpected failures.

A custom `_serialise()` helper function handles the type-conversion challenge that arises because MySQL returns Python types that are not natively JSON-serializable: `decimal.Decimal` is converted to `float`, `datetime.date` to ISO 8601 string, and `datetime.timedelta` to a `"HH:MM:SS"` string.

### 3.4 Database Security & Access Control

Security is implemented at the database level through three dedicated MySQL user accounts, following the **principle of least privilege** — each account is granted only the permissions it needs to perform its function.

#### User Accounts

**`cinema_admin@localhost`**

The administrative superuser. Used by the admin application backend and the DBA.
- **Privileges:** `ALL PRIVILEGES ON cinema_db.*`
- **Password Policy:** Expires every 90 days; account locks after 5 consecutive failed login attempts.
- **Can do:** Full DDL, DML, and user management.

**`cinema_staff@localhost`**

Used by the Box Office Portal (the public-facing booking application).
- **Privileges:** `SELECT` on Movies, CinemaRooms, Seats, Screenings, Tickets, Payments; `SELECT` and `INSERT` on Customers; `EXECUTE` on the `book_ticket` and `cancel_ticket` stored procedures; `SELECT` on the `daily_schedule` view.
- **Password Policy:** Expires every 180 days.
- **Cannot do:** Direct `INSERT`, `UPDATE`, or `DELETE` on Tickets or Payments; any DDL; access stored procedures other than the two booking procedures; access other databases.
- **Why this matters:** Staff can only modify ticket data by calling the controlled, validated stored procedures. They cannot execute arbitrary `INSERT INTO Tickets` statements.

**`cinema_readonly@localhost`**

Used by the Reports Portal and analysts.
- **Privileges:** `SELECT` on Movies, Screenings, Tickets, Payments, CinemaRooms; `SELECT` on all three views; `EXECUTE` on both UDFs.
- **Password Policy:** Expires every 365 days.
- **Cannot do:** `INSERT`, `UPDATE`, `DELETE`, execute stored procedures, or access DDL.

This design means that even if the application server running as `cinema_staff` is compromised, an attacker cannot delete customer records, drop the database, or access other databases on the same server.

### 3.5 Backup and Recovery

A production-grade backup system is implemented via three Bash scripts in the `scripts/` directory.

**`backup.sh`** — performs a full logical backup using `mysqldump` with the following flags:

```bash
mysqldump \
  --single-transaction \   # consistent snapshot without table locks
  --routines \             # includes stored procedures and UDFs
  --triggers \             # includes all 4 triggers
  --events \               # includes the status update event scheduler
  --set-gtid-purged=OFF    # compatibility with MySQL replication
```

Each backup is saved as a gzip-compressed file with a timestamped name: `cinema_db_YYYYMMDD_HHMMSS.sql.gz`. A `cinema_db_latest.sql.gz` symlink always points to the most recent file. Backups older than 30 days are automatically deleted. The script supports a `--dry-run` flag for testing, and all activity is appended to `backups/backup.log`. A cron schedule runs the backup automatically at 02:00 AM daily.

**`list_backups.sh`** — lists all existing backup files with their sizes and creation timestamps.

**`restore.sh`** — automates recovery with a confirmation prompt. After restoration, it runs a verification query to confirm table row counts are non-zero:

```sql
SELECT 'Movies',     COUNT(*) FROM Movies
UNION ALL
SELECT 'Screenings', COUNT(*) FROM Screenings
UNION ALL
SELECT 'Tickets',    COUNT(*) FROM Tickets;
```

---

## 4. Interface & Features

### 4.1 Box Office Portal (`/`)

The Box Office Portal is the primary staff-facing interface, designed for use by cinema ticket clerks. It is a single-page application with four functional tabs.

> **[IMAGE PLACEHOLDER — Box Office Portal: Screenings Tab]**
> *Insert a screenshot of the Box Office Portal's "Screenings" tab here. The screenshot should show the grid of screening cards, each displaying: movie title, screening date/time, room name, occupancy percentage, room type badge (IMAX, 4DX, etc.), and a "Book Now" button.*

**Screenings Tab:** Displays all upcoming screenings fetched from `GET /api/screenings?upcoming=true`. Each screening is displayed as a card showing the movie title, date and time, room name and type, current occupancy percentage, price, and a "Book Now" action button.

**Book a Seat Tab:** A four-step guided booking wizard:

> **[IMAGE PLACEHOLDER — Box Office Portal: Interactive Seat Map]**
> *Insert a screenshot of the interactive seat map here. The screenshot should show a grid of seats for a selected screening, with color coding clearly visible: green-outlined seats (available), gold/yellow seats (currently selected by the user), red seats (already taken by another booking), blue seats (VIP), and teal-bordered seats (wheelchair accessible). The booking summary panel on the right showing selected seat labels, quantity, and total price should also be visible.*

- **Step 1:** The staff member selects a screening from the displayed cards.
- **Step 2:** An interactive seat map renders the room layout. Seats are color-coded: green outline (available), gold (currently selected), red (already booked by another customer), blue (VIP), teal border (wheelchair accessible). The seat map re-fetches availability from the server after each seat selection, preventing stale data if another user books a seat simultaneously.
- **Step 3:** The staff member enters the customer's name, email address, and phone number, and selects the payment method.
- **Step 4:** A full booking summary is presented for review before confirmation.
- **Step 5 (Success):** A ticket stub is displayed showing the Ticket ID, movie name, seat, screening date/time, and total amount paid.

**Cancel Ticket Tab:** Staff enter a Ticket ID, view the full ticket details and the refund amount, and confirm cancellation. The system calls the `cancel_ticket` stored procedure and records a refund entry in the `Payments` table.

**Multi-Seat Booking:** Unlike basic systems that require booking one seat at a time, Starhouse allows clerks to select an unlimited number of available seats for a single customer. The system handles the bulk reservation and payment recording automatically.

**My Ticket Tab:** A lookup panel where any ticket can be retrieved by its ID to view its current status (`Booked`, `Cancelled`, or `Used`).

### 4.2 Admin Dashboard (`/admin`)

The Admin Dashboard provides full operational control to authorized personnel.

> **[IMAGE PLACEHOLDER — Admin Dashboard: Movies Management Table]**
> *Insert a screenshot of the Admin Dashboard's "Movies" tab here. The screenshot should show the data table listing all movies with sortable column headers. An "Edit" modal dialog should be visible (or described as available), showing form fields for MovieTitle, Genre, DurationMinutes, Director, ReleaseYear, Rating, and Description.*

**Admin Section** (four sub-tabs):

- **Movies:** Full CRUD operations. A sortable table lists all movies. An inline modal form allows creating new movies or editing existing ones. The delete operation is blocked by the database with a user-friendly error if the movie has any associated screenings.
- **Rooms:** Full CRUD operations. Manages room name, capacity, room type, and Dolby audio status.
- **Screenings:** Read and Cancel operations. Screenings cannot be edited after creation (by design — editing a screening's date or room after tickets have been sold would create inconsistencies). Administrators can cancel a screening, which sets its status to `'Cancelled'`.
- **Customers:** Full CRUD operations with a search/filter feature, allowing administrators to look up customers by name or email.

**Reports Section** (accessible from both the Admin Dashboard and the standalone Reports Portal):

> **[IMAGE PLACEHOLDER — Admin Dashboard: Revenue Report with Date Filter]**
> *Insert a screenshot of the "Top Movies by Revenue" report card here. The screenshot should show the report table with movie titles, total tickets sold, and total revenue figures. The integrated date-range picker (start date and end date inputs with a "Filter" button) should be clearly visible above the table.*

- **Today's Screenings:** A real-time occupancy table for all screenings scheduled for the current date, with occupancy percentages computed by the `fn_occupancy_rate` UDF.
- **Top 5 Movies by Revenue:** Ranks the five highest-grossing films. Features an integrated date-range picker enabling temporal analysis (e.g., "which films performed best last month?").
- **Room Utilisation Summary:** Compares rooms by total screenings hosted, total seats occupied, overall occupancy percentage, and total revenue generated. Also features date-range filtering.

All data tables in both portals support **sortable columns** — clicking a column header sorts the table in ascending order; clicking again sorts descending.

### 4.3 Reports Portal (`/reports`)

> **[IMAGE PLACEHOLDER — Reports Portal Overview]**
> *Insert a screenshot of the standalone Reports Portal here. The screenshot should show the read-only reports view with all three report cards visible: "Today's Screenings", "Top Movies by Revenue", and "Room Utilisation Summary". The absence of any CRUD controls or admin navigation tabs should be apparent.*

The Reports Portal is a read-only interface exposing only the three business reports, with no administrative tools visible. It is designed for use by analysts, auditors, or senior management who need access to business intelligence without the ability to modify any data.

It is backed by the `cinema_readonly` database account, which has `SELECT` and view/UDF `EXECUTE` permissions only. Any attempt by this interface to perform a write operation would be rejected at the database layer, providing an additional security guarantee beyond the UI design.

---

## 5. End-to-End Booking Walkthrough

This section traces a complete ticket booking request through all three layers of the system, from the initial user interaction in the browser to the final database commit.

**Step 1 — Staff opens the Box Office Portal:**
The browser loads `http://localhost:5000`. Flask serves `cinema_booking_ui.html`. JavaScript calls `GET /api/screenings?upcoming=true` → `screening_service.list_screenings(upcoming_only=True)` → `screening.get_upcoming_screenings()` → queries the `daily_schedule` view → returns JSON. The JS renders the screening cards.

**Step 2 — Staff selects a screening:**
Clicking "Inception — 01/05/2026" triggers `GET /api/screenings/5` (details) and `GET /api/screenings/5/seats` (availability). The API returns all seats for the room and the set of already-booked seat IDs. The JS renders the seat map with booked seats in red.

**Step 3 — Staff selects a seat:**
Clicking seat A3 (SeatID 123) adds it to `state.selectedSeats`. The seat map re-renders with A3 highlighted gold. The booking panel updates: *"Seats: A3 | Qty: 1 | Total: 150,000 VND"*.

**Step 4 — Staff enters customer details:**
Name, email, phone, and payment method are entered. Step 3 validates all fields before proceeding to the confirmation summary.

**Step 5 — Staff confirms the booking:**
`confirmBooking()` runs:
1. `POST /api/customers` with `{name, email, phone}` → creates or retrieves the customer record, returns `CustomerID: 9`.
2. `POST /api/bookings` with `{customer_id:9, screening_id:5, seat_ids:[123], payment_method:"Credit Card"}`.

**Step 6 — Flask processes the booking:**
`api_book_ticket()` in `app.py` routes the request. It extracts the list of seat IDs and calls `booking_service.book_ticket()` for each seat. Each individual booking is handled by the `book_ticket` stored procedure in MySQL.

**Step 7 — The stored procedure executes in MySQL:**
1. Acquires a `FOR UPDATE` lock on Screenings row 5.
2. Validates: screening exists and is `'Scheduled'` ✓
3. Validates: Seat 123 belongs to the room for Screening 5 ✓
4. Checks: no existing active ticket for `(ScreeningID=5, SeatID=123)` ✓
5. Checks: `AvailableSeats = 40 > 0` ✓
6. `START TRANSACTION`
7. `INSERT INTO Tickets → TicketID = 11`
8. `trg_prevent_overbooking` fires (BEFORE INSERT — passes)
9. `trg_after_ticket_insert` fires (AFTER INSERT → `AvailableSeats: 40 → 39`)
10. `INSERT INTO Payments → PaymentID = 12`
11. `COMMIT`
12. Returns `p_ticket_id = 11`

**Step 8 — Success response flows to the browser:**
`booking_service` returns `11`. `api_book_ticket()` returns `{"TicketIDs": [11]}` with HTTP `201 Created`. The UI displays the ticket stub: **#0011 | Inception | A3 | 01/05/2026 10:00 | 150,000 VND**.

**Step 9 — State is permanently updated:**
Any other user viewing the seat map for Screening 5 will see seat A3 in red. `AvailableSeats` in Screenings row 5 is now 39. A full audit trail exists: Ticket #11 + Payment #12.

---

## 6. Design Decisions & Justifications

**Why Flask instead of Django?**
Flask is a lightweight micro-framework that provides routing and request handling without imposing an ORM or migration system. Since this project's goal is to demonstrate raw SQL skills — stored procedures, triggers, UDFs — using Django's ORM would hide all of that behind auto-generated SQL. Flask's minimal footprint is appropriate for a project where the database does the heavy lifting.

**Why `mysql-connector-python` instead of SQLAlchemy?**
For the same reason: using SQLAlchemy's ORM would abstract away all of the SQL. By using the MySQL connector directly, every SQL statement is explicit, visible in the source code, and auditable — which is the educational objective of the project.

**Why store `AvailableSeats` as a denormalized column?**
`AvailableSeats` could be computed on demand as `Capacity - COUNT(non-cancelled tickets)`. However, this computation on a table with many tickets, executed on every page load across many concurrent users, would be expensive. The denormalized column trades minimal storage for significant read performance. The trigger system guarantees the column stays accurate; it never needs to be manually updated by application code.

**Why store seats as individual rows in a `Seats` table instead of a JSON array on `CinemaRooms`?**
Individual seat rows enable SQL-level queries (e.g., "find all wheelchair seats"), foreign key constraints linking tickets to specific seats, the `UNIQUE (ScreeningID, SeatID)` constraint that prevents double-booking, and per-seat type assignment (VIP, Standard, Wheelchair). A JSON blob would make all of this impossible or require complex, fragile application-level parsing.

**Why does the seat map re-render after every seat selection?**
After a seat is toggled, `toggleSeat()` calls `renderSeatMap()`, which re-fetches seat availability from the server. This means that if another user books a seat while the first user is choosing, the change is reflected immediately. Selected seats are tracked client-side and overlaid on the server's availability data, preventing stale reads.

**Why use `ON DELETE RESTRICT` for all foreign keys?**
Restricting deletes protects data integrity and provides a clear operational rule: you cannot delete a movie that has screenings, or a customer who has tickets. This forces the user to consciously handle child records first, preventing accidental data loss. Cascade deletes were explicitly rejected because silently deleting all tickets associated with a movie would be a catastrophic data loss.

---

## 7. Conclusion & Recommendations

### 7.1 System Evaluation

The Starhouse Cinema Management System successfully fulfills all requirements specified in Project 08. The system demonstrates:

- A well-normalized, constraint-rich relational database schema with seven tables, nine unique constraints, and multiple check constraints.
- Nine performance indexes targeting the most frequent query patterns.
- Three SQL views that abstract complex multi-table JOIN queries into reusable objects.
- Two stored procedures that enforce transactional atomicity and concurrency safety for the booking and cancellation workflows.
- Two user-defined functions that centralize business metric calculations in the database.
- Four triggers that form an automatic, bypass-proof seat inventory management system.
- A MySQL Event Scheduler that automates screening status transitions.
- A three-tier Python/Flask/MySQL application with clean layer separation (models vs. services vs. routes).
- A RESTful JSON API with proper HTTP status codes and SQL injection prevention via parameterized queries.
- Three browser-based user interfaces serving three distinct user roles.
- Role-based database security with three MySQL user accounts following the principle of least privilege.
- A production-grade backup, discovery, and restoration script suite.

### 7.2 Recommendations for Future Enhancement

**Online Payment Integration:** Integrating a payment gateway such as VNPay, MoMo, or Stripe would enable fully cashless transactions. The existing `Payments` table and `PaymentMethod` ENUM already accommodate `'Online'` and `'E-Wallet'` methods — only the application layer would need extending.

**QR Code Ticket Delivery:** Generating a unique QR code per ticket (encoded with the `TicketID` and a cryptographic hash) would enable rapid door-scanning and automatic status transition to `'Used'`. The `Tickets.Status` ENUM already includes the `'Used'` state.

**Membership and Loyalty System:** A new `Memberships` table and loyalty points column on `Customers` could support discounted pricing and reward tracking without structural changes to the core schema.

**Notifications:** Email or SMS confirmation of bookings and cancellations could be implemented by extending the Flask service layer to call an external notification API (e.g., SendGrid, Twilio) after the `book_ticket` stored procedure returns successfully.

**Full-Text Search:** A `FULLTEXT` index on `Movies.MovieTitle` and `Movies.Description` would enable fast natural-language movie search queries, improving the user experience on the Screenings tab.

---

## 8. References

1. MySQL 8.0 Reference Manual. Oracle Corporation. https://dev.mysql.com/doc/refman/8.0/en/
2. Flask Documentation (v3.x). Pallets Projects. https://flask.palletsprojects.com/
3. mysql-connector-python Developer Guide. Oracle Corporation. https://dev.mysql.com/doc/connector-python/en/
4. Python Documentation — contextlib: Utilities for with-statement contexts. Python Software Foundation. https://docs.python.org/3/library/contextlib.html
5. Ramakrishnan, R., & Gehrke, J. (2003). *Database Management Systems* (3rd ed.). McGraw-Hill.
6. Date, C. J. (2003). *An Introduction to Database Systems* (8th ed.). Addison-Wesley.
7. python-dotenv Documentation. https://pypi.org/project/python-dotenv/
8. MDN Web Docs — Fetch API. Mozilla. https://developer.mozilla.org/en-US/docs/Web/API/Fetch_API
9. OWASP SQL Injection Prevention Cheat Sheet. https://cheatsheetseries.owasp.org/cheatsheets/SQL_Injection_Prevention_Cheat_Sheet.html
10. MySQL 8.0 — The Event Scheduler. Oracle Corporation. https://dev.mysql.com/doc/refman/8.0/en/event-scheduler.html

---

*Report prepared for: Project 08 — Movie and Cinema Room Management System*
