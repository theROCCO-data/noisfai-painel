import pg from "pg";
import fs from "fs";
const PASSWORD = process.env.MIGRATION_DB_PASSWORD;
if (!PASSWORD) { console.error("Defina MIGRATION_DB_PASSWORD."); process.exit(1); }
const SQL = fs.readFileSync(new URL("./migrations/032_lista_conversas.sql", import.meta.url), "utf8");
// host direto (db.<ref>.supabase.co) sem DNS desde 24/09: usa o pooler (session mode)
const client = new pg.Client({ host: "aws-1-us-west-2.pooler.supabase.com", port: 5432, user: "postgres.bvydxgjotxxkkszubvbx", password: PASSWORD, database: "postgres", ssl: { rejectUnauthorized: false } });
try {
  await client.connect();
  await client.query(SQL);
  await client.query("notify pgrst, 'reload schema'");
  const inicio = Date.now();
  const r = await client.query("select * from public.lista_conversas(1000)");
  console.log("OK lista_conversas:", r.rows.length, "conversas em", Date.now() - inicio, "ms");
} catch (e) { console.error("Erro:", e.message); process.exit(1); } finally { await client.end(); }
