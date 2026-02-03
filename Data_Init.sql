USE buyticket_db;
GO
SET NOCOUNT ON;

-- 清空舊資料
DELETE FROM TicketSeat;
DELETE FROM Ticket;
DELETE FROM EventSeat;
DELETE FROM Event;
DELETE FROM Venue;
DELETE FROM [User];
GO

-- 初始化場地
INSERT INTO Venue (venue_id, venue_name, total_rows, total_cols) VALUES 
('V01', N'台北小巨蛋', 8, 12),     
('V02', N'臺北大巨蛋', 12, 16),       
('V03', N'高雄流行音樂中心', 6, 10);  
GO

-- 初始化活動
INSERT INTO Event (event_id, venue_id, name, event_date, image_icon, price_start) VALUES 
('E001', 'V01', N'周杰倫 嘉年華世界巡迴演唱會', '2025-12-25', N'🎤', 3800),
('E002', 'V01', N'蔡依林 Ugly Beauty 最終場', '2026-01-01', N'💃', 3200),
('E003', 'V02', N'五月天 回到那一天', '2025-12-31', N'🎸', 2800),
('E004', 'V02', N'Coldplay Music of the Spheres', '2026-02-14', N'🪐', 4800),
('E005', 'V03', N'大港開唱 Megaport Festival', '2026-03-30', N'🌊', 1500);
GO

-- 生成座位
DECLARE @EventID VARCHAR(10);
DECLARE @VenueID VARCHAR(10);
DECLARE @PriceStart NUMERIC(10,0);
DECLARE @TotalRows INT;
DECLARE @TotalCols INT;

DECLARE event_cursor CURSOR FOR 
SELECT e.event_id, e.venue_id, e.price_start, v.total_rows, v.total_cols
FROM Event e
JOIN Venue v ON e.venue_id = v.venue_id;

OPEN event_cursor;
FETCH NEXT FROM event_cursor INTO @EventID, @VenueID, @PriceStart, @TotalRows, @TotalCols;

-- 迴圈生成座位
WHILE @@FETCH_STATUS = 0
BEGIN
    PRINT '正在生成活動座位: ' + @EventID + ' (' + CAST(@TotalRows * @TotalCols AS VARCHAR) + ' 席)';

    DECLARE @r INT = 0; 
    
    WHILE @r < @TotalRows
    BEGIN
        DECLARE @RowChar CHAR(1);
        SET @RowChar = CHAR(65 + @r);
        
        DECLARE @CurrentPrice NUMERIC(10,0);
        SET @CurrentPrice = @PriceStart - (@r * 200);
        IF @CurrentPrice < 800 SET @CurrentPrice = 800; 

        DECLARE @c INT = 1; 

        WHILE @c <= @TotalCols
        BEGIN
            DECLARE @SeatID VARCHAR(10);
            SET @SeatID = @RowChar + CAST(@c AS VARCHAR);

            INSERT INTO EventSeat (event_id, seat_id, row_no, col_no, price, status)
            VALUES (@EventID, @SeatID, @RowChar, @c, @CurrentPrice, 'available');

            SET @c = @c + 1;
        END

        SET @r = @r + 1;
    END

    FETCH NEXT FROM event_cursor INTO @EventID, @VenueID, @PriceStart, @TotalRows, @TotalCols;
END

CLOSE event_cursor;
DEALLOCATE event_cursor;
GO