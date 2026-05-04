# 🎬 Cinema & Movie Room Management System
> Project 08 — Database Systems Final Project

A full-stack cinema booking system built with **MySQL 8.0**, **Python 3.12+**, and **Flask**.  
Features a 7-table relational schema, stored procedures, UDFs, **4 triggers** (including overbooking and past-date prevention), views, event scheduler, and role-based security. The system includes **3 distinct web-based UIs**: a **Box Office Portal** for ticket bookings with a live seat map, an **Admin Dashboard** for complete data management, and a read-only **Reports Portal** for business analytics.

---

## Architecture

```
Browser (UI)  ──fetch()──►  Flask API (app.py)  ──►  Services  ──►  MySQL
```

---

## Quick Start

```bash
# 1. Install dependencies
uv sync

# 2. Configure credentials
cp .env.example .env                # edit .env with your MySQL password

# 3. Import the database
python setup_db.py                  # runs all 7 SQL files in order 

# 4. Launch the application
python main.py                      # starts Flask on http://localhost:5000
```

The browser will open automatically.
- **Box Office Portal**: `http://localhost:5000`
- **Admin Dashboard**: `http://localhost:5000/admin`
- **Reports Portal**: `http://localhost:5000/reports`

---

## Repository Structure

```
finalproject/
├── .env                # Environment variables (database credentials)
├── .env.example        # Template for environment variables
├── .gitignore          # Files to ignore in git version control
├── .python-version     # Python version specification
├── README.md           # Project overview and quick start guide
├── pyproject.toml      # Python project dependencies and configuration
├── uv.lock             # Locked versions of python dependencies
├── app.py              # Flask server: maps URLs to Python functions
├── main.py             # Entry point: checks DB, starts Flask, opens browser
├── setup_db.py         # One-time setup: runs all SQL files in order
│
├── db/
│   ├── __init__.py
│   └── connection.py   # Role-based DB connections (admin/staff/readonly)
│
├── docs/               # Project documentation
│   ├── cinema_system_explained.md # Complete technical explanation
│   ├── erd.png         # Entity-Relationship Diagram
│   ├── task.md         # Project tasks description
│   └── task.pdf        # Project tasks (PDF version)
│
├── models/             # "What data looks like" — raw SQL queries
│   ├── __init__.py     # Custom error types (CinemaError, SeatAlreadyBooked…)
│   ├── customer.py     # SQL for Customers table
│   ├── movie.py        # SQL for Movies table
│   ├── room.py         # SQL for Rooms & Seats tables
│   ├── screening.py    # SQL for Screenings table
│   └── ticket.py       # SQL for Tickets table
│
├── scripts/
│   ├── backup.sh       # Automated database backup script
│   ├── list_backups.sh # Backup discovery script
│   └── restore.sh      # Database restoration script
│
├── services/           # "Business rules" — validation & error translation
│   ├── __init__.py
│   ├── booking_service.py  # Calls stored procedures
│   ├── customer_service.py
│   ├── movie_service.py
│   ├── report_service.py   # Calls views & UDFs
│   ├── room_service.py
│   └── screening_service.py
│
├── sql/                # Database schema, data, and logic
│   ├── schema.sql      # Tables and indexes
│   ├── sample_data.sql # Initial realistic data seeding
│   ├── views.sql       # SQL views for easy querying
│   ├── procedures.sql  # Stored procedures and functions
│   ├── triggers.sql    # Database triggers for data integrity
│   ├── security.sql    # Database user permissions
│   └── events.sql      # Scheduled events for automated state transitions
│
├── static/             # JavaScript files for the UIs
│   ├── admin.js        # Admin + reports logic
│   └── app.js          # Staff portal logic
│
└── templates/          # HTML pages served by Flask
    ├── cinema_admin_ui.html    # Admin dashboard
    ├── cinema_booking_ui.html  # Box Office portal
    └── cinema_reports_ui.html  # Reports portal (read-only)
```

---

## Web Interfaces

### Box Office Portal - Booking Portal (`/`)
| Tab | Description |
|---|---|
| **Screenings** | Live upcoming screenings as hoverable cards with occupancy % |
| **Book a Seat** | 4-step booking flow with interactive colour-coded seat map |
| **Cancel Ticket** | Look up by ID, view details, confirm cancellation + refund |
| **My Ticket** | Retrieve any booking by ID with full details |

### Admin Dashboard (`/admin`)
| Tab | Description |
|---|---|
| **Admin** | Full CRUD management for Movies, Rooms, Screenings, Customers |
| **Reports** | Today's occupancy, top movies by revenue, room utilisation; **supports custom date-range filtering** |

### Reports Portal (`/reports`)
| Tab | Description |
|---|---|
| **Reports** | Read-only access to today's occupancy, top movies, and room utilisation with **date-range filtering** |

---

## API Endpoints

| Method | Endpoint | Description |
|---|---|---|
| GET | `/api/movies` | List all movies |
| GET | `/api/movies/<id>` | Get movie details |
| POST | `/api/movies` | Add a movie |
| PUT | `/api/movies/<id>` | Update a movie |
| DELETE | `/api/movies/<id>` | Delete a movie |
| GET | `/api/rooms` | List all rooms |
| GET | `/api/rooms/<id>` | Get room details |
| POST | `/api/rooms` | Add a room |
| PUT | `/api/rooms/<id>` | Update a room |
| DELETE | `/api/rooms/<id>` | Delete a room |
| GET | `/api/rooms/<id>/seats` | Get seats for a room |
| GET | `/api/screenings` | List screenings (?date=, ?upcoming=true) |
| GET | `/api/screenings/<id>` | Get screening details |
| POST | `/api/screenings` | Create a screening |
| PUT | `/api/screenings/<id>` | Update a screening |
| DELETE | `/api/screenings/<id>` | Cancel a screening |
| GET | `/api/screenings/<id>/seats` | Seat map data for a screening |
| GET | `/api/customers` | List customers (?search=) |
| GET | `/api/customers/<id>` | Get customer details |
| POST | `/api/customers` | Add a customer |
| PUT | `/api/customers/<id>` | Update a customer |
| DELETE | `/api/customers/<id>` | Delete a customer |
| GET | `/api/customers/<id>/bookings` | Get all bookings for a customer |
| POST | `/api/bookings` | Book ticket(s) |
| POST | `/api/bookings/cancel` | Cancel a ticket + refund |
| GET | `/api/tickets` | List all tickets |
| GET | `/api/tickets/<id>` | Get ticket details |
| GET | `/api/reports/<type>` | Run a report (today, top_movies, room_utilisation); supports **?start_date= and ?end_date=** |

---

## Database Schema

### Tables (7)

| Table | Description |
|---|---|
| `Movies` | Film catalogue with genre, rating, duration, director |
| `CinemaRooms` | Physical screening rooms (Standard, IMAX, 4DX, VIP) |
| `Seats` | Every individual seat in every room |
| `Screenings` | A movie scheduled in a room at a date/time |
| `Customers` | Registered customers who purchase tickets |
| `Tickets` | One row per seat booking |
| `Payments` | Payment and refund records per ticket |

### Advanced Database Objects

| Object | Type | Purpose |
|---|---|---|
| `daily_schedule` | View | Upcoming screenings with occupancy % |
| `revenue_by_movie` | View | Net revenue grouped by movie |
| `room_utilisation` | View | Occupancy and revenue per room |
| `book_ticket` | SP | Validates and books a seat atomically |
| `cancel_ticket` | SP | Cancels a booking and inserts a refund |
| `fn_occupancy_rate` | UDF | Returns occupancy % for a screening |
| `fn_revenue_per_screening` | UDF | Returns net revenue for a screening |
| `trg_after_ticket_insert` | Trigger | Decrements AvailableSeats on booking |
| `trg_after_ticket_cancel` | Trigger | Increments AvailableSeats on cancel |
| `trg_prevent_overbooking` | Trigger | BEFORE INSERT — blocks overbooking at DB level |
| `trg_prevent_past_screenings` | Trigger | BEFORE INSERT — blocks scheduling screenings in the past |
| `ev_update_screening_status` | Event | Automatically transitions screening statuses |

---

## Security

| User | Role | Privileges |
|---|---|---|
| `cinema_admin` | DBA | `ALL PRIVILEGES` on cinema_db |
| `cinema_staff` | Box-office | SELECT all; INSERT/UPDATE Tickets, Customers, Payments; EXECUTE SPs |
| `cinema_readonly` | Analyst | SELECT all tables + views; EXECUTE UDFs only |

---

## Demo Script

1. `python main.py` — browser opens to http://localhost:5000
2. **Screenings tab** — shows live screening cards with occupancy
3. **Click a screening** → 4-step booking flow with interactive seat map
4. **Pick a seat** → fill customer details → review → confirm
5. **Ticket stub** appears with generated Ticket ID
6. **Return to seat map** — booked seat is now red/taken
7. **Cancel Ticket tab** — enter Ticket ID → confirm → refund shown
8. **Admin tab** → Movies → add/edit/delete a movie
9. **Admin tab** → Screenings → add a new screening
10. **Admin tab** → Customers → search and manage customers
11. **Reports tab** → view today's occupancy, top movies, room utilisation
12. **MySQL Workbench** → `SHOW TRIGGERS` → demonstrate overbooking trigger
13. **MySQL Workbench** → `SHOW EVENTS` → demonstrate automated screening status transitions

---

## Author

**[Nguyễn Hoàng Hà]**  
Database Systems — Project 08  
Academic Year 2025–2026