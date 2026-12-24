# Exported n8n Workflows Checklist

Export each finished workflow from `n8n` (with `pinData` cleared and no hardcoded secrets) into this directory:

- [x] `01_order_intake_gateway.json` — Secured `Webhook` (`POST /v1/orders`, `Header Auth`, Ack-First `200 OK`) calling `02_order_processor_worker` asynchronously.
- [x] `02_order_processor_worker.json` — Validation (`IF` + `Stop And Error`), live catalog fetch (`HTTP Request` with `Retry` & `Continue using error output`), `Postgres` parameterized `Upsert`, binary CSV receipt (`Convert to File`), and DLQ logging.
- [x] `03_ai_support_triage_agent.json` — Live customer support agent (`Chat Trigger` + `AI Agent` + `Postgres Chat Memory` + parameterized `lookup_order` & `create_ticket` `$fromAI` Postgres tools).
- [x] `04_global_error_handler_dlq.json` — Global `Error Trigger` logging incidents into `error_dlq` with direct execution URL.
