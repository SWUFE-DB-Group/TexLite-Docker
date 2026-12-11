import { statSync } from "node:fs";
import { DatabaseSync } from "node:sqlite";
import { loadConfig } from "/usr/local/lib/node_modules/texlite/dist/server/config.js";
import { activeAdminCount } from "/usr/local/lib/node_modules/texlite/dist/server/db.js";

const { databasePath } = loadConfig(process.argv[2]);
const database = statSync(databasePath, { throwIfNoEntry: false })
  ? new DatabaseSync(databasePath, { readOnly: true, timeout: 5000 })
  : undefined;

try {
  const usersTable = database?.prepare("SELECT 1 FROM sqlite_schema WHERE type = 'table' AND name = 'users'").get();
  console.log(Boolean(usersTable && activeAdminCount(database) > 0));
} finally {
  database?.close();
}
