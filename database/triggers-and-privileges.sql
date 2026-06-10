USE FeedbackSystem;
GO

/*
  SQL Server does not support the SQL standard CREATE ASSERTION statement.
  In SQL Server, assertion-style rules are usually implemented with CHECK
  constraints, UNIQUE constraints, FOREIGN KEY constraints, and triggers.
*/

IF COL_LENGTH('dbo.Feeds', 'q1') IS NOT NULL
BEGIN
  IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = 'CK_Feeds_Q1_Range')
    ALTER TABLE dbo.Feeds ADD CONSTRAINT CK_Feeds_Q1_Range CHECK (q1 BETWEEN 1 AND 5);

  IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = 'CK_Feeds_Q2_Range')
    ALTER TABLE dbo.Feeds ADD CONSTRAINT CK_Feeds_Q2_Range CHECK (q2 BETWEEN 1 AND 5);

  IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = 'CK_Feeds_Q3_Range')
    ALTER TABLE dbo.Feeds ADD CONSTRAINT CK_Feeds_Q3_Range CHECK (q3 BETWEEN 1 AND 5);

  IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = 'CK_Feeds_Q4_Range')
    ALTER TABLE dbo.Feeds ADD CONSTRAINT CK_Feeds_Q4_Range CHECK (q4 BETWEEN 1 AND 5);

  IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = 'CK_Feeds_Q5_Range')
    ALTER TABLE dbo.Feeds ADD CONSTRAINT CK_Feeds_Q5_Range CHECK (q5 BETWEEN 1 AND 5);

  IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = 'CK_Feeds_Q6_Range')
    ALTER TABLE dbo.Feeds ADD CONSTRAINT CK_Feeds_Q6_Range CHECK (q6 BETWEEN 1 AND 5);

  IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = 'CK_Feeds_Q7_Range')
    ALTER TABLE dbo.Feeds ADD CONSTRAINT CK_Feeds_Q7_Range CHECK (q7 BETWEEN 1 AND 5);

  IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = 'CK_Feeds_Q8_Range')
    ALTER TABLE dbo.Feeds ADD CONSTRAINT CK_Feeds_Q8_Range CHECK (q8 BETWEEN 1 AND 5);

  IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = 'CK_Feeds_Q9_Range')
    ALTER TABLE dbo.Feeds ADD CONSTRAINT CK_Feeds_Q9_Range CHECK (q9 BETWEEN 1 AND 5);

  IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = 'CK_Feeds_Q10_Range')
    ALTER TABLE dbo.Feeds ADD CONSTRAINT CK_Feeds_Q10_Range CHECK (q10 BETWEEN 1 AND 5);

  IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = 'CK_Feeds_Total_Range')
    ALTER TABLE dbo.Feeds ADD CONSTRAINT CK_Feeds_Total_Range CHECK (total BETWEEN 10 AND 50);

  IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = 'CK_Feeds_Percentage_Range')
    ALTER TABLE dbo.Feeds ADD CONSTRAINT CK_Feeds_Percentage_Range CHECK (percentage BETWEEN 20 AND 100);
END;
GO

IF OBJECT_ID('dbo.FeedbackAudit', 'U') IS NULL
CREATE TABLE dbo.FeedbackAudit (
  id INT IDENTITY(1,1) NOT NULL PRIMARY KEY,
  feedId INT NOT NULL,
  facultyId NVARCHAR(255) NOT NULL,
  subject NVARCHAR(255) NOT NULL,
  roll INT NOT NULL,
  actionType NVARCHAR(20) NOT NULL,
  actionAt DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME(),
  CONSTRAINT FK_FeedbackAudit_Feeds
    FOREIGN KEY (feedId) REFERENCES dbo.Feeds(id)
);
GO

IF OBJECT_ID('dbo.FeedbackAudit', 'U') IS NOT NULL
AND NOT EXISTS (
  SELECT 1
  FROM sys.foreign_keys
  WHERE name = 'FK_FeedbackAudit_Feeds'
)
BEGIN
  ALTER TABLE dbo.FeedbackAudit
  ADD CONSTRAINT FK_FeedbackAudit_Feeds
  FOREIGN KEY (feedId) REFERENCES dbo.Feeds(id);
END;
GO


IF OBJECT_ID('dbo.AdminAudit', 'U') IS NULL
CREATE TABLE dbo.AdminAudit (
  id INT IDENTITY(1,1) NOT NULL PRIMARY KEY,
  adminId NVARCHAR(255) NOT NULL,
  actionType NVARCHAR(50) NOT NULL,
  tableName NVARCHAR(100) NOT NULL,
  recordId NVARCHAR(255) NULL,
  description NVARCHAR(1000) NULL,
  actionAt DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME()
);
GO
CREATE OR ALTER TRIGGER dbo.trg_Feeds_AfterInsert
ON dbo.Feeds
AFTER INSERT
AS
BEGIN
  SET NOCOUNT ON;

  INSERT INTO dbo.FeedbackAudit (feedId, facultyId, subject, roll, actionType)
  SELECT id, facultyId, subject, roll, 'INSERT'
  FROM inserted;
END;
GO

CREATE OR ALTER TRIGGER dbo.trg_Feeds_ValidateScore
ON dbo.Feeds
AFTER INSERT, UPDATE
AS
BEGIN
  SET NOCOUNT ON;

  IF EXISTS (
    SELECT 1
    FROM inserted
    WHERE total <> q1 + q2 + q3 + q4 + q5 + q6 + q7 + q8 + q9 + q10
       OR percentage <> CAST(((q1 + q2 + q3 + q4 + q5 + q6 + q7 + q8 + q9 + q10) * 100.0 / 50.0) AS DECIMAL(5,2))
  )
  BEGIN
    ROLLBACK TRANSACTION;
    THROW 50001, 'Invalid feedback total or percentage.', 1;
  END;
END;
GO

/*
  Database user privilege example.
  Run the CREATE LOGIN command from the master database if the login does not exist.
*/


USE master;
GO

IF NOT EXISTS (
  SELECT 1
  FROM sys.sql_logins
  WHERE name = 'feedback_app_user'
)
BEGIN
  CREATE LOGIN feedback_app_user
  WITH PASSWORD = 'ChangeThisDemoPassword!123'; -- Change before real use
END;
GO

USE FeedbackSystem;
GO

IF NOT EXISTS (
  SELECT 1
  FROM sys.database_principals
  WHERE name = 'feedback_app_user'
)
BEGIN
  CREATE USER feedback_app_user
  FOR LOGIN feedback_app_user;
END;
GO


GRANT SELECT, INSERT, UPDATE, DELETE ON dbo.Faculty TO feedback_app_user;
GRANT SELECT, INSERT, UPDATE, DELETE ON dbo.Feeds TO feedback_app_user;
GRANT SELECT, INSERT, UPDATE, DELETE ON dbo.Comments TO feedback_app_user;
GRANT SELECT ON dbo.Questions TO feedback_app_user;
GRANT SELECT ON dbo.Admins TO feedback_app_user;
GO

-- To remove extra permissions later:
-- REVOKE SELECT, INSERT, UPDATE, DELETE ON dbo.Feeds FROM feedback_app_user;



