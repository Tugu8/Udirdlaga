/* ==========================================================================
   F.ITM237 — БИЕ ДААЛТ | LAB 4: АЮУЛГҮЙ БАЙДАЛ
   Агуулга: LOGIN/USER/ROLE, RBAC, GRANT/DENY/REVOKE, SQL Injection, Audit
   ==========================================================================
   Шаардлага (PDF):
   15. 3 LOGIN, 3 USER үүсгэж өгөгдлийн сантай холбох
   16. ROLE үүсгэж GRANT/DENY/REVOKE тохируулах (RBAC загвар)
   17. EXECUTE AS USER-ээр эрхийг баталгаажуулах
   18. Аюултай ба аюулгүй Stored Procedure харьцуулах (SQL Injection)
   19. Server Audit тохируулж лог унших
   ========================================================================== */

USE master;
GO


/* ------------------------------------------------------------------
   15. LOGIN ҮҮСГЭХ
   ------------------------------------------------------------------ */

PRINT '=== 15. LOGIN ҮҮСГЭХ ===';

IF EXISTS (SELECT name FROM sys.server_principals WHERE name = 'fd_admin_login')
    DROP LOGIN fd_admin_login;
IF EXISTS (SELECT name FROM sys.server_principals WHERE name = 'fd_manager_login')
    DROP LOGIN fd_manager_login;
IF EXISTS (SELECT name FROM sys.server_principals WHERE name = 'fd_customer_login')
    DROP LOGIN fd_customer_login;
IF EXISTS (SELECT name FROM sys.server_principals WHERE name = 'fd_driver_login')
    DROP LOGIN fd_driver_login;
GO

-- 3 үндсэн LOGIN (+ нэмэлт driver)
CREATE LOGIN fd_admin_login    WITH PASSWORD = 'Admin@FoodDelivery2026!',
                                    CHECK_POLICY = ON,
                                    CHECK_EXPIRATION = OFF;

CREATE LOGIN fd_manager_login  WITH PASSWORD = 'Manager@Food2026!',
                                    CHECK_POLICY = ON,
                                    CHECK_EXPIRATION = OFF;

CREATE LOGIN fd_customer_login WITH PASSWORD = 'Customer@Food2026!',
                                    CHECK_POLICY = ON,
                                    CHECK_EXPIRATION = OFF;

CREATE LOGIN fd_driver_login   WITH PASSWORD = 'Driver@Food2026!',
                                    CHECK_POLICY = ON,
                                    CHECK_EXPIRATION = OFF;
GO

PRINT N'✓ 4 LOGIN амжилттай үүслээ';

-- LOGIN-уудыг шалгах
SELECT name, type_desc, is_disabled, create_date
FROM sys.server_principals
WHERE name LIKE 'fd_%'
ORDER BY name;
GO


/* ------------------------------------------------------------------
   USER ҮҮСГЭЖ DATABASE-ТАЙ ХОЛБОХ
   ------------------------------------------------------------------ */

USE FoodDeliveryDB;
GO

PRINT '=== USER ҮҮСГЭХ ===';

IF EXISTS (SELECT name FROM sys.database_principals WHERE name = 'fd_admin_user')
    DROP USER fd_admin_user;
IF EXISTS (SELECT name FROM sys.database_principals WHERE name = 'fd_manager_user')
    DROP USER fd_manager_user;
IF EXISTS (SELECT name FROM sys.database_principals WHERE name = 'fd_customer_user')
    DROP USER fd_customer_user;
IF EXISTS (SELECT name FROM sys.database_principals WHERE name = 'fd_driver_user')
    DROP USER fd_driver_user;
GO

CREATE USER fd_admin_user    FOR LOGIN fd_admin_login;
CREATE USER fd_manager_user  FOR LOGIN fd_manager_login;
CREATE USER fd_customer_user FOR LOGIN fd_customer_login;
CREATE USER fd_driver_user   FOR LOGIN fd_driver_login;
GO

PRINT N'✓ 4 USER амжилттай үүслээ';

SELECT name, type_desc, create_date
FROM sys.database_principals
WHERE name LIKE 'fd_%'
ORDER BY name;
GO


/* ------------------------------------------------------------------
   16. ROLE ҮҮСГЭХ + GRANT / DENY / REVOKE (RBAC ЗАГВАР)
   ------------------------------------------------------------------ */

PRINT '=== 16. ROLE + RBAC ТОХИРУУЛГА ===';

-- Role үүсгэх
IF DATABASE_PRINCIPAL_ID('AdminRole')    IS NOT NULL DROP ROLE AdminRole;
IF DATABASE_PRINCIPAL_ID('ManagerRole')  IS NOT NULL DROP ROLE ManagerRole;
IF DATABASE_PRINCIPAL_ID('CustomerRole') IS NOT NULL DROP ROLE CustomerRole;
IF DATABASE_PRINCIPAL_ID('DriverRole')   IS NOT NULL DROP ROLE DriverRole;
GO

CREATE ROLE AdminRole;
CREATE ROLE ManagerRole;
CREATE ROLE CustomerRole;
CREATE ROLE DriverRole;
GO

-- Role-д гишүүн нэмэх
ALTER ROLE AdminRole    ADD MEMBER fd_admin_user;
ALTER ROLE ManagerRole  ADD MEMBER fd_manager_user;
ALTER ROLE CustomerRole ADD MEMBER fd_customer_user;
ALTER ROLE DriverRole   ADD MEMBER fd_driver_user;
GO

-- ┌──────────────────────────────────────────────────────────────┐
-- │ RBAC ЗАГВАР:                                                 │
-- │  AdminRole    → Бүх хүснэгтэд бүрэн эрх                    │
-- │  ManagerRole  → Захиалга/цэс харах, засах (устгах эрхгүй)  │
-- │  CustomerRole → Цэс харах, захиалга оруулах                 │
-- │  DriverRole   → Захиалгын статус шинэчлэх                  │
-- └──────────────────────────────────────────────────────────────┘

-- AdminRole: бүрэн эрх
GRANT SELECT, INSERT, UPDATE, DELETE ON Categories  TO AdminRole;
GRANT SELECT, INSERT, UPDATE, DELETE ON Users       TO AdminRole;
GRANT SELECT, INSERT, UPDATE, DELETE ON Restaurants TO AdminRole;
GRANT SELECT, INSERT, UPDATE, DELETE ON Drivers     TO AdminRole;
GRANT SELECT, INSERT, UPDATE, DELETE ON Menu_Items  TO AdminRole;
GRANT SELECT, INSERT, UPDATE, DELETE ON Coupons     TO AdminRole;
GRANT SELECT, INSERT, UPDATE, DELETE ON Orders      TO AdminRole;
GRANT SELECT, INSERT, UPDATE, DELETE ON Order_Items TO AdminRole;
GRANT SELECT, INSERT, UPDATE, DELETE ON Reviews     TO AdminRole;

-- ManagerRole: захиалга харах/засах, цэс удирдах
GRANT SELECT, UPDATE         ON Orders      TO ManagerRole;
GRANT SELECT                 ON Order_Items TO ManagerRole;
GRANT SELECT, INSERT, UPDATE ON Menu_Items  TO ManagerRole;
GRANT SELECT, INSERT, UPDATE ON Restaurants TO ManagerRole;
GRANT SELECT                 ON Reviews     TO ManagerRole;
GRANT SELECT                 ON Users       TO ManagerRole;
GRANT SELECT                 ON Drivers     TO ManagerRole;
-- DENY: Захиалга устгах эрхгүй
DENY  DELETE                 ON Orders      TO ManagerRole;
DENY  DELETE                 ON Reviews     TO ManagerRole;
DENY  DELETE                 ON Users       TO ManagerRole;

-- CustomerRole: захиалга хийх, цэс харах
GRANT SELECT                 ON Menu_Items  TO CustomerRole;
GRANT SELECT                 ON Restaurants TO CustomerRole;
GRANT SELECT                 ON Categories  TO CustomerRole;
GRANT SELECT                 ON Coupons     TO CustomerRole;
GRANT INSERT                 ON Orders      TO CustomerRole;
GRANT INSERT                 ON Order_Items TO CustomerRole;
GRANT SELECT, INSERT         ON Reviews     TO CustomerRole;
-- DENY: Бусад хэрэглэгчийн мэдээлэл харахгүй
DENY  SELECT                 ON Users       TO CustomerRole;
DENY  UPDATE, DELETE         ON Orders      TO CustomerRole;
DENY  DELETE                 ON Reviews     TO CustomerRole;

-- DriverRole: захиалгын статус шинэчлэх л хангалттай
GRANT SELECT, UPDATE         ON Orders      TO DriverRole;
GRANT SELECT                 ON Drivers     TO DriverRole;
-- DENY: Нууц мэдээлэл харахгүй
DENY  SELECT                 ON Users       TO DriverRole;
DENY  SELECT                 ON Coupons     TO DriverRole;
DENY  SELECT                 ON Reviews     TO DriverRole;
GO

PRINT N'✓ RBAC тохируулга дууслаа';

-- RBAC шалгалтын тойм
SELECT
    dp.name       AS RoleName,
    mp.name       AS MemberName,
    tp.name       AS TableName,
    p.permission_name,
    p.state_desc  AS PermState
FROM sys.database_permissions p
JOIN sys.database_principals dp ON p.grantee_principal_id = dp.principal_id
JOIN sys.objects to_obj          ON p.major_id = to_obj.object_id
JOIN sys.schemas ts              ON to_obj.schema_id = ts.schema_id
JOIN sys.database_role_members rm ON dp.principal_id = rm.role_principal_id
JOIN sys.database_principals mp   ON rm.member_principal_id = mp.principal_id
CROSS APPLY (SELECT to_obj.name) AS tp(name)
WHERE dp.type = 'R'
  AND dp.name IN ('AdminRole','ManagerRole','CustomerRole','DriverRole')
ORDER BY dp.name, tp.name, p.permission_name;
GO


/* ------------------------------------------------------------------
   17. EXECUTE AS USER — ЭРХИЙН БАТАЛГААЖУУЛАЛТ
   ------------------------------------------------------------------ */

PRINT '=== 17. EXECUTE AS USER — ЭРХИЙН ТЕСТ ===';

-- CustomerRole тест: Цэс харах ЗӨВШӨӨРӨГДСӨН
PRINT N'--- CustomerRole: Цэс харах (Зөвшөөрөгдсөн) ---';
EXECUTE AS USER = 'fd_customer_user';
    SELECT menu_item_id, name, price, discounted_price
    FROM Menu_Items WHERE is_available = 1;
REVERT;

-- CustomerRole тест: Users харах ХОРИГЛОСОН → Алдаа гарах
PRINT N'--- CustomerRole: Users харах (Хориглосон — алдаа гарна) ---';
EXECUTE AS USER = 'fd_customer_user';
BEGIN TRY
    SELECT user_id, name, email FROM Users;
    PRINT N'✓ Зөвшөөрөгдсөн (энэ мөр гарахгүй)';
END TRY
BEGIN CATCH
    PRINT N'✗ Зориудын DENY: ' + ERROR_MESSAGE();
END CATCH;
REVERT;

-- ManagerRole тест: Захиалга харах ЗӨВШӨӨРӨГДСӨН
PRINT N'--- ManagerRole: Захиалга харах (Зөвшөөрөгдсөн) ---';
EXECUTE AS USER = 'fd_manager_user';
    SELECT order_id, status, total_amount FROM Orders;
REVERT;

-- ManagerRole тест: Захиалга УСТГАХ ХОРИГЛОСОН
PRINT N'--- ManagerRole: Захиалга устгах (Хориглосон — алдаа гарна) ---';
EXECUTE AS USER = 'fd_manager_user';
BEGIN TRY
    DELETE FROM Orders WHERE order_id = 999;
    PRINT N'✓ Зөвшөөрөгдсөн (энэ мөр гарахгүй)';
END TRY
BEGIN CATCH
    PRINT N'✗ Зориудын DENY: ' + ERROR_MESSAGE();
END CATCH;
REVERT;

-- DriverRole тест: Захиалгын статус ШИНЭЧЛЭХ ЗӨВШӨӨРӨГДСӨН
PRINT N'--- DriverRole: Статус шинэчлэх (Зөвшөөрөгдсөн) ---';
EXECUTE AS USER = 'fd_driver_user';
    UPDATE Orders SET status = N'Хүргэлтэнд гарсан'
    WHERE order_id = 4 AND status = N'Хүлээгдэж байна';
    PRINT N'✓ Статус шинэчлэгдлээ';
REVERT;
GO


/* ------------------------------------------------------------------
   18. SQL INJECTION — АЮУЛТАЙ vs АЮУЛГҮЙ SP
   ------------------------------------------------------------------ */

PRINT '=== 18. SQL INJECTION ХАРЬЦУУЛАЛТ ===';

-- 18.1 АЮУЛТАЙ SP — Dynamic SQL, injection-д эмзэг
CREATE OR ALTER PROCEDURE sp_LoginDangerous
    @email    NVARCHAR(200),
    @password NVARCHAR(200)
AS
BEGIN
    -- ⚠ АЮУЛТАЙ: Оролтыг шууд залгасан — SQL Injection боломжтой
    DECLARE @sql NVARCHAR(1000);
    SET @sql = N'SELECT user_id, name, email FROM Users
                 WHERE email = ''' + @email + '''
                   AND password_hash = ''' + @password + '''';
    PRINT N'Ажиллуулж байгаа SQL: ' + @sql;
    EXEC sp_executesql @sql;
    -- Халдлага: @email = "' OR '1'='1'--"
    -- Үр дүн: WHERE email = '' OR '1'='1'--' → БҮГДИЙГ буцаана
END;
GO

-- 18.2 АЮУЛГҮЙ SP — Parameterized query
CREATE OR ALTER PROCEDURE sp_LoginSafe
    @email    NVARCHAR(200),
    @password NVARCHAR(200)
AS
BEGIN
    SET NOCOUNT ON;
    -- ✓ АЮУЛГҮЙ: Parameter binding — injection бүтэлгүйтнэ
    SELECT user_id, name, email, city
    FROM Users
    WHERE email = @email
      AND password_hash = @password
      AND is_active = 1;
    -- Injection оролдлого → хоосон үр дүн буцаана, алдаа гарахгүй
END;
GO

-- 18.3 АЮУЛГҮЙ SP — Захиалга оруулах
CREATE OR ALTER PROCEDURE sp_PlaceOrderSafe
    @userId      INT,
    @restaurantId INT,
    @deliveryAddr NVARCHAR(200),
    @couponCode  NVARCHAR(20) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    BEGIN TRANSACTION;
    BEGIN TRY
        -- Хэрэглэгч байгаа эсэх шалгах
        IF NOT EXISTS (SELECT 1 FROM Users WHERE user_id = @userId AND is_active = 1)
            RAISERROR(N'Хэрэглэгч олдсонгүй', 16, 1);

        -- Ресторан нээлттэй эсэх шалгах
        IF NOT EXISTS (SELECT 1 FROM Restaurants WHERE restaurant_id = @restaurantId AND is_open = 1)
            RAISERROR(N'Ресторан хаалттай байна', 16, 1);

        DECLARE @couponId INT = NULL;
        IF @couponCode IS NOT NULL
        BEGIN
            SELECT @couponId = coupon_id
            FROM Coupons
            WHERE code = @couponCode
              AND is_active = 1
              AND expires_at > GETDATE()
              AND used_count < max_uses;
            IF @couponId IS NULL
                RAISERROR(N'Купон хүчингүй', 16, 1);
        END

        INSERT INTO Orders (user_id, restaurant_id, coupon_id,
                           subtotal, delivery_fee, status, delivery_address)
        VALUES (@userId, @restaurantId, @couponId,
                0, 3000, N'Хүлээгдэж байна', @deliveryAddr);

        COMMIT TRANSACTION;
        SELECT SCOPE_IDENTITY() AS NewOrderId;
        PRINT N'✓ Захиалга амжилттай үүслээ';
    END TRY
    BEGIN CATCH
        ROLLBACK TRANSACTION;
        PRINT N'✗ Алдаа: ' + ERROR_MESSAGE();
    END CATCH;
END;
GO

-- Туршилт
PRINT N'--- 18.4 Аюулгүй нэвтрэлт (зөв нэр/нууц үг) ---';
EXEC sp_LoginSafe @email = 'bat@gmail.com', @password = 'hash_bat';

PRINT N'--- 18.5 SQL Injection оролдлого — Аюулгүй SP (хоосон буцаана) ---';
EXEC sp_LoginSafe
    @email    = N''' OR ''1''=''1''--',
    @password = N'anything';

PRINT N'--- 18.6 SQL Injection оролдлого — Аюултай SP ---';
EXEC sp_LoginDangerous
    @email    = N''' OR ''1''=''1''--',
    @password = N'anything';
-- ⚠ Дээрх нь бүх хэрэглэгчийн мэдээллийг буцаана!

PRINT N'--- 18.7 Аюулгүй захиалга оруулах SP ---';
EXEC sp_PlaceOrderSafe
    @userId       = 2,
    @restaurantId = 1,
    @deliveryAddr = N'Баянзүрх 5-р хороо',
    @couponCode   = 'WELCOME10';
GO


/* ------------------------------------------------------------------
   19. SERVER AUDIT
   ------------------------------------------------------------------ */

PRINT '=== 19. SERVER AUDIT ТОХИРУУЛГА ===';

USE master;
GO

-- Хуучин Audit устгах
IF EXISTS (SELECT * FROM sys.server_audits WHERE name = 'FoodDelivery_Audit')
BEGIN
    ALTER SERVER AUDIT FoodDelivery_Audit WITH (STATE = OFF);
    DROP SERVER AUDIT FoodDelivery_Audit;
END;
GO

-- Audit лог хадгалах хавтас үүсгэх (SSMS-д урьдчилан үүсгэх хэрэгтэй)
-- Хэрэв хавтас байхгүй бол APPLICATION_LOG руу хадгална
CREATE SERVER AUDIT FoodDelivery_Audit
TO APPLICATION_LOG           -- Windows Event Log руу хадгалах (хавтас шаардахгүй)
WITH
(
    QUEUE_DELAY    = 1000,   -- 1 секундийн хойшлолт
    ON_FAILURE     = CONTINUE
);
GO

ALTER SERVER AUDIT FoodDelivery_Audit WITH (STATE = ON);
GO

PRINT N'✓ Server Audit үүслээ';

-- Database Audit Specification
USE FoodDeliveryDB;
GO

IF EXISTS (SELECT * FROM sys.database_audit_specifications
           WHERE name = 'FoodDelivery_DB_Spec')
BEGIN
    ALTER DATABASE AUDIT SPECIFICATION FoodDelivery_DB_Spec WITH (STATE = OFF);
    DROP DATABASE AUDIT SPECIFICATION FoodDelivery_DB_Spec;
END;
GO

CREATE DATABASE AUDIT SPECIFICATION FoodDelivery_DB_Spec
FOR SERVER AUDIT FoodDelivery_Audit
    ADD (SELECT  ON Users     BY PUBLIC),   -- Хэрэглэгч мэдээлэл уншилт
    ADD (INSERT  ON Orders    BY PUBLIC),   -- Шинэ захиалга
    ADD (UPDATE  ON Orders    BY PUBLIC),   -- Захиалгын статус өөрчлөлт
    ADD (DELETE  ON Reviews   BY PUBLIC),   -- Сэтгэгдэл устгалт
    ADD (SELECT  ON Coupons   BY PUBLIC),   -- Купон харалт
    ADD (UPDATE  ON Coupons   BY PUBLIC),   -- Купон ашиглалт
    ADD (EXECUTE ON OBJECT::dbo.sp_LoginDangerous BY PUBLIC),
    ADD (EXECUTE ON OBJECT::dbo.sp_LoginSafe      BY PUBLIC)
WITH (STATE = ON);
GO

PRINT N'✓ Database Audit Specification үүслээ';

-- Audit тест: Хэд хэдэн үйлдэл хийж log үүсгэх
EXEC sp_LoginSafe @email = 'sara@gmail.com', @password = 'hash_sara';
SELECT TOP 3 order_id, status FROM Orders;
GO

-- Audit лог унших (Windows Event Log-с)
PRINT '=== 19.1 Audit лог унших ===';
SELECT TOP 20
    event_time,
    action_id,
    succeeded,
    server_principal_name,
    database_name,
    object_name,
    statement
FROM sys.fn_get_audit_file('\\.\pipe\MSSQL$*\sql\query', DEFAULT, DEFAULT)
WHERE database_name = 'FoodDeliveryDB'
ORDER BY event_time DESC;
GO

/*
   ТАЙЛБАР: APPLICATION_LOG ашиглах үед audit log-ийг
   Windows Event Viewer → Windows Logs → Application-с харна.
   
   FILE audit ашиглах бол:
   CREATE SERVER AUDIT FoodDelivery_Audit
   TO FILE (FILEPATH = 'C:\AuditLogs\', MAXSIZE = 100MB)
   
   Дараа нь:
   SELECT * FROM sys.fn_get_audit_file('C:\AuditLogs\*.sqlaudit', DEFAULT, DEFAULT)
*/

PRINT '=== LAB 4 ДУУСЛАА ===';
