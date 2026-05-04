-- =============================================================================
-- PROJECT 08: CINEMA & MOVIE ROOM MANAGEMENT SYSTEM
-- File: sample_data.sql
-- Description: Realistic sample data — 5-10 rows per table (7 tables)
-- Run after: schema.sql
-- DBMS: MySQL 8.0+
-- =============================================================================

USE cinema_db;

-- Disable FK checks during bulk insert so order doesn't matter
SET FOREIGN_KEY_CHECKS = 0;

-- =============================================================================
-- TABLE 1: Movies  (10 rows)
-- =============================================================================
INSERT INTO Movies (MovieTitle, Genre, DurationMinutes, Director, ReleaseYear, Rating, Description) VALUES
('Inception',                'Sci-Fi',       148, 'Christopher Nolan',   2010, 'PG-13', 'A thief who steals corporate secrets through dream-sharing technology.'),
('The Dark Knight',          'Action',       152, 'Christopher Nolan',   2008, 'PG-13', 'Batman faces the Joker, a criminal mastermind who plunges Gotham into chaos.'),
('Parasite',                 'Thriller',     132, 'Bong Joon-ho',        2019, 'R',     'A poor family schemes to become employed by a wealthy household.'),
('Spirited Away',            'Animation',    125, 'Hayao Miyazaki',      2001, 'PG',    'A girl finds herself in a mysterious world of spirits after her parents are transformed.'),
('Interstellar',             'Sci-Fi',       169, 'Christopher Nolan',   2014, 'PG-13', 'Explorers travel through a wormhole in space in an attempt to save humanity.'),
('La La Land',               'Romance',      128, 'Damien Chazelle',     2016, 'PG-13', 'A jazz pianist and an aspiring actress fall in love in Los Angeles.'),
('Get Out',                  'Horror',       104, 'Jordan Peele',        2017, 'R',     'A Black man uncovers a disturbing secret when visiting his girlfriend''s family.'),
('The Grand Budapest Hotel', 'Comedy',        99, 'Wes Anderson',        2014, 'R',     'A concierge and his lobby boy navigate a murder mystery and art theft.'),
('Avengers: Endgame',        'Action',       181, 'Anthony & Joe Russo', 2019, 'PG-13', 'The Avengers assemble to reverse the actions of Thanos and restore balance.'),
('Coco',                     'Animation',    105, 'Lee Unkrich',         2017, 'PG',    'A young boy journeys to the Land of the Dead to find his great-great-grandfather.');

-- =============================================================================
-- TABLE 2: CinemaRooms  (5 rows)
-- =============================================================================
INSERT INTO CinemaRooms (RoomName, Capacity, RoomType, HasDolby) VALUES
('Room 1 - Standard',   60, 'Standard', 0),
('Room 2 - Standard',   60, 'Standard', 1),
('Room 3 - IMAX',       40, 'IMAX',     1),
('Room 4 - VIP Lounge', 20, 'VIP',      1),
('Room 5 - 4DX',        30, '4DX',      1);

-- =============================================================================
-- TABLE 3: Seats
-- Room 1 & 2 : rows A-F, 10 seats  (60 seats each)
-- Room 3 IMAX: rows A-E, 8 seats   (40 seats)
-- Room 4 VIP : rows A-B, 10 seats  (20 seats)
-- Room 5 4DX : rows A-C, 10 seats  (30 seats)
-- =============================================================================

-- Room 1 (RoomID=1): SeatIDs 1-60
INSERT INTO Seats (RoomID, SeatRow, SeatNumber, SeatType) VALUES
(1,'A',1,'Standard'),(1,'A',2,'Standard'),(1,'A',3,'Standard'),(1,'A',4,'Standard'),(1,'A',5,'Standard'),
(1,'A',6,'Standard'),(1,'A',7,'Standard'),(1,'A',8,'Standard'),(1,'A',9,'Standard'),(1,'A',10,'Standard'),
(1,'B',1,'Standard'),(1,'B',2,'Standard'),(1,'B',3,'Standard'),(1,'B',4,'Standard'),(1,'B',5,'Standard'),
(1,'B',6,'Standard'),(1,'B',7,'Standard'),(1,'B',8,'Standard'),(1,'B',9,'Standard'),(1,'B',10,'Standard'),
(1,'C',1,'Standard'),(1,'C',2,'Standard'),(1,'C',3,'Standard'),(1,'C',4,'Standard'),(1,'C',5,'Standard'),
(1,'C',6,'Standard'),(1,'C',7,'Standard'),(1,'C',8,'Standard'),(1,'C',9,'Standard'),(1,'C',10,'Standard'),
(1,'D',1,'Standard'),(1,'D',2,'Standard'),(1,'D',3,'Standard'),(1,'D',4,'Standard'),(1,'D',5,'Standard'),
(1,'D',6,'Standard'),(1,'D',7,'Standard'),(1,'D',8,'Standard'),(1,'D',9,'Standard'),(1,'D',10,'Standard'),
(1,'E',1,'Standard'),(1,'E',2,'Standard'),(1,'E',3,'Standard'),(1,'E',4,'Standard'),(1,'E',5,'Standard'),
(1,'E',6,'Standard'),(1,'E',7,'Standard'),(1,'E',8,'Standard'),(1,'E',9,'Standard'),(1,'E',10,'Standard'),
(1,'F',1,'Wheelchair'),(1,'F',2,'Wheelchair'),(1,'F',3,'Standard'),(1,'F',4,'Standard'),(1,'F',5,'Standard'),
(1,'F',6,'Standard'),(1,'F',7,'Standard'),(1,'F',8,'Standard'),(1,'F',9,'Standard'),(1,'F',10,'Standard');

-- Room 2 (RoomID=2): SeatIDs 61-120
INSERT INTO Seats (RoomID, SeatRow, SeatNumber, SeatType) VALUES
(2,'A',1,'Standard'),(2,'A',2,'Standard'),(2,'A',3,'Standard'),(2,'A',4,'Standard'),(2,'A',5,'Standard'),
(2,'A',6,'Standard'),(2,'A',7,'Standard'),(2,'A',8,'Standard'),(2,'A',9,'Standard'),(2,'A',10,'Standard'),
(2,'B',1,'Standard'),(2,'B',2,'Standard'),(2,'B',3,'Standard'),(2,'B',4,'Standard'),(2,'B',5,'Standard'),
(2,'B',6,'Standard'),(2,'B',7,'Standard'),(2,'B',8,'Standard'),(2,'B',9,'Standard'),(2,'B',10,'Standard'),
(2,'C',1,'Standard'),(2,'C',2,'Standard'),(2,'C',3,'Standard'),(2,'C',4,'Standard'),(2,'C',5,'Standard'),
(2,'C',6,'Standard'),(2,'C',7,'Standard'),(2,'C',8,'Standard'),(2,'C',9,'Standard'),(2,'C',10,'Standard'),
(2,'D',1,'Standard'),(2,'D',2,'Standard'),(2,'D',3,'Standard'),(2,'D',4,'Standard'),(2,'D',5,'Standard'),
(2,'D',6,'Standard'),(2,'D',7,'Standard'),(2,'D',8,'Standard'),(2,'D',9,'Standard'),(2,'D',10,'Standard'),
(2,'E',1,'Standard'),(2,'E',2,'Standard'),(2,'E',3,'Standard'),(2,'E',4,'Standard'),(2,'E',5,'Standard'),
(2,'E',6,'Standard'),(2,'E',7,'Standard'),(2,'E',8,'Standard'),(2,'E',9,'Standard'),(2,'E',10,'Standard'),
(2,'F',1,'Wheelchair'),(2,'F',2,'Wheelchair'),(2,'F',3,'Standard'),(2,'F',4,'Standard'),(2,'F',5,'Standard'),
(2,'F',6,'Standard'),(2,'F',7,'Standard'),(2,'F',8,'Standard'),(2,'F',9,'Standard'),(2,'F',10,'Standard');

-- Room 3 (RoomID=3): SeatIDs 121-160
INSERT INTO Seats (RoomID, SeatRow, SeatNumber, SeatType) VALUES
(3,'A',1,'Standard'),(3,'A',2,'Standard'),(3,'A',3,'Standard'),(3,'A',4,'Standard'),
(3,'A',5,'Standard'),(3,'A',6,'Standard'),(3,'A',7,'Standard'),(3,'A',8,'Standard'),
(3,'B',1,'Standard'),(3,'B',2,'Standard'),(3,'B',3,'Standard'),(3,'B',4,'Standard'),
(3,'B',5,'Standard'),(3,'B',6,'Standard'),(3,'B',7,'Standard'),(3,'B',8,'Standard'),
(3,'C',1,'Standard'),(3,'C',2,'Standard'),(3,'C',3,'Standard'),(3,'C',4,'Standard'),
(3,'C',5,'Standard'),(3,'C',6,'Standard'),(3,'C',7,'Standard'),(3,'C',8,'Standard'),
(3,'D',1,'Standard'),(3,'D',2,'Standard'),(3,'D',3,'Standard'),(3,'D',4,'Standard'),
(3,'D',5,'Standard'),(3,'D',6,'Standard'),(3,'D',7,'Standard'),(3,'D',8,'Standard'),
(3,'E',1,'Wheelchair'),(3,'E',2,'Wheelchair'),(3,'E',3,'Standard'),(3,'E',4,'Standard'),
(3,'E',5,'Standard'),(3,'E',6,'Standard'),(3,'E',7,'Standard'),(3,'E',8,'Standard');

-- Room 4 (RoomID=4): SeatIDs 161-180
INSERT INTO Seats (RoomID, SeatRow, SeatNumber, SeatType) VALUES
(4,'A',1,'VIP'),(4,'A',2,'VIP'),(4,'A',3,'VIP'),(4,'A',4,'VIP'),(4,'A',5,'VIP'),
(4,'A',6,'VIP'),(4,'A',7,'VIP'),(4,'A',8,'VIP'),(4,'A',9,'VIP'),(4,'A',10,'VIP'),
(4,'B',1,'VIP'),(4,'B',2,'VIP'),(4,'B',3,'VIP'),(4,'B',4,'VIP'),(4,'B',5,'VIP'),
(4,'B',6,'VIP'),(4,'B',7,'VIP'),(4,'B',8,'VIP'),(4,'B',9,'VIP'),(4,'B',10,'VIP');

-- Room 5 (RoomID=5): SeatIDs 181-210
INSERT INTO Seats (RoomID, SeatRow, SeatNumber, SeatType) VALUES
(5,'A',1,'Standard'),(5,'A',2,'Standard'),(5,'A',3,'Standard'),(5,'A',4,'Standard'),(5,'A',5,'Standard'),
(5,'A',6,'Standard'),(5,'A',7,'Standard'),(5,'A',8,'Standard'),(5,'A',9,'Standard'),(5,'A',10,'Standard'),
(5,'B',1,'Standard'),(5,'B',2,'Standard'),(5,'B',3,'Standard'),(5,'B',4,'Standard'),(5,'B',5,'Standard'),
(5,'B',6,'Standard'),(5,'B',7,'Standard'),(5,'B',8,'Standard'),(5,'B',9,'Standard'),(5,'B',10,'Standard'),
(5,'C',1,'Standard'),(5,'C',2,'Standard'),(5,'C',3,'Standard'),(5,'C',4,'Standard'),(5,'C',5,'Standard'),
(5,'C',6,'Standard'),(5,'C',7,'Standard'),(5,'C',8,'Standard'),(5,'C',9,'Standard'),(5,'C',10,'Standard');

-- =============================================================================
-- TABLE 4: Screenings  (5 rows)
-- AvailableSeats = room Capacity at creation; corrected below after Tickets.
-- Mix of past (Completed) and future (Scheduled) for report variety.
-- =============================================================================
INSERT INTO Screenings (MovieID, RoomID, ScreeningDate, ScreeningTime, ScreeningDurationMinutes, Price, AvailableSeats, Status) VALUES
(1,  1, '2025-04-01', '09:00:00', 163,  80000, 60, 'Completed'),  -- 1  Inception,        Room 1
(2,  2, '2025-04-01', '12:00:00', 167,  80000, 60, 'Completed'),  -- 2  The Dark Knight,   Room 2
(9,  3, '2025-04-05', '18:00:00', 196, 150000, 40, 'Completed'),  -- 3  Avengers: Endgame, IMAX
(3,  5, '2025-04-10', '20:00:00', 147, 120000, 30, 'Completed'),  -- 4  Parasite,          4DX
(5,  3, '2025-05-01', '10:00:00', 184, 150000, 40, 'Completed');  -- 5  Interstellar,      IMAX

-- =============================================================================
-- TABLE 5: Customers  (8 rows)
-- =============================================================================
INSERT INTO Customers (CustomerName, PhoneNumber, Email, DateOfBirth) VALUES
('Nguyen Van An',  '0901234567', 'an.nguyen@email.com',   '1995-03-15'),
('Tran Thi Bich',  '0912345678', 'bich.tran@email.com',   '1998-07-22'),
('Le Hoang Cuong', '0923456789', 'cuong.le@email.com',    '1990-11-08'),
('Pham Minh Duc',  '0934567890', 'duc.pham@email.com',    '2000-01-30'),
('Hoang Thi Em',   '0945678901', 'em.hoang@email.com',    '1993-05-19'),
('Do Van Phong',   '0956789012', 'phong.do@email.com',    '1988-09-04'),
('Vu Thi Giang',   '0967890123', 'giang.vu@email.com',    '2001-12-25'),
('Bui Minh Hieu',  '0978901234', 'hieu.bui@email.com',    '1996-04-11');

-- =============================================================================
-- TABLE 6: Tickets  (11 rows — all tied to past Completed screenings)
-- SeatID ranges:
--   Room 1 → 1-60  | Room 2 → 61-120
--   Room 3 → 121-160 | Room 5 → 181-210
-- =============================================================================
INSERT INTO Tickets (CustomerID, ScreeningID, SeatID, Status) VALUES
-- Screening 1 (Inception, Room 1)
(1, 1,   1, 'Used'),
(2, 1,   2, 'Used'),
(3, 1,   3, 'Used'),
(4, 1,   4, 'Cancelled'),  -- cancellation demo: payment + refund below
-- Screening 2 (The Dark Knight, Room 2)
(5, 2,  61, 'Used'),
(6, 2,  62, 'Used'),
-- Screening 3 (Avengers: Endgame, IMAX)
(7, 3, 121, 'Used'),
(8, 3, 122, 'Used'),
-- Screening 4 (Parasite, 4DX)
(1, 4, 181, 'Used'),
(2, 4, 182, 'Used'),       -- 'Used' = ticket already scanned at door
-- Screening 5 (Interstellar, IMAX)
(3, 5, 123, 'Used');    

-- =============================================================================
-- TABLE 7: Payments  (12 rows)
-- One Payment per ticket + one Refund for the cancelled ticket (TicketID=4).
-- =============================================================================
INSERT INTO Payments (TicketID, Amount, PaymentMethod, PaymentType, PaidAt) VALUES
-- Screening 1 payments
(1,  80000, 'Cash',        'Payment', '2025-04-01 08:30:00'),
(2,  80000, 'Credit Card', 'Payment', '2025-04-01 08:35:00'),
(3,  80000, 'E-Wallet',    'Payment', '2025-04-01 08:40:00'),
(4,  80000, 'Cash',        'Payment', '2025-04-01 08:45:00'),  -- paid then cancelled
(4,  80000, 'Cash',        'Refund',  '2025-04-01 09:00:00'),  -- refund issued
-- Screening 2 payments
(5,  80000, 'Debit Card',  'Payment', '2025-04-01 11:00:00'),
(6,  80000, 'Online',      'Payment', '2025-04-01 11:05:00'),
-- Screening 3 payments
(7, 150000, 'Credit Card', 'Payment', '2025-04-05 17:00:00'),
(8, 150000, 'E-Wallet',    'Payment', '2025-04-05 17:10:00'),
-- Screening 4 payments
(9, 120000, 'Cash',        'Payment', '2025-04-10 19:30:00'),
(10,120000, 'Online',      'Payment', '2025-04-10 19:35:00'),
-- Screening 5 payments
(11,150000, 'Credit Card', 'Payment', '2025-05-01 09:30:00');

-- =============================================================================
-- Sync AvailableSeats for seeded past screenings
-- (Triggers handle this going forward; here we manually correct seeded data.)
--
-- Screening 1: 3 Booked + 1 Cancelled  → 60 - 3 = 57
-- Screening 2: 2 Booked                → 60 - 2 = 58
-- Screening 3: 2 Booked                → 40 - 2 = 38
-- Screening 4: 1 Booked + 1 Used       → 30 - 2 = 28
-- =============================================================================
UPDATE Screenings SET AvailableSeats = 57 WHERE ScreeningID = 1;
UPDATE Screenings SET AvailableSeats = 58 WHERE ScreeningID = 2;
UPDATE Screenings SET AvailableSeats = 38 WHERE ScreeningID = 3;
UPDATE Screenings SET AvailableSeats = 28 WHERE ScreeningID = 4;
UPDATE Screenings SET AvailableSeats = 39 WHERE ScreeningID = 5;

-- Re-enable FK checks
SET FOREIGN_KEY_CHECKS = 1;

-- =============================================================================
-- Quick row-count verification — run this after import to confirm all loaded
-- =============================================================================
-- SELECT 'Movies'      AS TableName, COUNT(*) AS RowNum FROM Movies      UNION ALL
-- SELECT 'CinemaRooms',               COUNT(*)          FROM CinemaRooms UNION ALL
-- SELECT 'Seats',                     COUNT(*)          FROM Seats       UNION ALL
-- SELECT 'Screenings',                COUNT(*)          FROM Screenings  UNION ALL
-- SELECT 'Customers',                 COUNT(*)          FROM Customers   UNION ALL
-- SELECT 'Tickets',                   COUNT(*)          FROM Tickets     UNION ALL
-- SELECT 'Payments',                  COUNT(*)          FROM Payments;

-- Expected output:
-- Movies       | 10
-- CinemaRooms  |  5
-- Seats        | 210
-- Screenings   |  5
-- Customers    |  8
-- Tickets      | 11
-- Payments     | 12

-- =============================================================================
-- End of sample_data.sql
-- Run next: views.sql → procedures.sql → triggers.sql → security.sql → events.sql
-- =============================================================================