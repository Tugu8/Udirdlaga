
------------------------------------------------------------
-- 1а. INNER JOIN
------------------------------------------------------------

SELECT
    s.FirstName + ' ' + s.LastName AS ОюутанНэр,
    s.RegistrationNumber AS Регистр,
    d.DepartmentName AS Тэнхим,
    s.GPA,
    s.Status
FROM Student s
INNER JOIN Department d
    ON s.DepartmentID = d.DepartmentID;
GO


------------------------------------------------------------
-- 1б. LEFT JOIN – Бүх оюутан
------------------------------------------------------------

SELECT
    s.FirstName + ' ' + s.LastName AS ОюутанНэр,
    s.RegistrationNumber,
    ISNULL(d.DepartmentName, N'Тэнхимгүй') AS Тэнхим
FROM Student s
LEFT JOIN Department d
    ON s.DepartmentID = d.DepartmentID;
GO


------------------------------------------------------------
-- 1б. Зөвхөн тэнхимгүй оюутан
------------------------------------------------------------

SELECT
    s.FirstName + ' ' + s.LastName AS ТэнхимгүйОюутан
FROM Student s
LEFT JOIN Department d
    ON s.DepartmentID = d.DepartmentID
WHERE d.DepartmentID IS NULL;
GO


------------------------------------------------------------
-- 1в. GROUP BY + JOIN
------------------------------------------------------------

SELECT
    d.DepartmentName AS Тэнхим,
    COUNT(s.StudentID) AS ОюутныТоо,
    AVG(s.GPA) AS ДундажGPA,
    MAX(s.GPA) AS ХамгийнӨндөрGPA
FROM Department d
LEFT JOIN Student s
    ON d.DepartmentID = s.DepartmentID
GROUP BY d.DepartmentName
ORDER BY ОюутныТоо DESC;
GO

------------------------------------------------------------
-- 2а. Subquery
------------------------------------------------------------

SELECT
    s.FirstName + ' ' + s.LastName AS ОюутанНэр,
    s.GPA,
    d.DepartmentName
FROM Student s
INNER JOIN Department d
    ON s.DepartmentID = d.DepartmentID
WHERE s.GPA >
      (SELECT AVG(GPA)
       FROM Student
       WHERE Status = N'Идэвхтэй')
AND s.Status = N'Идэвхтэй'
ORDER BY s.GPA DESC;
GO


------------------------------------------------------------
-- 2б. VIEW үүсгэх
------------------------------------------------------------
IF OBJECT_ID('vw_ActiveStudents', 'V') IS NOT NULL
    DROP VIEW vw_ActiveStudents;
GO

CREATE VIEW vw_ActiveStudents AS
SELECT
    s.StudentID,
    s.FirstName + ' ' + s.LastName AS БүрэнНэр,
    s.RegistrationNumber,
    s.GPA,
    s.EnrollmentDate,
    d.DepartmentName,
    d.Building
FROM Student s
INNER JOIN Department d
    ON s.DepartmentID = d.DepartmentID
WHERE s.Status = N'Идэвхтэй';
GO

SELECT * FROM vw_ActiveStudents;

SELECT БүрэнНэр, GPA
FROM vw_ActiveStudents
WHERE DepartmentName = N'Мэдээллийн технологи'
ORDER BY GPA DESC;
GO


------------------------------------------------------------
-- 2в. INDEX үүсгэх
------------------------------------------------------------

CREATE INDEX IDX_Student_GPA
ON Student(GPA);

CREATE INDEX IDX_Student_Status
ON Student(Status);

CREATE INDEX IDX_Student_Dept_GPA
ON Student(DepartmentID, GPA DESC);

SELECT name, type_desc
FROM sys.indexes
WHERE object_id = OBJECT_ID('Student');
GO

------------------------------------------------------------
-- 3а. Accounts хүснэгт
------------------------------------------------------------

IF OBJECT_ID('Accounts', 'U') IS NOT NULL
    DROP TABLE Accounts;

CREATE TABLE Accounts (
    AccountNumber INT PRIMARY KEY,
    OwnerName NVARCHAR(100),
    Balance DECIMAL(12,2) CHECK (Balance >= 0)
);

INSERT INTO Accounts VALUES
(1001, N'Бат', 1000000),
(1002, N'Сарнай', 500000);
GO


------------------------------------------------------------
-- Transaction гүйцэтгэх
------------------------------------------------------------
BEGIN TRANSACTION;

BEGIN TRY
    UPDATE Accounts
    SET Balance = Balance - 200000
    WHERE AccountNumber = 1001;

    UPDATE Accounts
    SET Balance = Balance + 100000
    WHERE AccountNumber = 1002;

    COMMIT;
    PRINT N'Шилжүүлэг амжилттай';
END TRY
BEGIN CATCH
    ROLLBACK;
    PRINT N'Алдаа гарлаа: ' + ERROR_MESSAGE();
END CATCH;

SELECT * FROM Accounts;
GO


------------------------------------------------------------
-- 3б. SAVEPOINT
------------------------------------------------------------

BEGIN TRANSACTION;

UPDATE Accounts
SET Balance = Balance - 50000
WHERE AccountNumber = 1001;

SAVE TRANSACTION SavePoint1;

UPDATE Accounts
SET Balance = Balance - 999999
WHERE AccountNumber = 1002;

ROLLBACK TRANSACTION SavePoint1;

COMMIT;

SELECT * FROM Accounts;
GO


------------------------------------------------------------
-- 3в. Isolation Level
------------------------------------------------------------

SET TRANSACTION ISOLATION LEVEL SERIALIZABLE;

BEGIN TRANSACTION;
    SELECT * FROM Accounts WHERE AccountNumber = 1001;

    UPDATE Accounts
    SET Balance = Balance - 30000
    WHERE AccountNumber = 1001;
COMMIT;

SET TRANSACTION ISOLATION LEVEL READ COMMITTED;
