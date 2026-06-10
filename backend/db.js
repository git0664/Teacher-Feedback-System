const useTrustedConnection = String(process.env.DB_TRUSTED_CONNECTION || "").toLowerCase() === "true";
const sql = useTrustedConnection ? require("mssql/msnodesqlv8") : require("mssql");

const booleanFromEnv = (value, fallback) => {
  if (value === undefined) return fallback;
  return String(value).toLowerCase() === "true";
};

const server = process.env.DB_SERVER || "localhost";
const database = process.env.DB_DATABASE || "FeedbackSystem";
const driver = process.env.DB_DRIVER || "ODBC Driver 17 for SQL Server";

function connectionString(targetDatabase) {
  return [
    "Driver={" + driver + "}",
    `Server=${server}`,
    `Database=${targetDatabase}`,
    "Trusted_Connection=Yes",
    `TrustServerCertificate=${booleanFromEnv(process.env.DB_TRUST_SERVER_CERTIFICATE, true) ? "Yes" : "No"}`,
    `Encrypt=${booleanFromEnv(process.env.DB_ENCRYPT, false) ? "Yes" : "No"}`
  ].join(";");
}

const baseConfig = {
  server: process.env.DB_SERVER || "localhost",
  port: Number(process.env.DB_PORT || 1433),
  user: process.env.DB_USER || "sa",
  password: process.env.DB_PASSWORD || "",
  options: {
    encrypt: booleanFromEnv(process.env.DB_ENCRYPT, false),
    trustServerCertificate: booleanFromEnv(process.env.DB_TRUST_SERVER_CERTIFICATE, true)
  }
};

const appConfig = useTrustedConnection
  ? { connectionString: connectionString(database) }
  : {
      ...baseConfig,
      database
    };

let poolPromise;

function getPool() {
  if (!poolPromise) {
    poolPromise = new sql.ConnectionPool(appConfig).connect();
  }
  return poolPromise;
}

function getMasterPool() {
  const config = useTrustedConnection
    ? { connectionString: connectionString("master") }
    : {
        ...baseConfig,
        database: "master"
      };
  return new sql.ConnectionPool(config).connect();
}

module.exports = {
  sql,
  appConfig,
  getPool,
  getMasterPool
};


