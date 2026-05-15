CREATE TABLE Department (
    DepartmentID INT PRIMARY KEY IDENTITY(1,1),
    DepartmentName NVARCHAR(100) NOT NULL UNIQUE,
    EstablishedYear INT CHECK (EstablishedYear >= 1900 AND EstablishedYear <= YEAR(GETDATE())),
    HeadOfDepartment NVARCHAR(100),
    Building NVARCHAR(50),
    PhoneNumber NVARCHAR(20)
);
CREATE TABLE Student (
    StudentID INT PRIMARY KEY IDENTITY(1,1),
    FirstName NVARCHAR(50) NOT NULL,
    LastName NVARCHAR(50) NOT NULL,
    RegistrationNumber NVARCHAR(10) UNIQUE NOT NULL,
    Email NVARCHAR(100) UNIQUE,
    PhoneNumber NVARCHAR(20),
    DateOfBirth DATE,
    Age AS (DATEDIFF(YEAR, DateOfBirth, GETDATE())),
    Gender NVARCHAR(10) CHECK (Gender IN (N'Эрэгтэй', N'Эмэгтэй', N'Бусад')),
    Address NVARCHAR(200),
    DepartmentID INT,
    EnrollmentDate DATE DEFAULT GETDATE(),
    Status NVARCHAR(20) DEFAULT N'Идэвхтэй'
        CHECK (Status IN (N'Идэвхтэй', N'Түр зогссон', N'Төгссөн', N'Хасагдсан')),
    GPA DECIMAL(3,2) CHECK (GPA >= 0.00 AND GPA <= 4.00),
    FOREIGN KEY (DepartmentID)
        REFERENCES Department(DepartmentID)
        ON DELETE SET NULL
        ON UPDATE CASCADE
);
INSERT INTO Department (DepartmentName, EstablishedYear, HeadOfDepartment, Building, PhoneNumber)
VALUES
(N'Компьютерийн шинжлэх ухаан', 1995, N'Д.Батаа', N'1-р байр', '976-11-123456'),
(N'Мэдээллийн технологи', 2000, N'С.Өлзийбаяр', N'2-р байр', '976-11-234567'),
(N'Програм хангамж', 2005, N'Б.Цэцэг', N'1-р байр', '976-11-345678'),
(N'Өгөгдлийн шинжлэх ухаан', 2018, N'Г.Болд', N'3-р байр', '976-11-456789'),
(N'Кибер аюулгүй байдал', 2020, N'Ж.Төмөр', N'2-р байр', '976-11-567890');

INSERT INTO Student 
(FirstName, LastName, RegistrationNumber, Email, PhoneNumber, 
 DateOfBirth, Gender, Address, DepartmentID, EnrollmentDate, Status, GPA)
VALUES
(N'Бат', N'Баяр', 'B220001', 'bat.bayar@student.edu.mn', '99001122', 
 '2004-03-15', N'Эрэгтэй', N'УБ хот', 1, '2022-09-01', N'Идэвхтэй', 3.45),
(N'Сарантуяа', N'Болд', 'B220002', 'sara.bold@student.edu.mn', '99112233', 
 '2003-07-22', N'Эмэгтэй', N'УБ хот', 2, '2022-09-01', N'Идэвхтэй', 3.78),
(N'Ганбат', N'Дорж', 'B210015', 'gan.dorj@student.edu.mn', '99223344', 
 '2003-11-05', N'Эрэгтэй', N'Дархан хот', 1, '2021-09-01', N'Идэвхтэй', 3.12),
(N'Оюунаа', N'Цэцэг', 'B230025', 'oyun.tsetseg@student.edu.mn', '99334455', 
 '2005-01-30', N'Эмэгтэй', N'УБ хот', 3, '2023-09-01', N'Идэвхтэй', 3.89),
(N'Төмөр', N'Баттулга', 'B220045', 'tum.bat@student.edu.mn', '99445566', 
 '2004-05-18', N'Эрэгтэй', N'Эрдэнэт хот', 4, '2022-09-01', N'Түр зогссон', 2.95),
(N'Номин', N'Сүх', 'B210008', 'nomin.suh@student.edu.mn', '99556677', 
 '2002-09-12', N'Эмэгтэй', N'УБ хот', 2, '2021-09-01', N'Идэвхтэй', 3.67),
(N'Энхболд', N'Батаа', 'B190022', 'enkh.bataa@student.edu.mn', '99667788', 
 '2001-12-25', N'Эрэгтэй', N'Чойбалсан хот', 1, '2019-09-01', N'Төгссөн', 3.45),
(N'Алтанцэцэг', N'Мөнх', 'B230055', 'altan.munk@student.edu.mn', '99778899', 
 '2005-04-08', N'Эмэгтэй', N'УБ хот', 5, '2023-09-01', N'Идэвхтэй', 3.92);

SELECT FirstName, LastName
FROM Student
WHERE FirstName LIKE N'Бат%';

SELECT FirstName, LastName, Email
FROM Student
WHERE Email LIKE '%student.edu.mn';

SELECT COUNT(*) AS TotalStudents
FROM Student;


SELECT*FROM Student;
SET STATISTICS TIME ON;
SET STATISTICS IO ON;

SELECT *
FROM Student
WHERE LastName = 'Batbayar';