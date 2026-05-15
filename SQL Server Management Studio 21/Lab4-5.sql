/* =========================================
0. ӨГӨГДЛИЙН БЭЛТГЭЛ
========================================= */

USE UniversityDB;
GO

-- Нууц хүснэгт үүсгэх
CREATE TABLE SecretData (
    id INT PRIMARY KEY IDENTITY(1,1),
    info NVARCHAR(200),
    created_at DATETIME DEFAULT GETDATE()
);

INSERT INTO SecretData (info) VALUES
(N'Нууц мэдээлэл 1 - зөвхөн admin харна'),
(N'Нууц мэдээлэл 2 - зөвхөн admin харна'),
(N'Нийтийн мэдээлэл - бүх хэрэглэгч харна');

-- Шалгах
SELECT COUNT(*) AS StudentCount FROM Student;
SELECT COUNT(*) AS DeptCount FROM Department;
SELECT COUNT(*) AS SecretCount FROM SecretData;



/* =========================================
1A. LOGIN ҮҮСГЭХ
========================================= */

CREATE LOGIN db_admin
WITH PASSWORD = 'Admin@Secure2024',
CHECK_POLICY = ON,
CHECK_EXPIRATION = ON;

CREATE LOGIN dept_reader
WITH PASSWORD = 'Reader@2024!',
CHECK_POLICY = ON;

CREATE LOGIN student_writer
WITH PASSWORD = 'Writer@2024!',
CHECK_POLICY = ON;

-- Login шалгах
SELECT name, type_desc, is_disabled, create_date
FROM sys.server_principals
WHERE type = 'S' AND name NOT LIKE '##%'
ORDER BY create_date DESC;



/* =========================================
1B. USER ҮҮСГЭХ
========================================= */

USE UniversityDB;
GO

CREATE USER db_admin FOR LOGIN db_admin;
CREATE USER dept_reader FOR LOGIN dept_reader;
CREATE USER student_writer FOR LOGIN student_writer;

-- User шалгах
SELECT name, type_desc, create_date
FROM sys.database_principals
WHERE type = 'S'
AND name NOT IN ('dbo','guest','INFORMATION_SCHEMA','sys')
ORDER BY create_date DESC;



/* =========================================
2A. ROLE ҮҮСГЭХ БА GRANT
========================================= */

CREATE ROLE role_admin;
CREATE ROLE role_dept_reader;
CREATE ROLE role_student_editor;


GRANT SELECT, INSERT, UPDATE, DELETE ON Department TO role_admin;
GRANT SELECT, INSERT, UPDATE, DELETE ON Student TO role_admin;
GRANT SELECT, INSERT, UPDATE, DELETE ON SecretData TO role_admin;


GRANT SELECT ON Department TO role_dept_reader;


GRANT SELECT, INSERT, UPDATE ON Student TO role_student_editor;


ALTER ROLE role_admin ADD MEMBER db_admin;
ALTER ROLE role_dept_reader ADD MEMBER dept_reader;
ALTER ROLE role_student_editor ADD MEMBER student_writer;



/* =========================================
2B. DENY ба REVOKE
========================================= */


DENY SELECT ON SecretData TO dept_reader;


REVOKE UPDATE ON Student FROM role_student_editor;


SELECT
dp.name AS Хэрэглэгч,
OBJECT_NAME(p.major_id) AS ОбьектНэр,
p.permission_name AS Эрх,
p.state_desc AS Төлөв
FROM sys.database_permissions p
JOIN sys.database_principals dp
ON p.grantee_principal_id = dp.principal_id
WHERE dp.name IN
('dept_reader','student_writer','db_admin',
'role_admin','role_dept_reader','role_student_editor')
ORDER BY dp.name, p.permission_name;



/* =========================================
3A. EXECUTE AS USER
========================================= */

USE UniversityDB;
GO

-- dept_reader тест
EXECUTE AS USER = 'dept_reader';
SELECT * FROM Department;
SELECT * FROM SecretData;   -- ERROR гарах ёстой
REVERT;

-- student_writer тест
EXECUTE AS USER = 'student_writer';

SELECT FirstName, LastName, GPA FROM Student;

INSERT INTO Student
(FirstName, LastName, RegistrationNumber, Gender, DepartmentID, Status, GPA)
VALUES
(N'Туршилт', N'Хэрэглэгч', 'T999999', N'Эрэгтэй', 1, N'Идэвхтэй', 3.00);

UPDATE Student
SET GPA = 4.00
WHERE RegistrationNumber = 'T999999';  -- ERROR гарах ёстой

REVERT;

-- туршилтын өгөгдөл устгах
DELETE FROM Student WHERE RegistrationNumber = 'T999999';



/* =========================================
4A. SQL INJECTION ТУРШИЛТ
========================================= */

USE UniversityDB;
GO

-- АЮУЛТАЙ stored procedure
CREATE PROCEDURE sp_GetStudent_Unsafe
@RegNum NVARCHAR(50)
AS
BEGIN
DECLARE @SQL NVARCHAR(500)

SET @SQL =
N'SELECT FirstName, LastName, GPA FROM Student
WHERE RegistrationNumber = ''' + @RegNum + ''''

EXEC sp_executesql @SQL
END
GO

-- Injection тест
EXEC sp_GetStudent_Unsafe
@RegNum = 'X'' OR ''1''=''1''--';



-- АЮУЛГҮЙ stored procedure
CREATE PROCEDURE sp_GetStudent_Safe
@RegNum NVARCHAR(50)
AS
BEGIN
SELECT FirstName, LastName, GPA
FROM Student
WHERE RegistrationNumber = @RegNum
END
GO

-- Injection тест
EXEC sp_GetStudent_Safe
@RegNum = 'X'' OR ''1''=''1''--';

-- зөв хэрэглээ
EXEC sp_GetStudent_Safe
@RegNum = 'B220001';



/* =========================================
5A. SERVER AUDIT ҮҮСГЭХ
========================================= */

-- 1. Өмнөх аудитуудыг цэвэрлэх (Шинээр эхлэхийн тулд)
USE UniversityDB;
GO
IF EXISTS (SELECT * FROM sys.database_audit_specifications WHERE name = 'StudentDataAudit')
BEGIN
    ALTER DATABASE AUDIT SPECIFICATION StudentDataAudit WITH (STATE = OFF);
    DROP DATABASE AUDIT SPECIFICATION StudentDataAudit;
END
GO

USE master;
GO
IF EXISTS (SELECT * FROM sys.server_audits WHERE name = 'UniversityAudit')
BEGIN
    ALTER SERVER AUDIT UniversityAudit WITH (STATE = OFF);
    DROP SERVER AUDIT UniversityAudit;
END
GO

-- 2. SERVER AUDIT үүсгэх (Таслал болон хаалтыг зассан)
CREATE SERVER AUDIT UniversityAudit
TO FILE (
    FILEPATH = 'C:\AuditLogs\',  -- Энэ фолдер C диск дээр бодитоор байх ёстой
    MAXSIZE = 10 MB,
    MAX_FILES = 5,
    RESERVE_DISK_SPACE = OFF
)
WITH (ON_FAILURE = CONTINUE);
GO

-- Аудитыг асаах
ALTER SERVER AUDIT UniversityAudit WITH (STATE = ON);
GO

-- 3. DATABASE AUDIT SPECIFICATION үүсгэх
USE UniversityDB;
GO
CREATE DATABASE AUDIT SPECIFICATION StudentDataAudit
FOR SERVER AUDIT UniversityAudit
ADD (INSERT ON dbo.Student BY [public]),
ADD (UPDATE ON dbo.Student BY [public]),
ADD (DELETE ON dbo.Student BY [public]),
ADD (SELECT ON dbo.SecretData BY [public])
WITH (STATE = ON);
GO

-- 4. Шалгах (Баганы нэрсийг зөв болгосон)
SELECT name, is_state_enabled, type_desc
FROM sys.server_audits;



/* =========================================
5B. AUDIT TEST
========================================= */

USE UniversityDB;
GO

INSERT INTO Student
(FirstName, LastName, RegistrationNumber, Gender, DepartmentID, Status, GPA)
VALUES
(N'Аудит', N'Тест', 'AUDIT001', N'Эрэгтэй', 1, N'Идэвхтэй', 3.50);

UPDATE Student
SET GPA = 3.99
WHERE RegistrationNumber = 'AUDIT001';

DELETE FROM Student
WHERE RegistrationNumber = 'AUDIT001';



-- Audit log унших
SELECT 
    event_time AS [Цаг],
    server_principal_name AS [Хэрэглэгч],
    database_name AS [Өгөгдлийн сан],
    object_name AS [Хүснэгт],
    statement AS [Ажиллуулсан SQL код]
FROM sys.fn_get_audit_file('C:\AuditLogs\*.sqlaudit', DEFAULT, DEFAULT)
ORDER BY event_time DESC;



SELECT event_time, server_principal_name, action_id, statement
FROM sys.fn_get_audit_file('C:\AuditLogs\*.sqlaudit', DEFAULT, DEFAULT)
WHERE object_name = 'Student'
ORDER BY event_time DESC;