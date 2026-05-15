USE UniversityDB; 
GO

SELECT
    OBJECT_NAME(ips.object_id)              AS ХүснэгтНэр,
    i.name                                  AS ИндексНэр,
    ips.index_type_desc                     AS ИндексТөрөл,
    ROUND(ips.avg_fragmentation_in_percent, 2) AS Фрагментац_хувь,
    ips.page_count                          AS НүүрийнТоо
FROM sys.dm_db_index_physical_stats(
    DB_ID(), NULL, NULL, NULL, 'LIMITED') ips
JOIN sys.indexes i
    ON ips.object_id = i.object_id
    AND ips.index_id = i.index_id
WHERE ips.avg_fragmentation_in_percent > 5
  AND ips.page_count > 0         
  AND OBJECT_NAME(ips.object_id) IN ('Student', 'Department')
ORDER BY ips.avg_fragmentation_in_percent DESC;

-- Алхам 2а: Фрагментац > 30% — REBUILD (Student хүснэгт)
ALTER INDEX ALL ON Student
    REBUILD WITH (ONLINE = OFF, FILLFACTOR = 80);

-- Алхам 2б: Фрагментац 10–30% — REORGANIZE (Department хүснэгт)
ALTER INDEX ALL ON Department
    REORGANIZE;

-- Алхам 3: ӨС-ийн БҮГД хүснэгтийн индексийг Cursor-оор дахин бүтээх
DECLARE @tbl NVARCHAR(256);
DECLARE cur CURSOR FOR
    SELECT QUOTENAME(TABLE_SCHEMA) + '.' + QUOTENAME(TABLE_NAME)
    FROM INFORMATION_SCHEMA.TABLES
    WHERE TABLE_TYPE = 'BASE TABLE';

OPEN cur;
FETCH NEXT FROM cur INTO @tbl;
WHILE @@FETCH_STATUS = 0
BEGIN
    EXEC('ALTER INDEX ALL ON ' + @tbl + ' REBUILD;');
    PRINT N'Дахин байгуулагдлаа: ' + @tbl;
    FETCH NEXT FROM cur INTO @tbl;
END
CLOSE cur;
DEALLOCATE cur;
PRINT N'Бүх индекс дахин байгуулагдлаа.';
GO

-- ============================================================
-- ДААЛГАВАР 1Б: Хүснэгтийн статистикийг шинэчлэх
-- ============================================================

-- Student хүснэгтийн статистик шинэчлэх 
UPDATE STATISTICS Student WITH FULLSCAN;
PRINT N'Student статистик шинэчлэгдлээ.';

-- Department хүснэгтийн статистик шинэчлэх
UPDATE STATISTICS Department WITH FULLSCAN;
PRINT N'Department статистик шинэчлэгдлээ.';

-- ӨС-ийн бүгд хүснэгтийн статистик нэгэн зэрэг шинэчлэх
EXEC sp_updatestats;
PRINT N'Бүх статистик шинэчлэгдлээ.';

-- Статистикийн мэдээлэл харах — сүүлд шинэчлэгдсэн огноо, мөрийн тоо
SELECT
    OBJECT_NAME(s.object_id)    AS ХүснэгтНэр,
    s.name                      AS СтатистикНэр,
    sp.last_updated             AS СүүлдШинэчлэгдсэн,
    sp.rows                     AS МөрийнТоо,
    sp.rows_sampled             AS СорьцМөр
FROM sys.stats s
CROSS APPLY sys.dm_db_stats_properties(s.object_id, s.stats_id) sp
WHERE OBJECT_NAME(s.object_id) IN ('Student', 'Department')
ORDER BY sp.last_updated DESC;
GO



-- ============================================================
-- ДААЛГАВАР 2А: DBCC CHECKDB ашиглан бүрэн бүтэн байдал шалгах
-- ============================================================

-- Бүрэн шалгалт — бүх хүснэгт, индекс, системийн объект
DBCC CHECKDB WITH NO_INFOMSGS, ALL_ERRORMSGS;

-- Хурдан физик шалгалт (нийт тоолол шалгахгүй)
DBCC CHECKDB WITH PHYSICAL_ONLY;

-- Student хүснэгт тусад нь шалгах
DBCC CHECKTABLE (Student) WITH NO_INFOMSGS;

-- Department хүснэгт тусад нь шалгах
DBCC CHECKTABLE (Department) WITH NO_INFOMSGS;

-- Зай хуваарилалтын бүтэц шалгах
DBCC CHECKALLOC WITH NO_INFOMSGS;

-- Системийн каталогийн тохирол шалгах
DBCC CHECKCATALOG;
GO


-- ============================================================
-- ДААЛГАВАР 2Б: Гэмтэл илэрвэл засах алхмууд
-- ============================================================

-- АЛХАМ 1: Эхлээд заавал нөөцлөлт хийнэ
BACKUP DATABASE [өөрийн_өс_нэр]
    TO DISK = N'C:\Backup\StudentDB_BeforeRepair.bak'
    WITH INIT, FORMAT;

-- АЛХАМ 2: EMERGENCY болон SINGLE_USER горимд оруулах
ALTER DATABASE [өөрийн_өс_нэр] SET EMERGENCY;
ALTER DATABASE [өөрийн_өс_нэр] SET SINGLE_USER;

-- АЛХАМ 3а: Өгөгдөл алдагдалгүй засах (эхлээд энийг туршина)
DBCC CHECKDB ([өөрийн_өс_нэр], REPAIR_REBUILD) WITH NO_INFOMSGS;

-- АЛХАМ 3б: REPAIR_REBUILD амжилтгүй бол — сүүлийн арга
--           АНХААРУУЛГА: Өгөгдөл алдагдаж болно!
-- DBCC CHECKDB ([өөрийн_өс_нэр], REPAIR_ALLOW_DATA_LOSS);

-- АЛХАМ 4: Хэвийн горимд буцаах
ALTER DATABASE [өөрийн_өс_нэр] SET MULTI_USER;
ALTER DATABASE [өөрийн_өс_нэр] SET ONLINE;

-- АЛХАМ 5: Засагдсан эсэхийг баталгаажуулах
DBCC CHECKDB WITH NO_INFOMSGS;
GO

-- ============================================================
-- ДААЛГАВАР 3А: Зай ашиглалтын тайлан гаргах
-- ============================================================

-- ӨС-ийн нийт зай ашиглалт
EXEC sp_spaceused;

-- Хамгийн их зай эзэлсэн хүснэгтүүд (Student, Department харьцуулалт)
SELECT TOP 10
    t.NAME                                  AS ХүснэгтНэр,
    p.rows                                  AS МөрийнТоо,
    CAST(SUM(a.total_pages) * 8 / 1024.0
        AS DECIMAL(10,2))                   AS НийтЗай_МБ,
    CAST(SUM(a.used_pages) * 8 / 1024.0
        AS DECIMAL(10,2))                   AS АшиглагдсанЗай_МБ,
    CAST((SUM(a.total_pages) - SUM(a.used_pages)) * 8 / 1024.0
        AS DECIMAL(10,2))                   AS ЧөлөөтЗай_МБ
FROM sys.tables t
JOIN sys.indexes i
    ON t.OBJECT_ID = i.object_id
JOIN sys.partitions p
    ON i.object_id = p.OBJECT_ID
    AND i.index_id = p.index_id
JOIN sys.allocation_units a
    ON p.partition_id = a.container_id
GROUP BY t.Name, p.Rows
ORDER BY НийтЗай_МБ DESC;
GO

-- ============================================================
-- ДААЛГАВАР 3Б: Хуучин оюутны өгөгдлийг архивлах
-- ============================================================

-- АЛХАМ 1: Архивийн хүснэгт үүсгэх (хэрэв байхгүй бол)
IF NOT EXISTS (
    SELECT 1 FROM INFORMATION_SCHEMA.TABLES
    WHERE TABLE_NAME = 'Archived_Student')
BEGIN
    SELECT * INTO Archived_Student
    FROM Student
    WHERE 1 = 0; -- Бүтцийг хуулах, өгөгдөл хуулахгүй
    PRINT N'Archived_Student хүснэгт үүслээ.';
END

-- АЛХАМ 2 & 3: Transaction дотор архивлаж, эх хүснэгтээс устгах
BEGIN TRANSACTION;
BEGIN TRY
    -- Архивт хуулах: 5+ жилийн өмнө элссэн оюутнууд
    INSERT INTO Archived_Student
    SELECT * FROM Student
    WHERE EnrollmentDate < DATEADD(YEAR, -5, GETDATE());

    PRINT N'Архивлагдсан мөрийн тоо: ' +
          CAST(@@ROWCOUNT AS NVARCHAR(20));

    -- Эх хүснэгтээс устгах
    DELETE FROM Student
    WHERE EnrollmentDate < DATEADD(YEAR, -5, GETDATE());

    PRINT N'Эх хүснэгтээс устгагдсан мөрийн тоо: ' +
          CAST(@@ROWCOUNT AS NVARCHAR(20));

    COMMIT;
    PRINT N'Архивлалт амжилттай дууслаа.';
END TRY
BEGIN CATCH
    ROLLBACK;
    PRINT N'Алдаа гарлаа: ' + ERROR_MESSAGE();
END CATCH;

-- Шалгалт: хоёр хүснэгтийн мөрийн тоог харьцуулах
SELECT COUNT(*) AS ИдэвхтэйОюутан  FROM Student;
SELECT COUNT(*) AS АрхивийнОюутан  FROM Archived_Student;
GO

-- ============================================================
-- ДААЛГАВАР 3В: Хэрэгцээгүй өгөгдлийг Batch DELETE-ээр цэвэрлэх
-- ============================================================


INSERT INTO Student 
(FirstName, LastName, RegistrationNumber, Email, PhoneNumber, 
DateOfBirth, Gender, Address, DepartmentID, EnrollmentDate, Status, GPA)
VALUES 
(N'Болд', N'Гэрэл', 'B200099', 'bold.g@student.edu.mn', '99887766', 
'2002-05-10', N'Эрэгтэй', N'УБ хот', 1, '2020-09-01', N'Хасагдсан', 1.20),

(N'Наран', N'Хүү', 'B190088', 'naran.h@student.edu.mn', '99115544', 
'2001-08-20', N'Эрэгтэй', N'Дархан хот', 2, '2019-09-01', N'Хасагдсан', 0.85);
-- Устгахаас өмнө хэдэн мөр устгагдахыг шалгах

SELECT COUNT(*) AS УстгагдахМөр
FROM Student
WHERE Status = N'Хасагдсан'
  AND EnrollmentDate < DATEADD(YEAR, -2, GETDATE());

-- Аюулгүй Batch DELETE — 1000 мөрийн багцаар
DECLARE @BatchSize INT  = 1000;
DECLARE @Deleted   INT  = 1;
DECLARE @Нийт     INT  = 0;

WHILE @Deleted > 0
BEGIN
    DELETE TOP (@BatchSize) FROM Student
    WHERE Status = N'Хасагдсан'
      AND EnrollmentDate < DATEADD(YEAR, -2, GETDATE());

    SET @Deleted = @@ROWCOUNT;
    SET @Нийт   = @Нийт + @Deleted;

    PRINT N'Устгагдсан: ' + CAST(@Deleted AS NVARCHAR) +
          N' | Нийт: '   + CAST(@Нийт   AS NVARCHAR);

    WAITFOR DELAY '00:00:01'; -- 1 секунд амрах
END

PRINT N'Цэвэрлэгээ дууслаа. Нийт устгагдсан: ' +
      CAST(@Нийт AS NVARCHAR) + N' мөр.';
GO



