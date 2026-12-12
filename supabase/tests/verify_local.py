"""Run the SQL regressions on a new, loopback-only PostgreSQL cluster."""
import os
from pathlib import Path
import secrets
import shutil
import socket
import subprocess
import tempfile

from concurrent_confirmation import verify

ROOT = Path(__file__).resolve().parents[2]
DEFAULT_BIN = Path(r"C:\Program Files\PostgreSQL\18\bin")


def main():
    bins = Path(os.environ.get("PG_BIN", shutil.which("pg_ctl") or DEFAULT_BIN))
    if bins.is_file():
        bins = bins.parent
    with tempfile.TemporaryDirectory(prefix="aervia-sql-") as tmp:
        base = Path(tmp)
        data = base / "data"
        password = base / "pw"
        with socket.socket() as listener:
            listener.bind(("127.0.0.1", 0))
            port = str(listener.getsockname()[1])
        env = dict(os.environ, PGPASSWORD=secrets.token_hex(24), PGUSER="postgres",
                   PGHOST="127.0.0.1", PGPORT=port, PGDATABASE="postgres")
        password.write_text(env["PGPASSWORD"], encoding="ascii")

        def run(name, *args, sql=None):
            executable = bins / (name + (".exe" if os.name == "nt" else ""))
            subprocess.run([str(executable), *map(str, args)], env=env, input=sql,
                           text=True, check=True)

        def psql(*args, sql=None):
            run("psql", "-X", "-q", "-v", "ON_ERROR_STOP=1", *args, sql=sql)

        try:
            run("initdb", "-D", data, "-U", "postgres", "--pwfile", password,
                "-A", "scram-sha-256", "-E", "UTF8", "--no-locale")
        finally:
            password.unlink(missing_ok=True)
        run("pg_ctl", "-D", data, "-l", base / "server.log", "-o", f"-h 127.0.0.1 -p {port}", "-w", "start")
        try:
            psql(sql="""create role anon; create role authenticated; create schema auth;
                create table auth.users(id uuid primary key, raw_user_meta_data jsonb);
                create function auth.uid() returns uuid language sql stable as $$
                  select nullif(current_setting('request.jwt.claim.sub',true),'')::uuid $$;
                grant usage on schema auth to authenticated,anon;""")
            for migration in sorted((ROOT / "supabase/migrations").glob("*.sql")):
                psql("-f", migration)
            for _ in range(2):
                psql("-f", ROOT / "supabase/seed.sql")
            for name in ["booking_draft.sql", "flight_search.sql", "travel_library.sql", "confirmation.sql"]:
                psql("-f", ROOT / "supabase/tests" / name)
            verify(bins / ("psql.exe" if os.name == "nt" else "psql"), env)
        finally:
            run("pg_ctl", "-D", data, "-m", "fast", "-w", "stop")


if __name__ == "__main__":
    main()
