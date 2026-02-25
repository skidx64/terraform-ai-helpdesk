import os
import uuid
import time
from contextlib import asynccontextmanager
from datetime import datetime
from typing import Optional

import httpx
from fastapi import FastAPI, HTTPException, Depends
from fastapi.middleware.cors import CORSMiddleware
from fastapi.security import HTTPBearer, HTTPAuthorizationCredentials
from pydantic import BaseModel
from dotenv import load_dotenv, find_dotenv

from database import init_postgres, get_pg_connection, init_mongo, get_mongo_db
from auth import create_access_token, verify_token, hash_password, verify_password

load_dotenv(find_dotenv())

OLLAMA_URL = os.getenv("OLLAMA_URL", "http://localhost:11434")
MODEL_NAME = os.getenv("MODEL_NAME", "mistral")

security = HTTPBearer()


# ── Startup / shutdown ────────────────────────────────────────────────────────

@asynccontextmanager
async def lifespan(app: FastAPI):
    init_postgres()
    init_mongo()
    yield


app = FastAPI(title="AI Helpdesk", version="0.1.0", lifespan=lifespan)

app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_methods=["*"],
    allow_headers=["*"],
)


# ── Request / response models ─────────────────────────────────────────────────

class RegisterRequest(BaseModel):
    email: str
    password: str

class LoginRequest(BaseModel):
    email: str
    password: str

class AskRequest(BaseModel):
    question: str
    session_id: Optional[str] = None

class AskResponse(BaseModel):
    answer: str
    session_id: str
    latency_ms: int


# ── Auth endpoints ────────────────────────────────────────────────────────────

@app.post("/register", status_code=201)
def register(req: RegisterRequest):
    conn = get_pg_connection()
    cur = conn.cursor()
    try:
        cur.execute(
            "INSERT INTO users (id, email, hashed_password, created_at) VALUES (%s, %s, %s, %s)",
            (str(uuid.uuid4()), req.email, hash_password(req.password), datetime.utcnow()),
        )
        conn.commit()
        return {"message": "User created"}
    except Exception:
        conn.rollback()
        raise HTTPException(status_code=400, detail="Email already registered")
    finally:
        cur.close()
        conn.close()


@app.post("/login")
def login(req: LoginRequest):
    conn = get_pg_connection()
    cur = conn.cursor()
    cur.execute(
        "SELECT id, hashed_password FROM users WHERE email = %s", (req.email,)
    )
    row = cur.fetchone()
    cur.close()
    conn.close()

    if not row or not verify_password(req.password, row[1]):
        raise HTTPException(status_code=401, detail="Invalid credentials")

    token = create_access_token({"sub": str(row[0]), "email": req.email})
    return {"access_token": token, "token_type": "bearer"}


# ── Ask endpoint ──────────────────────────────────────────────────────────────

@app.post("/ask", response_model=AskResponse)
async def ask(
    req: AskRequest,
    credentials: HTTPAuthorizationCredentials = Depends(security),
):
    payload    = verify_token(credentials.credentials)
    user_id    = payload["sub"]
    session_id = req.session_id or str(uuid.uuid4())

    # 1. Call Mistral via Ollama
    start = time.time()
    async with httpx.AsyncClient(timeout=120.0) as client:
        try:
            resp = await client.post(
                f"{OLLAMA_URL}/api/generate",
                json={"model": MODEL_NAME, "prompt": req.question, "stream": False},
            )
            resp.raise_for_status()
        except httpx.RequestError:
            raise HTTPException(status_code=503, detail="AI inference service unavailable")
        except httpx.HTTPStatusError as e:
            raise HTTPException(status_code=502, detail=f"Ollama error: {e.response.text}")

    latency_ms = int((time.time() - start) * 1000)
    answer     = resp.json()["response"]

    # 2. Write query metadata to PostgreSQL
    conn = get_pg_connection()
    cur  = conn.cursor()
    cur.execute(
        "INSERT INTO queries (id, user_id, prompt, model_version, latency_ms, created_at) "
        "VALUES (%s, %s, %s, %s, %s, %s)",
        (str(uuid.uuid4()), user_id, req.question, MODEL_NAME, latency_ms, datetime.utcnow()),
    )
    conn.commit()
    cur.close()
    conn.close()

    # 3. Write full chat turn to MongoDB
    now = datetime.utcnow()
    db  = get_mongo_db()
    db.chat_messages.insert_many([
        {"user_id": user_id, "session_id": session_id, "created_at": now, "role": "user",      "content": req.question, "model": MODEL_NAME},
        {"user_id": user_id, "session_id": session_id, "created_at": now, "role": "assistant", "content": answer,       "model": MODEL_NAME},
    ])

    return AskResponse(answer=answer, session_id=session_id, latency_ms=latency_ms)


# ── Health check ──────────────────────────────────────────────────────────────

@app.get("/health")
def health():
    return {"status": "ok"}
