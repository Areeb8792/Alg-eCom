# Algions E-Commerce: Demonstrated DevOps & Cloud Capabilities Inventory

This document certifies and audits all 20 DevOps and cloud infrastructure capabilities implemented in the **HEAVYWEIGHT Luxury Fashion (Season 04)** platform repository (`https://github.com/Areeb8792/Alg-eCom`).

---

## 1. Docker & Multi-Stage Dockerfiles
- **API Dockerfile**: [`apps/api/Dockerfile`](file:///d:/My%20personal/algions/apps/api/Dockerfile)
  - Base Image: `node:24-alpine` for ultra-lean attack surface (<180MB).
  - Multi-stage stages: `base` -> `dependencies` (`npm ci --include=dev`) -> `builder` (`npm run build`) -> `runner` (`npm prune --omit=dev`).
  - Security: Non-root execution using dedicated system user `nodejs:nodejs` (UID 1000).
  - Health check: Built-in `HEALTHCHECK --interval=30s --timeout=5s --start-period=10s --retries=3 CMD wget -qO- http://localhost:4000/api/v1/health/ready || exit 1`.
- **Web Dockerfile**: [`apps/web/Dockerfile`](file:///d:/My%20personal/algions/apps/web/Dockerfile)
  - Multi-stage build compiling React 18 / Vite TypeScript SPA into optimized static chunks.
  - Final stage: `nginx:1.25-alpine` serving HTML/CSS/JS with Brotli/Gzip compression and immutable cache headers.

---

## 2. Docker Compose Multi-Service Orchestration
- **Compose Configuration**: [`docker-compose.yml`](file:///d:/My%20personal/algions/docker-compose.yml)
- **Coordinated Services**:
  1. `algions-nginx`: Edge reverse proxy, SSL termination, and rate-limiting gateway on ports 80/443.
  2. `algions-api`: Node.js Express API service running on port 4000 with connection pooling.
  3. `algions-postgres`: PostgreSQL 16 Alpine container with health probes and initialization hooks.
  4. `algions-prometheus`: Prometheus v3.13 metric scraper polling `/api/v1/metrics` every 15s.
  5. `algions-grafana`: Grafana 13.3 dashboard visualization service bound to loopback `127.0.0.1:3001`.

---

## 3. Container Networking & Persistent Volumes
- **Network**: Dedicated isolated internal bridge `algions-internal-bridge` (Subnet: `172.28.0.0/16`).
- **Isolation Policy**: PostgreSQL, API, and Prometheus communicate entirely across the internal bridge; database port 5432 is not exposed to the public host interface.
- **Persistent Named Volumes**:
  - `postgres_data`: Preserves transactional ledger and audit trails across restarts.
  - `prometheus_data`: Retains time-series performance metrics.
  - `grafana_data`: Retains provisioned dashboards, alert rules, and user preferences.

---

## 4. Nginx Reverse Proxy & Edge Routing
- **Configuration File**: [`infra/nginx/default.conf`](file:///d:/My%20personal/algions/infra/nginx/default.conf)
- **Capabilities**:
  - Automatic HTTP-to-HTTPS 301 redirection on Port 80.
  - TLS 1.2 / 1.3 termination with modern cryptographic cipher suites.
  - Reverse proxy upstream forwarding to `api:4000` with `X-Forwarded-For`, `X-Forwarded-Proto`, and `X-Request-ID`.
  - Client request body limits (`client_max_body_size 10M`) to mitigate DoS buffer exhaustion.
  - Strict security headers: `Content-Security-Policy`, `X-Frame-Options: DENY`, `X-Content-Type-Options: nosniff`.

---

## 5. PostgreSQL Database Deployment & High-Integrity Schema
- **Database Engine**: PostgreSQL 16 Alpine (Local Docker) & Serverless PostgreSQL 16 (Neon Cloud).
- **DDL Schema**: [`apps/api/src/database/schema.sql`](file:///d:/My%20personal/algions/apps/api/src/database/schema.sql)
- **Capabilities**:
  - 25 strongly typed relational tables with foreign key cascades and check constraints.
  - Append-only audit table `audit_events` capturing client IP, actor, entity mutated, and before/after JSON payloads.
  - Row-level concurrency control (`SELECT ... FOR UPDATE`) during order placement to eliminate race hazards.

---

## 6. GitHub Actions Automated CI/CD Pipeline
- **Workflow File**: [`.github/workflows/ci.yml`](file:///d:/My%20personal/algions/.github/workflows/ci.yml)
- **Pipeline Gates (32 Criteria Verified)**:
  - Commit Secret Scan: Gitleaks scanning for credentials and private keys.
  - Static Code Analysis: ESLint strict linting across monorepo workspaces.
  - Type Safety: TypeScript compiler (`tsc --noEmit`) in strict mode with zero `any` exemptions.
  - Unit & Concurrency Suite: 103 Vitest tests validating idempotency, stock reservations, and JWT security.
  - End-to-End Suite: 8 Playwright browser tests verifying complete customer and admin journeys.
  - Container Vulnerability Scanning: Aqua Security Trivy scanning container layers for 0 CVEs.

---

## 7. GitHub Container Registry (GHCR) Publishing
- **Target Registry**: `ghcr.io/areeb8792/alg-ecom`
- **Images Published**:
  - `ghcr.io/areeb8792/alg-ecom/api:v1.0.3`
  - `ghcr.io/areeb8792/alg-ecom/web:v1.0.3`
- **Metadata**: Automated OCI labeling, commit SHA tagging, and semantic versioning (`v1.0.x`).

---

## 8. Multi-Architecture Container Builds
- **Builder**: Docker Buildx using QEMU emulation.
- **Architectures Supported**: `linux/amd64` (x86_64 cloud environments) and `linux/arm64` (Apple Silicon & AWS Graviton).

---

## 9. Automated Testing & Quality Assurance
- **Unit & Concurrency Tests**: 103 test cases executed in 6.2s using Vitest.
- **Integration Tests**: Database integration tests against ephemeral PostgreSQL service containers in GitHub Actions.
- **E2E Tests**: 8 Playwright scenarios simulating real browser sessions across Chromium, Firefox, and WebKit.

---

## 10. Vercel Frontend Edge Deployment
- **Configuration**: [`vercel.json`](file:///d:/My%20personal/algions/vercel.json)
- **Capabilities**:
  - Global edge distribution of static React build assets.
  - Path rewrites forwarding `/api/v1/:path*` directly to the Render backend.
  - Preserves same-origin cookies and simplifies CORS requirements.

---

## 11. Render Backend Web Service Deployment
- **Configuration**: [`render.yaml`](file:///d:/My%20personal/algions/render.yaml)
- **Region**: Singapore (`singapore`), co-located with Neon database.
- **Build Command**: `npm ci --include=dev && npm run build --workspace=@algions/api && npm prune --omit=dev`.
- **Start Command**: `npm run start --workspace=@algions/api`.
- **Health Check**: Native integration with `/api/v1/health/ready`.

---

## 12. Neon Serverless PostgreSQL Cloud Database
- **Host**: `ep-rough-cake-azom3xrh-pooler.c-3.ap-southeast-1.aws.neon.tech` (Singapore).
- **Architecture**: Autoscaling compute, automated point-in-time recovery, connection pooling via PgBouncer.
- **Provisioning Automation**: [`scripts/provision-neon.js`](file:///d:/My%20personal/algions/scripts/provision-neon.js).

---

## 13. Prometheus Metrics & Scrape Infrastructure
- **Metrics Endpoint**: `/api/v1/metrics`
- **Configuration**: [`infra/prometheus/prometheus.yml`](file:///d:/My%20personal/algions/infra/prometheus/prometheus.yml)
- **Gauges & Counters**:
  - `database_up`: Real-time health status of PostgreSQL connection.
  - `process_uptime_seconds`: API process uptime.
  - `process_heap_used_bytes`: Memory consumption.
  - `http_requests_total`: Request volume sliced by method, status code, and endpoint.

---

## 14. Grafana Monitoring Dashboards
- **Dashboards**: Provisioned JSON dashboards in [`infra/grafana/dashboards/`](file:///d:/My%20personal/algions/infra/grafana/dashboards/).
- **Panels**: Real-time request latency (p95, p99), error rates (5xx), active database connection pool stats, and memory utilization.

---

## 15. Comprehensive Health Check Probes
- **Liveness Probe**: `/api/v1/health/live` (confirms Node event loop is unblocked).
- **Readiness Probe**: `/api/v1/health/ready` (actively verifies database query execution, response latency, and role identity).

---

## 16. Database Migrations & Least-Privilege Provisioning
- **Role Isolation**:
  - `algions_admin`: Full DDL privileges (table creation, schema alter).
  - `algions_app`: DML only (SELECT, INSERT, UPDATE, DELETE). Append-only on `audit_events`.
  - `algions_backup`: Read-only SELECT permissions for backup dumps.
- **Escaping Safety**: Role and password configuration implemented using PostgreSQL native `format(%I, %L)` parameterization.

---

## 17. Environment & Secrets Management
- **Security Policy**: Zero secrets in source control. Strict `.gitignore` on all `.env*` files except `.env.example`.
- **File System Protection**: Generated production credentials stored in `.env.production.local` with restrictive file permissions (`0600`).

---

## 18. API Security, JWT, CORS & Cookie Architecture
- **Authentication**: Stateless HMAC-SHA256 JWT tokens.
- **Token Security**: Stored in `httpOnly`, `SameSite=Strict`, `Secure` cookies to eliminate XSS token theft.
- **CORS Protection**: Explicit allow-list checking origin against configured frontend domains.

---

## 19. Structured Logging & Error Handling
- **Logger**: Fast, structured JSON logging using Pino.
- **Traceability**: Unique correlation ID (`X-Request-ID`) attached to every incoming HTTP request and propagated into log records.

---

## 20. Release & Version Management
- **Versioning**: Strict semantic versioning (`v1.0.4`).
- **Release Automation**: GitHub Releases with automated release notes and asset tagging.
