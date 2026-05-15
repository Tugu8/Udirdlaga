/* ==========================================================================
   F.ITM237 — БИЕ ДААЛТ | LAB 7: АРЧИЛГАА (MAINTENANCE)
   Агуулга: Index Rebuild, Statistics, DBCC CHECKDB, Archive
   ==========================================================================
   Шаардлага (PDF):
   29. Бүх индексийг дахин бүтээх SQL команд + яагаад чухал болохыг тайлбарла
   30. 2+ хүснэгтийн статистик шинэчлэх
   31. DBCC CHECKDB-ийн үр дүн
   32. Хуучин өгөгдлийг архивлах SQL команд
   ========================================================================== */

USE FoodDeliveryDB;
GO


/* ------------------------------------------------------------------
   29. INDEX FRAGMENTATION ШАЛГАЖ REBUILD/REORGANIZE ХИЙХ
   ------------------------------------------------------------------ */

PRINT '=== 29. INDEX REBUILD/REORGANIZE ===';


-- 29.1 Fragmentation-ийн одоогийн байдал шалгах
PRINT '--- 29.1 Fragmentation шалгах ---';
SELECT
    OBJECT_NAME(ips.object_id)              AS TableName,
    i.name                                  AS IndexName,
    ips.index_type_desc,
    CAST(ips.avg_fragmentation_in_percent AS DECIMAL(5,1)) AS FragPct,
    ips.page_count,
    CASE
        WHEN ips.avg_fragmentation_in_percent >= 30 THEN N'REBUILD шаардлагатай'
        WHEN ips.avg_fragmentation_in_percent >= 10 THEN N'REORGANIZE шаардлагатай'
        ELSE N'Сайн байна ✓'
    END AS Recommendation
FROM sys.dm_db_index_physical_stats(
    DB_ID('FoodDeliveryDB'), NULL, NULL, NULL, 'SAMPLED') ips
JOIN sys.indexes i
    ON ips.object_id = i.object_id AND ips.index_id = i.index_id
WHERE ips.index_id > 0
  AND ips.page_count > 0
ORDER BY ips.avg_fragmentation_in_percent DESC;

-- 29.2 Зориудаар fragmentation үүсгэх (тест зорилгоор)
PRINT '--- 29.2 Зориудаар fragmentation үүсгэж байна ---';
DECLARE @i INT = 1;
WHILE @i <= 50
BEGIN
    INSERT INTO Reviews (user_id, restaurant_id, rating, comment)
    VALUES ((@i % 6) + 1, (@i % 5) + 1, (@i % 5) + 1,
            N'Тест сэтгэгдэл #' + CAST(@i AS NVARCHAR));
    DELETE FROM Reviews WHERE comment = N'Тест сэтгэгдэл #' + CAST(@i AS NVARCHAR);
    SET @i = @i + 1;
END;
PRINT N'✓ Fragmentation үүслээ';

-- 29.3 Fragmentation-г дахин шалгах
PRINT '--- 29.3 Fragmentation дахин шалгах ---';
SELECT
    OBJECT_NAME(ips.object_id)  AS TableName,
    i.name                      AS IndexName,
    CAST(ips.avg_fragmentation_in_percent AS DECIMAL(5,1)) AS FragPct,
    ips.page_count
FROM sys.dm_db_index_physical_stats(
    DB_ID('FoodDeliveryDB'), OBJECT_ID('Reviews'), NULL, NULL, 'SAMPLED') ips
JOIN sys.indexes i
    ON ips.object_id = i.object_id AND ips.index_id = i.index_id
WHERE ips.index_id > 0;

-- 29.4 БҮХ INDEX REBUILD ХИЙХ
PRINT '--- 29.4 Бүх хүснэгтийн index дахин бүтээж байна ---';

ALTER INDEX ALL ON Categories  REBUILD WITH (ONLINE = OFF, FILLFACTOR = 90);
PRINT N'✓ Categories index rebuild дууслаа';

ALTER INDEX ALL ON Users       REBUILD WITH (ONLINE = OFF, FILLFACTOR = 90);
PRINT N'✓ Users index rebuild дууслаа';

ALTER INDEX ALL ON Restaurants REBUILD WITH (ONLINE = OFF, FILLFACTOR = 90);
PRINT N'✓ Restaurants index rebuild дууслаа';

ALTER INDEX ALL ON Drivers     REBUILD WITH (ONLINE = OFF, FILLFACTOR = 90);
PRINT N'✓ Drivers index rebuild дууслаа';

ALTER INDEX ALL ON Menu_Items  REBUILD WITH (ONLINE = OFF, FILLFACTOR = 85);
PRINT N'✓ Menu_Items index rebuild дууслаа';

ALTER INDEX ALL ON Coupons     REBUILD WITH (ONLINE = OFF, FILLFACTOR = 90);
PRINT N'✓ Coupons index rebuild дууслаа';

ALTER INDEX ALL ON Orders      REBUILD WITH (ONLINE = OFF, FILLFACTOR = 80);
-- FILLFACTOR=80: Insert олон тул өсөх зай үлдээнэ
PRINT N'✓ Orders index rebuild дууслаа';

ALTER INDEX ALL ON Order_Items REBUILD WITH (ONLINE = OFF, FILLFACTOR = 80);
PRINT N'✓ Order_Items index rebuild дууслаа';

ALTER INDEX ALL ON Reviews     REBUILD WITH (ONLINE = OFF, FILLFACTOR = 85);
PRINT N'✓ Reviews index rebuild дууслаа';

/*
   FILLFACTOR тайлбар:
   FILLFACTOR = 80 → Page-ийн 80%-г дүүргэж, 20%-г хоосон үлдээнэ
   → Дараагийн INSERT-д page split байхгүй болно
   → Orders/Order_Items: Идэвхтэй insert тул 80% тохиромжтой
   → Lookup хүснэгтүүд (Categories, Users): 90% → Бага insert
*/

-- 29.5 Rebuild дараах fragmentation шалгах
PRINT '--- 29.5 Rebuild дараах fragmentation (0% ойролцоо байна) ---';
SELECT
    OBJECT_NAME(ips.object_id)  AS TableName,
    i.name                      AS IndexName,
    CAST(ips.avg_fragmentation_in_percent AS DECIMAL(5,1)) AS FragPctAfterRebuild,
    ips.page_count
FROM sys.dm_db_index_physical_stats(
    DB_ID('FoodDeliveryDB'), NULL, NULL, NULL, 'SAMPLED') ips
JOIN sys.indexes i
    ON ips.object_id = i.object_id AND ips.index_id = i.index_id
WHERE ips.index_id > 0
  AND ips.page_count > 0
ORDER BY OBJECT_NAME(ips.object_id);
GO


/* ------------------------------------------------------------------
   30. СТАТИСТИК ШИНЭЧЛЭХ
   ------------------------------------------------------------------ */

PRINT '=== 30. СТАТИСТИК ШИНЭЧЛЭХ ===';

/*
   Яагаад статистик шинэчлэх вэ?
   SQL Server-ийн query optimizer статистикт тулгуурлан
   хамгийн сайн execution plan сонгодог.
   Хуучирсан статистик → буруу plan → удаан гүйцэтгэл.
*/

-- Статистик шинэчлэхийн өмнө мэдээлэл харах
PRINT '--- Одоогийн статистикийн мэдээлэл ---';
SELECT
    OBJECT_NAME(s.object_id)    AS TableName,
    s.name                      AS StatName,
    sp.last_updated,
    sp.rows,
    sp.rows_sampled,
    CAST(sp.rows_sampled * 100.0 / NULLIF(sp.rows,0) AS DECIMAL(5,1)) AS SamplePct,
    sp.modification_counter     AS ModsSinceLastUpdate
FROM sys.stats s
CROSS APPLY sys.dm_db_stats_properties(s.object_id, s.stats_id) sp
WHERE OBJECT_NAME(s.object_id) IN
    ('Orders','Order_Items','Menu_Items','Users','Reviews','Restaurants')
ORDER BY OBJECT_NAME(s.object_id), s.name;

-- FULLSCAN-аар статистик шинэчлэх (бүх мөрийг скан хийнэ — хамгийн нарийвчлалтай)
UPDATE STATISTICS Orders      WITH FULLSCAN;
PRINT N'✓ Orders статистик шинэчлэгдлээ';

UPDATE STATISTICS Order_Items WITH FULLSCAN;
PRINT N'✓ Order_Items статистик шинэчлэгдлээ';

UPDATE STATISTICS Menu_Items  WITH FULLSCAN;
PRINT N'✓ Menu_Items статистик шинэчлэгдлээ';

UPDATE STATISTICS Users       WITH FULLSCAN;
PRINT N'✓ Users статистик шинэчлэгдлээ';

UPDATE STATISTICS Reviews     WITH FULLSCAN;
PRINT N'✓ Reviews статистик шинэчлэгдлээ';

UPDATE STATISTICS Restaurants WITH FULLSCAN;
PRINT N'✓ Restaurants статистик шинэчлэгдлээ';

-- Шинэчлэсний дараа last_updated шалгах
PRINT '--- Шинэчлэсний дараах статистик ---';
SELECT
    OBJECT_NAME(s.object_id)    AS TableName,
    s.name                      AS StatName,
    sp.last_updated,
    sp.rows,
    sp.modification_counter
FROM sys.stats s
CROSS APPLY sys.dm_db_stats_properties(s.object_id, s.stats_id) sp
WHERE OBJECT_NAME(s.object_id) IN ('Orders','Order_Items','Menu_Items','Users')
ORDER BY OBJECT_NAME(s.object_id);
GO


/* ------------------------------------------------------------------
   31. DBCC CHECKDB — БҮРЭН БҮТЭН БАЙДАЛ ШАЛГАХ
   ------------------------------------------------------------------ */

PRINT '=== 31. DBCC CHECKDB ===';

/*
   DBCC CHECKDB юу хийдэг вэ?
   • Хүснэгт, index-үүдийн бүтцийн зөв байдлыг шалгана
   • Хуудас (page)-ийн checksum шалгана
   • FK холбоосын бүрэн бүтэн байдлыг шалгана
   • Allocation үнэн зөвийг шалгана

   Зөвлөмж: Долоо хоногт нэг удаа ажиллуулах
*/

-- Бүрэн шалгалт
DBCC CHECKDB ('FoodDeliveryDB')
WITH NO_INFOMSGS, ALL_ERRORMSGS;
-- NO_INFOMSGS: Зөвхөн алдааг харуулна
-- ALL_ERRORMSGS: Бүх алдааг харуулна

-- Хурдан шалгалт (зөвхөн allocation)
PRINT '--- DBCC CHECKALLOC ---';
DBCC CHECKALLOC ('FoodDeliveryDB') WITH NO_INFOMSGS;

-- Хүснэгт бүрийн шалгалт
PRINT '--- DBCC CHECKTABLE ---';
DBCC CHECKTABLE ('Orders')      WITH NO_INFOMSGS;
DBCC CHECKTABLE ('Order_Items') WITH NO_INFOMSGS;
DBCC CHECKTABLE ('Users')       WITH NO_INFOMSGS;
DBCC CHECKTABLE ('Menu_Items')  WITH NO_INFOMSGS;
GO

-- Database-ийн хэмжээ шалгах
PRINT '--- Database хэмжээ ---';
SELECT
    df.name         AS FileName,
    df.type_desc,
    CAST(df.size * 8.0 / 1024 AS DECIMAL(10,2)) AS SizeMB,
    CAST(FILEPROPERTY(df.name,'SpaceUsed') * 8.0 / 1024 AS DECIMAL(10,2)) AS UsedMB,
    CAST((df.size - FILEPROPERTY(df.name,'SpaceUsed')) * 8.0 / 1024 AS DECIMAL(10,2)) AS FreeMB
FROM sys.database_files df;

-- Хүснэгт бүрийн мөрийн тоо, хэмжээ
PRINT '--- Хүснэгт бүрийн хэмжээ ---';
SELECT
    t.name              AS TableName,
    p.rows              AS RowCount,
    CAST(SUM(a.total_pages)  * 8.0 / 1024 AS DECIMAL(10,3)) AS TotalMB,
    CAST(SUM(a.used_pages)   * 8.0 / 1024 AS DECIMAL(10,3)) AS UsedMB,
    CAST(SUM(a.data_pages)   * 8.0 / 1024 AS DECIMAL(10,3)) AS DataMB
FROM sys.tables t
JOIN sys.indexes i     ON t.object_id  = i.object_id
JOIN sys.partitions p  ON i.object_id  = p.object_id AND i.index_id = p.index_id
JOIN sys.allocation_units a ON p.partition_id = a.container_id
WHERE t.is_ms_shipped = 0
GROUP BY t.name, p.rows
ORDER BY SUM(a.total_pages) DESC;
GO


/* ------------------------------------------------------------------
   32. ХУУЧИН ӨГӨГДЛИЙГ АРХИВЛАХ
   ------------------------------------------------------------------ */

PRINT '=== 32. АРХИВЛАХ ===';

-- 32.1 Archive хүснэгт үүсгэх
IF NOT EXISTS (SELECT * FROM sys.tables WHERE name = 'Orders_Archive')
BEGIN
    CREATE TABLE Orders_Archive (
        archive_id    INT           PRIMARY KEY IDENTITY(1,1),
        original_id   INT           NOT NULL,
        user_id       INT,
        restaurant_id INT,
        driver_id     INT,
        order_date    DATETIME,
        delivered_at  DATETIME,
        subtotal      DECIMAL(10,2),
        discount_amt  DECIMAL(10,2),
        delivery_fee  DECIMAL(10,2),
        total_amount  DECIMAL(10,2),
        status        NVARCHAR(50),
        delivery_address NVARCHAR(200),
        archived_at   DATETIME DEFAULT GETDATE(),
        archive_reason NVARCHAR(100) DEFAULT N'Хугацаа дуусгавар болсон'
    );
    PRINT N'✓ Orders_Archive хүснэгт үүслээ';
END;

IF NOT EXISTS (SELECT * FROM sys.tables WHERE name = 'Reviews_Archive')
BEGIN
    CREATE TABLE Reviews_Archive (
        archive_id    INT           PRIMARY KEY IDENTITY(1,1),
        original_id   INT           NOT NULL,
        user_id       INT,
        restaurant_id INT,
        order_id      INT,
        rating        INT,
        comment       NVARCHAR(1000),
        review_date   DATETIME,
        archived_at   DATETIME DEFAULT GETDATE()
    );
    PRINT N'✓ Reviews_Archive хүснэгт үүслээ';
END;
GO

-- 32.2 Архивлах логик: 6 сараас хуучин дууссан захиалгуудыг архивлах
PRINT '--- 32.2 Захиалга архивлах ---';

-- Архивлах захиалгуудын тоо
SELECT
    COUNT(*) AS ToArchiveCount,
    SUM(total_amount) AS ToArchiveRevenue
FROM Orders
WHERE order_date < DATEADD(MONTH, -6, GETDATE())
  AND status IN (N'Хүргэгдсэн', N'Цуцлагдсан');

-- Тест зорилгоор хуучин огноотой нэг захиалга нэмэх
INSERT INTO Orders (user_id, restaurant_id, subtotal, delivery_fee, status, delivery_address, order_date)
VALUES (1, 2, 20000, 3000, N'Хүргэгдсэн', N'Тест хаяг', DATEADD(MONTH, -7, GETDATE()));
DECLARE @testOldOrderId INT = SCOPE_IDENTITY();
INSERT INTO Order_Items (order_id, menu_item_id, quantity, unit_price)
VALUES (@testOldOrderId, 5, 1, 20000);
GO

-- Archive руу хуулах (Transaction дотор)
BEGIN TRANSACTION T_Archive;
BEGIN TRY
    DECLARE @archiveDate DATETIME = DATEADD(MONTH, -6, GETDATE());
    DECLARE @archivedCount INT;

    -- Захиалгуудыг архивлах
    INSERT INTO Orders_Archive
        (original_id, user_id, restaurant_id, driver_id,
         order_date, delivered_at, subtotal, discount_amt,
         delivery_fee, total_amount, status, delivery_address)
    SELECT
        order_id, user_id, restaurant_id, driver_id,
        order_date, delivered_at, subtotal, discount_amt,
        delivery_fee, total_amount, status, delivery_address
    FROM Orders
    WHERE order_date < @archiveDate
      AND status IN (N'Хүргэгдсэн', N'Цуцлагдсан');

    SET @archivedCount = @@ROWCOUNT;
    PRINT N'✓ ' + CAST(@archivedCount AS NVARCHAR) + N' захиалга архивлагдлаа';

    -- Архивласны дараа эх хүснэгтээс устгах
    DELETE FROM Orders
    WHERE order_date < @archiveDate
      AND status IN (N'Хүргэгдсэн', N'Цуцлагдсан');

    PRINT N'✓ Эх хүснэгтээс ' + CAST(@@ROWCOUNT AS NVARCHAR) + N' мөр устгагдлаа';

    COMMIT TRANSACTION T_Archive;
    PRINT N'✓ Архивлалт амжилттай дууслаа';
END TRY
BEGIN CATCH
    ROLLBACK TRANSACTION T_Archive;
    PRINT N'✗ Алдаа: ' + ERROR_MESSAGE();
END CATCH;
GO

-- 32.3 Хуучин сэтгэгдлүүдийг архивлах (1 жилээс хуучин)
PRINT '--- 32.3 Сэтгэгдэл архивлах (1 жилээс хуучин) ---';

BEGIN TRANSACTION T_ReviewArchive;
BEGIN TRY
    INSERT INTO Reviews_Archive
        (original_id, user_id, restaurant_id, order_id,
         rating, comment, review_date)
    SELECT
        review_id, user_id, restaurant_id, order_id,
        rating, comment, review_date
    FROM Reviews
    WHERE review_date < DATEADD(YEAR, -1, GETDATE())
      AND is_visible = 0;  -- Харагдахгүй болгосон сэтгэгдлүүд

    PRINT N'✓ ' + CAST(@@ROWCOUNT AS NVARCHAR) + N' сэтгэгдэл архивлагдлаа';

    DELETE FROM Reviews
    WHERE review_date < DATEADD(YEAR, -1, GETDATE())
      AND is_visible = 0;

    COMMIT TRANSACTION T_ReviewArchive;
END TRY
BEGIN CATCH
    ROLLBACK TRANSACTION T_ReviewArchive;
    PRINT N'✗ Алдаа: ' + ERROR_MESSAGE();
END CATCH;
GO

-- 32.4 Архивын тайлан
PRINT '--- 32.4 Архивын нэгтгэл ---';
SELECT
    N'Orders (Идэвхтэй)'  AS DataSource,
    COUNT(*)              AS RecordCount,
    MIN(order_date)       AS OldestRecord,
    MAX(order_date)       AS NewestRecord
FROM Orders
UNION ALL
SELECT
    N'Orders_Archive',
    COUNT(*),
    MIN(order_date),
    MAX(order_date)
FROM Orders_Archive;
GO

PRINT '=== LAB 7 ДУУСЛАА ===';
PRINT '';
PRINT '╔══════════════════════════════════════════╗';
PRINT '║   F.ITM237 БҮРЭН ЛАБОРАТОРИЙН АЖИЛ      ║';
PRINT '║   Lab 3: JOIN, Subquery, VIEW, Tx        ║';
PRINT '║   Lab 4: Security, RBAC, Audit           ║';
PRINT '║   Lab 5: Backup, Recovery, Agent Job     ║';
PRINT '║   Lab 6: Performance, Index              ║';
PRINT '║   Lab 7: Rebuild, Statistics, Archive    ║';
PRINT '╚══════════════════════════════════════════╝';
