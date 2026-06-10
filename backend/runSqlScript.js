require("dotenv").config();

const fs = require("fs");
const path = require("path");
const { getMasterPool } = require("./db");

const scriptPath = process.argv[2];

if (!scriptPath) {
  console.error("Usage: node backend/runSqlScript.js <script.sql>");
  process.exit(1);
}

function splitBatches(script) {
  return script
    .split(/\r?\nGO\r?\n/gi)
    .map((batch) => batch.trim())
    .filter(Boolean);
}

async function main() {
  const absolutePath = path.resolve(scriptPath);
  const script = fs.readFileSync(absolutePath, "utf8");
  const pool = await getMasterPool();

  try {
    for (const batch of splitBatches(script)) {
      await pool.request().batch(batch);
    }
  } finally {
    await pool.close();
  }

  console.log(`SQL script executed: ${absolutePath}`);
}

main().catch((error) => {
  console.error(error);
  process.exit(1);
});

