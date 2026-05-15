
USE UniversityDB;
GO

-- Recovery Model FULL болгох
ALTER DATABASE UniversityDB SET RECOVERY FULL;
GO

-- Recovery model шалгах
SELECT name, recovery_model_desc
FROM sys.databases
WHERE name = 'UniversityDB';
GO

-- Хүснэгтүүдийн мэдээлэл шалгах
SELECT COUNT(*) AS StudentCount FROM Student;
SELECT COUNT(*) AS DepartmentCount FROM Department;
GO

-- Туршилтын өгөгдөл нэмэх
INSERT INTO Student
(FirstName, LastName, RegistrationNumber, Email, Gender, DepartmentID,Status, GPA)
VALUES
(N'Нөөц', N'Тест1', 'BACK101','Тест1@test.com', N'Эрэгтэй', 1, N'Идэвхтэй', 3.00),
(N'Нөөц', N'Тест2', 'BACK102','Тест2@test.com', N'Эмэгтэй', 2, N'Идэвхтэй', 3.20);
GO


/* =========================================================
   1. БҮРЭН НӨӨЦЛӨЛТ (FULL BACKUP)
   ========================================================= */
 INSERT INTO Student
(FirstName, LastName, RegistrationNumber,Email, Gender, DepartmentID, Status, GPA)
VALUES
(N'Дифф', N'Тест1', 'Full001','Full1@test.com', N'Эрэгтэй', 3, N'Идэвхтэй', 3.60),
(N'Дифф', N'Тест2', 'Full002','Full2@test.com', N'Эмэгтэй', 4, N'Идэвхтэй', 3.80);
GO

USE master;
GO

BACKUP DATABASE UniversityDB
TO DISK = 'C:\Backup\UniversityDB_Full.bak'
WITH INIT,
NAME = 'UniversityDB Full Backup',
DESCRIPTION = 'Бүрэн нөөцлөлт',
FORMAT,
STATS = 10;
GO

-- Backup файл шалгах
RESTORE HEADERONLY
FROM DISK = 'C:\Backup\UniversityDB_Full.bak';
GO

-- Backup түүх харах
SELECT TOP 5
    database_name,
    backup_start_date,
    backup_finish_date,
    backup_size/1024 AS KB,
    type
FROM msdb.dbo.backupset
WHERE database_name = 'UniversityDB'
ORDER BY backup_finish_date DESC;
GO


/* =========================================================
   2. ДИФФЕРЕНЦИАЛ НӨӨЦЛӨЛТ
   ========================================================= */
DELETE FROM Student 
WHERE RegistrationNumber IN ('Full001', 'Full002');

USE UniversityDB;
GO

SELECT*FROM Student;

-- Өгөгдөл өөрчлөх
INSERT INTO Student
(FirstName, LastName, RegistrationNumber,Email, Gender, DepartmentID, Status, GPA)
VALUES
(N'Дифф', N'Тест1', 'DIFF001','Diff1@test.com', N'Эрэгтэй', 3, N'Идэвхтэй', 3.60),
(N'Дифф', N'Тест2', 'DIFF002','Diff2@test.com', N'Эмэгтэй', 4, N'Идэвхтэй', 3.80);
GO

-- GPA шинэчлэх
UPDATE Student
SET GPA = 4.00
WHERE RegistrationNumber = 'BACK101';
GO

-- Өөрчлөлт шалгах
SELECT FirstName, LastName, RegistrationNumber, GPA
FROM Student
WHERE RegistrationNumber IN ('BACK101','DIFF001','DIFF002');
GO

-- Differential backup
USE master;
GO

BACKUP DATABASE UniversityDB
TO DISK = 'C:\Backup\UniversityDB_Diff.bak'
WITH DIFFERENTIAL,
INIT,
NAME = 'UniversityDB Differential Backup',
STATS = 10;
GO

-- Backup файлуудын мэдээлэл
SELECT
    type AS Төрөл,
    backup_start_date,
    backup_size/1024 AS KB
FROM msdb.dbo.backupset
WHERE database_name = 'UniversityDB'
ORDER BY backup_finish_date DESC;
GO


/* =========================================================
   3. TRANSACTION LOG BACKUP
   ========================================================= */

USE master;
GO

SELECT name, recovery_model_desc
FROM sys.databases
WHERE name = 'UniversityDB';
GO

USE UniversityDB;
GO

-- Цаг тэмдэглэх
SELECT GETDATE() AS BackupTime;
GO

-- Шинэ өгөгдөл
INSERT INTO Student
(FirstName, LastName, RegistrationNumber,Email, Gender, DepartmentID, Status, GPA)
VALUES
(N'Лог', N'Тест', 'LOG001','Log@test.com', N'Эрэгтэй', 1, N'Идэвхтэй', 3.70);
GO

USE master;
GO

-- Transaction Log backup
BACKUP LOG UniversityDB
TO DISK = 'C:\Backup\UniversityDB_Log1.bak'
WITH INIT,
NAME = 'UniversityDB Log Backup',
STATS = 10;
GO

SELECT GETDATE() AS LogBackupTime;
GO

USE UniversityDB
GO

SELECT*FROM Student;
/* =========================================================
   4. POINT-IN-TIME RECOVERY
   ========================================================= */

USE UniversityDB;
GO

-- Туршилтаар өгөгдөл устгах
DELETE FROM Student;
GO

SELECT COUNT(*) AS StudentCount
FROM Student;
GO

USE master;
GO

ALTER DATABASE UniversityDB
SET OFFLINE WITH ROLLBACK IMMEDIATE;
GO

-- Full backup сэргээх
RESTORE DATABASE UniversityDB
FROM DISK = 'C:\Backup\UniversityDB_Full.bak'
WITH NORECOVERY,
REPLACE,
STATS = 10;
GO

-- Differential backup сэргээх
RESTORE DATABASE UniversityDB
FROM DISK = 'C:\Backup\UniversityDB_Diff.bak'
WITH NORECOVERY,
STATS = 10;
GO

-- Log backup сэргээх
RESTORE LOG UniversityDB
FROM DISK = 'C:\Backup\UniversityDB_Log1.bak'
WITH STOPAT = '2026-03-13T09:00:00',
RECOVERY,
STATS = 10;
GO

ALTER DATABASE UniversityDB SET ONLINE;
GO

USE UniversityDB;
GO

-- Сэргээлт шалгах
SELECT FirstName, LastName, RegistrationNumber, GPA
FROM Student
WHERE RegistrationNumber LIKE 'LOG%'
   OR RegistrationNumber LIKE 'DIFF%';
GO

SELECT COUNT(*) AS TotalStudents
FROM Student;
GO


/* =========================================================
   5. DATABASE SNAPSHOT
   ========================================================= */

USE master;
GO

CREATE DATABASE UniversityDB_Snap
ON
(
NAME = 'UniversityDB',
FILENAME = 'C:\Data\UniversityDB_Snap.ss'
)
AS SNAPSHOT OF UniversityDB;
GO

-- Snapshot шалгах
SELECT name, source_database_id, create_date
FROM sys.databases
WHERE source_database_id IS NOT NULL;
GO

-- Snapshot мэдээлэл харах
USE UniversityDB_Snap;
GO

SELECT COUNT(*) AS SnapshotStudentCount
FROM Student;
GO

-- Үндсэн DB дээр өгөгдөл устгах
USE UniversityDB;
GO

DELETE FROM Student WHERE RegistrationNumber LIKE 'DIFF%';
DELETE FROM Student WHERE RegistrationNumber LIKE 'LOG%';
GO

SELECT COUNT(*) AS RemainingStudents
FROM Student;
GO

-- Snapshot-оос сэргээх
USE master;
GO

RESTORE DATABASE UniversityDB
FROM DATABASE_SNAPSHOT = 'UniversityDB_Snap';
GO

USE UniversityDB;
GO

SELECT COUNT(*) AS RestoredStudents
FROM Student;
GO

-- Snapshot устгах
USE master;
GO

DROP DATABASE UniversityDB_Snap;
GO


----------------------------------------------------------------------------------------------------

USE UniversityDB;
GO

-- 1. Student1 нэмэх
INSERT INTO Student (FirstName, LastName, RegistrationNumber, Email, Gender, DepartmentID, Status, GPA)
VALUES (N'Оюутан', N'Нэг', 'S001', 's001@test.com', N'Эрэгтэй', 1, N'Идэвхтэй', 3.10);
GO

-- 2. Full Backup хийх
USE master;
GO
BACKUP DATABASE UniversityDB
TO DISK = 'C:\Backup\UniversityDB_Full.bak'
WITH INIT, FORMAT, NAME = 'Full Backup with S001';
GO


USE UniversityDB;
GO

-- 3. Student2 нэмэх
INSERT INTO Student (FirstName, LastName, RegistrationNumber, Email, Gender, DepartmentID, Status, GPA)
VALUES (N'Оюутан', N'Хоёр', 'S002', 's002@test.com', N'Эмэгтэй', 1, N'Идэвхтэй', 3.20);
GO

-- 4. Differential Backup хийх
USE master;
GO
BACKUP DATABASE UniversityDB
TO DISK = 'C:\Backup\UniversityDB_Diff.bak'
WITH DIFFERENTIAL, INIT, NAME = 'Diff Backup with S002';
GO

USE UniversityDB;
GO

-- 5. Student3 нэмэх
INSERT INTO Student (FirstName, LastName, RegistrationNumber, Email, Gender, DepartmentID, Status, GPA)
VALUES (N'Оюутан', N'Гурав', 'S003', 's003@test.com', N'Эрэгтэй', 1, N'Идэвхтэй', 3.30);
GO


-- 6. Log Backup хийх
USE master;
GO
BACKUP LOG UniversityDB
TO DISK = 'C:\Backup\UniversityDB_Log.bak'
WITH INIT, NAME = 'Log Backup with S003';
GO

SELECT
    type AS Төрөл,

    backup_start_date,
    backup_size/1024 AS KB
FROM msdb.dbo.backupset
WHERE database_name = 'UniversityDB'
ORDER BY backup_finish_date DESC;
GO


USE master;
GO
ALTER DATABASE UniversityDB SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
GO
DROP DATABASE UniversityDB;
GO

USE master;
GO

-- А. Full сэргээх (NORECOVERY)
RESTORE DATABASE UniversityDB
FROM DISK = 'C:\Backup\UniversityDB_Full.bak'
WITH NORECOVERY, REPLACE;
GO

-- Б. Differential сэргээх (NORECOVERY)
RESTORE DATABASE UniversityDB
FROM DISK = 'C:\Backup\UniversityDB_Diff.bak'
WITH NORECOVERY;
GO

-- В. Log сэргээх (RECOVERY - Амилуулах)
RESTORE LOG UniversityDB
FROM DISK = 'C:\Backup\UniversityDB_Log1.bak'
WITH STOPAT = '2026-03-13T14:47:10'
RECOVERY;
GO

USE UniversityDB;
GO
SELECT * FROM Student 
WHERE RegistrationNumber IN ('S001', 'S002', 'S003');
GO