# Implementation Plan: AI Q&A Application – 3-Tier Architecture

## Overview

Self-managed AI application stack on AWS using PostgreSQL, MongoDB, and Mistral (open source).
Strict 3-tier separation with a path toward EKS and/or Amazon Bedrock as scale demands grow.

---

## Architecture

```
                   ┌──────────────────────┐
                   │   Frontend (Browser) │
                   │   JS / Web UI        │
                   └──────────┬───────────┘
                              │
                   ┌──────────▼───────────┐
                   │  Application Layer   │
                   │  FastAPI (Python)    │
                   │  Auth, API, Routing  │
                   └──────────┬───────────┘
                              │
          ┌───────────────────┼───────────────────┐
          │                   │                   │
┌─────────▼─────────┐ ┌───────▼────────┐ ┌────────▼────────┐
│ AI Inference Tier  │ │ PostgreSQL Tier │ │ MongoDB Tier  │
│ Mistral (Stateless)│ │ Strong Consist. │ │ High-Write Logs │
│ EC2 (micro → EKS)  │ │ User + Metadata │ │ Chat History    │
└───────────────────┘ └─────────────────┘ └─────────────────┘
```

---

## Request Flow

1. User submits question via browser (JS frontend)
2. Request hits FastAPI application layer
3. FastAPI authenticates the user (JWT / session)
4. Prompt is forwarded to Mistral inference service
5. Mistral returns generated response
6. Session/query metadata written to PostgreSQL
7. Full chat message (prompt + response) written to MongoDB
8. Response returned to user

---

## Tier Breakdown

### Tier 1 – Application Layer

| Component | Choice | Notes |
|-----------|--------|-------|
| API framework | FastAPI (Python) | Async, OpenAPI docs out of the box |
| Frontend | Static JS (served via S3 + CloudFront or same EC2) | Minimal; can swap for React later |
| Auth | JWT tokens | Issued on login, validated per request |
| Hosting | EC2 t3.micro | Single instance to start; add ALB when scaling |

Responsibilities:
- Validate and authenticate all incoming requests
- Route prompts to the AI inference tier
- Coordinate writes to both PostgreSQL and MongoDB
- Return final response to the client

---

### Tier 2 – AI Inference Layer

| Component | Choice | Notes |
|-----------|--------|-------|
| Model | Mistral 7B (GGUF / quantized) | Runs on CPU with llama.cpp or via Ollama |
| Serving | REST endpoint (FastAPI wrapper or Ollama API) | Stateless; horizontally scalable |
| Hosting | EC2 t3.medium or g4dn.xlarge (GPU path) | Start CPU; upgrade to GPU for speed |
| Scaling path | EKS pods or Amazon Bedrock | Migrate when latency or cost demands it |

Model options (start small, scale up):

- **Mistral 7B GGUF (Q4_K_M)** – runs on CPU-only instances, lowest cost
- **Mistral 7B with GPU** – move to g4dn.xlarge for ~3–5x throughput gain
- **EKS** – containerize inference; scale pods horizontally under load
- **Amazon Bedrock** – drop-in swap to fully managed inference when self-hosting overhead outweighs cost

Inference service exposes a simple internal HTTP endpoint:

```
POST /generate
{
  "prompt": "...",
  "max_tokens": 512,
  "temperature": 0.7
}
```

---

### Tier 3 – Data Layer

#### PostgreSQL (System of Record)

| Attribute | Value |
|-----------|-------|
| Hosting | EC2 t3.micro (self-managed) → RDS later |
| Use case | Users, sessions, API keys, query metadata |
| Consistency | Strong (ACID) |

Core tables:

```sql
users          -- id, email, hashed_password, created_at
sessions       -- id, user_id, token, expires_at
queries        -- id, user_id, prompt_hash, model_version, latency_ms, created_at
```

#### MongoDB (High-Volume Event Store)

| Attribute | Value |
|-----------|-------|
| Hosting | EC2 t3.medium (single node to start) |
| Use case | Full chat history, message logs |
| Consistency | Eventual (tunable) |
| Write pattern | Append-only, high throughput |

Core table design:

```cql
CREATE TABLE chat_messages (
  user_id     UUID,
  session_id  UUID,
  created_at  TIMESTAMP,
  role        TEXT,       -- 'user' | 'assistant'
  content     TEXT,
  model       TEXT,
  PRIMARY KEY ((user_id, session_id), created_at)
) WITH CLUSTERING ORDER BY (created_at ASC);
```

---

## AWS Deployment (Phase 1 – Micro Instances)

All resources in a single VPC. Public subnet for the app tier; one private subnet for all backend
services. Subnet separation is deferred until Phase 4 when MongoDB expands to a multi-node ring
(each node requires its own AZ/subnet for meaningful replication).

```
VPC (10.0.0.0/16)
├── Public Subnet
│   └── EC2 t3.micro    →  FastAPI + static frontend
└── Private Subnet
    ├── EC2 t3.medium   →  Mistral inference (Ollama or llama.cpp)
    ├── EC2 t3.micro    →  PostgreSQL
    └── EC2 t3.medium   →  MongoDB (single node)
```

> **Phase 4 note:** When MongoDB expands to 3 nodes, split into per-AZ private subnets
> (one per node) so replication is genuinely cross-AZ. NACLs can then restrict port 9042
> to the MongoDB subnet only.

Security Groups:
- App EC2: inbound 80/443 from internet; outbound to private subnets only
- Inference EC2: inbound from app SG only
- PostgreSQL EC2: inbound 5432 from app SG only
- MongoDB EC2: inbound 9042 from app SG only

---

## Terraform Module Structure

```
terraform-ai-helpdesk/
├── main.tf
├── variables.tf
├── outputs.tf
├── modules/
│   ├── networking/       # VPC, subnets, IGW, route tables, SGs
│   ├── app/              # EC2 for FastAPI, IAM role, user data
│   ├── inference/        # EC2 for Mistral, user data (Ollama install)
│   ├── postgres/         # EC2 for PostgreSQL, EBS volume
│   └── MongoDB/        # EC2 for MongoDB, EBS volume
└── scripts/
    ├── install_app.sh
    ├── install_mistral.sh
    ├── install_postgres.sh
    └── install_MongoDB.sh
```

---

## Implementation Phases

### Phase 1 – Local Validation ✅ Complete

- [x] Run Mistral 7B locally via Ollama (`ollama run mistral`)
- [x] Build FastAPI app with `/ask` endpoint; wire to Ollama API
- [x] Set up PostgreSQL and MongoDB locally via Docker Compose
- [x] Confirm full request flow end-to-end

### Phase 2 – AWS Baseline (Micro Instances) 🔄 In Progress

**Done:**
- [x] Write Terraform for VPC, subnets, security groups (5 modules, 18 .tf files)
- [x] Provision EC2 instances (app, inference, postgres, mongodb) — `terraform apply` succeeded
- [x] Deploy FastAPI via systemd on app EC2 — service active, `/health` responding

**Bugs fixed during deployment:**
- Inverted apt lock wait logic in `install_app.sh.tpl` (caused infinite hang on boot)
- Added `deadsnakes` PPA — Ubuntu 22.04 default repos do not include Python 3.12
- Added `AmbientCapabilities=CAP_NET_BIND_SERVICE` — non-root systemd service cannot bind port 80 without it
- Fixed instance types: `t3.medium` is not free-tier eligible; set app/postgres → `t3.micro`, mongodb → `t3.small`, inference → `m7i-flex.large` (8 GB RAM required for Mistral 7B)

**Still to do:**
- [ ] Deploy full Phase 1 app code to EC2 — currently running scaffold (`/health` only); need to scp `main.py`, `auth.py`, `database.py` or set `app_repo_url` in `terraform.tfvars`
- [ ] Verify Ollama + Mistral loaded on inference EC2 (`curl http://<inference_ip>:11434/api/tags`)
- [ ] Initialize PostgreSQL schema and seed test user
- [ ] Initialize MongoDB database
- [ ] Smoke test full request flow: register → login → `/ask` → verify response

### Phase 3 – Hardening

- [ ] Add HTTPS via ACM + ALB (or Caddy/Nginx on app EC2)
- [ ] Parameterize secrets with AWS SSM Parameter Store
- [ ] Add CloudWatch metrics and basic alarms (CPU, memory, disk)
- [ ] Set up EBS snapshots for PostgreSQL and MongoDB volumes
- [ ] Lock down security groups; remove any 0.0.0.0/0 inbound

### Phase 4 – Scaling (when ready)

- [ ] Containerize FastAPI and Mistral inference (Docker images)
- [ ] Move to EKS: deploy inference pods with HPA based on request queue depth
- [ ] Evaluate Amazon Bedrock as a drop-in replacement for self-hosted Mistral
- [ ] Upgrade PostgreSQL to RDS (Multi-AZ) for managed failover
- [ ] Expand MongoDB to a 3-node ring for replication and resilience
- [ ] Add an ALB in front of multiple FastAPI instances

---

## Key Design Decisions

| Decision | Choice | Rationale |
|----------|--------|-----------|
| AI model | Mistral 7B (GGUF) | Open source, runs on CPU, good quality |
| Inference runtime | Ollama | Simple API, handles model loading/caching |
| App framework | FastAPI | Async Python, fast to build, good ecosystem |
| Relational DB | PostgreSQL | ACID compliance for user and session data |
| Event store | MongoDB | Append-only writes, scales horizontally |
| IaC | Terraform | Reproducible, modular, AWS-native |
| Start small | EC2 micro | Validate architecture before committing to EKS cost |
| Scale path | EKS → Bedrock | Kubernetes for self-managed scale; Bedrock to eliminate ops burden |

---

## Open Questions / Future Decisions

- Prompt history injection: how many prior turns to include in context window?
- Rate limiting: per-user token or request limits?
- Model versioning: how to handle rolling model upgrades without downtime?
- Multi-tenancy: single MongoDB keyspace vs. per-tenant keyspace?
- Observability: OpenTelemetry traces across all tiers?
