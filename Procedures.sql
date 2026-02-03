USE buyticket_db;
GO

-- 購票確認邏輯
CREATE OR ALTER PROCEDURE sp_confirm_purchase
    @user_id        VARCHAR(50),
    @event_id       VARCHAR(10),
    @seat_id        VARCHAR(10),
    @payment_method VARCHAR(30) = 'credit card'
AS
BEGIN
    SET NOCOUNT ON;
    -- 交易隔離
    SET TRANSACTION ISOLATION LEVEL SERIALIZABLE;

    -- 檢查座位是否已經被買走
    IF EXISTS (
        SELECT 1 FROM EventSeat 
        WHERE event_id = @event_id AND seat_id = @seat_id AND status = 'sold'
    )
    BEGIN
        -- 讓 Node.js 抓到並 Rollback
        RAISERROR('Seat already sold.', 16, 1);
        RETURN;
    END

    -- 沒被買走不做任何事
    
    -- 排他鎖
    UPDATE EventSeat
       SET status = 'sold', held_until = NULL
     WHERE event_id = @event_id AND seat_id = @seat_id;
END;
GO