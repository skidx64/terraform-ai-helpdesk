import os

import psycopg2
import pymongo
from dotenv import load_dotenv, find_dotenv

load_dotenv(find_dotenv())

PG_HOST     = os.getenv("PG_HOST",     "localhost")
PG_PORT     = os.getenv("PG_PORT",     "5432")
PG_USER     = os.getenv("PG_USER",     "helpdesk")
PG_PASSWORD = os.getenv("PG_PASSWORD", "helpdesk")
PG_DB       = os.getenv("PG_DB",       "helpdesk")

MONGO_URL = os.getenv("MONGO_URL", "mongodb://localhost:27017")

_mongo_client = None


# ── PostgreSQL ────────────────────────────────────────────────────────────────

def get_pg_connection():
    return psycopg2.connect(
        host=PG_HOST, port=PG_PORT,
        user=PG_USER, password=PG_PASSWORD,
        dbname=PG_DB,
    )


def init_postgres():
    conn = get_pg_connection()
    cur  = conn.cursor()
    cur.execute("""
        CREATE TABLE IF NOT EXISTS users (
            id              UUID PRIMARY KEY,
            email           VARCHAR(255) UNIQUE NOT NULL,
            hashed_password VARCHAR(255) NOT NULL,
            created_at      TIMESTAMP DEFAULT NOW()
        )
    """)
    cur.execute("""
        CREATE TABLE IF NOT EXISTS queries (
            id            UUID PRIMARY KEY,
            user_id       UUID REFERENCES users(id),
            prompt        TEXT NOT NULL,
            model_version VARCHAR(100),
            latency_ms    INTEGER,
            created_at    TIMESTAMP DEFAULT NOW()
        )
    """)
    conn.commit()
    cur.close()
    conn.close()
    print("[postgres] schema ready")


# ── MongoDB ───────────────────────────────────────────────────────────────────

def get_mongo_db():
    global _mongo_client
    if _mongo_client is None:
        _mongo_client = pymongo.MongoClient(MONGO_URL)
    return _mongo_client["helpdesk"]


def init_mongo():
    db = get_mongo_db()
    db.chat_messages.create_index(
        [("user_id", pymongo.ASCENDING), ("session_id", pymongo.ASCENDING), ("created_at", pymongo.ASCENDING)]
    )
    print("[mongodb] schema ready")
