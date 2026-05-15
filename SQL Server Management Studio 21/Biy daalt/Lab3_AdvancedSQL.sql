/* ==========================================================================
   F.ITM237 — БИЕ ДААЛТ | LAB 3: ДЭВШИЛТЭТ SQL
   Агуулга: JOIN, Subquery, VIEW, Transaction, Isolation Level
   ==========================================================================
   Шаардлага (PDF):
   10. INNER JOIN & LEFT JOIN — NULL тохиолдол
   11. Scalar subquery & Correlated subquery
   12. VIEW үүсгэж VIEW-аас шүүлт
   13. BEGIN/COMMIT/ROLLBACK/SAVEPOINT — алдааны сценари
   14. READ COMMITTED vs SERIALIZABLE — тайлбар
   ========================================================================== */

USE FoodDeliveryDB;
GO

/* ------------------------------------------------------------------
   10. JOIN QUERY
   ------------------------------------------------------------------ */

-- 10.1 INNER JOIN: Захиалга + Хэрэглэгч + Ресторан + Жолооч
PRINT '=== 10.1 INNER JOIN ===';
SELECT
    o.order_id,
    u.name          AS CustomerName,
    r.name          AS RestaurantName,
    d.name          AS DriverName,
    o.total_amount,
    o.status,
    CONVERT(NVARCHAR,o.order_date,120) AS OrderDate
FROM Orders o
INNER JOIN Users u       ON o.user_id       = u.user_id
INNER JOIN Restaurants r ON o.restaurant_id = r.restaurant_id
LEFT  JOIN Drivers d     ON o.driver_id     = d.driver_id
ORDER BY o.order_date DESC;

-- 10.2 LEFT JOIN — NULL тохиолдол: жолооч томилогдоогүй захиалгууд
PRINT '=== 10.2 LEFT JOIN — NULL (жолооч байхгүй) ===';
SELECT
    o.order_id,
    o.status,
    o.delivery_address,
    d.name      AS DriverName,
    d.phone     AS DriverPhone,
    CASE
        WHEN d.driver_id IS NULL THEN N'⚠ Жолооч томилогдоогүй'
        ELSE N'✓ Жолооч томилогдсон'
    END AS DriverStatus
FROM Orders o
LEFT JOIN Drivers d ON o.driver_id = d.driver_id
ORDER BY DriverStatus;

-- 10.3 LEFT JOIN — Ресторан + цэс (хоосон цэстэй байж болно)
PRINT '=== 10.3 Ресторан + цэс (хоосон ч харагдана) ===';
SELECT
    r.name          AS RestaurantName,
    r.city,
    m.name          AS MenuItem,
    m.price,
    m.discounted_price
FROM Restaurants r
LEFT JOIN Menu_Items m ON r.restaurant_id = m.restaurant_id
ORDER BY r.name, m.price DESC;

-- 10.4 LEFT JOIN — Үнэлгээ өгөөгүй хэрэглэгчид (NULL тохиолдол)
PRINT '=== 10.4 Үнэлгээ өгөөгүй хэрэглэгчид (NULL) ===';
SELECT
    u.name,
    u.email,
    u.city,
    COUNT(rev.review_id)    AS ReviewCount,
    CASE WHEN COUNT(rev.review_id) = 0
         THEN N'Үнэлгээ өгөөгүй'
         ELSE CAST(COUNT(rev.review_id) AS NVARCHAR) + N' үнэлгээ'
    END AS ReviewStatus
FROM Users u
LEFT JOIN Reviews rev ON u.user_id = rev.user_id
GROUP BY u.user_id, u.name, u.email, u.city
ORDER BY ReviewCount;
GO


/* ------------------------------------------------------------------
   11. SUBQUERY
   ------------------------------------------------------------------ */

-- 11.1 Scalar Subquery: Дундаж үнээс өндөр бүтээгдэхүүн
PRINT '=== 11.1 Scalar Subquery — дундаж үнээс өндөр ===';
SELECT
    name,
    price,
    (SELECT AVG(price) FROM Menu_Items WHERE is_available = 1) AS AvgPrice,
    price - (SELECT AVG(price) FROM Menu_Items WHERE is_available = 1) AS DiffFromAvg
FROM Menu_Items
WHERE price > (SELECT AVG(price) FROM Menu_Items WHERE is_available = 1)
  AND is_available = 1
ORDER BY price DESC;

-- 11.2 Correlated Subquery: Хэрэглэгч бүрийн хамгийн сүүлийн захиалга
PRINT '=== 11.2 Correlated Subquery — хамгийн сүүлийн захиалга ===';
SELECT
    u.name,
    u.email,
    (SELECT TOP 1 o.order_id
     FROM Orders o WHERE o.user_id = u.user_id
     ORDER BY o.order_date DESC) AS LastOrderID,
    (SELECT TOP 1 o.status
     FROM Orders o WHERE o.user_id = u.user_id
     ORDER BY o.order_date DESC) AS LastStatus,
    (SELECT TOP 1 o.total_amount
     FROM Orders o WHERE o.user_id = u.user_id
     ORDER BY o.order_date DESC) AS LastOrderAmt
FROM Users u
WHERE u.is_active = 1;

-- 11.3 IN Subquery: 4-аас дээш үнэлгээтэй рестораны захиалгууд
PRINT '=== 11.3 IN Subquery — өндөр үнэлгээт рестораны захиалгууд ===';
SELECT
    o.order_id,
    r.name          AS RestaurantName,
    r.rating_avg,
    o.total_amount,
    o.status
FROM Orders o
JOIN Restaurants r ON o.restaurant_id = r.restaurant_id
WHERE o.restaurant_id IN (
    SELECT restaurant_id FROM Reviews
    WHERE is_visible = 1
    GROUP BY restaurant_id
    HAVING AVG(CAST(rating AS FLOAT)) >= 4
)
ORDER BY r.rating_avg DESC;

-- 11.4 EXISTS Subquery: Купон ашигласан захиалгатай хэрэглэгчид
PRINT '=== 11.4 EXISTS Subquery — купон ашигласан хэрэглэгчид ===';
SELECT u.name, u.email, u.city
FROM Users u
WHERE EXISTS (
    SELECT 1 FROM Orders o
    WHERE o.user_id = u.user_id
      AND o.coupon_id IS NOT NULL
);
GO


/* ------------------------------------------------------------------
   12. VIEW
   ------------------------------------------------------------------ */

-- 12.1 Захиалгын нэгтгэл VIEW
CREATE OR ALTER VIEW vw_OrderSummary AS
SELECT
    o.order_id,
    u.name              AS CustomerName,
    u.phone             AS CustomerPhone,
    r.name              AS RestaurantName,
    r.city              AS RestaurantCity,
    d.name              AS DriverName,
    o.order_date,
    o.delivered_at,
    o.subtotal,
    o.discount_amt,
    o.delivery_fee,
    o.total_amount,
    o.status,
    DATEDIFF(MINUTE, o.order_date,
        ISNULL(o.delivered_at, GETDATE())) AS MinutesToDeliver
FROM Orders o
JOIN  Users u        ON o.user_id       = u.user_id
JOIN  Restaurants r  ON o.restaurant_id = r.restaurant_id
LEFT  JOIN Drivers d ON o.driver_id     = d.driver_id;
GO

-- 12.2 Ресторан борлуулалтын нэгтгэл VIEW
CREATE OR ALTER VIEW vw_RestaurantSales AS
SELECT
    r.restaurant_id,
    r.name              AS RestaurantName,
    r.city,
    r.rating_avg,
    COUNT(DISTINCT o.order_id)  AS TotalOrders,
    SUM(o.total_amount)         AS TotalRevenue,
    AVG(o.total_amount)         AS AvgOrderValue,
    MIN(o.order_date)           AS FirstOrder,
    MAX(o.order_date)           AS LastOrder
FROM Restaurants r
LEFT JOIN Orders o ON r.restaurant_id = o.restaurant_id
    AND o.status = N'Хүргэгдсэн'
GROUP BY r.restaurant_id, r.name, r.city, r.rating_avg;
GO

-- 12.3 Хамгийн их борлогдсон бүтээгдэхүүн VIEW
CREATE OR ALTER VIEW vw_TopMenuItems AS
SELECT
    m.menu_item_id,
    m.name              AS ItemName,
    r.name              AS RestaurantName,
    m.price,
    m.discounted_price,
    SUM(oi.quantity)    AS TotalSold,
    SUM(oi.subtotal)    AS TotalRevenue
FROM Menu_Items m
JOIN Restaurants r  ON m.restaurant_id = r.restaurant_id
JOIN Order_Items oi ON m.menu_item_id  = oi.menu_item_id
GROUP BY m.menu_item_id, m.name, r.name, m.price, m.discounted_price;
GO

-- VIEW-с шүүлт хийх
PRINT '=== 12.4 VIEW-с шүүлт — Хүргэгдсэн захиалгууд ===';
SELECT * FROM vw_OrderSummary
WHERE status = N'Хүргэгдсэн'
ORDER BY total_amount DESC;

PRINT '=== 12.5 VIEW-с шүүлт — Улаанбаатар рестораны борлуулалт ===';
SELECT * FROM vw_RestaurantSales
WHERE city = N'Улаанбаатар'
ORDER BY TotalRevenue DESC;

PRINT '=== 12.6 VIEW-с шүүлт — TOP 5 хамгийн их борлогдсон ===';
SELECT TOP 5 * FROM vw_TopMenuItems
ORDER BY TotalSold DESC;
GO


/* ------------------------------------------------------------------
   13. TRANSACTION — BEGIN/COMMIT/ROLLBACK/SAVEPOINT
   ACID: Atomicity, Consistency, Isolation, Durability
   ------------------------------------------------------------------ */

-- 13.1 Амжилттай гүйлгээ — захиалга + Order_Items нэгэн зэрэг
PRINT '=== 13.1 Амжилттай Transaction ===';
BEGIN TRANSACTION T_NewOrder;
BEGIN TRY
    DECLARE @newOrderId INT;

    INSERT INTO Orders (user_id, restaurant_id, driver_id,
                        subtotal, delivery_fee, status, delivery_address)
    VALUES (3, 1, 2, 0, 3000, N'Баталгаажсан', N'Дархан 2-р хороо');

    SET @newOrderId = SCOPE_IDENTITY();

    INSERT INTO Order_Items (order_id, menu_item_id, quantity, unit_price)
    VALUES (@newOrderId, 1, 1, 28000),
           (@newOrderId, 3, 1, 25000);

    -- subtotal шинэчлэх
    UPDATE Orders
    SET subtotal = (SELECT SUM(subtotal) FROM Order_Items
                    WHERE order_id = @newOrderId)
    WHERE order_id = @newOrderId;

    COMMIT TRANSACTION T_NewOrder;
    PRINT N'✓ Захиалга амжилттай. OrderID: ' + CAST(@newOrderId AS NVARCHAR);
END TRY
BEGIN CATCH
    ROLLBACK TRANSACTION T_NewOrder;
    PRINT N'✗ Алдаа: ' + ERROR_MESSAGE();
END CATCH;
GO

-- 13.2 Алдааны сценари — ROLLBACK туршилт
PRINT '=== 13.2 ROLLBACK сценари (алдаатай хэрэглэгч ID) ===';
BEGIN TRANSACTION T_FailOrder;
BEGIN TRY
    -- Буруу user_id (99999 байхгүй) → FK алдаа өгнө
    INSERT INTO Orders (user_id, restaurant_id, subtotal,
                        delivery_fee, status, delivery_address)
    VALUES (99999, 1, 28000, 3000, N'Хүлээгдэж байна', N'Тест хаяг');

    COMMIT TRANSACTION T_FailOrder;
    PRINT N'✓ Амжилттай (энэ мөр гарахгүй)';
END TRY
BEGIN CATCH
    ROLLBACK TRANSACTION T_FailOrder;
    PRINT N'✗ Зориудын алдаа — ROLLBACK хийгдлээ: ' + ERROR_MESSAGE();
END CATCH;
GO

-- 13.3 SAVEPOINT — хэсэгчилсэн буцаалт
PRINT '=== 13.3 SAVEPOINT — хэсэгчилсэн буцаалт ===';
BEGIN TRANSACTION T_Partial;

    UPDATE Menu_Items SET price = price * 1.05
    WHERE restaurant_id = 1;
    PRINT N'✓ Pizza Palace үнэ 5% нэмэгдлээ (хадгалагдах)';

    SAVE TRANSACTION SP_PriceUpdated;

    DELETE FROM Reviews WHERE rating <= 2;
    PRINT N'✓ Бага үнэлгээт сэтгэгдлүүд устгагдлаа (буцаагдах)';

    ROLLBACK TRANSACTION SP_PriceUpdated;
    PRINT N'↩ Зөвхөн DELETE буцаагдлаа — үнийн өөрчлөлт хадгалагдав';

COMMIT TRANSACTION T_Partial;
GO

-- Үнийн өөрчлөлтийг шалгах
PRINT '=== 13.4 Үнийн өөрчлөлт шалгах (5% нэмэгдсэн байх ёстой) ===';
SELECT menu_item_id, name, price, discounted_price
FROM Menu_Items WHERE restaurant_id = 1;
GO


PRINT '=== 14.1 READ COMMITTED — энгийн унших ===';
SET TRANSACTION ISOLATION LEVEL READ COMMITTED;
BEGIN TRANSACTION;
    SELECT order_id, status, total_amount FROM Orders
    WHERE status = N'Хүлээгдэж байна';
COMMIT;
GO

PRINT '=== 14.2 SERIALIZABLE — купоны аюулгүй ашиглалт ===';
SET TRANSACTION ISOLATION LEVEL SERIALIZABLE;
BEGIN TRANSACTION T_CouponCheck;
BEGIN TRY
    DECLARE @cId INT, @maxU INT, @usedU INT, @minAmt DECIMAL(10,2);

    SELECT @cId = coupon_id, @maxU = max_uses,
           @usedU = used_count, @minAmt = min_order_amt
    FROM Coupons
    WHERE code = 'WELCOME10'
      AND is_active = 1
      AND expires_at > GETDATE();

    IF @cId IS NULL
        PRINT N'✗ Купон олдсонгүй эсвэл хүчингүй';
    ELSE IF @usedU >= @maxU
        PRINT N'✗ Купоны ашиглалтын хязгаар дүүрсэн (' +
              CAST(@usedU AS NVARCHAR) + '/' + CAST(@maxU AS NVARCHAR) + ')';
    ELSE
    BEGIN
        UPDATE Coupons SET used_count = used_count + 1
        WHERE coupon_id = @cId;
        PRINT N'✓ Купон амжилттай ашиглагдлаа. Үлдсэн: ' +
              CAST(@maxU - @usedU - 1 AS NVARCHAR);
    END

    COMMIT TRANSACTION T_CouponCheck;
END TRY
BEGIN CATCH
    ROLLBACK TRANSACTION T_CouponCheck;
    PRINT N'✗ Алдаа: ' + ERROR_MESSAGE();
END CATCH;

-- Default level-д буцаах
SET TRANSACTION ISOLATION LEVEL READ COMMITTED;
GO

PRINT '=== LAB 3 ДУУСЛАА ===';
