-- 1. 確保資料庫存在
IF DB_ID('buyticket_db') IS NULL
    CREATE DATABASE buyticket_db;
GO

-- 2. 使用正確的資料庫
USE buyticket_db;
GO

-- 3. 清除舊表
IF OBJECT_ID('TicketSeat', 'U')      IS NOT NULL DROP TABLE TicketSeat;
IF OBJECT_ID('Ticket', 'U')          IS NOT NULL DROP TABLE Ticket;
IF OBJECT_ID('EventSeat', 'U')       IS NOT NULL DROP TABLE EventSeat;
IF OBJECT_ID('Event', 'U')           IS NOT NULL DROP TABLE Event;
IF OBJECT_ID('Venue', 'U')           IS NOT NULL DROP TABLE Venue;
IF OBJECT_ID('[User]', 'U')          IS NOT NULL DROP TABLE [User];
GO

-- 4. 建立表格

-- [User] 使用者
CREATE TABLE [User]
(
    user_id   VARCHAR(50) NOT NULL,  
    name      NVARCHAR(50) NOT NULL,
    password  VARCHAR(255) NOT NULL,
    CONSTRAINT PK_User PRIMARY KEY (user_id)
);

-- [Venue] 場地
CREATE TABLE Venue
(
    venue_id        VARCHAR(50) NOT NULL,
    venue_name      NVARCHAR(100) NOT NULL,
    total_rows      INT,                   
    total_cols      INT,                  
    CONSTRAINT PK_Venue PRIMARY KEY (venue_id)
);

-- [Event] 活動
CREATE TABLE Event
(
    event_id    VARCHAR(50) NOT NULL,  
    venue_id    VARCHAR(50),
    name        NVARCHAR(100) NOT NULL,
    event_date  DATE NOT NULL,
    image_icon  NVARCHAR(20),  
    price_start NUMERIC(10,0), 
    CONSTRAINT PK_Event PRIMARY KEY (event_id),
    CONSTRAINT FK_Event_Venue
        FOREIGN KEY (venue_id) REFERENCES Venue (venue_id)
        ON DELETE CASCADE
);

-- [EventSeat] 座位庫存
CREATE TABLE EventSeat
(
    event_id   VARCHAR(50) NOT NULL,
    seat_id    VARCHAR(50) NOT NULL, 
    row_no     VARCHAR(10), 
    col_no     INT,        
    price      NUMERIC(10,0),
    status     VARCHAR(20) DEFAULT 'available' 
               CHECK (status IN ('available', 'held', 'sold')),
    held_until DATETIME, 
    
    CONSTRAINT PK_EventSeat PRIMARY KEY (event_id, seat_id),
    CONSTRAINT FK_EventSeat_Event
        FOREIGN KEY (event_id) REFERENCES Event (event_id)
        ON DELETE CASCADE
);

-- [Ticket] 訂單
CREATE TABLE Ticket
(
    ticket_id      VARCHAR(50) NOT NULL,   
    user_id        VARCHAR(50), 
    user_phone     VARCHAR(20),  
    user_email     VARCHAR(100),  
    payment_method VARCHAR(20),   
    buy_time       DATETIME NOT NULL DEFAULT GETDATE(),
    paid_price     NUMERIC(10,0), 
    
    CONSTRAINT PK_Ticket PRIMARY KEY (ticket_id),
    CONSTRAINT FK_Ticket_User
        FOREIGN KEY (user_id) REFERENCES [User] (user_id)
        ON DELETE SET NULL
);

-- [TicketSeat] 訂單明細
CREATE TABLE TicketSeat
(
    ticket_id VARCHAR(50) NOT NULL,
    event_id  VARCHAR(50) NOT NULL,
    seat_id   VARCHAR(50) NOT NULL,
    
    CONSTRAINT PK_TicketSeat PRIMARY KEY (ticket_id, event_id, seat_id),
    CONSTRAINT FK_TicketSeat_Ticket
        FOREIGN KEY (ticket_id) REFERENCES Ticket (ticket_id)
        ON DELETE CASCADE,
    CONSTRAINT FK_TicketSeat_EventSeat
        FOREIGN KEY (event_id, seat_id) REFERENCES EventSeat (event_id, seat_id)
);
GO
