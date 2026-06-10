# Teacher Student Feedback System - SQL Project Report

## 1. Project Overview

The Teacher Student Feedback System is a web application for collecting student feedback about faculty members and subjects. The system uses:

- Frontend: HTML, CSS, and browser JavaScript in `frontend/`
- Backend: Node.js and Express in `backend/`
- Database: Microsoft SQL Server scripts in `database/`

The project is now organized around a database-first design. Important operations are handled through SQL Server stored procedures, views, constraints, triggers, audit tables, and transaction rollback.

## 2. Clean Project Structure

```text
teacher_feedback/
├── backend/       # Express API and SQL Server connection code
├── frontend/      # HTML, CSS, and browser JavaScript
├── database/      # SQL schema, triggers, privileges, upgrades, cleanup scripts
├── README.md
├── PROJECT_SQL_REPORT.md
└── package.json
```

This structure separates responsibilities clearly:

- `frontend/` handles user interface files.
- `backend/` handles API routes and communication with SQL Server.
- `database/` contains database schema, rules, stored procedures, and cleanup scripts.

## 3. Main Database

Database name:

```sql
FeedbackSystem
```

The database stores admins, faculty, subjects, questions, submitted feedback, comments, and audit records.

## 4. Base Tables

### Admins

Stores admin login details.

Important columns:

- `aid`
- `name`
- `passwordHash`

### Faculty

Stores faculty records.

Important columns:

- `id`
- `facultyId`
- `name`
- `subject1`
- `subject2`

### Questions

Stores the ten feedback questions used by the feedback form.

### Feeds

Stores numeric feedback ratings.

Important columns:

- `facultyId`
- `facultyName`
- `subject`
- `q1` to `q10`
- `total`
- `percentage`
- `roll`
- `createdAt`

### Comments

Stores student comments linked with faculty, subject, and roll number.

### AdminAudit

Stores admin-side actions such as adding faculty, deleting faculty, and changing password.

### FeedbackAudit

Stores automatic audit records when feedback is inserted.

## 5. SQL Upgrade Tables

The phase-1 SQL upgrade adds normalized subject support.

### Subjects

Stores unique subject names.

### FacultySubjects

Maps faculty members to subjects. This is a cleaner relational design than keeping only `subject1` and `subject2` forever.

## 6. Constraints

The database uses primary keys, unique constraints, foreign keys, and check constraints.

Examples:

- `Faculty.facultyId` is unique.
- `Feeds` prevents duplicate feedback from the same roll number for the same faculty and subject.
- `Feeds` has a foreign key to `Faculty`.
- Feedback score checks ensure `q1` to `q10` stay between 1 and 5.

## 7. Triggers

The project includes SQL Server triggers in `database/triggers-and-privileges.sql`.

### `trg_Feeds_AfterInsert`

Automatically inserts a row into `FeedbackAudit` whenever feedback is submitted.

### `trg_Feeds_ValidateScore`

Checks that `total` and `percentage` match the ten rating values. If the values are wrong, SQL Server rolls back the transaction and throws an error.

## 8. Database-Side Transaction Rollback

Earlier, some transaction logic existed in the backend. The upgraded project now moves transaction rollback into SQL Server stored procedures.

Stored procedures with transaction rollback:

- `sp_AddFaculty`
- `sp_DeleteFaculty`
- `sp_ChangeAdminPassword`
- `sp_SubmitFeedback`

Pattern used:

```sql
BEGIN TRY
  BEGIN TRANSACTION;

  -- Database operation 1
  -- Database operation 2
  -- Audit insert

  COMMIT TRANSACTION;
END TRY
BEGIN CATCH
  IF @@TRANCOUNT > 0
    ROLLBACK TRANSACTION;

  THROW;
END CATCH;
```

This means related database work is treated as one safe unit. If any step fails, SQL Server rolls back the complete operation.

## 9. Stored Procedures

### `sp_AddFaculty`

Adds a faculty member, creates subject records if needed, links faculty to subjects, and inserts an admin audit row in one transaction.

### `sp_DeleteFaculty`

Deletes a faculty member and writes an audit record in one transaction.

### `sp_ChangeAdminPassword`

Validates the old password hash, updates the password, and writes an audit record in one transaction.

### `sp_SubmitFeedback`

Validates faculty and subject, inserts feedback, inserts comment, and relies on triggers/checks for score validation.

### `sp_GetDashboardStats`

Returns dashboard-ready counts, top faculty summary, and recent admin activity.

### `sp_GetFacultyReport`

Returns faculty report summary, question-wise scores, and comments.

## 10. Views

### `vw_FacultySubjects`

Shows faculty and normalized subject relationships.

### `vw_FeedbackAnswerRows`

Converts `q1` to `q10` into row-based question-score records. This is useful for charts and question-wise reports.

### `vw_FacultyFeedbackSummary`

Aggregates feedback by faculty and subject.

## 11. Indexes

The upgrade script adds indexes for reporting and lookup speed:

- `IX_Feeds_FacultySubject`
- `IX_Feeds_CreatedAt`
- `IX_Comments_FacultySubject`
- `IX_FeedbackAudit_ActionAt`

These indexes support report filters, dashboard summaries, and recent audit views.

## 12. User Privileges

The privileges script creates a SQL login and database user named `feedback_app_user` and grants selected table-level permissions. This demonstrates controlled database access.

## 13. Cleanup Script

The file `database/clean-all-data.sql` removes all stored application data in foreign-key-safe order and resets identity counters.

Command:

```powershell
npm.cmd run db:clean
```

After cleaning, run this to recreate default seed data:

```powershell
npm.cmd run db:init
```

## 14. Running the Project

```powershell
npm.cmd install
npm.cmd run db:init
npm.cmd run db:upgrade
npm.cmd start
```

Open:

```text
http://localhost:3000
```

Default login after seeding:

```text
Admin ID: admin
Password: admin
```

## 15. Conclusion

The project now has a clearer structure and a stronger SQL foundation. The database layer demonstrates relational design, constraints, triggers, views, stored procedures, indexes, audit logging, privileges, and transaction rollback. The backend is simpler because SQL Server now owns the important multi-step database operations. This prepares the project for a stronger frontend dashboard in the next phase.
