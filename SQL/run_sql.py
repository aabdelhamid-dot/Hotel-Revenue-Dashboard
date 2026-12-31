"""Run SQL/analyze.sql with DuckDB and print every result table.

Usage (from the repository root):  python SQL/run_sql.py [path/to/file.sql]
"""
import os
import sys
from pathlib import Path

import duckdb

ROOT = Path(__file__).resolve().parent.parent
sql_path = Path(sys.argv[1]) if len(sys.argv) > 1 else ROOT / "SQL" / "analyze.sql"

# Drop comment lines, then split into statements.
lines = [ln for ln in sql_path.read_text(encoding="utf-8").splitlines() if not ln.lstrip().startswith("--")]
statements = [s.strip() for s in "\n".join(lines).split(";") if s.strip()]

con = duckdb.connect()
# The SQL refers to the CSV by a repo-relative path.
os.chdir(ROOT)

for stmt in statements:
    cur = con.execute(stmt)
    if stmt.upper().startswith("SELECT"):  # skip CREATE VIEW acknowledgements
        df = cur.fetchdf()
        print(df.to_string(index=False))
        print()
