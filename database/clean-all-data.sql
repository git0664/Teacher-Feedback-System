USE FeedbackSystem;
GO

/*
  Clean all stored project data.
  This deletes rows from every application table in dependency order and resets identity counters.
  Run db:init afterward if you want to recreate the default admin/questions seed data.
*/

BEGIN TRY
  BEGIN TRANSACTION;

  IF OBJECT_ID('dbo.FeedbackAudit', 'U') IS NOT NULL DELETE FROM dbo.FeedbackAudit;
  IF OBJECT_ID('dbo.Comments', 'U') IS NOT NULL DELETE FROM dbo.Comments;
  IF OBJECT_ID('dbo.Feeds', 'U') IS NOT NULL DELETE FROM dbo.Feeds;
  IF OBJECT_ID('dbo.AdminAudit', 'U') IS NOT NULL DELETE FROM dbo.AdminAudit;
  IF OBJECT_ID('dbo.FacultySubjects', 'U') IS NOT NULL DELETE FROM dbo.FacultySubjects;
  IF OBJECT_ID('dbo.Subjects', 'U') IS NOT NULL DELETE FROM dbo.Subjects;
  IF OBJECT_ID('dbo.Faculty', 'U') IS NOT NULL DELETE FROM dbo.Faculty;
  IF OBJECT_ID('dbo.Questions', 'U') IS NOT NULL DELETE FROM dbo.Questions;
  IF OBJECT_ID('dbo.Admins', 'U') IS NOT NULL DELETE FROM dbo.Admins;

  IF OBJECT_ID('dbo.FeedbackAudit', 'U') IS NOT NULL DBCC CHECKIDENT ('dbo.FeedbackAudit', RESEED, 0) WITH NO_INFOMSGS;
  IF OBJECT_ID('dbo.Comments', 'U') IS NOT NULL DBCC CHECKIDENT ('dbo.Comments', RESEED, 0) WITH NO_INFOMSGS;
  IF OBJECT_ID('dbo.Feeds', 'U') IS NOT NULL DBCC CHECKIDENT ('dbo.Feeds', RESEED, 0) WITH NO_INFOMSGS;
  IF OBJECT_ID('dbo.AdminAudit', 'U') IS NOT NULL DBCC CHECKIDENT ('dbo.AdminAudit', RESEED, 0) WITH NO_INFOMSGS;
  IF OBJECT_ID('dbo.FacultySubjects', 'U') IS NOT NULL DBCC CHECKIDENT ('dbo.FacultySubjects', RESEED, 0) WITH NO_INFOMSGS;
  IF OBJECT_ID('dbo.Subjects', 'U') IS NOT NULL DBCC CHECKIDENT ('dbo.Subjects', RESEED, 0) WITH NO_INFOMSGS;
  IF OBJECT_ID('dbo.Faculty', 'U') IS NOT NULL DBCC CHECKIDENT ('dbo.Faculty', RESEED, 0) WITH NO_INFOMSGS;
  IF OBJECT_ID('dbo.Questions', 'U') IS NOT NULL DBCC CHECKIDENT ('dbo.Questions', RESEED, 0) WITH NO_INFOMSGS;

  COMMIT TRANSACTION;
END TRY
BEGIN CATCH
  IF @@TRANCOUNT > 0
    ROLLBACK TRANSACTION;

  THROW;
END CATCH;
GO
