/* ==========================================================================
   F.ITM237 — БИЕ ДААЛТ | LAB 5: НӨӨЦЛӨЛТ БА СЭРГЭЭХ
   Агуулга: Full, Differential, Log Backup, STOPAT, Snapshot, Agent Job
   ==========================================================================
   Шаардлага (PDF):
   20. Full Backup (SQL команд)
   21. Differential Backup — файлын хэмжээ харьцуулалт
   22. Transaction Log Backup (Full Recovery Model)
   23. Point-in-Time Recovery — STOPAT ашиглан
   24. Database Snapshot үүсгэж snapshot-оос сэргээх
   25. SQL Server Agent Job үүсгэх
   ========================================================================== */

USE master;
GO

-- ┌──────────────────────────────────────────────────────────────────┐
-- │ АНХААР: Дараах замуудыг өөрийн системд тааруулна               │
-- │  BACKUP_DIR  = Backup хадгалах хавтас                          │
-- │  SNAPSHOT_DIR = Snapshot файлын хавтас                         │
-- │                                                                  │
-- │ Хавтас байгаа эсэхийг шалгах:                                  │
-- │  xp_cmdshell 'dir C:\Backups\FoodDelivery\'                    │
-- └──────────────────────────────────────────────────────────────────┘

-- Backup хавтас үүсгэх (xp_cmdshell идэвхтэй байх шаардлагатай)
EXEC sp_configure 'show advanced options', 1; RECONFIGURE;
EXEC sp_configure 'xp_cmdshell', 1; RECONFIGURE;
GO
EXEC xp_cmdshell 'if not exist "C:\Backups\FoodDelivery" mkdir "C:\Backups\FoodDelivery"';
EXEC xp_cmdshell 'if not exist "C:\Snapshots" mkdir "C:\Snapshots"';
GO
-- xp_cmdshell-г унтраах (аюулгүй байдлын үүднээс)
EXEC sp_configure 'xp_cmdshell', 0; RECONFIGURE;
GO


/* ------------------------------------------------------------------
   20. FULL BACKUP
   ------------------------------------------------------------------ */

PRINT '=== 20. FULL BACKUP ===';

-- Backup өмнөх мэдээлэл
SELECT
    database_name,
    recovery_model_desc,
    log_reuse_wait_desc
FROM sys.databases WHERE name = 'FoodDeliveryDB';

-- Full Backup хийх
DECLARE @fullBackupPath NVARCHAR(200) =
    'C:\Backups\FoodDelivery\FoodDeliveryDB_Full_' +
    REPLACE(CONVERT(NVARCHAR,GETDATE(),112),'/','')+'.bak';

BACKUP DATABASE FoodDeliveryDB
TO DISK = 'C:\Backups\FoodDelivery\FoodDeliveryDB_Full_20260327.bak'
WITH
    NAME        = N'FoodDeliveryDB — Full Backup',
    DESCRIPTION = N'Долоо хоног бүрийн бүрэн нөөцлөлт',
    COMPRESSION,           -- Шахалт идэвхжүүлэх
    CHECKSUM,              -- Integrity шалгалт
    STATS = 10;            -- 10% тутамд явц харуулах
GO

PRINT N'✓ Full Backup дууслаа';

-- Backup мэдээллийг шалгах
RESTORE HEADERONLY
FROM DISK = 'C:\Backups\FoodDelivery\FoodDeliveryDB_Full_20260327.bak';

RESTORE FILELISTONLY
FROM DISK = 'C:\Backups\FoodDelivery\FoodDeliveryDB_Full_20260327.bak';
GO


/* ------------------------------------------------------------------
   21. DIFFERENTIAL BACKUP — ФАЙЛЫН ХЭМЖЭЭ ХАРЬЦУУЛАЛТ
   ------------------------------------------------------------------ */

PRINT '=== 21. DIFFERENTIAL BACKUP ===';

-- Зарим өгөгдөл нэмж өөрчлөлт үүсгэх
USE FoodDeliveryDB;
INSERT INTO Reviews (user_id, restaurant_id, rating, comment)
VALUES (3, 2, 5, N'Шинэ сэтгэгдэл — Differential backup тест');
UPDATE Menu_Items SET price = price * 1.02 WHERE restaurant_id = 2;
GO

USE master;
GO

-- Differential Backup
BACKUP DATABASE FoodDeliveryDB
TO DISK = 'C:\Backups\FoodDelivery\FoodDeliveryDB_Diff_20260327.bak'
WITH
    DIFFERENTIAL,
    NAME        = N'FoodDeliveryDB — Differential Backup',
    DESCRIPTION = N'Өдөр бүрийн өөрчлөлтийн нөөцлөлт',
    COMPRESSION,
    CHECKSUM,
    STATS = 10;
GO

PRINT N'✓ Differential Backup дууслаа';

-- Файлын хэмжээ харьцуулалт
PRINT '--- Full vs Differential файлын хэмжээ ---';
SELECT
    database_name,
    backup_type,
    CASE backup_type
        WHEN 'D' THEN 'Full Backup'
        WHEN 'I' THEN 'Differential'
        WHEN 'L' THEN 'Log Backup'
    END AS BackupTypeName,
    backup_start_date,
    backup_finish_date,
    CAST(backup_size/1024.0/1024.0 AS DECIMAL(10,2))          AS BackupSizeMB,
    CAST(compressed_backup_size/1024.0/1024.0 AS DECIMAL(10,2)) AS CompressedSizeMB,
    CAST((1 - compressed_backup_size*1.0/backup_size)*100 AS DECIMAL(5,1)) AS CompressionPct
FROM msdb.dbo.backupset
WHERE database_name = 'FoodDeliveryDB'
ORDER BY backup_start_date DESC;
GO


/* ------------------------------------------------------------------
   22. TRANSACTION LOG BACKUP (FULL RECOVERY MODEL)
   ------------------------------------------------------------------ */

PRINT '=== 22. TRANSACTION LOG BACKUP ===';

-- Мэдээлэл өөрчилж log үүсгэх
USE FoodDeliveryDB;
UPDATE Orders SET status = N'Баталгаажсан' WHERE order_id = 4;
INSERT INTO Reviews (user_id, restaurant_id, rating, comment)
VALUES (6, 3, 4, N'Log backup тест — сэтгэгдэл');
GO

USE master;
GO

-- Log Backup
BACKUP LOG FoodDeliveryDB
TO DISK = 'C:\Backups\FoodDelivery\FoodDeliveryDB_Log_20260327_1.trn'
WITH
    NAME        = N'FoodDeliveryDB — Transaction Log Backup 1',
    COMPRESSION,
    STATS = 10;
GO

PRINT N'✓ Transaction Log Backup дууслаа';

-- Log backup мэдээлэл
SELECT
    b.database_name,
    CASE b.backup_type WHEN 'L' THEN 'Log' WHEN 'D' THEN 'Full' WHEN 'I' THEN 'Diff' END AS Type,
    b.backup_start_date,
    b.first_lsn,
    b.last_lsn,
    CAST(b.backup_size/1024.0 AS DECIMAL(10,2)) AS SizeKB
FROM msdb.dbo.backupset b
WHERE b.database_name = 'FoodDeliveryDB'
ORDER BY b.backup_start_date;
GO


/* ------------------------------------------------------------------
   23. POINT-IN-TIME RECOVERY — STOPAT
   ------------------------------------------------------------------ */

PRINT '=== 23. POINT-IN-TIME RECOVERY (STOPAT) ===';

/*
   STOPAT ашиглан тодорхой цаг хүртэлх өгөгдлийг сэргээх.

   АНХААР: Энэ командууд FoodDeliveryDB-г offline болгоно!
   Туршилт хийхэд тусдаа орчинд ажиллуулна.
   Доорх нь бичгийн тайлбар + RESTORE командын бүтэц.

   АЛХАМ 1: Full Backup сэргээх (NORECOVERY = дараа нь нэмэлт сэргээлт хийнэ)
*/

PRINT N'--- RESTORE командын бүтэц (offline орчинд ажиллуулна) ---';
PRINT N'
-- Алхам 1: Full backup сэргээх
RESTORE DATABASE FoodDeliveryDB
FROM DISK = ''C:\Backups\FoodDelivery\FoodDeliveryDB_Full_20260327.bak''
WITH NORECOVERY, REPLACE,
     MOVE ''FoodDeliveryDB_Data'' TO ''C:\Program Files\Microsoft SQL Server\MSSQL15.MSSQLSERVER\MSSQL\DATA\FoodDeliveryDB.mdf'',
     MOVE ''FoodDeliveryDB_Log''  TO ''C:\Program Files\Microsoft SQL Server\MSSQL15.MSSQLSERVER\MSSQL\DATA\FoodDeliveryDB.ldf'';

-- Алхам 2: Differential backup сэргээх
RESTORE DATABASE FoodDeliveryDB
FROM DISK = ''C:\Backups\FoodDelivery\FoodDeliveryDB_Diff_20260327.bak''
WITH NORECOVERY;

-- Алхам 3: Log backup + STOPAT — яг 2026-03-27 14:30:00 хүртэл сэргээх
RESTORE LOG FoodDeliveryDB
FROM DISK = ''C:\Backups\FoodDelivery\FoodDeliveryDB_Log_20260327_1.trn''
WITH RECOVERY,
     STOPAT = ''2026-03-27 14:30:00'';
';

-- Backup chains шалгах (STOPAT-ийн өмнө хамгийн сүүлийн backup олох)
SELECT TOP 5
    database_name,
    CASE backup_type
        WHEN 'D' THEN 'Full'
        WHEN 'I' THEN 'Differential'
        WHEN 'L' THEN 'Log'
    END AS BackupType,
    CONVERT(NVARCHAR,backup_start_date,120)  AS StartTime,
    CONVERT(NVARCHAR,backup_finish_date,120) AS FinishTime,
    first_lsn,
    last_lsn
FROM msdb.dbo.backupset
WHERE database_name = 'FoodDeliveryDB'
ORDER BY backup_start_date DESC;
GO


/* ------------------------------------------------------------------
   24. DATABASE SNAPSHOT
   ------------------------------------------------------------------ */

PRINT '=== 24. DATABASE SNAPSHOT ===';

USE FoodDeliveryDB;
GO

-- Snapshot үүсгэхийн өмнөх өгөгдөл
PRINT '--- Snapshot үүсгэхийн өмнө ---';
SELECT order_id, status, total_amount FROM Orders ORDER BY order_id;

USE master;
GO

-- Snapshot үүсгэх
IF EXISTS (SELECT name FROM sys.databases WHERE name = 'FoodDeliveryDB_Snap')
    DROP DATABASE FoodDeliveryDB_Snap;
GO

CREATE DATABASE FoodDeliveryDB_Snap
ON (
    NAME     = 'FoodDeliveryDB_Data',
    FILENAME = 'C:\Snapshots\FoodDeliveryDB_Snap_20260327.ss'
)
AS SNAPSHOT OF FoodDeliveryDB;
GO

PRINT N'✓ Database Snapshot үүслээ: FoodDeliveryDB_Snap';

-- Snapshot-оос унших
PRINT '--- Snapshot-оос уншиж байна ---';
SELECT order_id, status, total_amount
FROM FoodDeliveryDB_Snap.dbo.Orders
ORDER BY order_id;

-- Өгөгдөл өөрчлөх (snapshot-д нөлөөлөхгүй)
USE FoodDeliveryDB;
DELETE FROM Reviews WHERE comment LIKE N'%тест%';
UPDATE Orders SET status = N'Цуцлагдсан' WHERE order_id = 8;
PRINT N'✓ Зарим өгөгдлийг өөрчиллөө (Orders, Reviews)';
GO

-- Snapshot-с эх DB-г сэргээх
PRINT '--- Snapshot-с сэргээж байна ---';
USE master;
RESTORE DATABASE FoodDeliveryDB
FROM DATABASE_SNAPSHOT = 'FoodDeliveryDB_Snap';
GO

PRINT N'✓ Snapshot-с сэргээлт дууслаа';

-- Сэргэсэн өгөгдлийг шалгах
USE FoodDeliveryDB;
SELECT order_id, status, total_amount FROM Orders ORDER BY order_id;
GO

-- Snapshot устгах
USE master;
DROP DATABASE FoodDeliveryDB_Snap;
PRINT N'✓ Snapshot устгагдлаа';
GO


/* ------------------------------------------------------------------
   25. SQL SERVER AGENT JOB — АВТОМАТ НӨӨЦЛӨЛТ
   ------------------------------------------------------------------ */

PRINT '=== 25. SQL SERVER AGENT JOB ===';

USE msdb;
GO

-- Хуучин ажил устгах
IF EXISTS (SELECT job_id FROM msdb.dbo.sysjobs WHERE name = N'FoodDelivery_AutoBackup')
    EXEC sp_delete_job @job_name = N'FoodDelivery_AutoBackup', @delete_unused_schedule = 1;
GO

-- Operator үүсгэх (алдааны мэдэгдэл илгээх)
IF NOT EXISTS (SELECT name FROM msdb.dbo.sysoperators WHERE name = N'DBA_Operator')
    EXEC msdb.dbo.sp_add_operator
        @name       = N'DBA_Operator',
        @enabled    = 1,
        @email_address = N'dba@fooddelivery.mn';
GO

-- Agent Job үүсгэх
EXEC msdb.dbo.sp_add_job
    @job_name               = N'FoodDelivery_AutoBackup',
    @description            = N'FoodDeliveryDB автомат нөөцлөлтийн ажил — Full (Ням), Diff (Даваа-Бямба)',
    @enabled                = 1,
    @notify_level_eventlog  = 2,   -- Алдаа гарвал Event Log-д бичнэ
    @notify_level_email     = 2,   -- Алдаа гарвал имэйл илгээнэ
    @notify_email_operator_name = N'DBA_Operator';
GO

-- Алхам 1: Full Backup (Ням гарагт ажиллана)
EXEC msdb.dbo.sp_add_jobstep
    @job_name    = N'FoodDelivery_AutoBackup',
    @step_name   = N'Full Backup',
    @step_id     = 1,
    @on_success_action = 3,   -- Дараагийн алхам руу
    @on_fail_action    = 2,   -- Ажлыг зогсоох
    @command     = N'
DECLARE @path NVARCHAR(300) =
    ''C:\Backups\FoodDelivery\Full_'' + REPLACE(CONVERT(NVARCHAR,GETDATE(),112),''-'','''') + ''.bak'';
BACKUP DATABASE FoodDeliveryDB
TO DISK = @path
WITH COMPRESSION, CHECKSUM, STATS=10,
     NAME = ''FoodDeliveryDB Auto Full Backup'';
PRINT ''Full Backup дууслаа: '' + @path;
';
GO

-- Алхам 2: Differential Backup (Даваа-Бямба гарагт)
EXEC msdb.dbo.sp_add_jobstep
    @job_name    = N'FoodDelivery_AutoBackup',
    @step_name   = N'Differential Backup',
    @step_id     = 2,
    @on_success_action = 3,
    @on_fail_action    = 2,
    @command     = N'
DECLARE @path NVARCHAR(300) =
    ''C:\Backups\FoodDelivery\Diff_'' + REPLACE(CONVERT(NVARCHAR,GETDATE(),112),''-'','''') + ''.bak'';
BACKUP DATABASE FoodDeliveryDB
TO DISK = @path
WITH DIFFERENTIAL, COMPRESSION, CHECKSUM, STATS=10,
     NAME = ''FoodDeliveryDB Auto Differential Backup'';
PRINT ''Differential Backup дууслаа: '' + @path;
';
GO

-- Алхам 3: Transaction Log Backup (3 цаг тутамд)
EXEC msdb.dbo.sp_add_jobstep
    @job_name    = N'FoodDelivery_AutoBackup',
    @step_name   = N'Log Backup',
    @step_id     = 3,
    @on_success_action = 1,   -- Амжилттай дуусгах
    @on_fail_action    = 2,
    @command     = N'
DECLARE @path NVARCHAR(300) =
    ''C:\Backups\FoodDelivery\Log_'' + REPLACE(REPLACE(CONVERT(NVARCHAR,GETDATE(),120),'':'',''''),'' '',''_'') + ''.trn'';
BACKUP LOG FoodDeliveryDB
TO DISK = @path
WITH COMPRESSION, STATS=10,
     NAME = ''FoodDeliveryDB Auto Log Backup'';
PRINT ''Log Backup дууслаа: '' + @path;
';
GO

-- Цагийн хуваарь 1: Ням гараг 02:00 → Full Backup
EXEC msdb.dbo.sp_add_schedule
    @schedule_name       = N'Weekly_Sunday_Full',
    @freq_type           = 8,       -- Долоо хоногт
    @freq_interval       = 1,       -- Ням гараг (1=Ням, 2=Даваа...)
    @freq_recurrence_factor = 1,
    @active_start_time   = 20000;   -- 02:00:00
GO

-- Цагийн хуваарь 2: Даваа-Бямба 03:00 → Differential
EXEC msdb.dbo.sp_add_schedule
    @schedule_name       = N'Daily_Weekday_Diff',
    @freq_type           = 8,
    @freq_interval       = 62,      -- Даваа(2)+Мягмар(4)+Лхагва(8)+Пүрэв(16)+Баасан(32)=62
    @freq_recurrence_factor = 1,
    @active_start_time   = 30000;   -- 03:00:00
GO

-- Хуваарийг Job-д холбох
EXEC msdb.dbo.sp_attach_schedule
    @job_name      = N'FoodDelivery_AutoBackup',
    @schedule_name = N'Weekly_Sunday_Full';

EXEC msdb.dbo.sp_attach_schedule
    @job_name      = N'FoodDelivery_AutoBackup',
    @schedule_name = N'Daily_Weekday_Diff';
GO

-- Job-ийг SQL Server Agent-д бүртгэх
EXEC msdb.dbo.sp_add_jobserver
    @job_name = N'FoodDelivery_AutoBackup';
GO

PRINT N'✓ SQL Server Agent Job амжилттай үүслээ';

-- Job-ийн дэлгэрэнгүй шалгах
SELECT
    j.name          AS JobName,
    j.description,
    j.enabled,
    s.name          AS ScheduleName,
    CASE s.freq_type
        WHEN 4 THEN N'Өдөр бүр'
        WHEN 8 THEN N'Долоо хоногт'
    END AS Frequency,
    STUFF('',1,0,
        CASE WHEN s.freq_interval & 1  > 0 THEN N'Ням,'  ELSE '' END +
        CASE WHEN s.freq_interval & 2  > 0 THEN N'Даваа,' ELSE '' END +
        CASE WHEN s.freq_interval & 4  > 0 THEN N'Мягмар,' ELSE '' END +
        CASE WHEN s.freq_interval & 8  > 0 THEN N'Лхагва,' ELSE '' END +
        CASE WHEN s.freq_interval & 16 > 0 THEN N'Пүрэв,' ELSE '' END +
        CASE WHEN s.freq_interval & 32 > 0 THEN N'Баасан,' ELSE '' END +
        CASE WHEN s.freq_interval & 64 > 0 THEN N'Бямба,' ELSE '' END
    ) AS Days,
    RIGHT('00'+CAST(s.active_start_time/10000 AS NVARCHAR),2)+':'+
    RIGHT('00'+CAST((s.active_start_time%10000)/100 AS NVARCHAR),2) AS StartTime
FROM msdb.dbo.sysjobs j
JOIN msdb.dbo.sysjobschedules js ON j.job_id = js.job_id
JOIN msdb.dbo.sysschedules s     ON js.schedule_id = s.schedule_id
WHERE j.name = N'FoodDelivery_AutoBackup';

-- Backup түүх харах
SELECT TOP 10
    j.name AS JobName,
    h.step_name,
    CASE h.run_status
        WHEN 1 THEN N'✓ Амжилттай'
        WHEN 0 THEN N'✗ Амжилтгүй'
        WHEN 4 THEN N'⏸ Зогсоосон'
    END AS Status,
    msdb.dbo.agent_datetime(h.run_date, h.run_time) AS RunTime,
    h.message
FROM msdb.dbo.sysjobhistory h
JOIN msdb.dbo.sysjobs j ON h.job_id = j.job_id
WHERE j.name = N'FoodDelivery_AutoBackup'
ORDER BY h.run_date DESC, h.run_time DESC;
GO

USE FoodDeliveryDB;
GO
PRINT '=== LAB 5 ДУУСЛАА ===';
