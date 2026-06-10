USE FeedbackSystem;
GO

/*
  SQL upgrade phase 1
  - Adds normalized subject tables without breaking the current app.
  - Adds indexes for duplicate checks and reports.
  - Adds report/dashboard views for the future frontend.
  - Adds stored procedures with SQL Server transaction rollback.
*/

IF OBJECT_ID('dbo.Subjects', 'U') IS NULL
CREATE TABLE dbo.Subjects (
  id INT IDENTITY(1,1) NOT NULL PRIMARY KEY,
  subjectName NVARCHAR(255) NOT NULL,
  createdAt DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME(),
  CONSTRAINT UQ_Subjects_SubjectName UNIQUE (subjectName)
);
GO

IF OBJECT_ID('dbo.FacultySubjects', 'U') IS NULL
CREATE TABLE dbo.FacultySubjects (
  id INT IDENTITY(1,1) NOT NULL PRIMARY KEY,
  facultyId NVARCHAR(255) NOT NULL,
  subjectId INT NOT NULL,
  createdAt DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME(),
  CONSTRAINT UQ_FacultySubjects_FacultySubject UNIQUE (facultyId, subjectId),
  CONSTRAINT FK_FacultySubjects_Faculty
    FOREIGN KEY (facultyId) REFERENCES dbo.Faculty(facultyId) ON DELETE CASCADE,
  CONSTRAINT FK_FacultySubjects_Subjects
    FOREIGN KEY (subjectId) REFERENCES dbo.Subjects(id) ON DELETE CASCADE
);
GO

INSERT INTO dbo.Subjects (subjectName)
SELECT DISTINCT subjectName
FROM (
  SELECT LTRIM(RTRIM(subject1)) AS subjectName FROM dbo.Faculty
  UNION
  SELECT LTRIM(RTRIM(subject2)) AS subjectName FROM dbo.Faculty
) AS sourceSubjects
WHERE subjectName <> ''
AND NOT EXISTS (
  SELECT 1
  FROM dbo.Subjects AS existing
  WHERE existing.subjectName = sourceSubjects.subjectName
);
GO

INSERT INTO dbo.FacultySubjects (facultyId, subjectId)
SELECT faculty.facultyId, subjects.id
FROM dbo.Faculty AS faculty
CROSS APPLY (
  VALUES (LTRIM(RTRIM(faculty.subject1))), (LTRIM(RTRIM(faculty.subject2)))
) AS facultySubject(subjectName)
INNER JOIN dbo.Subjects AS subjects
  ON subjects.subjectName = facultySubject.subjectName
WHERE facultySubject.subjectName <> ''
AND NOT EXISTS (
  SELECT 1
  FROM dbo.FacultySubjects AS existing
  WHERE existing.facultyId = faculty.facultyId
    AND existing.subjectId = subjects.id
);
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_Feeds_FacultySubject' AND object_id = OBJECT_ID('dbo.Feeds'))
  CREATE INDEX IX_Feeds_FacultySubject ON dbo.Feeds (facultyId, subject) INCLUDE (total, percentage, createdAt);
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_Feeds_CreatedAt' AND object_id = OBJECT_ID('dbo.Feeds'))
  CREATE INDEX IX_Feeds_CreatedAt ON dbo.Feeds (createdAt);
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_Comments_FacultySubject' AND object_id = OBJECT_ID('dbo.Comments'))
  CREATE INDEX IX_Comments_FacultySubject ON dbo.Comments (facultyId, subject) INCLUDE (roll, comment, createdAt);
GO

IF OBJECT_ID('dbo.FeedbackAudit', 'U') IS NOT NULL
AND NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_FeedbackAudit_ActionAt' AND object_id = OBJECT_ID('dbo.FeedbackAudit'))
  CREATE INDEX IX_FeedbackAudit_ActionAt ON dbo.FeedbackAudit (actionAt);
GO

CREATE OR ALTER VIEW dbo.vw_FacultySubjects
AS
SELECT
  faculty.id AS facultyDbId,
  faculty.facultyId,
  faculty.name AS facultyName,
  subjects.id AS subjectId,
  subjects.subjectName
FROM dbo.Faculty AS faculty
INNER JOIN dbo.FacultySubjects AS facultySubjects
  ON facultySubjects.facultyId = faculty.facultyId
INNER JOIN dbo.Subjects AS subjects
  ON subjects.id = facultySubjects.subjectId;
GO

CREATE OR ALTER VIEW dbo.vw_FeedbackAnswerRows
AS
SELECT
  feeds.id AS feedId,
  feeds.facultyId,
  feeds.facultyName,
  feeds.subject,
  feeds.roll,
  feeds.createdAt,
  answerRows.questionNumber,
  answerRows.questionText,
  answerRows.score
FROM dbo.Feeds AS feeds
CROSS JOIN (
  SELECT TOP 1 *
  FROM dbo.Questions
  ORDER BY id
) AS questions
CROSS APPLY (
  VALUES
    (1, questions.q1, feeds.q1),
    (2, questions.q2, feeds.q2),
    (3, questions.q3, feeds.q3),
    (4, questions.q4, feeds.q4),
    (5, questions.q5, feeds.q5),
    (6, questions.q6, feeds.q6),
    (7, questions.q7, feeds.q7),
    (8, questions.q8, feeds.q8),
    (9, questions.q9, feeds.q9),
    (10, questions.q10, feeds.q10)
) AS answerRows(questionNumber, questionText, score);
GO

CREATE OR ALTER VIEW dbo.vw_FacultyFeedbackSummary
AS
SELECT
  feeds.facultyId,
  MAX(feeds.facultyName) AS facultyName,
  feeds.subject,
  COUNT(*) AS studentCount,
  CAST(AVG(CAST(feeds.total AS DECIMAL(10,2))) AS DECIMAL(10,2)) AS averageTotal,
  CAST(AVG(feeds.percentage) AS DECIMAL(10,2)) AS averagePercentage,
  MIN(feeds.createdAt) AS firstFeedbackAt,
  MAX(feeds.createdAt) AS latestFeedbackAt
FROM dbo.Feeds AS feeds
GROUP BY feeds.facultyId, feeds.subject;
GO

CREATE OR ALTER PROCEDURE dbo.sp_GetDashboardStats
AS
BEGIN
  SET NOCOUNT ON;

  SELECT
    (SELECT COUNT(*) FROM dbo.Faculty) AS facultyCount,
    (SELECT COUNT(*) FROM dbo.Subjects) AS subjectCount,
    (SELECT COUNT(*) FROM dbo.Feeds) AS feedbackCount,
    (SELECT COUNT(*) FROM dbo.Comments) AS commentCount,
    COALESCE((SELECT CAST(AVG(percentage) AS DECIMAL(10,2)) FROM dbo.Feeds), 0) AS averagePercentage;

  SELECT TOP 5
    facultyName,
    subject,
    studentCount,
    averagePercentage
  FROM dbo.vw_FacultyFeedbackSummary
  ORDER BY averagePercentage DESC, studentCount DESC;

  SELECT TOP 10
    adminId,
    actionType,
    tableName,
    recordId,
    description,
    actionAt
  FROM dbo.AdminAudit
  ORDER BY actionAt DESC;
END;
GO

CREATE OR ALTER PROCEDURE dbo.sp_GetFacultyReport
  @facultyId NVARCHAR(255),
  @subject NVARCHAR(255)
AS
BEGIN
  SET NOCOUNT ON;

  SELECT
    facultyId,
    facultyName,
    subject,
    studentCount,
    averageTotal,
    averagePercentage,
    firstFeedbackAt,
    latestFeedbackAt
  FROM dbo.vw_FacultyFeedbackSummary
  WHERE facultyId = @facultyId
    AND subject = @subject;

  SELECT
    questionNumber,
    MAX(questionText) AS questionText,
    SUM(score) AS totalScore,
    CAST(AVG(CAST(score AS DECIMAL(10,2))) AS DECIMAL(10,2)) AS averageScore
  FROM dbo.vw_FeedbackAnswerRows
  WHERE facultyId = @facultyId
    AND subject = @subject
  GROUP BY questionNumber
  ORDER BY questionNumber;

  SELECT
    roll,
    comment,
    createdAt
  FROM dbo.Comments
  WHERE facultyId = @facultyId
    AND subject = @subject
  ORDER BY createdAt DESC, id DESC;
END;
GO

CREATE OR ALTER PROCEDURE dbo.sp_AddFaculty
  @adminId NVARCHAR(255),
  @facultyId NVARCHAR(255),
  @name NVARCHAR(255),
  @subject1 NVARCHAR(255),
  @subject2 NVARCHAR(255)
AS
BEGIN
  SET NOCOUNT ON;
  SET XACT_ABORT ON;

  DECLARE @insertedFaculty TABLE (id INT);

  BEGIN TRY
    BEGIN TRANSACTION;

    INSERT INTO dbo.Faculty (facultyId, name, subject1, subject2)
    OUTPUT INSERTED.id INTO @insertedFaculty
    VALUES (@facultyId, @name, @subject1, @subject2);

    INSERT INTO dbo.Subjects (subjectName)
    SELECT subjectName
    FROM (
      VALUES (LTRIM(RTRIM(@subject1))), (LTRIM(RTRIM(@subject2)))
    ) AS newSubjects(subjectName)
    WHERE subjectName <> ''
    AND NOT EXISTS (
      SELECT 1
      FROM dbo.Subjects AS existing
      WHERE existing.subjectName = newSubjects.subjectName
    );

    INSERT INTO dbo.FacultySubjects (facultyId, subjectId)
    SELECT @facultyId, subjects.id
    FROM dbo.Subjects AS subjects
    WHERE subjects.subjectName IN (LTRIM(RTRIM(@subject1)), LTRIM(RTRIM(@subject2)))
    AND NOT EXISTS (
      SELECT 1
      FROM dbo.FacultySubjects AS existing
      WHERE existing.facultyId = @facultyId
        AND existing.subjectId = subjects.id
    );

    INSERT INTO dbo.AdminAudit (adminId, actionType, tableName, recordId, description)
    SELECT
      @adminId,
      'INSERT',
      'Faculty',
      CAST(id AS NVARCHAR(255)),
      CONCAT('Added faculty ', @name, ' with subjects ', @subject1, ', ', @subject2)
    FROM @insertedFaculty;

    COMMIT TRANSACTION;

    SELECT id FROM @insertedFaculty;
  END TRY
  BEGIN CATCH
    IF @@TRANCOUNT > 0
      ROLLBACK TRANSACTION;

    THROW;
  END CATCH;
END;
GO

CREATE OR ALTER PROCEDURE dbo.sp_DeleteFaculty
  @adminId NVARCHAR(255),
  @id INT
AS
BEGIN
  SET NOCOUNT ON;
  SET XACT_ABORT ON;

  DECLARE @facultyId NVARCHAR(255);
  DECLARE @name NVARCHAR(255);
  DECLARE @subject1 NVARCHAR(255);
  DECLARE @subject2 NVARCHAR(255);

  BEGIN TRY
    BEGIN TRANSACTION;

    SELECT
      @facultyId = facultyId,
      @name = name,
      @subject1 = subject1,
      @subject2 = subject2
    FROM dbo.Faculty
    WHERE id = @id;

    IF @facultyId IS NULL
      THROW 50020, 'Faculty not found.', 1;

    DELETE FROM dbo.Faculty
    WHERE id = @id;

    INSERT INTO dbo.AdminAudit (adminId, actionType, tableName, recordId, description)
    VALUES (
      @adminId,
      'DELETE',
      'Faculty',
      CAST(@id AS NVARCHAR(255)),
      CONCAT('Deleted faculty ', @name, ' with subjects ', @subject1, ', ', @subject2)
    );

    COMMIT TRANSACTION;
  END TRY
  BEGIN CATCH
    IF @@TRANCOUNT > 0
      ROLLBACK TRANSACTION;

    THROW;
  END CATCH;
END;
GO

CREATE OR ALTER PROCEDURE dbo.sp_ChangeAdminPassword
  @adminId NVARCHAR(255),
  @oldPasswordHash NVARCHAR(255),
  @newPasswordHash NVARCHAR(255)
AS
BEGIN
  SET NOCOUNT ON;
  SET XACT_ABORT ON;

  BEGIN TRY
    BEGIN TRANSACTION;

    UPDATE dbo.Admins
    SET passwordHash = @newPasswordHash
    WHERE aid = @adminId
      AND passwordHash = @oldPasswordHash;

    IF @@ROWCOUNT = 0
      THROW 50030, 'Old password is incorrect.', 1;

    INSERT INTO dbo.AdminAudit (adminId, actionType, tableName, recordId, description)
    VALUES (@adminId, 'UPDATE', 'Admins', @adminId, 'Changed admin password');

    COMMIT TRANSACTION;
  END TRY
  BEGIN CATCH
    IF @@TRANCOUNT > 0
      ROLLBACK TRANSACTION;

    THROW;
  END CATCH;
END;
GO
CREATE OR ALTER PROCEDURE dbo.sp_SubmitFeedback
  @facultyId NVARCHAR(255),
  @subject NVARCHAR(255),
  @roll INT,
  @q1 INT,
  @q2 INT,
  @q3 INT,
  @q4 INT,
  @q5 INT,
  @q6 INT,
  @q7 INT,
  @q8 INT,
  @q9 INT,
  @q10 INT,
  @comment NVARCHAR(1000)
AS
BEGIN
  SET NOCOUNT ON;
  SET XACT_ABORT ON;

  DECLARE @facultyName NVARCHAR(255);
  DECLARE @total INT = @q1 + @q2 + @q3 + @q4 + @q5 + @q6 + @q7 + @q8 + @q9 + @q10;
  DECLARE @percentage DECIMAL(5,2) = CAST((@total * 100.0 / 50.0) AS DECIMAL(5,2));

  BEGIN TRY
    BEGIN TRANSACTION;

    SELECT @facultyName = name
    FROM dbo.Faculty
    WHERE facultyId = @facultyId;

    IF @facultyName IS NULL
      THROW 50010, 'Invalid faculty.', 1;

    IF NOT EXISTS (
      SELECT 1
      FROM dbo.Faculty
      WHERE facultyId = @facultyId
        AND (@subject = subject1 OR @subject = subject2)
    )
      THROW 50011, 'Invalid subject for selected faculty.', 1;

    INSERT INTO dbo.Feeds
      (facultyId, facultyName, subject, q1, q2, q3, q4, q5, q6, q7, q8, q9, q10, total, percentage, roll)
    VALUES
      (@facultyId, @facultyName, @subject, @q1, @q2, @q3, @q4, @q5, @q6, @q7, @q8, @q9, @q10, @total, @percentage, @roll);

    INSERT INTO dbo.Comments (facultyId, subject, roll, comment)
    VALUES (@facultyId, @subject, @roll, COALESCE(@comment, ''));

    COMMIT TRANSACTION;
  END TRY
  BEGIN CATCH
    IF @@TRANCOUNT > 0
      ROLLBACK TRANSACTION;

    THROW;
  END CATCH;
END;
GO

