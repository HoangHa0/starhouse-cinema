-- =============================================================================
-- PROJECT 08: CINEMA & MOVIE ROOM MANAGEMENT SYSTEM
-- File: schema.sql
-- Description: Full database schema — 7 tables, constraints, indexes
-- DBMS: MySQL 8.0+
-- =============================================================================

-- Drop and recreate the database for a clean slate
DROP DATABASE IF EXISTS cinema_db;
CREATE DATABASE cinema_db
    CHARACTER SET utf8mb4
    COLLATE utf8mb4_unicode_ci;

USE cinema_db;

-- =============================================================================
-- TABLE 1: Movies
-- Stores all movie catalogue information.
-- =============================================================================
CREATE TABLE Movies (
    MovieID         INT             NOT NULL AUTO_INCREMENT,
    MovieTitle      VARCHAR(200)    NOT NULL,
    Genre           ENUM(
                        'Action', 'Comedy', 'Drama', 'Horror',
                        'Romance', 'Sci-Fi', 'Thriller', 'Animation',
                        'Documentary', 'Fantasy'
                    )               NOT NULL,
    DurationMinutes SMALLINT        NOT NULL,
    Director        VARCHAR(150)    NULL,
    ReleaseYear     YEAR            NULL,
    Rating          ENUM('G','PG','PG-13','R','NC-17') NULL,
    Description     TEXT            NULL,
    CreatedAt       DATETIME        NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT pk_movies        PRIMARY KEY (MovieID),
    CONSTRAINT chk_duration     CHECK (DurationMinutes > 0 AND DurationMinutes <= 600),
    CONSTRAINT chk_release_year CHECK (ReleaseYear >= 1888)
);

-- =============================================================================
-- TABLE 2: CinemaRooms
-- Represents physical screening rooms inside the cinema.
-- =============================================================================
CREATE TABLE CinemaRooms (
    RoomID      INT             NOT NULL AUTO_INCREMENT,
    RoomName    VARCHAR(100)    NOT NULL,
    Capacity    SMALLINT        NOT NULL,
    RoomType    ENUM('Standard','IMAX','4DX','VIP') NOT NULL DEFAULT 'Standard',
    HasDolby    TINYINT(1)      NOT NULL DEFAULT 0,
    CreatedAt   DATETIME        NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT pk_rooms         PRIMARY KEY (RoomID),
    CONSTRAINT uq_room_name     UNIQUE (RoomName),
    CONSTRAINT chk_capacity     CHECK (Capacity > 0 AND Capacity <= 1000)
);

-- =============================================================================
-- TABLE 3: Seats
-- Each physical seat in a room. Kept separate from Tickets so availability
-- can be checked at any screening without scanning ticket history.
-- =============================================================================
CREATE TABLE Seats (
    SeatID      INT             NOT NULL AUTO_INCREMENT,
    RoomID      INT             NOT NULL,
    SeatRow     CHAR(2)         NOT NULL,   -- e.g. 'A', 'B', 'AA'
    SeatNumber  TINYINT         NOT NULL,   -- e.g. 1–30
    SeatType    ENUM('Standard','VIP','Wheelchair') NOT NULL DEFAULT 'Standard',

    CONSTRAINT pk_seats         PRIMARY KEY (SeatID),
    CONSTRAINT fk_seats_room    FOREIGN KEY (RoomID)
                                    REFERENCES CinemaRooms(RoomID)
                                    ON DELETE RESTRICT
                                    ON UPDATE CASCADE,
    CONSTRAINT uq_seat_in_room  UNIQUE (RoomID, SeatRow, SeatNumber)
);

-- =============================================================================
-- TABLE 4: Screenings
-- Links a movie to a room at a specific date and time.
-- available_seats is maintained by triggers (trg_after_ticket_insert /cancel).
-- =============================================================================
CREATE TABLE Screenings (
    ScreeningID     INT             NOT NULL AUTO_INCREMENT,
    MovieID         INT             NOT NULL,
    RoomID          INT             NOT NULL,
    ScreeningDate   DATE            NOT NULL,
    ScreeningTime   TIME            NOT NULL,
    ScreeningDurationMinutes SMALLINT NOT NULL,
    Price           DECIMAL(10,2)   NOT NULL,
    AvailableSeats  SMALLINT        NOT NULL,   -- decremented by trigger
    Status          ENUM('Scheduled','Ongoing','Completed','Cancelled')
                                    NOT NULL DEFAULT 'Scheduled',
    CreatedAt       DATETIME        NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT pk_screenings        PRIMARY KEY (ScreeningID),
    CONSTRAINT fk_screenings_movie  FOREIGN KEY (MovieID)
                                        REFERENCES Movies(MovieID)
                                        ON DELETE RESTRICT
                                        ON UPDATE CASCADE,
    CONSTRAINT fk_screenings_room   FOREIGN KEY (RoomID)
                                        REFERENCES CinemaRooms(RoomID)
                                        ON DELETE RESTRICT
                                        ON UPDATE CASCADE,
    CONSTRAINT chk_screening_duration CHECK (ScreeningDurationMinutes > 0 AND ScreeningDurationMinutes <= 600),
    CONSTRAINT chk_price            CHECK (Price >= 0),
    CONSTRAINT chk_avail_seats      CHECK (AvailableSeats >= 0),
    -- Prevent double-booking the same room at the same date/time
    CONSTRAINT uq_room_datetime     UNIQUE (RoomID, ScreeningDate, ScreeningTime)
);

-- =============================================================================
-- TABLE 5: Customers
-- Registered cinema customers (guests who buy tickets).
-- =============================================================================
CREATE TABLE Customers (
    CustomerID      INT             NOT NULL AUTO_INCREMENT,
    CustomerName    VARCHAR(150)    NOT NULL,
    PhoneNumber     VARCHAR(20)     NULL,
    Email           VARCHAR(200)    NULL,
    DateOfBirth     DATE            NULL,
    CreatedAt       DATETIME        NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT pk_customers         PRIMARY KEY (CustomerID),
    CONSTRAINT uq_customer_email    UNIQUE (Email),
    CONSTRAINT uq_customer_phone    UNIQUE (PhoneNumber),
    CONSTRAINT chk_email_format     CHECK (Email LIKE '%@%.%')
);

-- =============================================================================
-- TABLE 6: Tickets
-- Each row = one seat booking for one customer at one screening.
-- =============================================================================
CREATE TABLE Tickets (
    TicketID        INT             NOT NULL AUTO_INCREMENT,
    CustomerID      INT             NOT NULL,
    ScreeningID     INT             NOT NULL,
    SeatID          INT             NOT NULL,
    Status          ENUM('Booked','Cancelled','Used') NOT NULL DEFAULT 'Booked',
    BookedAt        DATETIME        NOT NULL DEFAULT CURRENT_TIMESTAMP,
    UpdatedAt       DATETIME        NOT NULL DEFAULT CURRENT_TIMESTAMP
                                        ON UPDATE CURRENT_TIMESTAMP,

    CONSTRAINT pk_tickets               PRIMARY KEY (TicketID),
    CONSTRAINT fk_tickets_customer      FOREIGN KEY (CustomerID)
                                            REFERENCES Customers(CustomerID)
                                            ON DELETE RESTRICT
                                            ON UPDATE CASCADE,
    CONSTRAINT fk_tickets_screening     FOREIGN KEY (ScreeningID)
                                            REFERENCES Screenings(ScreeningID)
                                            ON DELETE RESTRICT
                                            ON UPDATE CASCADE,
    CONSTRAINT fk_tickets_seat          FOREIGN KEY (SeatID)
                                            REFERENCES Seats(SeatID)
                                            ON DELETE RESTRICT
                                            ON UPDATE CASCADE,
    -- A seat can only be booked once per screening (prevents double-booking)
    CONSTRAINT uq_seat_per_screening    UNIQUE (ScreeningID, SeatID)
);

-- =============================================================================
-- TABLE 7: Payments
-- Tracks payment (and refund) records linked to tickets.
-- Enables revenue reporting and invoice generation.
-- =============================================================================
CREATE TABLE Payments (
    PaymentID       INT             NOT NULL AUTO_INCREMENT,
    TicketID        INT             NOT NULL,
    Amount          DECIMAL(10,2)   NOT NULL,
    PaymentMethod   ENUM('Cash','Credit Card','Debit Card','E-Wallet','Online')
                                    NOT NULL DEFAULT 'Cash',
    PaymentType     ENUM('Payment','Refund') NOT NULL DEFAULT 'Payment',
    PaidAt          DATETIME        NOT NULL DEFAULT CURRENT_TIMESTAMP,
    Note            VARCHAR(255)    NULL,

    CONSTRAINT pk_payments          PRIMARY KEY (PaymentID),
    CONSTRAINT fk_payments_ticket   FOREIGN KEY (TicketID)
                                        REFERENCES Tickets(TicketID)
                                        ON DELETE RESTRICT
                                        ON UPDATE CASCADE,
    CONSTRAINT chk_amount           CHECK (Amount >= 0)
);


-- =============================================================================
-- INDEXES
-- Strategy: index columns used in JOIN conditions, WHERE filters, and ORDER BY.
-- =============================================================================

-- Screenings: most common query pattern — "show me screenings on a date"
CREATE INDEX idx_screenings_date_room
    ON Screenings (ScreeningDate, RoomID);

-- Screenings: filter by movie for "now showing" pages
CREATE INDEX idx_screenings_movie
    ON Screenings (MovieID);

-- Tickets: look up all tickets for a screening (occupancy check)
CREATE INDEX idx_tickets_screening
    ON Tickets (ScreeningID);

-- Tickets: look up booking history for a customer
CREATE INDEX idx_tickets_customer
    ON Tickets (CustomerID);

-- Tickets: filter by status (Booked / Cancelled)
CREATE INDEX idx_tickets_status
    ON Tickets (Status);

-- Movies: search or filter by genre
CREATE INDEX idx_movies_genre
    ON Movies (Genre);

-- Seats: quickly fetch all seats for a given room (seat map rendering)
CREATE INDEX idx_seats_room
    ON Seats (RoomID);

-- Payments: revenue queries grouped by date
CREATE INDEX idx_payments_paid_at
    ON Payments (PaidAt);

-- Payments: filter refunds vs payments
CREATE INDEX idx_payments_type
    ON Payments (PaymentType);


-- =============================================================================
-- VIEWS
-- =============================================================================

-- View 1: daily_schedule
-- Human-readable schedule for today and future dates.
-- Shows available seat count via a correlated subquery on Screenings.
CREATE OR REPLACE VIEW daily_schedule AS
SELECT
    sc.ScreeningID,
    sc.ScreeningDate,
    sc.ScreeningTime,
    sc.ScreeningDurationMinutes,
    m.MovieTitle,
    m.Genre,
    m.DurationMinutes,
    r.RoomName,
    r.RoomType,
    sc.Price,
    sc.AvailableSeats,
    r.Capacity,
    ROUND((r.Capacity - sc.AvailableSeats) / r.Capacity * 100, 1) AS OccupancyPct,
    sc.Status
FROM Screenings sc
JOIN Movies      m  ON sc.MovieID = m.MovieID
JOIN CinemaRooms r  ON sc.RoomID  = r.RoomID
ORDER BY sc.ScreeningDate, sc.ScreeningTime;

-- View 2: revenue_by_movie
-- Total confirmed revenue grouped by movie title.
-- Joins through Tickets so only paid, non-refunded amounts count.
CREATE OR REPLACE VIEW revenue_by_movie AS
SELECT
    m.MovieID,
    m.MovieTitle,
    m.Genre,
    COUNT(DISTINCT t.TicketID)  AS TotalTicketsSold,
    SUM(p.Amount)               AS TotalRevenue,
    AVG(p.Amount)               AS AvgTicketPrice
FROM Movies     m
JOIN Screenings sc ON m.MovieID     = sc.MovieID
JOIN Tickets    t  ON sc.ScreeningID = t.ScreeningID
                   AND t.Status      = 'Booked'
JOIN Payments   p  ON t.TicketID    = p.TicketID
                   AND p.PaymentType = 'Payment'
GROUP BY m.MovieID, m.MovieTitle, m.Genre
ORDER BY TotalRevenue DESC;


-- =============================================================================
-- End of schema.sql
-- Run next:  sample_data.sql → views.sql → procedures.sql → triggers.sql → events.sql
-- =============================================================================