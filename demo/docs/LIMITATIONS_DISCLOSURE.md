# Algions E-Commerce: Known Operational Limitations & Architecture Disclosure

In accordance with strict technical engineering integrity guidelines, this document explicitly discloses the operational boundaries, sandbox configurations, and simulated external integrations within the demonstrated project.

---

## 1. Local Docker Compose vs. Public Cloud Production
- **Local Demonstration Environment**:
  - The live operational walk-through demonstrated in the technical video executes on the high-fidelity local Docker Compose stack (`algions-nginx`, `algions-api`, `algions-postgres`, `algions-prometheus`, `algions-grafana`).
  - This allows continuous inspection of localhost edge routing, Prometheus scraping, and container health probes without network jitter.
- **Public Cloud Production Environment**:
  - The production infrastructure is independently configured across:
    - **Neon PostgreSQL**: Serverless PostgreSQL 16 provisioned in Singapore (`ap-southeast-1`) with 25 tables, 24 seeded luxury products, and three least-privilege roles (`algions_admin`, `algions_app`, `algions_backup`).
    - **Render API**: Web service defined via `render.yaml` configured for zero-downtime healthcheck polling against `/api/v1/health/ready`.
    - **Vercel Frontend**: Production React bundle with `vercel.json` reverse-proxy path rewrites.
  - To prevent continuous cloud infrastructure billing and potential quota exhaustion during automated regression testing, long-term testing is executed on the local Docker stack.

---

## 2. Payment Gateway Sandbox & Simulation Mode
- **Current Behavior**:
  - The checkout process (`/checkout`) executes a complete transactional order commit to the PostgreSQL database with row-level locks, stock decrementation, and historic price snapshotting.
  - Actual credit card tokenization via Stripe or Razorpay is simulated in this demonstration.
  - The database records the payment status as `CONFIRMED_SIMULATED`, preserving end-to-end data integrity without charging real payment instruments.

---

## 3. Email Delivery Service (SMTP Simulation)
- **Current Behavior**:
  - In `apps/api/src/services/emailService.ts`, when valid third-party SMTP provider credentials (`SMTP_HOST`, `SMTP_USER`, `SMTP_PASS`) are omitted or set to placeholder values, the `EmailService` automatically switches to `DEVELOPMENT_SIMULATION` mode.
  - Dispatch requests (e.g. order confirmations and tracking links) are formatted into real HTML/text templates, rendered, and logged to the structured console output and in-memory audit store rather than dispatched across public mail exchanges.

---

## 4. Disaster Recovery & Replication
- **Demonstrated Mechanism**:
  - Least-privilege backup role `algions_backup` is provisioned with SELECT-only privileges across all tables and sequences for safe non-locking `pg_dump` backups.
  - Automated cross-region replica synchronization is configured at the cloud database provider tier (Neon Point-in-Time Recovery) rather than managed inside container code.
