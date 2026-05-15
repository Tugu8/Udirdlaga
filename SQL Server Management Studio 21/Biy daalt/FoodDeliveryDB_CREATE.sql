/* ==========================================================================
   FOOD DELIVERY SYSTEM — FoodDeliveryDB
   SETUP SCRIPT: Database + Tables + Sample Data
   F.ITM237 Бие даалт
   ==========================================================================
   АЖИЛЛУУЛАХ ЗААВАР:
   1. Энэ скриптийг SSMS-д нээнэ
   2. Бүгдийг Select хийнэ (Ctrl+A)
   3. F5 дарж ажиллуулна
   ========================================================================== */


/* ==========================================================================
   АЛХАМ 1: ХУУЧИН DATABASE-ГАА ЦЭВЭРЛЭХ
   ========================================================================== */

-- Одоогийн холболтыг master руу шилжүүлэх
USE master;
GO

-- Бусад холболтуудыг таслах, дараа нь устгах
IF EXISTS (SELECT name FROM sys.databases WHERE name = 'FoodDeliveryDB')
BEGIN
    ALTER DATABASE FoodDeliveryDB SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
    DROP DATABASE FoodDeliveryDB;
    PRINT 'Хуучин FoodDeliveryDB устгагдлаа.';
END
GO


/* ==========================================================================
   АЛХАМ 2: ШИНЭ DATABASE ҮҮСГЭХ
   ========================================================================== */

CREATE DATABASE FoodDeliveryDB;
GO

USE FoodDeliveryDB;
GO

-- Full Recovery Model (Transaction Log Backup-д шаардлагатай)
ALTER DATABASE FoodDeliveryDB SET RECOVERY FULL;
GO

PRINT 'FoodDeliveryDB үүслээ.';
GO


/* ==========================================================================
   АЛХАМ 3: ХҮСНЭГТ ҮҮСГЭХ — 9 TABLE
   PRIMARY KEY, FOREIGN KEY, CHECK, DEFAULT, NOT NULL, UNIQUE
   Computed Column, IDENTITY, ON DELETE/ON UPDATE
   ========================================================================== */

-- 3.1 Categories
CREATE TABLE Categories (
    category_id   INT           PRIMARY KEY IDENTITY(1,1),
    name          NVARCHAR(100) NOT NULL UNIQUE,
    description   NVARCHAR(200) NULL,
    created_at    DATETIME      NOT NULL DEFAULT GETDATE()
);
GO

-- 3.2 Users
CREATE TABLE Users (
    user_id       INT           PRIMARY KEY IDENTITY(1,1),
    name          NVARCHAR(100) NOT NULL,
    email         NVARCHAR(100) NOT NULL UNIQUE,
    phone         NVARCHAR(20)  NOT NULL,
    password_hash NVARCHAR(256) NOT NULL,
    address       NVARCHAR(200) NOT NULL,
    city          NVARCHAR(100) NOT NULL DEFAULT N'Улаанбаатар',
    is_active     BIT           NOT NULL DEFAULT 1,
    created_at    DATETIME      NOT NULL DEFAULT GETDATE(),
    CONSTRAINT chk_users_phone CHECK (LEN(phone) >= 8)
);
GO

-- 3.3 Restaurants
CREATE TABLE Restaurants (
    restaurant_id INT           PRIMARY KEY IDENTITY(1,1),
    name          NVARCHAR(100) NOT NULL,
    address       NVARCHAR(200) NOT NULL,
    phone         NVARCHAR(20)  NOT NULL,
    city          NVARCHAR(100) NOT NULL DEFAULT N'Улаанбаатар',
    category_id   INT           NULL,
    rating_avg    DECIMAL(3,2)  NOT NULL DEFAULT 0.00,
    is_open       BIT           NOT NULL DEFAULT 1,
    created_at    DATETIME      NOT NULL DEFAULT GETDATE(),
    CONSTRAINT chk_restaurant_rating CHECK (rating_avg >= 0 AND rating_avg <= 5),
    CONSTRAINT fk_restaurant_category FOREIGN KEY (category_id)
        REFERENCES Categories(category_id)
        ON DELETE SET NULL
        ON UPDATE CASCADE
);
GO

-- 3.4 Drivers
CREATE TABLE Drivers (
    driver_id        INT           PRIMARY KEY IDENTITY(1,1),
    name             NVARCHAR(100) NOT NULL,
    phone            NVARCHAR(20)  NOT NULL UNIQUE,
    license_plate    NVARCHAR(20)  NOT NULL UNIQUE,
    vehicle_type     NVARCHAR(50)  NOT NULL DEFAULT N'Мотоцикл',
    is_available     BIT           NOT NULL DEFAULT 1,
    rating_avg       DECIMAL(3,2)  NOT NULL DEFAULT 5.00,
    total_deliveries INT           NOT NULL DEFAULT 0,
    created_at       DATETIME      NOT NULL DEFAULT GETDATE(),
    CONSTRAINT chk_driver_rating   CHECK (rating_avg >= 0 AND rating_avg <= 5),
    CONSTRAINT chk_vehicle_type    CHECK (vehicle_type IN (N'Мотоцикл', N'Машин', N'Дугуй'))
);
GO

-- 3.5 Menu_Items
CREATE TABLE Menu_Items (
    menu_item_id     INT           PRIMARY KEY IDENTITY(1,1),
    restaurant_id    INT           NOT NULL,
    category_id      INT           NULL,
    name             NVARCHAR(100) NOT NULL,
    description      NVARCHAR(500) NULL,
    price            DECIMAL(10,2) NOT NULL,
    discount_pct     DECIMAL(5,2)  NOT NULL DEFAULT 0.00,
    -- Computed Column: хөнгөлөлтийн дараах үнэ
    discounted_price AS CAST(price * (1 - discount_pct / 100.0) AS DECIMAL(10,2)) PERSISTED,
    is_available     BIT           NOT NULL DEFAULT 1,
    created_at       DATETIME      NOT NULL DEFAULT GETDATE(),
    CONSTRAINT chk_menu_price    CHECK (price > 0),
    CONSTRAINT chk_menu_discount CHECK (discount_pct >= 0 AND discount_pct <= 100),
    CONSTRAINT fk_menu_restaurant FOREIGN KEY (restaurant_id)
        REFERENCES Restaurants(restaurant_id)
        ON DELETE CASCADE
        ON UPDATE CASCADE,
    CONSTRAINT fk_menu_category  FOREIGN KEY (category_id)
        REFERENCES Categories(category_id)
        ON DELETE NO ACTION
        ON UPDATE NO ACTION
);
GO

-- 3.6 Coupons
CREATE TABLE Coupons (
    coupon_id     INT           PRIMARY KEY IDENTITY(1,1),
    code          NVARCHAR(20)  NOT NULL UNIQUE,
    discount_pct  DECIMAL(5,2)  NOT NULL,
    min_order_amt DECIMAL(10,2) NOT NULL DEFAULT 0,
    max_uses      INT           NOT NULL DEFAULT 100,
    used_count    INT           NOT NULL DEFAULT 0,
    expires_at    DATETIME      NOT NULL,
    is_active     BIT           NOT NULL DEFAULT 1,
    CONSTRAINT chk_coupon_discount CHECK (discount_pct > 0 AND discount_pct <= 100),
    CONSTRAINT chk_coupon_uses    CHECK (used_count <= max_uses)
);
GO

-- 3.7 Orders (Users ба Restaurants-ийн M:N холбоос — association entity)
CREATE TABLE Orders (
    order_id         INT           PRIMARY KEY IDENTITY(1,1),
    user_id          INT           NOT NULL,
    restaurant_id    INT           NOT NULL,
    driver_id        INT           NULL,
    coupon_id        INT           NULL,
    order_date       DATETIME      NOT NULL DEFAULT GETDATE(),
    delivered_at     DATETIME      NULL,
    subtotal         DECIMAL(10,2) NOT NULL DEFAULT 0,
    discount_amt     DECIMAL(10,2) NOT NULL DEFAULT 0,
    delivery_fee     DECIMAL(10,2) NOT NULL DEFAULT 3000,
    -- Computed Column: нийт төлбөр
    total_amount     AS CAST(subtotal - discount_amt + delivery_fee AS DECIMAL(10,2)) PERSISTED,
    status           NVARCHAR(50)  NOT NULL DEFAULT N'Хүлээгдэж байна',
    delivery_address NVARCHAR(200) NOT NULL,
    CONSTRAINT chk_order_status CHECK (status IN (
        N'Хүлээгдэж байна', N'Баталгаажсан', N'Бэлтгэгдэж байна',
        N'Хүргэлтэнд гарсан', N'Хүргэгдсэн', N'Цуцлагдсан'
    )),
    CONSTRAINT chk_order_subtotal    CHECK (subtotal >= 0),
    CONSTRAINT chk_order_discount    CHECK (discount_amt >= 0),
    CONSTRAINT chk_order_deliveryfee CHECK (delivery_fee >= 0),
    CONSTRAINT fk_order_user       FOREIGN KEY (user_id)
        REFERENCES Users(user_id),
    CONSTRAINT fk_order_restaurant FOREIGN KEY (restaurant_id)
        REFERENCES Restaurants(restaurant_id),
    CONSTRAINT fk_order_driver     FOREIGN KEY (driver_id)
        REFERENCES Drivers(driver_id)
        ON DELETE SET NULL,
    CONSTRAINT fk_order_coupon     FOREIGN KEY (coupon_id)
        REFERENCES Coupons(coupon_id)
        ON DELETE SET NULL
);
GO

-- 3.8 Order_Items (Orders ба Menu_Items-ийн M:N холбоос)
CREATE TABLE Order_Items (
    order_item_id INT           PRIMARY KEY IDENTITY(1,1),
    order_id      INT           NOT NULL,
    menu_item_id  INT           NOT NULL,
    quantity      INT           NOT NULL DEFAULT 1,
    unit_price    DECIMAL(10,2) NOT NULL,
    subtotal      AS CAST(unit_price * quantity AS DECIMAL(10,2)) PERSISTED,
    CONSTRAINT chk_oi_quantity CHECK (quantity > 0),
    CONSTRAINT chk_oi_price    CHECK (unit_price > 0),
    CONSTRAINT fk_oi_order     FOREIGN KEY (order_id)
        REFERENCES Orders(order_id)
        ON DELETE CASCADE,
    CONSTRAINT fk_oi_menu      FOREIGN KEY (menu_item_id)
        REFERENCES Menu_Items(menu_item_id)
);
GO

-- 3.9 Reviews (Users ба Restaurants-ийн M:N холбоос)
CREATE TABLE Reviews (
    review_id     INT            PRIMARY KEY IDENTITY(1,1),
    user_id       INT            NOT NULL,
    restaurant_id INT            NOT NULL,
    order_id      INT            NULL,
    rating        INT            NOT NULL,
    comment       NVARCHAR(1000) NULL,
    review_date   DATETIME       NOT NULL DEFAULT GETDATE(),
    is_visible    BIT            NOT NULL DEFAULT 1,
    CONSTRAINT chk_review_rating CHECK (rating BETWEEN 1 AND 5),
    CONSTRAINT uq_review_order   UNIQUE (user_id, order_id),
    CONSTRAINT fk_review_user    FOREIGN KEY (user_id)
        REFERENCES Users(user_id),
    CONSTRAINT fk_review_rest    FOREIGN KEY (restaurant_id)
        REFERENCES Restaurants(restaurant_id)
        ON DELETE CASCADE,
    CONSTRAINT fk_review_order   FOREIGN KEY (order_id)
        REFERENCES Orders(order_id)
        ON DELETE SET NULL
);
GO

PRINT 'Бүх 9 хүснэгт амжилттай үүслээ.';
GO


/* ==========================================================================
   АЛХАМ 4: ӨГӨГДӨЛ ОРУУЛАХ — 30+ МӨР
   ========================================================================== */

-- 4.1 Categories (6 мөр)
INSERT INTO Categories (name, description) VALUES
(N'Итали хоол',          N'Пицца, паста болон бусад итали хоол'),
(N'Америк хоол',         N'Бургер, хот-дог, фри'),
(N'Азийн хоол',          N'Суши, рамэн, дим сам'),
(N'Монгол хоол',         N'Буз, хуушуур, цуйван'),
(N'Эрүүл хоол',          N'Салат, smoothie, органик хоол'),
(N'Талхны бүтээгдэхүүн', N'Талх, бялуу, пирог');
GO

-- 4.2 Users (7 мөр)
INSERT INTO Users (name, email, phone, password_hash, address, city) VALUES
(N'Батболд Дорж',   'bat@gmail.com',    '99112233', 'hash_bat',    N'Хан-Уул дүүрэг, 3-р хороо',       N'Улаанбаатар'),
(N'Сарантуяа Ган',  'sara@gmail.com',   '99113344', 'hash_sara',   N'Баянзүрх дүүрэг, 5-р хороо',      N'Улаанбаатар'),
(N'Болд Нямаа',     'bold@gmail.com',   '99114455', 'hash_bold',   N'Дархан хот, 2-р хороо',            N'Дархан'),
(N'Энхтуяа Лхам',   'enkh@gmail.com',   '99115566', 'hash_enkh',   N'Сүхбаатар дүүрэг, 1-р хороо',     N'Улаанбаатар'),
(N'Мөнхбаяр Сүрэн', 'munkh@gmail.com',  '99116677', 'hash_munkh',  N'Чингэлтэй дүүрэг, 2-р хороо',     N'Улаанбаатар'),
(N'Дэлгэрмаа Бат',  'delger@gmail.com', '99117788', 'hash_delger', N'Налайх дүүрэг',                   N'Улаанбаатар'),
(N'Оюунтуяа Жав',   'oyun@gmail.com',   '99118899', 'hash_oyun',   N'Эрдэнэт хот, 3-р хороо',          N'Эрдэнэт');
GO

-- 4.3 Restaurants (6 мөр)
INSERT INTO Restaurants (name, address, phone, city, category_id) VALUES
(N'Pizza Palace',        N'Энхтайваны өргөн чөлөө 15',   '77001122', N'Улаанбаатар', 1),
(N'Burger Master',       N'Чингисийн өргөн чөлөө 8',      '77002233', N'Улаанбаатар', 2),
(N'Tokyo Ramen',         N'Их тойруу 22',                 '77003344', N'Улаанбаатар', 3),
(N'Монгол Гэр Ресторан', N'Баянгол дүүрэг, 3-р хороо',   '77004455', N'Улаанбаатар', 4),
(N'Green Bowl',          N'Сүхбаатар талбай 5',           '77005566', N'Улаанбаатар', 5),
(N'Darkhan Pizza',       N'Аж үйлдвэрийн гудамж 10',      '77006677', N'Дархан',      1);
GO

-- 4.4 Drivers (4 мөр)
INSERT INTO Drivers (name, phone, license_plate, vehicle_type) VALUES
(N'Ганбаатар Дорж',   '88001111', N'8888УБА', N'Мотоцикл'),
(N'Сэргэлэн Бат',     '88002222', N'9999УББ', N'Машин'),
(N'Нарантуяа Лхам',   '88003333', N'7777УБВ', N'Мотоцикл'),
(N'Жаргалсайхан Ган', '88004444', N'6666УБГ', N'Машин');
GO

-- 4.5 Menu_Items (20 мөр)
INSERT INTO Menu_Items (restaurant_id, category_id, name, description, price, discount_pct) VALUES
-- Pizza Palace (restaurant_id=1)
(1, 1, N'Pepperoni Pizza',   N'Том хэмжээний пепперони пицца',  28000, 0),
(1, 1, N'Margherita Pizza',  N'Сонгодог маргарита',             22000, 10),
(1, 1, N'BBQ Chicken Pizza', N'Тахианы мах, BBQ соус',          25000, 0),
(1, 6, N'Garlic Bread',      N'Часнытай талх, 4 ширхэг',         8000, 0),
-- Burger Master (restaurant_id=2)
(2, 2, N'Double Beef Burger', N'Давхар үхрийн мах',             18000, 0),
(2, 2, N'Crispy Chicken',     N'Хрустэй тахиа',                 15000, 15),
(2, 2, N'Veggie Burger',      N'Ногооны бургер',                12000, 0),
(2, 2, N'French Fries L',     N'Том хэмжээний төмсний чипс',     6000, 0),
-- Tokyo Ramen (restaurant_id=3)
(3, 3, N'Tonkotsu Ramen',    N'Гахайн ясны шөл',               24000, 0),
(3, 3, N'Spicy Miso Ramen',  N'Халуун мисо шөл',               22000, 0),
(3, 3, N'Gyoza (8pcs)',       N'Буза маягийн жижиг боов',        9000, 0),
-- Монгол Гэр (restaurant_id=4)
(4, 4, N'Буз (10ш)',          N'Гараар боосон буз',             12000, 0),
(4, 4, N'Хуушуур (5ш)',       N'Шарсан хуушуур',                8000, 0),
(4, 4, N'Тавгийн цуйван',    N'Уламжлалт монгол цуйван',       15000, 0),
(4, 4, N'Шөл',               N'Монгол шөл, нэг ааяга',          5000, 0),
-- Green Bowl (restaurant_id=5)
(5, 5, N'Caesar Salad',      N'Сезарийн салат, тахиатай',      16000, 0),
(5, 5, N'Smoothie Bowl',     N'Жимсний smoothie боул',         14000, 20),
(5, 5, N'Avocado Toast',     N'Авокадо тост, 2 ширхэг',        12000, 0),
-- Darkhan Pizza (restaurant_id=6)
(6, 1, N'Cheese Pizza M',    N'Дунд хэмжээний бяслагтай',      20000, 0),
(6, 1, N'Meat Lover Pizza',  N'Олон төрлийн мах',              26000, 0);
GO

-- 4.6 Coupons (3 мөр)
INSERT INTO Coupons (code, discount_pct, min_order_amt, max_uses, expires_at) VALUES
('WELCOME10', 10, 15000, 500, '2026-12-31'),
('SUMMER20',  20, 25000, 200, '2026-09-01'),
('VIP30',     30, 50000,  50, '2026-06-30');
GO

-- 4.7 Orders (9 мөр)
INSERT INTO Orders (user_id, restaurant_id, driver_id, coupon_id,
                    subtotal, discount_amt, delivery_fee, status, delivery_address)
VALUES
(1, 1, 1, 1,    28000,  2800, 3000, N'Хүргэгдсэн',        N'Хан-Уул 3-р хороо'),
(2, 2, 2, NULL, 33000,     0, 3000, N'Хүргэгдсэн',        N'Баянзүрх 5-р хороо'),
(1, 3, 3, NULL, 46000,     0, 3000, N'Хүргэлтэнд гарсан', N'Хан-Уул 3-р хороо'),
(3, 4, NULL, NULL, 25000,  0,    0, N'Хүлээгдэж байна',   N'Дархан 2-р хороо'),
(4, 1, 1, 2,    55000, 11000, 3000, N'Хүргэгдсэн',        N'Сүхбаатар 1-р хороо'),
(5, 5, 4, NULL, 28000,     0, 3000, N'Бэлтгэгдэж байна',  N'Чингэлтэй 2-р хороо'),
(2, 2, 2, NULL, 18000,     0, 3000, N'Хүргэгдсэн',        N'Баянзүрх 5-р хороо'),
(6, 4, NULL, NULL, 20000,  0,    0, N'Баталгаажсан',      N'Налайх дүүрэг'),
(7, 6, 3, NULL, 46000,     0, 2000, N'Хүргэгдсэн',        N'Эрдэнэт хот');
GO

-- Захиалгын огноог тохируулах
UPDATE Orders SET order_date = DATEADD(DAY, -30, GETDATE()) WHERE order_id = 1;
UPDATE Orders SET order_date = DATEADD(DAY, -25, GETDATE()) WHERE order_id = 2;
UPDATE Orders SET order_date = DATEADD(DAY, -20, GETDATE()) WHERE order_id = 3;
UPDATE Orders SET order_date = DATEADD(DAY, -15, GETDATE()) WHERE order_id = 4;
UPDATE Orders SET order_date = DATEADD(DAY, -10, GETDATE()) WHERE order_id = 5;
UPDATE Orders SET order_date = DATEADD(DAY,  -5, GETDATE()) WHERE order_id = 6;
UPDATE Orders SET order_date = DATEADD(DAY,  -3, GETDATE()) WHERE order_id = 7;
UPDATE Orders SET order_date = DATEADD(DAY,  -1, GETDATE()) WHERE order_id = 8;

-- Хүргэгдсэн захиалгын хүргэлтийн цаг
UPDATE Orders
SET delivered_at = DATEADD(MINUTE, 45, order_date)
WHERE status = N'Хүргэгдсэн';
GO

-- 4.8 Order_Items (17 мөр)
INSERT INTO Order_Items (order_id, menu_item_id, quantity, unit_price) VALUES
(1, 1,  1, 28000),
(2, 5,  1, 18000),
(2, 8,  3,  6000),
(3, 9,  1, 24000),
(3, 10, 1, 22000),
(4, 12, 2, 12000),
(5, 1,  1, 28000),
(5, 3,  1, 25000),
(5, 4,  2,  8000),
(5, 2,  1, 22000),
(6, 16, 1, 16000),
(6, 17, 1, 14000),
(7, 5,  1, 18000),
(8, 13, 1,  8000),
(8, 15, 2,  5000),
(9, 19, 1, 20000),
(9, 20, 1, 26000);
GO

-- 4.9 Reviews (6 мөр)
INSERT INTO Reviews (user_id, restaurant_id, order_id, rating, comment) VALUES
(1, 1, 1, 5, N'Маш амттай пицца, хурдан хүргэж өгсөн!'),
(2, 2, 2, 4, N'Бургер сайн байсан, дараагийн удаа ч захиална'),
(4, 1, 5, 5, N'Хамгийн дуртай пицца газраа. Тогтмол захиалдаг'),
(2, 2, 7, 3, N'Хоол сайн, гэхдээ хүргэлт удаан байсан'),
(7, 6, 9, 4, N'Эрдэнэт дэх шилдэг пицца газар'),
(5, 5, 6, 5, N'Эрүүл хоол, цэвэрхэн газар. Маш санал болгоно!');
GO

-- Ресторануудын дундаж үнэлгээ шинэчлэх
UPDATE r
SET r.rating_avg = sub.avg_rating
FROM Restaurants r
JOIN (
    SELECT restaurant_id,
           CAST(AVG(CAST(rating AS FLOAT)) AS DECIMAL(3,2)) AS avg_rating
    FROM Reviews
    WHERE is_visible = 1
    GROUP BY restaurant_id
) sub ON r.restaurant_id = sub.restaurant_id;
GO

PRINT '==========================================';
PRINT 'БҮГД АМЖИЛТТАЙ ДУУСЛАА!';
PRINT '==========================================';

SELECT 'Categories'  AS [Хүснэгт], COUNT(*) AS [Мөрийн тоо] FROM Categories UNION ALL
SELECT 'Users',       COUNT(*) FROM Users       UNION ALL
SELECT 'Restaurants', COUNT(*) FROM Restaurants UNION ALL
SELECT 'Drivers',     COUNT(*) FROM Drivers     UNION ALL
SELECT 'Menu_Items',  COUNT(*) FROM Menu_Items  UNION ALL
SELECT 'Coupons',     COUNT(*) FROM Coupons     UNION ALL
SELECT 'Orders',      COUNT(*) FROM Orders      UNION ALL
SELECT 'Order_Items', COUNT(*) FROM Order_Items UNION ALL
SELECT 'Reviews',     COUNT(*) FROM Reviews;
GO
