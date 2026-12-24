# Autonomous E-Commerce Order & Support Operations Engine (`n8n` + `Postgres` + `AI`)

A production-grade automation system built with **n8n**, **PostgreSQL 16**, **Google Gemini AI Agents**, **Docker Compose**, and **Caddy HTTPS** — designed to demonstrate resilient, secure, self-hosted workflow engineering.

---

## Business Problem Solved

Small and mid-size e-commerce teams lose revenue and engineering hours due to:
- **Duplicate webhook deliveries** creating double-billed or duplicate orders.
- **Unauthenticated webhook endpoints** exposed to token-draining abuse and spam writes.
- **Silent failures** (e.g., negative quantities or missing SKUs returning `200 OK`).
- **Unstructured customer support requests** requiring slow manual triage and repetitive database lookups.
- **Zero observability** when background automations fail overnight.

This repository replaces fragile scripts and spreadsheets with a modular, idempotent, self-hosted operations engine.

---

## Architecture Overview

```mermaid
flowchart LR
  Client["Storefront / Webhook Client"] -->|"POST + X-Webhook-Secret"| GW["01_order_intake_gateway"]
  GW -->|"Ack-First 200 OK"| Client
  GW -->|"Fire-and-Forget Sub-workflow"| Worker["02_order_processor_worker"]
  Worker -->|"GET /products/{id} (Batch + Retry)"| API["Catalog API (DummyJSON)"]
  Worker -->|"Parameterized Upsert"| PG[("PostgreSQL 16")]
  Worker -->|"Binary CSV Receipt"| Receipt["CSV Export Artifact"]
  Worker -->|"On Error (404/Invalid)"| PG

  Customer["Customer Chat"] --> AI["03_ai_support_triage_agent"]
  AI -->|"Postgres Chat Memory + lookup_order / create_ticket ($fromAI)"| PG

  GW -.->|"Active Crash / Stop And Error"| Err["04_global_error_handler_dlq"]
  Worker -.->|"Active Crash / Stop And Error"| Err
  Err -->|"Log Incident + Alert"| PG
```

---

## Tech Stack

- **Orchestration:** n8n (`2.49.8`, modular parent/sub-workflow architecture)
- **Database:** PostgreSQL 16 (parameterized SQL, `UNIQUE` & `CHECK` constraints, JSONB DLQ)
- **AI Layer:** Google Gemini Chat Model (`Temperature=0`), `Postgres Chat Memory`, `$fromAI` SQL tools
- **Infrastructure:** Docker Compose (dev & prod profiles), Caddy 2 (auto-HTTPS reverse proxy)
- **Testing:** PowerShell automated verification harness

---

## Workflows

| File | Role | Key Patterns Demonstrated |
|---|---|---|
| [`workflows/01_order_intake_gateway.json`](./workflows/01_order_intake_gateway.json) | Public intake gateway | `Webhook` (`POST`), `Header Auth`, Ack-First `200 OK`, `Execute Sub-workflow` (Wait OFF) |
| [`workflows/02_order_processor_worker.json`](./workflows/02_order_processor_worker.json) | Async order processor | Input validation, `IF` + `Stop And Error`, `HTTP Request` (`Retry` + `Continue using error output`), `Postgres` `Upsert`, `Convert to File` (CSV) |
| [`workflows/03_ai_support_triage_agent.json`](./workflows/03_ai_support_triage_agent.json) | Live AI support & triage agent | `Chat Trigger`, `AI Agent`, `Google Gemini` (`Temperature=0`), `Postgres Chat Memory`, parameterized `lookup_order` & `create_ticket` `$fromAI` Postgres tools, `Max Iterations=5` |
| [`workflows/04_global_error_handler_dlq.json`](./workflows/04_global_error_handler_dlq.json) | Central error monitor | `Error Trigger`, parameterized SQL logging into `error_dlq`, direct execution URL |

---

## Engineering Highlights

- **Security:** `Header Auth` gate (`403 Forbidden` on missing/invalid secret), `**hidden**` log redaction, parameterized SQL (`$1, $2` via `Query Parameters`), `.env`-driven config, zero hardcoded secrets, Caddy auto-HTTPS reverse proxy.
- **Reliability:** Ack-First `200 OK` webhooks, idempotent `Upsert` on `UNIQUE(order_id)`, per-item error isolation (`Continue using error output`), Silent-Failure guards (`IF` + `Stop And Error`), global `Error Workflow` monitoring.
- **Data Integrity:** PostgreSQL `CHECK` constraints (`quantity > 0`, `unit_price > 0`, `priority BETWEEN 1 AND 3`), `UNIQUE` constraints, JSONB dead-letter payload storage (`error_dlq`).
- **AI Cost & Privacy Controls:** Dynamic `Session ID` isolation, `Postgres Chat Memory` persistence across restarts, bounded `Max Iterations`, `Temperature=0` for deterministic tool calling.

---

## Quick Start

### 1. Local Development (Database Only — pair with local `n8n`)

```powershell
Copy-Item .env.example .env
docker compose up -d
docker compose ps
```

PostgreSQL starts on `localhost:5432` and automatically executes [`sql/schema.sql`](./sql/schema.sql) to create `orders`, `support_tickets`, and `error_dlq`. Import all 4 JSON files from [`workflows/`](./workflows/) into `n8n` and configure your `Postgres`, `Header Auth`, and `Google Gemini` credentials.

> **Docker note:** When connecting a containerized `n8n` instance on Windows/Mac to this local Postgres port, use `host.docker.internal` as the host name.

### 2. Full Production Stack (VPS with `n8n` + `Postgres` + `Caddy HTTPS`)

Update `N8N_ENCRYPTION_KEY`, `WEBHOOK_URL`, `POSTGRES_PASSWORD`, and `Caddyfile` domain first, then run:

```bash
cp .env.example .env
# Edit .env and Caddyfile with your production domain & secrets
docker compose --profile prod up -d
```

> **Critical:** Back up `N8N_ENCRYPTION_KEY` in a password manager off-server. Losing it makes all encrypted `n8n` credentials unrecoverable.

---

## Verification Test Matrix

Run [`scripts/test_orders.ps1`](./scripts/test_orders.ps1) against your `01_order_intake_gateway` webhook:

| Test Case | Input | Expected Result |
|---|---|---|
| **1. Unauthorized** | Missing `X-Webhook-Secret` header | HTTP `403 Forbidden` (zero downstream execution) |
| **2. Valid Order** | `ORD-2026-1001`, `product_id: 1`, `quantity: 2` | HTTP `200 OK` Ack-First; 1 row inserted in `orders` |
| **3. Duplicate Retry** | Same `ORD-2026-1001` payload sent twice | HTTP `200 OK`; still **1 row** in `orders` (`Upsert`) |
| **4. Silent Failure** | `ORD-2026-1002`, `quantity: -3` | Caught by validation (`Stop And Error` / blocked from DB) |
| **5. AI Support Lookup** | Query status of `ORD-2026-1001` | Calls `lookup_order` SQL tool; returns real DB row |
| **6. AI Ticket Triage** | Report double charge for `ORD-2026-1001` | Calls `create_ticket` (`TKT-1002`, `billing`, `priority=1`) |

> **Verified Live (2026-12-24):** All 6 cases passed against Docker PostgreSQL 16 (`1 row` in `orders` after duplicate retry, `1 row` `TKT-1002` in `support_tickets`, `0` unauthorized writes).

---

## Repository Structure

```text
n8n-ai-order-ops-engine/
├── .env.example                              # Safe environment variable template
├── .gitignore                                # Excludes .env and local temp files
├── Caddyfile                                 # Auto-HTTPS reverse proxy configuration
├── docker-compose.yml                        # Dev (Postgres) and prod (full stack) Compose config
├── LICENSE                                   # MIT License
├── README.md                                 # Architecture & operations guide
├── scripts/
│   └── test_orders.ps1                       # Automated PowerShell verification harness
├── sql/
│   └── schema.sql                            # PostgreSQL schema (orders, support_tickets, error_dlq)
└── workflows/
    ├── 01_order_intake_gateway.json          # Secured Ack-First webhook gateway
    ├── 02_order_processor_worker.json        # Async worker with Upsert, CSV & DLQ
    ├── 03_ai_support_triage_agent.json       # Gemini AI agent with Postgres memory & tools
    ├── 04_global_error_handler_dlq.json      # Global Error Trigger logger
    └── README.md                             # Exported workflow checklist
```

---

## License

Released under the [MIT License](./LICENSE).
