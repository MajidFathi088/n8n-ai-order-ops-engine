-- Autonomous E-Commerce Order & Support Operations Engine
-- PostgreSQL 16 Production Schema (auto-executed on first container startup)

CREATE TABLE IF NOT EXISTS orders (
    id             SERIAL PRIMARY KEY,
    order_id       TEXT UNIQUE NOT NULL,
    customer_name  TEXT NOT NULL,
    customer_email TEXT NOT NULL,
    product_id     INT NOT NULL,
    product_title  TEXT,
    quantity       INT NOT NULL CHECK (quantity > 0),
    unit_price     NUMERIC(10, 2) NOT NULL CHECK (unit_price > 0),
    total_amount   NUMERIC(10, 2) NOT NULL CHECK (total_amount > 0),
    status         TEXT NOT NULL DEFAULT 'processed',
    created_at     TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at     TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS support_tickets (
    id             SERIAL PRIMARY KEY,
    ticket_ref     TEXT UNIQUE NOT NULL,
    order_id       TEXT,
    customer_email TEXT NOT NULL,
    message        TEXT NOT NULL,
    department     TEXT NOT NULL,
    priority       INT NOT NULL CHECK (priority BETWEEN 1 AND 3),
    summary        TEXT NOT NULL,
    created_at     TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS error_dlq (
    id              SERIAL PRIMARY KEY,
    source_workflow TEXT NOT NULL,
    failed_node     TEXT NOT NULL,
    error_message   TEXT NOT NULL,
    payload         JSONB,
    execution_url   TEXT,
    resolved        BOOLEAN NOT NULL DEFAULT FALSE,
    created_at      TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_orders_customer_email
    ON orders (customer_email);

CREATE INDEX IF NOT EXISTS idx_support_tickets_dept_priority
    ON support_tickets (department, priority);

CREATE INDEX IF NOT EXISTS idx_error_dlq_resolved_created
    ON error_dlq (resolved, created_at DESC);
