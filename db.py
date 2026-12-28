# c:\Users\haian\Downloads\pvp mobile\db.py
# Unified persistent storage: uses PostgreSQL (DATABASE_URL) on cloud so redeploys never wipe keys,
# and falls back to local SQLite (whitelist.db) when DATABASE_URL is not set.

import os
import sqlite3

DATABASE_URL = os.getenv("DATABASE_URL", "").strip()
DB_PATH = os.path.join(os.path.dirname(os.path.abspath(__file__)), "whitelist.db")

_USE_PG = DATABASE_URL.startswith("postgres://") or DATABASE_URL.startswith("postgresql://")
if _USE_PG:
    import psycopg2
    import psycopg2.extras


class _UnifiedCursor:
    def __init__(self, rows):
        self._rows = rows

    def fetchone(self):
        return self._rows[0] if self._rows else None

    def fetchall(self):
        return self._rows


class UnifiedDB:
    def __init__(self):
        if _USE_PG:
            url = DATABASE_URL
            if url.startswith("postgres://"):
                url = "postgresql://" + url[len("postgres://"):]
            self._conn = psycopg2.connect(url)
            self._is_pg = True
        else:
            self._conn = sqlite3.connect(DB_PATH)
            self._conn.row_factory = sqlite3.Row
            self._is_pg = False

    def execute(self, sql: str, params: tuple = ()):
        if self._is_pg:
            pg_sql = sql.replace("?", "%s")
            with self._conn.cursor(cursor_factory=psycopg2.extras.RealDictCursor) as cur:
                cur.execute(pg_sql, params)
                if cur.description is not None:
                    return _UnifiedCursor([dict(r) for r in cur.fetchall()])
                return _UnifiedCursor([])
        else:
            cur = self._conn.execute(sql, params)
            if cur.description is not None:
                return _UnifiedCursor([dict(r) for r in cur.fetchall()])
            return _UnifiedCursor([])

    def commit(self) -> None:
        self._conn.commit()

    def close(self) -> None:
        self._conn.close()


def get_db() -> UnifiedDB:
    db = UnifiedDB()
    db.execute(
        """
        CREATE TABLE IF NOT EXISTS keys (
            key_value TEXT PRIMARY KEY,
            discord_id BIGINT NOT NULL,
            hwid TEXT,
            expires_at BIGINT,
            last_hwid_reset BIGINT DEFAULT 0,
            created_at BIGINT NOT NULL
        )
        """
    )
    db.execute(
        """
        CREATE TABLE IF NOT EXISTS codes (
            code TEXT PRIMARY KEY,
            kind TEXT NOT NULL,
            duration_hours INTEGER DEFAULT 24,
            used_by BIGINT
        )
        """
    )
    db.commit()
    return db
