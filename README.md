# Teacher Student Feedback System

A SQL Server focused Teacher Student Feedback System with a simple JavaScript frontend, Express backend, and database-first transaction logic.

## Project Structure

```text
teacher_feedback/
├── backend/
│   ├── db.js                  # SQL Server connection
│   ├── initDb.js              # Creates base database schema and seed data
│   ├── runSqlScript.js        # Runs SQL scripts from the database folder
│   ├── server.js              # Express API server
│   └── views/                 # Old EJS views kept for reference
├── frontend/
│   ├── index.html             # Admin login page
│   ├── admin.html             # Admin dashboard
│   ├── feedback.html          # Student feedback form
│   ├── app.js                 # Browser JavaScript
│   └── style.css              # Frontend styles
├── database/
│   ├── sqlserver.sql                  # Base SQL Server schema
│   ├── triggers-and-privileges.sql    # Triggers, checks, and DB privileges
│   ├── sql-upgrade-phase1.sql         # SQL views, indexes, and stored procedures
│   └── clean-all-data.sql             # Deletes all stored application data
├── .env.example
├── package.json
└── PROJECT_SQL_REPORT.md
```

## Main Features

- Admin login and session-protected admin APIs
- Faculty management
- Student feedback submission
- Feedback reports with comments
- SQL Server database with constraints, triggers, audit tables, views, indexes, and stored procedures
- Database-side transaction rollback for important operations

## Setup

Install dependencies:

```powershell
npm.cmd install
```

Create or update `.env` from `.env.example`.

For local SQL Server Express with Windows authentication:

```env
PORT=3000
SESSION_SECRET=change-this-secret
DB_SERVER=.\SQLEXPRESS
DB_DATABASE=FeedbackSystem
DB_TRUSTED_CONNECTION=true
DB_ENCRYPT=false
DB_TRUST_SERVER_CERTIFICATE=true
```

Initialize the base database:

```powershell
npm.cmd run db:init
```

Apply SQL upgrades, stored procedures, views, and indexes:

```powershell
npm.cmd run db:upgrade
```

Start the website:

```powershell
npm.cmd start
```

Open:

```text
http://localhost:3000
```

Default admin login after `db:init` for local demo only:

```text
Admin ID: admin
Password: admin
```

## Database Commands

```powershell
npm.cmd run db:init
```

Creates the base database tables and seed data.

```powershell
npm.cmd run db:extras
```

Runs trigger, check constraint, audit, and privilege examples.

```powershell
npm.cmd run db:upgrade
```

Adds the phase-1 SQL improvements: normalized subject tables, report views, indexes, dashboard/report procedures, and transaction stored procedures.

```powershell
npm.cmd run db:clean
```

Deletes all stored application data from every table and resets identity counters. After this, run `npm.cmd run db:init` again if you want the default admin and questions back.

## SQL Transaction Rollback

Transaction rollback now lives in SQL Server stored procedures inside `database/sql-upgrade-phase1.sql`:

- `sp_AddFaculty`
- `sp_DeleteFaculty`
- `sp_ChangeAdminPassword`
- `sp_SubmitFeedback`

Each procedure uses:

```sql
BEGIN TRY
  BEGIN TRANSACTION;
  -- database work
  COMMIT TRANSACTION;
END TRY
BEGIN CATCH
  IF @@TRANCOUNT > 0
    ROLLBACK TRANSACTION;
  THROW;
END CATCH;
```

The backend calls these procedures with `.execute(...)`; it no longer manages transaction rollback in JavaScript.

## Important SQL Objects

Base tables:

- `Admins`
- `Faculty`
- `Questions`
- `Feeds`
- `Comments`
- `AdminAudit`
- `FeedbackAudit`

Phase-1 upgrade tables:

- `Subjects`
- `FacultySubjects`

Views:

- `vw_FacultySubjects`
- `vw_FeedbackAnswerRows`
- `vw_FacultyFeedbackSummary`

Stored procedures:

- `sp_GetDashboardStats`
- `sp_GetFacultyReport`
- `sp_AddFaculty`
- `sp_DeleteFaculty`
- `sp_ChangeAdminPassword`
- `sp_SubmitFeedback`

## Notes

The current frontend is intentionally simple. The SQL layer is now prepared for the next frontend phase: dashboard cards, charts, question-wise averages, recent activity, faculty comparison, and report filters.

## GitHub Upload Checklist

Before pushing this project to GitHub:

1. Keep `.env` private. It is ignored by Git and should not be uploaded.
2. Upload `.env.example` so others know which variables are required.
3. Do not upload `node_modules/` or `.npm-cache/`; both are ignored.
4. Run these checks locally:

```powershell
node --check backend/server.js
node --check backend/initDb.js
node --check backend/runSqlScript.js
npm.cmd run
```

5. Recommended Git commands:

```powershell
git add .
git status
git commit -m "Prepare teacher feedback system for GitHub"
git branch -M main
git remote add origin https://github.com/YOUR_USERNAME/teacher-feedback-system.git
git push -u origin main
```

## Security Notes

This is a college/demo project. Change the default admin password and `SESSION_SECRET` before using it beyond local testing. Database privilege examples use demo credentials and should be replaced with strong credentials in real deployments.

