const express = require('express');
const sql = require('mssql');
const cors = require('cors');
const path = require('path');
const app = express();
app.use(cors());
app.use(express.json());

// ==========================================
// 設定靜態檔案與首頁
// ==========================================
app.use(express.static(__dirname));

app.get('/', (req, res) => {
    res.sendFile(path.join(__dirname, 'index.html'));
});

// ==========================================
// DEBUG 區
// ==========================================
app.use((req, res, next) => {
    // 顯示 API 請求
    if (req.url.startsWith('/api')) {
        const time = new Date().toLocaleTimeString();
        console.log(`[${time}] 🔥 收到 API 請求: ${req.method} ${req.url}`);
    }
    next(); 
});

// 資料庫連線設定
const dbConfig = {
    user: 'sa',             
    password: 'YourPassword123',
    server: 'localhost',    
    database: 'buyticket_db', 
    options: {
        encrypt: true,
        trustServerCertificate: true 
    }
};

sql.connect(dbConfig).then(pool => {
    if (pool.connected) console.log('✅ SQL Server 連線成功！');
}).catch(err => console.error('❌ SQL 連線失敗:', err));

app.get('/api/events', async (req, res) => {
    try {
        const pool = await sql.connect(dbConfig);
        const result = await pool.request().query(`
            SELECT e.event_id, e.name, e.event_date, e.image_icon, e.price_start, v.venue_name as venue, v.venue_id
            FROM Event e
            JOIN Venue v ON e.venue_id = v.venue_id
        `);
        const events = result.recordset.map(e => ({
            ...e,
            date: new Date(e.event_date).toISOString().split('T')[0], 
            soldOut: false
        }));
        res.json(events);
    } catch (err) {
        res.status(500).send(err.message);
    }
});

app.get('/api/seats/:eventId', async (req, res) => {
    try {
        const pool = await sql.connect(dbConfig);
        const result = await pool.request()
            .input('eid', sql.VarChar, req.params.eventId)
            .query(`SELECT seat_id, row_no, col_no, price, status FROM EventSeat WHERE event_id = @eid ORDER BY row_no, col_no`);
        res.json(result.recordset);
    } catch (err) { res.status(500).send(err.message); }
});

// 購票 API
app.post('/api/buy', async (req, res) => {
    const { user_id, user_phone, user_email, event_id, seats, payment_method, total_price } = req.body;
    try {
        const pool = await sql.connect(dbConfig);
        const transaction = new sql.Transaction(pool);
        await transaction.begin();
        try {
            const seatList = seats.map(s => `'${s}'`).join(',');
            const check = await new sql.Request(transaction).query(`SELECT seat_id FROM EventSeat WHERE event_id = '${event_id}' AND seat_id IN (${seatList}) AND status = 'sold'`);
            if (check.recordset.length > 0) throw new Error(`慢了一步！座位 ${check.recordset[0].seat_id} 剛剛被搶走了！`);

            const ticketId = 'T' + Date.now().toString().slice(-9);
            await new sql.Request(transaction).input('tid', sql.VarChar, ticketId).input('uid', sql.VarChar, user_id).input('uphone', sql.VarChar, user_phone).input('uemail', sql.VarChar, user_email).input('pay', sql.VarChar, payment_method).input('price', sql.Numeric, total_price)
                .query(`INSERT INTO Ticket (ticket_id, user_id, user_phone, user_email, payment_method, paid_price, buy_time) VALUES (@tid, @uid, @uphone, @uemail, @pay, @price, GETDATE())`);

            for (const seat_id of seats) {
                await new sql.Request(transaction).input('tid', sql.VarChar, ticketId).input('eid', sql.VarChar, event_id).input('sid', sql.VarChar, seat_id).query(`INSERT INTO TicketSeat (ticket_id, event_id, seat_id) VALUES (@tid, @eid, @sid)`);
                await new sql.Request(transaction).input('eid', sql.VarChar, event_id).input('sid', sql.VarChar, seat_id).query(`UPDATE EventSeat SET status = 'sold' WHERE event_id = @eid AND seat_id = @sid`);
            }
            await transaction.commit();
            res.json({ success: true, message: '購票成功！' });
        } catch (err) { await transaction.rollback(); res.status(400).json({ success: false, message: err.message }); }
    } catch (err) { res.status(500).send(err.message); }
});

// 我的票券 API
app.get('/api/tickets/:userId', async (req, res) => {
    try {
        const pool = await sql.connect(dbConfig);
        const result = await pool.request().input('uid', sql.VarChar, req.params.userId).query(`SELECT t.ticket_id, t.buy_time, t.payment_method, e.name as concertName, e.event_date as date, e.image_icon as image, v.venue_name as venue, ts.seat_id FROM Ticket t JOIN TicketSeat ts ON t.ticket_id = ts.ticket_id JOIN Event e ON ts.event_id = e.event_id JOIN Venue v ON e.venue_id = v.venue_id WHERE t.user_id = @uid ORDER BY t.buy_time DESC`);
        const ticketsMap = {};
        result.recordset.forEach(row => {
            if (!ticketsMap[row.ticket_id]) {
                ticketsMap[row.ticket_id] = { ticket_id: row.ticket_id, concertName: row.concertName, date: new Date(row.date).toISOString().split('T')[0], venue: row.venue, image: row.image, payment_method: row.payment_method, buy_time: row.buy_time, seats: [] };
            }
            ticketsMap[row.ticket_id].seats.push(row.seat_id);
        });
        res.json(Object.values(ticketsMap));
    } catch (err) { res.status(500).send(err.message); }
});

// 登入 API
app.post('/api/login', async (req, res) => {
    const { user_id, password } = req.body;
    try {
        const pool = await sql.connect(dbConfig);
        const check = await pool.request().input('uid', sql.VarChar, user_id).query('SELECT * FROM [User] WHERE user_id = @uid');
        if (check.recordset.length > 0) {
            if (check.recordset[0].password === password) res.json({ success: true });
            else res.status(401).json({ success: false, message: '密碼錯誤' });
        } else {
            await pool.request().input('uid', sql.VarChar, user_id).input('pwd', sql.VarChar, password).input('name', sql.VarChar, user_id).query("INSERT INTO [User] (user_id, name, password) VALUES (@uid, @name, @pwd)");
            res.json({ success: true, message: '註冊成功並登入' });
        }
    } catch (err) { res.status(500).send(err.message); }
});

// 退票 API
app.post('/api/refund', async (req, res) => {
    const { ticket_id } = req.body;
    try {
        const pool = await sql.connect(dbConfig);
        await pool.request().input('tid', sql.VarChar, ticket_id).query(`UPDATE EventSeat SET status = 'available' WHERE seat_id IN (SELECT seat_id FROM TicketSeat WHERE ticket_id = @tid) AND event_id IN (SELECT event_id FROM TicketSeat WHERE ticket_id = @tid); DELETE FROM Ticket WHERE ticket_id = @tid;`);
        res.json({ success: true });
    } catch (err) { res.status(500).send(err.message); }
});

// 啟動伺服器
app.listen(3000, () => {
    console.log('🚀 Server running on http://localhost:3000');
    console.log('🌍 網頁現在也可以透過 http://localhost:3000 訪問了！');
});
