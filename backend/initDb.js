require("dotenv").config();

const crypto = require("crypto");
const { sql, getMasterPool, getPool } = require("./db");

const dbName = process.env.DB_DATABASE || "FeedbackSystem";

function sha1(value) {
  return crypto.createHash("sha1").update(value).digest("hex");
}

async function createDatabase() {
  const master = await getMasterPool();
  try {
    await master
      .request()
      .input("name", sql.NVarChar, dbName)
      .query(`
        IF DB_ID(@name) IS NULL
        BEGIN
          DECLARE @statement NVARCHAR(MAX) = N'CREATE DATABASE ' + QUOTENAME(@name);
          EXEC(@statement);
        END
      `);
  } finally {
    await master.close();
  }
}

async function createSchema() {
  const pool = await getPool();

  await pool.request().query(`
    IF OBJECT_ID('dbo.Admins', 'U') IS NULL
    CREATE TABLE dbo.Admins (
      aid NVARCHAR(255) NOT NULL PRIMARY KEY,
      name NVARCHAR(255) NOT NULL,
      passwordHash NVARCHAR(255) NOT NULL
    );
  `);

  await pool.request().query(`
    IF OBJECT_ID('dbo.Faculty', 'U') IS NULL
    CREATE TABLE dbo.Faculty (
      id INT IDENTITY(1,1) NOT NULL PRIMARY KEY,
      facultyId NVARCHAR(255) NOT NULL UNIQUE,
      name NVARCHAR(255) NOT NULL,
      subject1 NVARCHAR(255) NOT NULL,
      subject2 NVARCHAR(255) NOT NULL
    );
  `);

  await pool.request().query(`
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
  `);

  await pool.request().query(`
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
  `);

  await pool.request().query(`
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
  `);

  await pool.request().query(`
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
  `);
}

async function seedData() {
  const pool = await getPool();

  await pool.request()
    .input("aid", sql.NVarChar, "admin")
    .input("name", sql.NVarChar, "Admin User")
    .input("passwordHash", sql.NVarChar, sha1("admin"))
    .query(`
      IF NOT EXISTS (SELECT 1 FROM dbo.Admins WHERE aid = @aid)
      INSERT INTO dbo.Admins (aid, name, passwordHash) VALUES (@aid, @name, @passwordHash);
    `);

  await pool.request().query(`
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
  `);
}

async function createRulesAndTriggers() {
  const pool = await getPool();

  const checks = [
    ["CK_Feeds_Q1_Range", "q1 BETWEEN 1 AND 5"],
    ["CK_Feeds_Q2_Range", "q2 BETWEEN 1 AND 5"],
    ["CK_Feeds_Q3_Range", "q3 BETWEEN 1 AND 5"],
    ["CK_Feeds_Q4_Range", "q4 BETWEEN 1 AND 5"],
    ["CK_Feeds_Q5_Range", "q5 BETWEEN 1 AND 5"],
    ["CK_Feeds_Q6_Range", "q6 BETWEEN 1 AND 5"],
    ["CK_Feeds_Q7_Range", "q7 BETWEEN 1 AND 5"],
    ["CK_Feeds_Q8_Range", "q8 BETWEEN 1 AND 5"],
    ["CK_Feeds_Q9_Range", "q9 BETWEEN 1 AND 5"],
    ["CK_Feeds_Q10_Range", "q10 BETWEEN 1 AND 5"],
    ["CK_Feeds_Total_Range", "total BETWEEN 10 AND 50"],
    ["CK_Feeds_Percentage_Range", "percentage BETWEEN 20 AND 100"]
  ];

  for (const [name, rule] of checks) {
    await pool.request().query(`
      IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = '${name}')
      ALTER TABLE dbo.Feeds ADD CONSTRAINT ${name} CHECK (${rule});
    `);
  }

  await pool.request().query(`
    IF OBJECT_ID('dbo.FeedbackAudit', 'U') IS NULL
    CREATE TABLE dbo.FeedbackAudit (
      id INT IDENTITY(1,1) NOT NULL PRIMARY KEY,
      feedId INT NOT NULL,
      facultyId NVARCHAR(255) NOT NULL,
      subject NVARCHAR(255) NOT NULL,
      roll INT NOT NULL,
      actionType NVARCHAR(20) NOT NULL,
      actionAt DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME(),
      CONSTRAINT FK_FeedbackAudit_Feeds FOREIGN KEY (feedId) REFERENCES dbo.Feeds(id)
    );
  `);

  await pool.request().query(`
    IF OBJECT_ID('dbo.FeedbackAudit', 'U') IS NOT NULL
    AND NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = 'FK_FeedbackAudit_Feeds')
    BEGIN
      ALTER TABLE dbo.FeedbackAudit
      ADD CONSTRAINT FK_FeedbackAudit_Feeds FOREIGN KEY (feedId) REFERENCES dbo.Feeds(id);
    END;
  `);

  await pool.request().query(`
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
  `);

  await pool.request().query(`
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
  `);
}

async function createAppUserPrivileges() {
  const appUserPassword = process.env.DB_APP_USER_PASSWORD;

  if (!appUserPassword) {
    console.warn("Skipping SQL login creation. Set DB_APP_USER_PASSWORD if you want db:init to create feedback_app_user automatically.");
    return;
  }

  try {
    const master = await getMasterPool();
    try {
      await master.request()
        .input("password", sql.NVarChar, appUserPassword)
        .query(`
          IF NOT EXISTS (SELECT 1 FROM sys.sql_logins WHERE name = 'feedback_app_user')
          BEGIN
            DECLARE @statement NVARCHAR(MAX) = N'CREATE LOGIN feedback_app_user WITH PASSWORD = ' + QUOTENAME(@password, '''');
            EXEC(@statement);
          END;
        `);
    } finally {
      await master.close();
    }

    const pool = await getPool();
    await pool.request().query(`
      IF NOT EXISTS (SELECT 1 FROM sys.database_principals WHERE name = 'feedback_app_user')
      BEGIN
        CREATE USER feedback_app_user FOR LOGIN feedback_app_user;
      END;

      GRANT SELECT, INSERT, UPDATE, DELETE ON dbo.Faculty TO feedback_app_user;
      GRANT SELECT, INSERT, UPDATE, DELETE ON dbo.Feeds TO feedback_app_user;
      GRANT SELECT, INSERT, UPDATE, DELETE ON dbo.Comments TO feedback_app_user;
      GRANT SELECT ON dbo.Questions TO feedback_app_user;
      GRANT SELECT ON dbo.Admins TO feedback_app_user;
    `);
  } catch (error) {
    console.warn("Could not create SQL login/user privileges automatically. Run database/triggers-and-privileges.sql manually as an administrator if needed.");
    console.warn(readableError(error));
  }
}

async function main() {
  await createDatabase();
  await createSchema();
  await createRulesAndTriggers();
  await seedData();
  await createAppUserPrivileges();
  console.log(`SQL Server database '${dbName}' is ready.`);
}

function readableError(error) {
  if (!error) return "Unknown error";
  const original = error.originalError || error;
  if (Array.isArray(original.details) && original.details.length) {
    return original.details.map((detail) => detail.message || String(detail)).join("\n");
  }
  if (typeof original.message === "string" && original.message !== "[object Object]") {
    return original.message;
  }
  return JSON.stringify(original, null, 2);
}

main()
  .then(() => process.exit(0))
  .catch((error) => {
    console.error(readableError(error));
    process.exit(1);
  });



