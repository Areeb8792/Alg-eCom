# Algions E-Commerce: Technical Shot List & Visual Progression

This shot list details the visual sequence, screen composition, duration, and key technical takeaways captured in the 1080p demonstration video.

---

| Shot # | Timestamp | Visual Scene / Window | Pacing | Key Technical & DevOps Demonstration Point |
|:---|:---|:---|:---|:---|
| **01** | `00:00 - 00:50` | Slide 1: System Topology & Flow | 50s | High-level system architecture: Client Browser -> Nginx Reverse Proxy -> Node.js 24 API -> PostgreSQL 16 (Local/Neon) -> Prometheus/Grafana. |
| **02** | `00:50 - 01:40` | Slide 2: Multi-Stage Docker & Compose | 50s | Container architecture: Isolated network (`172.28.0.0/16`), named persistent volumes, and non-root UID 1000 execution. |
| **03** | `01:40 - 02:30` | Slide 3: GitHub Actions CI/CD Gates | 50s | Automated 32-gate quality assurance: TypeScript strict, Gitleaks, ESLint, 103 Vitest tests, 8 Playwright E2E tests, and Trivy 0-CVE container scan. |
| **04** | `02:30 - 03:20` | Slide 4: Least-Privilege DB & Cloud | 50s | Role-based database security: `algions_admin` (DDL), `algions_app` (DML, append-only audit), `algions_backup` (read-only), plus Render/Vercel/Neon deployment. |
| **05** | `03:20 - 03:55` | `/api/v1/health/ready` Endpoint | 35s | Live Kubernetes/Render readiness probe returning JSON status, database connectivity check, latency (0ms), and executing role (`algions_app`). |
| **06** | `03:55 - 04:30` | `/api/v1/metrics` Prometheus Exporter | 35s | Real-time time-series telemetry exporter displaying process uptime, heap memory, resident memory, and `database_up: 1`. |
| **07** | `04:30 - 05:20` | Homepage & Editorial Hero | 50s | Brutalist Season 04 storefront presentation, Anton typography, dynamic product catalog loaded from live PostgreSQL backend. |
| **08** | `05:20 - 06:00` | Category Filtering & Archive Search | 40s | Interactive client routing, category filtering (`OUTERWEAR`), and dynamic live archive searching for flagship garments. |
| **09** | `06:00 - 06:50` | Product Detail Page: Statement Puffer | 50s | Flagship product specification, SKU tracking (`HW-PF-001`), stock reservation visualization, PostgreSQL row-locking guarantee, and Add to Bag. |
| **10** | `06:50 - 07:30` | Shopping Bag & LocalStorage | 40s | Cart state management, quantity mutation (`+1`), hard page reload demonstration proving state persistence across sessions. |
| **11** | `07:30 - 08:15` | Checkout Workflow & Diagnostics | 45s | End-to-end checkout form, transactional integrity guarantee, and developer diagnostics drawer demonstrating architectural transparency. |
| **12** | `08:15 - 09:00` | Real Database Order Creation | 45s | Atomic transactional commit to PostgreSQL, stock decrement, creation of immutable historic price snapshot, and high-entropy reference generation. |
| **13** | `09:00 - 09:40` | Secure Order Tracking & Verification | 40s | Zero-credential public tracking portal pairing high-entropy reference with customer verification email to view order state. |
| **14** | `09:40 - 10:20` | Admin Portal Login & JWT Authentication | 40s | Administrator authentication with secure credentials (`admin@algions.com`), issuing signed HMAC-SHA256 JWT stored in secure cookies. |
| **15** | `10:20 - 11:05` | Stock Control & PostgreSQL Audit Trail | 45s | Live operational inventory adjustment (`+5 pieces`), automated stock update, and immutable database audit event recording in `audit_events`. |
| **16** | `11:05 - 11:40` | Executive Architecture Closure | 35s | Summary of infrastructure achievements, container isolation, CI/CD automation, least-privilege security, and cloud scalability. |
