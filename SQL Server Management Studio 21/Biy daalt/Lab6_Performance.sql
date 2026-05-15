/* ==========================================================================
   F.ITM237 — БИЕ ДААЛТ | LAB 6: ГҮЙЦЭТГЭЛ САЙЖРУУЛАХ (PERFORMANCE)
   Агуулга: Execution Plan, Index, Удаан асуулгыг оновчлох
   ==========================================================================
   Шаардлага (PDF):
   26. Удаан асуулга + Execution Plan харьцуулалт
   27. Оновчилсон хувилбар
   28. Index нэмэж гүйцэтгэлийн өөрчлөлтийг баталгаажуулах
   ========================================================================== */

USE FoodDeliveryDB;
GO


/* ------------------------------------------------------------------
   26. УДААН АСУУЛГА — INDEX БАЙХГҮЙ ҮЕИЙН ГҮЙЦЭТГЭЛ
   ------------------------------------------------------------------ */

PRINT '=== 26. УДААН АСУУЛГА (Index байхгүй) ===';

-- Execution Plan идэвхжүүлэх
-- SSMS дээр: Query → Include Actual Execution Plan (Ctrl+M)

-- IO болон цагийн статистик идэвхжүүлэх
SET STATISTICS IO ON;
SET STATISTICS TIME ON;
GO

-- 26.1 Удаан асуулга 1: Status + огноогоор шүүх (Table Scan)
PRINT '--- 26.1 Захиалга хайх — Table Scan ---';
SELECT
    o.order_id,
    u.name          AS CustomerName,
    r.name          AS RestaurantName,
    o.total_amount,
    o.status,
    o.order_date
FROM Orders o
JOIN Users u       ON o.user_id       = u.user_id
JOIN Restaurants r ON o.restaurant_id = r.restaurant_id
WHERE o.status = N'Хүргэгдсэн'
  AND o.order_date >= DATEADD(MONTH, -1, GETDATE());
-- ^ Execution Plan: "Table Scan" эсвэл "Clustered Index Scan" харагдана
--   Estimated Cost өндөр байна

-- 26.2 Удаан асуулга 2: Email-ээр хэрэглэгч хайх
PRINT '--- 26.2 Email-ээр хайх — Index байхгүй ---';
SELECT user_id, name, email, phone, city
FROM Users
WHERE email = 'bat@gmail.com';

-- 26.3 Удаан асуулга 3: Үнийн мужаар цэс хайх
PRINT '--- 26.3 Үнийн мужаар цэс хайх ---';
SELECT m.name, m.price, r.name AS Restaurant
FROM Menu_Items m
JOIN Restaurants r ON m.restaurant_id = r.restaurant_id
WHERE m.price BETWEEN 10000 AND 25000
  AND m.is_available = 1
ORDER BY m.price DESC;

SET STATISTICS IO OFF;
SET STATISTICS TIME OFF;
GO


/* ------------------------------------------------------------------
   27. ОНОВЧИЛСОН ХУВИЛБАР — INDEX НЭМЭХ
   ------------------------------------------------------------------ */

PRINT '=== 27-28. INDEX НЭМЭЖ ОНОВЧЛОХ ===';

-- 27.1 Orders хүснэгтийн Composite Index
-- status + order_date нийлсэн хайлт нь хамгийн нийтлэг тул нэгтгэж index үүсгэнэ
IF NOT EXISTS (SELECT name FROM sys.indexes
               WHERE name = 'idx_orders_status_date' AND object_id = OBJECT_ID('Orders'))
CREATE NONCLUSTERED INDEX idx_orders_status_date
ON Orders(status, order_date DESC)
INCLUDE (user_id, restaurant_id, total_amount, delivery_address);
GO
PRINT N'✓ idx_orders_status_date үүслээ';

-- 27.2 Users email хайлт
IF NOT EXISTS (SELECT name FROM sys.indexes
               WHERE name = 'idx_users_email' AND object_id = OBJECT_ID('Users'))
CREATE NONCLUSTERED INDEX idx_users_email
ON Users(email)
INCLUDE (user_id, name, phone, city, is_active);
GO
PRINT N'✓ idx_users_email үүслээ';

-- 27.3 Users city хайлт
IF NOT EXISTS (SELECT name FROM sys.indexes
               WHERE name = 'idx_users_city' AND object_id = OBJECT_ID('Users'))
CREATE NONCLUSTERED INDEX idx_users_city
ON Users(city, is_active);
GO

-- 27.4 Menu_Items үнэ + ресторан
IF NOT EXISTS (SELECT name FROM sys.indexes
               WHERE name = 'idx_menu_price' AND object_id = OBJECT_ID('Menu_Items'))
CREATE NONCLUSTERED INDEX idx_menu_price
ON Menu_Items(price, is_available)
INCLUDE (name, restaurant_id, discounted_price, discount_pct);
GO
PRINT N'✓ idx_menu_price үүслээ';

-- 27.5 Menu_Items ресторан + нэр хайлт
IF NOT EXISTS (SELECT name FROM sys.indexes
               WHERE name = 'idx_menu_restaurant' AND object_id = OBJECT_ID('Menu_Items'))
CREATE NONCLUSTERED INDEX idx_menu_restaurant
ON Menu_Items(restaurant_id, is_available)
INCLUDE (menu_item_id, name, price, discounted_price);
GO

-- 27.6 Orders хэрэглэгчийн захиалга
IF NOT EXISTS (SELECT name FROM sys.indexes
               WHERE name = 'idx_orders_user' AND object_id = OBJECT_ID('Orders'))
CREATE NONCLUSTERED INDEX idx_orders_user
ON Orders(user_id, order_date DESC)
INCLUDE (order_id, status, total_amount);
GO

-- 27.7 Order_Items захиалгын дэлгэрэнгүй
IF NOT EXISTS (SELECT name FROM sys.indexes
               WHERE name = 'idx_orderitems_order' AND object_id = OBJECT_ID('Order_Items'))
CREATE NONCLUSTERED INDEX idx_orderitems_order
ON Order_Items(order_id)
INCLUDE (menu_item_id, quantity, unit_price, subtotal);
GO

-- 27.8 Reviews ресторан + үнэлгээ
IF NOT EXISTS (SELECT name FROM sys.indexes
               WHERE name = 'idx_reviews_restaurant' AND object_id = OBJECT_ID('Reviews'))
CREATE NONCLUSTERED INDEX idx_reviews_restaurant
ON Reviews(restaurant_id, rating, is_visible);
GO

-- 27.9 Orders ресторан
IF NOT EXISTS (SELECT name FROM sys.indexes
               WHERE name = 'idx_orders_restaurant' AND object_id = OBJECT_ID('Orders'))
CREATE NONCLUSTERED INDEX idx_orders_restaurant
ON Orders(restaurant_id, status)
INCLUDE (order_id, order_date, total_amount);
GO

PRINT N'✓ Бүх Index-үүд үүслээ';


/* ------------------------------------------------------------------
   28. ОНОВЧИЛСОН АСУУЛГА — EXECUTION PLAN ХАРЬЦУУЛАЛТ
   ------------------------------------------------------------------ */

PRINT '=== 28. ОНОВЧИЛСОН АСУУЛГА (Index Seek) ===';

SET STATISTICS IO ON;
SET STATISTICS TIME ON;
GO

-- 28.1 Оновчилсон асуулга 1 (idx_orders_status_date ашиглана)
PRINT '--- 28.1 Захиалга хайх — Index Seek ---';
SELECT
    o.order_id,
    u.name          AS CustomerName,
    r.name          AS RestaurantName,
    o.total_amount,
    o.status,
    o.order_date
FROM Orders o
JOIN Users u       ON o.user_id       = u.user_id
JOIN Restaurants r ON o.restaurant_id = r.restaurant_id
WHERE o.status = N'Хүргэгдсэн'
  AND o.order_date >= DATEADD(MONTH, -1, GETDATE());
-- ^ Execution Plan: "Index Seek" болсон байна — хурдасна

-- 28.2 Оновчилсон асуулга 2 (idx_users_email ашиглана)
PRINT '--- 28.2 Email-ээр хайх — Index Seek ---';
SELECT user_id, name, email, phone, city
FROM Users
WHERE email = 'bat@gmail.com';

-- 28.3 Оновчилсон асуулга 3 (idx_menu_price ашиглана)
PRINT '--- 28.3 Үнийн мужаар цэс хайх — Index Seek ---';
SELECT m.name, m.price, r.name AS Restaurant
FROM Menu_Items m
JOIN Restaurants r ON m.restaurant_id = r.restaurant_id
WHERE m.price BETWEEN 10000 AND 25000
  AND m.is_available = 1
ORDER BY m.price DESC;

SET STATISTICS IO OFF;
SET STATISTICS TIME OFF;
GO


/* ------------------------------------------------------------------
   INDEX ГҮЙЦЭТГЭЛИЙГ ШАЛГАХ
   ------------------------------------------------------------------ */

PRINT '=== INDEX АШИГЛАЛТЫН ТАЙЛАН ===';

-- Бүх index-үүдийн жагсаалт
SELECT
    OBJECT_NAME(i.object_id)    AS TableName,
    i.name                      AS IndexName,
    i.type_desc                 AS IndexType,
    i.is_unique,
    (
        SELECT STRING_AGG(c.name, ', ')
        FROM sys.index_columns ic
        JOIN sys.columns c ON ic.object_id = c.object_id
            AND ic.column_id = c.column_id
        WHERE ic.object_id = i.object_id
          AND ic.index_id  = i.index_id
          AND ic.is_included_column = 0
    ) AS KeyColumns,
    (
        SELECT STRING_AGG(c.name, ', ')
        FROM sys.index_columns ic
        JOIN sys.columns c ON ic.object_id = c.object_id
            AND ic.column_id = c.column_id
        WHERE ic.object_id = i.object_id
          AND ic.index_id  = i.index_id
          AND ic.is_included_column = 1
    ) AS IncludedColumns
FROM sys.indexes i
WHERE OBJECT_NAME(i.object_id) IN
    ('Orders','Users','Menu_Items','Order_Items','Reviews','Restaurants')
  AND i.type > 0
ORDER BY OBJECT_NAME(i.object_id), i.name;

-- Index ашиглалтын статистик (sys.dm_db_index_usage_stats)
-- (SQL Server restart хийсний дараа reset болдог)
SELECT
    OBJECT_NAME(i.object_id)    AS TableName,
    i.name                      AS IndexName,
    ISNULL(ius.user_seeks,  0)  AS Seeks,
    ISNULL(ius.user_scans,  0)  AS Scans,
    ISNULL(ius.user_lookups,0)  AS Lookups,
    ISNULL(ius.user_updates,0)  AS Updates,
    ISNULL(ius.last_user_seek, NULL) AS LastSeek
FROM sys.indexes i
LEFT JOIN sys.dm_db_index_usage_stats ius
    ON i.object_id = ius.object_id
    AND i.index_id = ius.index_id
    AND ius.database_id = DB_ID('FoodDeliveryDB')
WHERE OBJECT_NAME(i.object_id) IN
    ('Orders','Users','Menu_Items','Order_Items')
  AND i.type > 0
ORDER BY ISNULL(ius.user_seeks,0) DESC;
GO

PRINT '=== LAB 6 ДУУСЛАА ===';
PRINT 'АНХААР: SSMS дээр Ctrl+M дарж Actual Execution Plan идэвхжүүлээд';
PRINT 'Index байхгүй болон байгаа асуулгуудыг тус тусад нь ажиллуулж';
PRINT 'Table Scan → Index Seek болсон өөрчлөлтийг харна.';
