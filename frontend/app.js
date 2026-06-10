const message = document.getElementById("message");
let facultyList = [];
let questionsData = null;

function showMessage(text, type = "success") {
  if (!message) return;
  message.textContent = text;
  message.className = type;
}

async function api(url, options = {}) {
  const response = await fetch(url, {
    headers: { "Content-Type": "application/json" },
    ...options
  });
  const data = await response.json();
  if (!response.ok) throw new Error(data.error || "Request failed");
  return data;
}

function optionList(items, valueKey, textKey) {
  return items.map((item) => `<option value="${item[valueKey]}">${item[textKey]}</option>`).join("");
}

async function loadFaculty() {
  facultyList = await api("/api/faculty");
  return facultyList;
}

async function setupLoginPage() {
  const form = document.getElementById("loginForm");
  if (!form) return;

  form.addEventListener("submit", async (event) => {
    event.preventDefault();
    try {
      const body = Object.fromEntries(new FormData(form));
      await api("/api/login", { method: "POST", body: JSON.stringify(body) });
      location.href = "/admin.html";
    } catch (error) {
      showMessage(error.message, "error");
    }
  });
}

async function setupAdminPage() {
  if (!document.getElementById("facultyBox")) return;

  const session = await api("/api/session");
  if (!session.loggedIn) {
    location.href = "/";
    return;
  }

  document.querySelectorAll("[data-tab]").forEach((button) => {
    button.addEventListener("click", () => {
      document.querySelectorAll(".tabBox").forEach((box) => box.classList.add("hidden"));
      document.querySelectorAll("[data-tab]").forEach((tab) => tab.classList.remove("active"));
      document.getElementById(button.dataset.tab).classList.remove("hidden");
      button.classList.add("active");
    });
  });

  document.getElementById("logoutBtn").addEventListener("click", async () => {
    await api("/api/logout", { method: "POST" });
    location.href = "/";
  });

  await refreshFacultyTable();
  setupFacultyForm();
  setupPasswordForm();
  setupReportForm();
}

async function refreshFacultyTable() {
  await loadFaculty();
  const table = document.getElementById("facultyTable");
  const reportFaculty = document.getElementById("reportFaculty");
  const reportSubject = document.getElementById("reportSubject");

  table.innerHTML = `
    <tr><th>#</th><th>Name</th><th>Subject 1</th><th>Subject 2</th><th>Action</th></tr>
    ${facultyList.map((item, index) => `
      <tr>
        <td>${index + 1}</td>
        <td>${item.name}</td>
        <td>${item.subject1}</td>
        <td>${item.subject2}</td>
        <td><button onclick="deleteFaculty(${item.id})">Delete</button></td>
      </tr>
    `).join("")}
  `;

  reportFaculty.innerHTML = `<option value="">Select Faculty</option>${optionList(facultyList, "facultyId", "name")}`;
  reportSubject.innerHTML = `<option value="">Select Subject</option>`;

  reportFaculty.onchange = () => {
    const selected = facultyList.find((item) => item.facultyId === reportFaculty.value);
    const subjects = selected ? [selected.subject1, selected.subject2] : [];
    reportSubject.innerHTML = `<option value="">Select Subject</option>${subjects.map((subject) => `<option>${subject}</option>`).join("")}`;
  };
}

async function deleteFaculty(id) {
  if (!confirm("Delete this faculty?")) return;
  await api(`/api/faculty/${id}`, { method: "DELETE" });
  showMessage("Faculty deleted");
  await refreshFacultyTable();
}
window.deleteFaculty = deleteFaculty;

function setupFacultyForm() {
  const form = document.getElementById("facultyForm");
  form.addEventListener("submit", async (event) => {
    event.preventDefault();
    try {
      const body = Object.fromEntries(new FormData(form));
      await api("/api/faculty", { method: "POST", body: JSON.stringify(body) });
      form.reset();
      showMessage("Faculty added");
      await refreshFacultyTable();
    } catch (error) {
      showMessage(error.message, "error");
    }
  });
}

function setupPasswordForm() {
  const form = document.getElementById("passwordForm");
  form.addEventListener("submit", async (event) => {
    event.preventDefault();
    try {
      const body = Object.fromEntries(new FormData(form));
      await api("/api/change-password", { method: "POST", body: JSON.stringify(body) });
      form.reset();
      showMessage("Password changed");
    } catch (error) {
      showMessage(error.message, "error");
    }
  });
}

function setupReportForm() {
  const form = document.getElementById("reportForm");
  form.addEventListener("submit", async (event) => {
    event.preventDefault();
    try {
      const values = new URLSearchParams(new FormData(form));
      const report = await api(`/api/report?${values}`);
      showReport(report);
    } catch (error) {
      showMessage(error.message, "error");
    }
  });
}

function showReport(report) {
  const rows = [];
  for (let i = 1; i <= 10; i++) {
    rows.push(`<tr><th>${i}. ${report.questions[`q${i}`]}</th><td>${report.totals[`q${i}`]}</td></tr>`);
  }

  document.getElementById("reportResult").innerHTML = `
    <h3>${report.faculty.name} - ${report.subject}</h3>
    <table>
      ${rows.join("")}
      <tr><th>Total Students</th><td>${report.totals.studentCount}</td></tr>
      <tr><th>Total Score</th><td>${report.totals.total}</td></tr>
    </table>
    <h3>Comments</h3>
    ${report.comments.length ? report.comments.map((item) => `<p>Roll ${item.roll}: ${item.comment}</p>`).join("") : "<p>No comments yet.</p>"}
  `;
}

async function setupFeedbackPage() {
  const form = document.getElementById("feedbackForm");
  if (!form) return;

  const roll = document.getElementById("roll");
  const faculty = document.getElementById("feedbackFaculty");
  const subject = document.getElementById("feedbackSubject");

  roll.innerHTML = `<option value="">Select Roll No</option>${Array.from({ length: 200 }, (_, i) => `<option>${i + 1}</option>`).join("")}`;

  await loadFaculty();
  faculty.innerHTML = `<option value="">Select Faculty</option>${optionList(facultyList, "facultyId", "name")}`;

  faculty.addEventListener("change", () => {
    const selected = facultyList.find((item) => item.facultyId === faculty.value);
    const subjects = selected ? [selected.subject1, selected.subject2] : [];
    subject.innerHTML = `<option value="">Select Subject</option>${subjects.map((item) => `<option>${item}</option>`).join("")}`;
  });

  questionsData = await api("/api/questions");
  drawQuestions();

  form.addEventListener("submit", async (event) => {
    event.preventDefault();
    try {
      const data = new FormData(form);
      const answers = [];
      for (let i = 1; i <= 10; i++) answers.push(data.get(`q${i}`));

      await api("/api/feedback", {
        method: "POST",
        body: JSON.stringify({
          roll: data.get("roll"),
          facultyId: data.get("facultyId"),
          subject: data.get("subject"),
          comment: data.get("comment"),
          answers
        })
      });

      form.reset();
      showMessage("Feedback submitted");
    } catch (error) {
      showMessage(error.message, "error");
    }
  });
}

function drawQuestions() {
  const labels = ["Poor", "Fair", "Good", "Very Good", "Excellent"];
  const box = document.getElementById("questions");
  box.innerHTML = "";

  for (let i = 1; i <= 10; i++) {
    box.innerHTML += `
      <div class="question">
        <p><b>${i}. ${questionsData[`q${i}`]}</b></p>
        <div class="ratingRow">
          ${labels.map((label, index) => `
            <label><input type="radio" name="q${i}" value="${index + 1}" required> ${label}</label>
          `).join("")}
        </div>
      </div>
    `;
  }
}

setupLoginPage();
setupAdminPage();
setupFeedbackPage();

