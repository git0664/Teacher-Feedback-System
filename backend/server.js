require("dotenv").config();

const crypto = require("crypto");
const path = require("path");
const express = require("express");
const session = require("express-session");
const { sql, getPool } = require("./db");

const app = express();
const port = Number(process.env.PORT || 3000);

app.use(express.json());
app.use(express.urlencoded({ extended: false }));
app.use(express.static(path.join(__dirname, "..", "frontend")));
app.use(session({
  secret: process.env.SESSION_SECRET || "feedback-system-secret",
  resave: false,
  saveUninitialized: false
}));

function sha1(text) {
  return crypto.createHash("sha1").update(text).digest("hex");
}

function requireLogin(req, res, next) {
  if (!req.session.adminId) {
    return res.status(401).json({ error: "Please login first" });
  }
  next();
}

async function findFaculty(facultyId) {
  const pool = await getPool();
  const result = await pool.request()
    .input("facultyId", sql.NVarChar, facultyId)
    .query("SELECT id, facultyId, name, subject1, subject2 FROM dbo.Faculty WHERE facultyId = @facultyId");
  return result.recordset[0];
}


app.get("/api/session", (req, res) => {
  res.json({ loggedIn: Boolean(req.session.adminId), adminId: req.session.adminId || null });
});

app.post("/api/login", async (req, res, next) => {
  try {
    const pool = await getPool();
    const result = await pool.request()
      .input("aid", sql.NVarChar, req.body.aid)
      .input("passwordHash", sql.NVarChar, sha1(req.body.password || ""))
      .query("SELECT aid, name FROM dbo.Admins WHERE aid = @aid AND passwordHash = @passwordHash");

    if (!result.recordset.length) {
      return res.status(401).json({ error: "Incorrect Admin ID or Password" });
    }

    req.session.adminId = result.recordset[0].aid;
    res.json({ message: "Login successful", admin: result.recordset[0] });
  } catch (error) {
    next(error);
  }
});

app.post("/api/logout", (req, res) => {
  req.session.destroy(() => res.json({ message: "Logged out" }));
});

app.get("/api/faculty", async (req, res, next) => {
  try {
    const pool = await getPool();
    const result = await pool.request()
      .query("SELECT id, facultyId, name, subject1, subject2 FROM dbo.Faculty ORDER BY name");
    res.json(result.recordset);
  } catch (error) {
    next(error);
  }
});

app.post("/api/faculty", requireLogin, async (req, res, next) => {
  try {
    const pool = await getPool();
    const facultyId = crypto.randomUUID();

    await pool.request()
      .input("adminId", sql.NVarChar, req.session.adminId)
      .input("facultyId", sql.NVarChar, facultyId)
      .input("name", sql.NVarChar, req.body.name)
      .input("subject1", sql.NVarChar, req.body.subject1)
      .input("subject2", sql.NVarChar, req.body.subject2)
      .execute("dbo.sp_AddFaculty");

    res.json({ message: "Faculty added" });
  } catch (error) {
    next(error);
  }
});
app.delete("/api/faculty/:id", requireLogin, async (req, res, next) => {
  try {
    const pool = await getPool();

    await pool.request()
      .input("adminId", sql.NVarChar, req.session.adminId)
      .input("id", sql.Int, Number(req.params.id))
      .execute("dbo.sp_DeleteFaculty");

    res.json({ message: "Faculty deleted" });
  } catch (error) {
    if (error.number === 50020) {
      return res.status(404).json({ error: "Faculty not found" });
    }
    next(error);
  }
});
app.post("/api/change-password", requireLogin, async (req, res, next) => {
  try {
    const pool = await getPool();

    await pool.request()
      .input("adminId", sql.NVarChar, req.session.adminId)
      .input("oldPasswordHash", sql.NVarChar, sha1(req.body.oldPassword || ""))
      .input("newPasswordHash", sql.NVarChar, sha1(req.body.newPassword || ""))
      .execute("dbo.sp_ChangeAdminPassword");

    res.json({ message: "Password changed" });
  } catch (error) {
    if (error.number === 50030) {
      return res.status(400).json({ error: "Old password is incorrect" });
    }
    next(error);
  }
});
app.get("/api/questions", async (req, res, next) => {
  try {
    const pool = await getPool();
    const result = await pool.request().query("SELECT TOP 1 * FROM dbo.Questions ORDER BY id");
    res.json(result.recordset[0]);
  } catch (error) {
    next(error);
  }
});

app.post("/api/feedback", async (req, res, next) => {
  try {
    const answers = req.body.answers || [];
    if (answers.length !== 10) {
      return res.status(400).json({ error: "Answer all 10 questions" });
    }

    const scores = answers.map(Number);
    if (scores.some((score) => !Number.isInteger(score) || score < 1 || score > 5)) {
      return res.status(400).json({ error: "Every score must be between 1 and 5" });
    }

    const pool = await getPool();
    const request = pool.request()
      .input("facultyId", sql.NVarChar, req.body.facultyId)
      .input("subject", sql.NVarChar, req.body.subject)
      .input("roll", sql.Int, Number(req.body.roll))
      .input("comment", sql.NVarChar, req.body.comment || "");

    scores.forEach((score, index) => {
      request.input(`q${index + 1}`, sql.Int, score);
    });

    await request.execute("dbo.sp_SubmitFeedback");

    res.json({ message: "Feedback submitted" });
  } catch (error) {
    if (error.number === 2627 || error.number === 2601) {
      return res.status(400).json({ error: "Feedback already submitted for this faculty and subject" });
    }
    if (error.number === 50010) {
      return res.status(400).json({ error: "Invalid faculty" });
    }
    if (error.number === 50011) {
      return res.status(400).json({ error: "Invalid subject for selected faculty" });
    }
    next(error);
  }
});
app.get("/api/report", requireLogin, async (req, res, next) => {
  try {
    const pool = await getPool();
    const totals = await pool.request()
      .input("facultyId", sql.NVarChar, req.query.facultyId)
      .input("subject", sql.NVarChar, req.query.subject)
      .query(`
        SELECT COUNT(*) AS studentCount,
          COALESCE(SUM(q1), 0) AS q1, COALESCE(SUM(q2), 0) AS q2,
          COALESCE(SUM(q3), 0) AS q3, COALESCE(SUM(q4), 0) AS q4,
          COALESCE(SUM(q5), 0) AS q5, COALESCE(SUM(q6), 0) AS q6,
          COALESCE(SUM(q7), 0) AS q7, COALESCE(SUM(q8), 0) AS q8,
          COALESCE(SUM(q9), 0) AS q9, COALESCE(SUM(q10), 0) AS q10,
          COALESCE(SUM(total), 0) AS total
        FROM dbo.Feeds
        WHERE facultyId = @facultyId AND subject = @subject
      `);

    const comments = await pool.request()
      .input("facultyId", sql.NVarChar, req.query.facultyId)
      .input("subject", sql.NVarChar, req.query.subject)
      .query("SELECT roll, comment FROM dbo.Comments WHERE facultyId = @facultyId AND subject = @subject ORDER BY id DESC");

    const faculty = await findFaculty(req.query.facultyId);
    const questions = await pool.request().query("SELECT TOP 1 * FROM dbo.Questions ORDER BY id");

    res.json({ faculty, subject: req.query.subject, questions: questions.recordset[0], totals: totals.recordset[0], comments: comments.recordset });
  } catch (error) {
    next(error);
  }
});

app.get("*", (req, res) => {
  res.sendFile(path.join(__dirname, "..", "frontend", "index.html"));
});

function readableError(error) {
  if (!error) return "Server error";
  if (typeof error.message === "string" && error.message !== "[object Object]") {
    return error.message;
  }
  if (Array.isArray(error.details) && error.details.length) {
    return error.details.map((detail) => detail.message || String(detail)).join(" ");
  }
  if (error.originalError) return readableError(error.originalError);
  return "Database connection failed. Check SQL Server instance, authentication, and .env settings.";
}

app.use((error, req, res, next) => {
  console.error(error);
  res.status(500).json({ error: readableError(error) });
});

app.listen(port, () => {
  console.log(`Feedback system running at http://localhost:${port}`);
});


