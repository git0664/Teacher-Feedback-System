IF DB_ID('FeedbackSystem') IS NULL
BEGIN
  CREATE DATABASE FeedbackSystem;
END;
GO

USE FeedbackSystem;
GO

IF OBJECT_ID('dbo.Admins', 'U') IS NULL
CREATE TABLE dbo.Admins (
  aid NVARCHAR(255) NOT NULL PRIMARY KEY,
  name NVARCHAR(255) NOT NULL,
  passwordHash NVARCHAR(255) NOT NULL
);
GO

IF OBJECT_ID('dbo.Faculty', 'U') IS NULL
CREATE TABLE dbo.Faculty (
  id INT IDENTITY(1,1) NOT NULL PRIMARY KEY,
  facultyId NVARCHAR(255) NOT NULL UNIQUE,
  name NVARCHAR(255) NOT NULL,
  subject1 NVARCHAR(255) NOT NULL,
  subject2 NVARCHAR(255) NOT NULL
);
GO

IF OBJECT_ID('dbo.Questions', 'U') IS NULL
CREATE TABLE dbo.Questions (
  id INT IDENTITY(1,1) NOT NULL PRIMARY KEY,
  q1 NVARCHAR(255) NOT NULL,
  q2 NVARCHAR(255) NOT NULL,
  q3 NVARCHAR(255) NOT NULL,
  q4 NVARCHAR(255) NOT NULL,
  q5 NVARCHAR(255) NOT NULL,
  q6 NVARCHAR(255) NOT NULL,
  q7 NVARCHAR(255) NOT NULL,
  q8 NVARCHAR(255) NOT NULL,
  q9 NVARCHAR(255) NOT NULL,
  q10 NVARCHAR(255) NOT NULL
);
GO

IF OBJECT_ID('dbo.Feeds', 'U') IS NULL
CREATE TABLE dbo.Feeds (
  id INT IDENTITY(1,1) NOT NULL PRIMARY KEY,
  facultyId NVARCHAR(255) NOT NULL,
  facultyName NVARCHAR(255) NOT NULL,
  subject NVARCHAR(255) NOT NULL,
  q1 INT NOT NULL,
  q2 INT NOT NULL,
  q3 INT NOT NULL,
  q4 INT NOT NULL,
  q5 INT NOT NULL,
  q6 INT NOT NULL,
  q7 INT NOT NULL,
  q8 INT NOT NULL,
  q9 INT NOT NULL,
  q10 INT NOT NULL,
  total INT NOT NULL,
  percentage DECIMAL(5,2) NOT NULL,
  roll INT NOT NULL,
  createdAt DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME(),
  CONSTRAINT UQ_Feeds_RollFacultySubject UNIQUE (roll, facultyId, subject),
  CONSTRAINT FK_Feeds_Faculty FOREIGN KEY (facultyId) REFERENCES dbo.Faculty(facultyId) ON DELETE CASCADE
);
GO

IF OBJECT_ID('dbo.Comments', 'U') IS NULL
CREATE TABLE dbo.Comments (
  id INT IDENTITY(1,1) NOT NULL PRIMARY KEY,
  facultyId NVARCHAR(255) NOT NULL,
  subject NVARCHAR(255) NOT NULL,
  roll INT NOT NULL,
  comment NVARCHAR(1000) NOT NULL,
  createdAt DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME(),
  CONSTRAINT FK_Comments_Faculty FOREIGN KEY (facultyId) REFERENCES dbo.Faculty(facultyId) ON DELETE CASCADE
);
GO

IF NOT EXISTS (SELECT 1 FROM dbo.Admins WHERE aid = 'admin')
INSERT INTO dbo.Admins (aid, name, passwordHash)
VALUES ('admin', 'Admin User', 'd033e22ae348aeb5660fc2140aec35850c4da997');
GO

/*IF NOT EXISTS (SELECT 1 FROM dbo.Admins WHERE aid = 'ashish')
INSERT INTO dbo.Admins (aid, name, passwordHash)
VALUES ('ashish', 'Tech Vegan', '40bd001563085fc35165329ea1ff5c5ecbdbbeef');
GO

IF NOT EXISTS (SELECT 1 FROM dbo.Faculty WHERE facultyId = '5fffefc28686f')
INSERT INTO dbo.Faculty (facultyId, name, subject1, subject2)
VALUES ('5fffefc28686f', 'Ashish Vegan', 'PHP', 'JAVA');
GO*/

IF NOT EXISTS (SELECT 1 FROM dbo.Questions WHERE id = 1)
INSERT INTO dbo.Questions (q1, q2, q3, q4, q5, q6, q7, q8, q9, q10)
VALUES (
  'Description of course objectives & assignments',
  'Communication of ideas & information',
  'Expression of expectations for performance',
  'Availability to assist students in or out of class',
  'Respect or concern for students',
  'Stimulation of interest in course',
  'Facilitation of learning',
  'Enthusiasm for the subject',
  'Encourage students to think independently, creatively & critically',
  'Overall rating'
);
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
