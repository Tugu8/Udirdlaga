INSERT INTO Departments_Test (DepartmentID, DepartmentName)
SELECT TOP 1000
    ROW_NUMBER() OVER (ORDER BY (SELECT NULL)),
    N'Department_' + CAST(ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS NVARCHAR)
FROM sys.objects a, sys.objects b;


INSERT INTO Students_Test (FirstName, LastName, DepartmentID, GPA)
SELECT TOP 10000
    N'Name' + CAST(ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS NVARCHAR),
    
    CASE 
        WHEN ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) % 5 = 0 THEN N'Баяр'
        WHEN ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) % 5 = 1 THEN N'Болд'
        WHEN ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) % 5 = 2 THEN N'Сараа'
        WHEN ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) % 5 = 3 THEN N'Тэмүүжин'
        ELSE N'Номин'
    END,
    
    ABS(CHECKSUM(NEWID())) % 1000 + 1,  -- DepartmentID (1–1000)
    
    CAST((RAND(CHECKSUM(NEWID())) * 4.0) AS DECIMAL(3,2))  -- GPA 0–4
FROM sys.objects a
CROSS JOIN sys.objects b;

SELECT COUNT(*) AS StudentCount 
FROM Students_Test;

SELECT COUNT(*) AS DepartmentCount 
FROM Departments_Test;


USE UniversityDB
GO


CHECKPOINT;
DBCC DROPCLEANBUFFERS;
DBCC FREEPROCCACHE;

SET STATISTICS TIME ON;
SET STATISTICS IO ON;

--ХАМГИЙН МУУ QUERY
SELECT *
FROM Students_Test s
JOIN Departments_Test d 
    ON s.DepartmentID = d.DepartmentID
WHERE UPPER(s.LastName) = N'БАЯР'   -- function ашигласан 
ORDER BY s.GPA + 0 DESC;           -- expression ашигласан 


----------WHERE ОНОВЧЛОЛ-------------
SELECT *
FROM Students_Test s
JOIN Departments_Test d 
    ON s.DepartmentID = d.DepartmentID
WHERE s.LastName = N'Баяр'  
ORDER BY s.GPA DESC;

--------SELECT -------------
SELECT 
    s.FirstName, 
    s.LastName, 
    s.GPA, 
    d.DepartmentName
FROM Students_Test s
JOIN Departments_Test d 
    ON s.DepartmentID = d.DepartmentID
WHERE s.LastName = N'Баяр'
ORDER BY s.GPA DESC;


------------CREATE INDEX-------------
CREATE INDEX IDX_Students_LastName_GPA
ON Students_Test(LastName, GPA DESC)
INCLUDE (FirstName, DepartmentID);

SELECT 
    s.FirstName, 
    s.LastName, 
    s.GPA, 
    d.DepartmentName
FROM Students_Test s
JOIN Departments_Test d 
    ON s.DepartmentID = d.DepartmentID
WHERE s.LastName = N'Баяр'
ORDER BY s.GPA DESC;

--------------TOP ------------
SELECT TOP 100
    s.FirstName, 
    s.LastName, 
    s.GPA, 
    d.DepartmentName
FROM Students_Test s
JOIN Departments_Test d 
    ON s.DepartmentID = d.DepartmentID
WHERE s.LastName = N'Баяр'
ORDER BY s.GPA DESC;


-- Индексийг устгах
DROP INDEX IDX_Students_LastName_GPA ON Students_Test;