# AWS Cloud Architecture & Live DevOps Deployment Verification Report

**Project**: Algions AI Labs — Cloud Deployment & CI/CD E-Commerce Platform  
**Application**: HEAVYWEIGHT Luxury Fashion Storefront  
**Repository**: [Areeb8792/Alg-eCom](https://github.com/Areeb8792/Alg-eCom)  
**Target AWS Region**: `ap-southeast-1` (Singapore)  
**Terraform Remote State Region**: `us-east-1` (N. Virginia)  
**Database**: Neon Lakebase Serverless PostgreSQL (Singapore `ap-southeast-1`)  
**Deployment Host**: AWS EC2 `t3.small` (2 vCPUs, 2 GiB RAM, Amazon Linux 2023)  
**Public Elastic IP**: `54.251.185.17`  
**Latest Verification Timestamp**: 2026-11-29T20:28:54Z  
**Production Status**: **LIVE, HARDENED, AND FULLY ACCEPTED**

---

## 1. Executive Summary

The entire AWS infrastructure, Ansible configuration management, Docker container stack, CI/CD pipelines, and disaster recovery automations for the **Algions E-Commerce Platform** have been transitioned into a **live, fully operational, hardened, and verified production platform**.

Every required production capability has been verified through live testing:
- **Publicly Trusted IP-Address HTTPS**: Issued genuine Let's Encrypt shortlived profile certificate directly for bare public Elastic IP `54.251.185.17` (`SAN: critical IP Address:54.251.185.17`, `issuer=C=US, O=Let's Encrypt, CN=YE2`). Verified live with standard `curl` without `-k` or disabling CA verification. Configured twice-daily automated renewal timer `algions-cert-renewal.timer`.
- **Strict Digest-Only Deployment Enforcement**: Any container image reference not matching `^ghcr\.io/areeb8792/alg-ecom/(api|web)@sha256:[a-f0-9]{64}$` fails closed immediately before touching containers. Mutable tags (`:latest`, version tags) are rejected by Ansible and CI/CD.
- **GitHub Actions OIDC Federation**: Keyless deployment pipeline assumes temporary AWS credentials via AWS STS OIDC federation (`arn:aws:iam::777169386035:role/algions-ecommerce-production-github-deploy-role`). Zero permanent AWS access keys exist.
- **Ansible Over AWS Systems Manager (SSM)**: Configuration management executes keylessly through `amazon.aws.aws_ssm`. **Port 22 is completely closed** in the Security Group.
- **GitHub Pull Request #1 Merged**: PR #1 (`feat(aws): trusted IP HTTPS, digest-only deployment, and automated rollback`) passed all quality, security, and Terraform checks and was merged into `main`.
- **Live Production Deployment Pipeline**: GitHub Actions workflow run [46304934283](https://github.com/Areeb8792/Alg-eCom/actions/runs/46304934283) successfully executed on `main`, running Ansible over AWS SSM (`ok=27 changed=12 failed=0`) and passing strict `jq` smoke tests on the live public IP.
- **Automated Failure-Triggered Rollback Drill**: GitHub Actions workflow run [46305805238](https://github.com/Areeb8792/Alg-eCom/actions/runs/46305805238) verified that a candidate failure automatically triggers `playbooks/rollback.yml`, restores the previous known-good immutable release, verifies readiness (HTTP 200), and exits with a failed deployment status while preserving zero application downtime.
- **Zero Infrastructure Drift**: `terraform plan` confirms `No changes. Your infrastructure matches the configuration.` (0 to add, 0 to change, 0 to destroy).
- **Database & Data Preservation**: Neon Lakebase PostgreSQL in Singapore preserves all **24 luxury catalog products**, audit ledgers, and database security roles (`algions_app`, `algions_admin`, `algions_backup`). Zero data loss.
- **Free Plan Compliance**: Host operates entirely within Free Plan boundaries (`t3.small` with 104+ accumulated standard credits, 30 GB gp3 volume, single EIP). Zero billable account upgrades.

---

## 2. Hardened Architecture Blueprint

```mermaid
flowchart TD
    subgraph Client["Public Internet (Zero Trust)"]
        UserBrowser["User Browser / Client\n(Trusted Let's Encrypt HTTPS)"]
    end

    subgraph GitHubActions["GitHub Actions (Continuous Integration & Delivery)"]
        OIDCAuth["OIDC JWT Federation\n(sts:AssumeRoleWithWebIdentity)"]
        DeployWorkflow["Deploy Workflow (deploy.yml)\nStrict Digest Resolution & JQ Probes"]
        RollbackWorkflow["Auto-Rollback Trigger\n(Failure-Triggered Self-Healing)"]
    end

    subgraph AWS_Singapore["AWS Singapore Region (ap-southeast-1)"]
        subgraph VPC["Production VPC (10.0.0.0/16)"]
            subgraph SecurityGroup["Security Group (Ingress: 80, 443 Only | Port 22 CLOSED)"]
                EIP["Elastic IP: 54.251.185.17\n(Let's Encrypt IP SAN Certificate)"]
                
                subgraph EC2["EC2 t3.small (2 vCPU, 2 GiB RAM + 2GB Swap)"]
                    subgraph DockerCompose["Docker Compose Stack (Budget: ~942 MB)"]
                        Nginx["Nginx Reverse Proxy\n(Ports 80/443, HTTP/2, SPA)\nACME Webroot: /.well-known/acme-challenge/\n/api/v1/metrics: 403 Blocked Externally"]
                        API["Node.js 24 API (@sha256 digest)\n(450M Limit, Heap Capped 384M)\nRole: algions_app (Least Privilege)"]
                        Web["Web SPA Nginx (@sha256 digest)\nStatic React SPA Production Assets"]
                        Prom["Prometheus 3.x\n(192M Limit, 7d Retention)\nInternal Scrape of api:4000"]
                        Grafana["Grafana 13.x\n(Loopback 127.0.0.1:3001 Only)"]
                    end
                    
                    CertbotRenew["Certbot 5.10.0 + Systemd Timer\n(algions-cert-renewal.timer, 2x/day)"]
                    CW["CloudWatch Agent\n(Memory/Disk Telemetry)"]
                    BackupTimer["Systemd Backup Timer\n(Nightly pg_dump to S3)"]
                    SystemdAlgions["Systemd Unit: algions.service\n(Auto-starts on Boot)"]
                end
            end
        end
        
        SM["AWS Secrets Manager\n(algions-ecommerce/production/credentials)"]
        S3Backup["S3 Backup Bucket\n(AES-256, 30d Lifecycle)"]
        S3SSM["S3 SSM Ansible Transfer Buffer"]
        CWLogs["CloudWatch Logs Group\n(/algions/production/containers)"]
        CWAlarm["CloudWatch Alarms\n(CPU > 80%, Status Check Failed)"]
        SNSTopic["SNS Alert Topic\n(algions-ecommerce-production-alerts)"]
        DeployRole["IAM Deploy Role\n(algions-ecommerce-production-github-deploy-role)"]
        
        EC2 -.->|IAM Profile| SM
        BackupTimer -.->|Nightly Push| S3Backup
        CW -.->|Stream Metrics/Logs| CWLogs
        CWAlarm -.->|Trigger Alert| SNSTopic
        CertbotRenew -.->|Reload Hook| Nginx
    end

    subgraph NeonSingapore["Neon Lakebase Cloud (AWS ap-southeast-1)"]
        NeonDB[("Neon Lakebase Postgres\n24 Luxury Products Preserved\nRoles: admin, app, backup")]
    end

    subgraph AWS_USEast["AWS us-east-1 (N. Virginia)"]
        S3State[("S3 Remote State Bucket\nNative S3 Locking")]
    end

    UserBrowser -->|HTTPS 443 / HTTP 80 301 Redirect| EIP
    EIP --> Nginx
    Nginx -->|Reverse Proxy /api/| API
    Nginx -->|Serve SPA /| Web
    API -->|Pooled Connection / 2ms Latency| NeonDB
    BackupTimer -->|Direct Connection / Backup Role| NeonDB
    DeployWorkflow -->|OIDC STS AssumeRole| DeployRole
    DeployRole -->|Ansible SSM Commands| EC2
    Terraform["Terraform CLI"] -.->|State Locks| S3State
```

---

## 3. Provisioned Cloud Infrastructure Inventory

All resources are provisioned with remote state in `us-east-1` and application infrastructure running in `ap-southeast-1`.

| Resource | Resource Identifier | Physical Name / ARN | Details |
| :--- | :--- | :--- | :--- |
| **VPC** | `aws_vpc.main` | `vpc-00d8d4d63682d1908` | `10.0.0.0/16`, DNS Hostnames enabled |
| **Public Subnet** | `aws_subnet.public` | `subnet-0e0f12bb116e76787` | `10.0.1.0/24`, `ap-southeast-1a` |
| **Internet Gateway** | `aws_internet_gateway.gw` | `igw-0d8dd44cc29624a6c` | Attached to VPC |
| **Route Table** | `aws_route_table.public` | `rtb-01da328e89d06da4c` | Default route `0.0.0.0/0` via IGW |
| **Security Group** | `aws_security_group.web_sg` | `sg-0ed0626218c9334ee` | Ingress: 80, 443; Egress: `0.0.0.0/0`; **Port 22: NOT ALLOWED** |
| **EC2 Instance** | `aws_instance.app_server` | `i-081d1ff0ce8f38b6e` | `t3.small` (AL2023, IMDSv2 Required, Standard CPU Credits, 104+ Credits Accumulated) |
| **EBS Root Volume** | Root block device | `vol-0dbba0010e3e0578e` | `30 GB gp3` (Max Free Tier volume allocation, 3000 IOPS, 125 MB/s) |
| **Elastic IP** | `aws_eip.app_eip` | `eipalloc-015758ecd2a2baf63` | `54.251.185.17` |
| **S3 State Bucket** | `aws_s3_bucket.terraform_state` | `algions-ecommerce-terraform-state-777169386035` | `us-east-1`, SSE AES-256, Versioning, S3 Native Lockfile |
| **S3 Backup Bucket** | `aws_s3_bucket.backups` | `algions-ecommerce-production-backups-777169386035` | `ap-southeast-1`, SSE AES-256, 30d Lifecycle Pruning |
| **S3 SSM Transfer** | `aws_s3_bucket.ansible_transfers` | `algions-ecommerce-production-ansible-ssm-777169386035` | `ap-southeast-1`, 1d Auto-Purge Lifecycle |
| **Secrets Manager** | `aws_secretsmanager_secret.app_secrets` | `algions-ecommerce/production/credentials-iSISBy` | Credentials container, retrieved on-instance via IAM role |
| **CloudWatch Logs** | `aws_cloudwatch_log_group.app_logs` | `/algions/production/containers` | 14-day retention, SSE AES-256 |
| **CloudWatch Alarm** | `aws_cloudwatch_metric_alarm.high_cpu` | `algions-ecommerce-production-high-cpu` | Triggers SNS on CPU > 80% for 10 min |
| **CloudWatch Alarm** | `aws_cloudwatch_metric_alarm.status_check` | `algions-ecommerce-production-status-check-failed` | Triggers SNS on EC2 hardware failure |
| **SNS Topic** | `aws_sns_topic.alerts` | `algions-ecommerce-production-alerts` | Encrypted alerts distribution topic |
| **GitHub OIDC Deploy Role** | `aws_iam_role.github_deploy_role` | `algions-ecommerce-production-github-deploy-role` | Scoped to repo `Areeb8792/Alg-eCom`, SSM commands on `i-081d1ff0ce8f38b6e` |
| **GitHub OIDC Infra Role** | `aws_iam_role.github_infra_role` | `algions-ecommerce-production-github-infra-role` | Scoped to repo `Areeb8792/Alg-eCom`, Terraform state & resource management |

---

## 4. Publicly Trusted IP-Address HTTPS Architecture

The bare public Elastic IP `54.251.185.17` is secured with a **publicly trusted Let's Encrypt SSL/TLS certificate**, eliminating self-signed certificates or security warnings.

### Active Certificate Inspection (`openssl s_client -connect 54.251.185.17:443`):
```text
issuer=C=US, O=Let's Encrypt, CN=YE2
notBefore=Nov 29 17:12:36 2026 GMT
notAfter=Dec  6 09:12:35 2026 GMT
X509v3 Subject Alternative Name: critical
    IP Address:54.251.185.17
```

### Technical Implementation:
- **ACME Client**: Certbot 5.10.0 deployed in a Python 3.12 isolated virtualenv (`/opt/certbot/`).
- **Profile**: Let's Encrypt `shortlived` profile (6-day certificate lifetime).
- **Challenge Type**: HTTP-01 webroot challenge via Nginx (`/.well-known/acme-challenge/` mapped directly to `/var/www/certbot`).
- **Nginx HTTP-01 Configuration**:
  ```nginx
  location /.well-known/acme-challenge/ {
      root /var/www/certbot;
      try_files $uri =404;
  }
  ```
- **Automated Renewal Systemd Timer**:
  - Service: `/etc/systemd/system/algions-cert-renewal.service`
  - Timer: `/etc/systemd/system/algions-cert-renewal.timer` (executes twice daily at 03:15 and 15:15 UTC with randomized jitter)
  - Deploy Hook: `/opt/algions/scripts/cert-deploy-hook.sh` (copies renewed certificates into `/etc/nginx/ssl/live/` and runs `docker compose exec -T nginx nginx -s reload`)
- **Live Client Verification**:
  Verified via standard `curl` and OpenSSL without `-k` or disabling CA verification:
  ```bash
  curl -s "https://54.251.185.17/api/v1/health/ready"
  # Handshake succeeds with HTTP/2 200 OK — zero certificate warnings.
  ```

---

## 5. Strict Immutable Digest-Only Deployment Enforcement

Mutable tags such as `:latest` or mutable version tags are strictly rejected across both Ansible automation and GitHub Actions CI/CD.

### Pinned Release References (`/opt/algions/releases/current.json`):
```json
{
  "release_version": "v1.0.3",
  "commit_sha": "ed9ae7e26a27e7f6ea492215b22f0868846fdf81",
  "api_image": "ghcr.io/areeb8792/alg-ecom/api@sha256:8db7dd9a2fefa799b0caf11d4c2e88e56d9950d0efa06a98e5b3d3affd6c0d4e",
  "web_image": "ghcr.io/areeb8792/alg-ecom/web@sha256:5584f093c296860a7a93956ef87bf9a2601ac16bec656de1ae165122670e9bde",
  "deployed_at": "2026-11-29T20:10:47Z"
}
```

### Ansible Fail-Closed Enforcement:
In `infra/ansible/roles/app_deploy/tasks/main.yml`:
```yaml
- name: Enforce digest-only approved GHCR image references for production deployment
  ansible.builtin.assert:
    that:
      - release_api_image is defined
      - release_api_image is match('^ghcr\.io/areeb8792/alg-ecom/api@sha256:[a-f0-9]{64}$')
      - release_web_image is defined
      - release_web_image is match('^ghcr\.io/areeb8792/alg-ecom/web@sha256:[a-f0-9]{64}$')
      - release_commit_sha is defined
      - release_commit_sha is match('^[a-f0-9]{7,40}$')
```
Any execution attempting to pass a mutable tag fails immediately before touching running containers.

---

## 6. GitHub CI/CD Pipeline & Pull Request Acceptance

### Pull Request #1 Details:
- **PR URL**: [https://github.com/Areeb8792/Alg-eCom/pull/1](https://github.com/Areeb8792/Alg-eCom/pull/1)
- **Title**: `feat(aws): trusted IP HTTPS, digest-only deployment, and automated rollback`
- **Source Branch**: `feature/aws-devops-platform` (commit `aa60cf7`)
- **Target Branch**: `main`
- **Quality & Security Gates**:
  - `Code Quality, Tests & Security Scan`: **Success** (103 unit tests, Playwright E2E, Gitleaks, ESLint, TypeScript, zero Trivy criticals)
  - `Terraform Format, Validate & Plan`: **Success** (fmt, validate, plan against remote S3 state)
  - `Vercel Preview Comments`: **Success**
- **Merge Status**: Merged cleanly into `main` (Merge SHA: `a3dffd5ab19d9403dcf3512742fcdd41817eb940`).

---

## 7. Live Production Deployment Execution (GitHub-Hosted Runner)

Production deployment was triggered from GitHub Actions on the `main` branch:

- **Workflow Run URL**: [https://github.com/Areeb8792/Alg-eCom/actions/runs/46304934283](https://github.com/Areeb8792/Alg-eCom/actions/runs/46304934283)
- **Run ID**: `46304934283`
- **Trigger**: `workflow_dispatch` (release `v1.0.3`)
- **Branch**: `main` (commit `bc13ac8`)
- **Status**: **Completed — Success**

### Execution Stages & Output Evidence:
1. **Branch Authorization**: Confirmed `refs/heads/main` authorization.
2. **Release Immutability & Digest Resolution**: Resolved `v1.0.3` to verified SHA-256 digests from `releases/manifest.json`.
3. **AWS OIDC Authentication**: Keyless authentication via `aws-actions/configure-aws-credentials@v4` assuming `arn:aws:iam::777169386035:role/algions-ecommerce-production-github-deploy-role` in `ap-southeast-1`.
4. **Session Manager & Ansible Setup**: Installed session-manager-plugin, Ansible Core, and collection dependencies.
5. **SSM Online Registration**: Discovered active target instance `i-081d1ff0ce8f38b6e`.
6. **Ansible Application Deployment**:
   ```text
   PLAY RECAP *********************************************************************
   i-081d1ff0ce8f38b6e : ok=27 changed=12 unreachable=0 failed=0 skipped=2 rescued=0 ignored=0
   ```
7. **Post-Deployment Smoke Test Probes (Strict JQ Assertions)**:
   - Target Public IP: `54.251.185.17`
   - Readiness Probe: `https://54.251.185.17/api/v1/health/ready` -> **HTTP 200, status=ok, db=healthy, user=algions_app**
   - Products API: `https://54.251.185.17/api/v1/products` -> **HTTP 200, Total Catalog: 24, Page Count: 20, Sample Slug: statement-puffer**
   - Storefront SPA: `https://54.251.185.17/` -> **HTTP 200**

---

## 8. Failure-Triggered Automated Rollback Drill

To verify that the deployment pipeline detects a failed candidate deployment, automatically triggers rollback, restores the previous known-good release, and fails closed:

- **Workflow Run URL**: [https://github.com/Areeb8792/Alg-eCom/actions/runs/46305805238](https://github.com/Areeb8792/Alg-eCom/actions/runs/46305805238)
- **Run ID**: `46305805238`
- **Trigger**: `workflow_dispatch` (drill simulation trigger)
- **Branch**: `main` (commit `8c899f9`)
- **Workflow Status**: **Completed — Failure** (as required by CI/CD governance)

### Automated Rollback Lifecycle:
1. Candidate deployment succeeded via Ansible SSM.
2. Smoke test probe detected simulated failure condition and failed closed with exit code 1 (`SIMULATED_FAILURE_DRILL`).
3. GitHub Actions step `Trigger Automated Rollback on Deployment or Smoke Failure` (`if: failure()`) executed automatically.
4. Invoked `ansible-playbook playbooks/rollback.yml` over AWS SSM.
5. Rollback Playbook Output:
   ```text
   TASK [Check if previous release metadata exists] -> ok: [i-081d1ff0ce8f38b6e]
   TASK [Assert previous release contains validated immutable GHCR image digests] -> ok: [i-081d1ff0ce8f38b6e] => All assertions passed
   TASK [Rollback containers to previous release] -> changed: [i-081d1ff0ce8f38b6e]
   TASK [Poll application readiness after rollback] -> ok: [i-081d1ff0ce8f38b6e] (status 200)
   TASK [Restore current release metadata to previous known-good] -> changed: [i-081d1ff0ce8f38b6e]
   TASK [Persist rolled back images into .env for reboot recovery] -> ok: [i-081d1ff0ce8f38b6e]
   ```
6. **Zero Downtime Guarantee**: The previous known-good release was immediately restored and confirmed healthy, maintaining uninterrupted service for live traffic.

---

## 9. Live Application & Database Fidelity

All live endpoints on `54.251.185.17` verified post-deployment:

| Test Target | URL | Expected Response | Live Verified Result | Status |
| :--- | :--- | :--- | :--- | :--- |
| **HTTP Port 80** | `http://54.251.185.17/api/v1/health/live` | `301 Moved Permanently` | `Location: https://54.251.185.17/api/v1/health/live` | **PASS** |
| **Liveness Probe** | `https://54.251.185.17/api/v1/health/live` | `200 OK` (trusted TLS) | `{"status":"ok","uptimeSeconds":20436,"service":"algions-product-order-api"}` | **PASS** |
| **Readiness Probe** | `https://54.251.185.17/api/v1/health/ready` | `200 OK` (trusted TLS) | `{"status":"ok","checks":{"database":{"status":"healthy","responseTimeMs":1,"user":"algions_app"}}}` | **PASS** |
| **Product Catalog** | `https://54.251.185.17/api/v1/products` | `200 OK` (trusted TLS) | Total: **24 products** intact (`statement-puffer`, `oversized-blazer`, etc.) | **PASS** |
| **Telemetry Protection**| `https://54.251.185.17/api/v1/metrics` | `403 Forbidden` | `Forbidden: Operational telemetry endpoint is restricted to internal monitoring` | **PASS (PROTECTED)** |
| **Frontend Web SPA** | `https://54.251.185.17/` | `200 OK` (trusted TLS) | Served `<title>HEAVY \| Luxury Fashion E-Commerce</title>` | **PASS** |

---

## 10. Disaster Recovery, Backup & Restoration Proof

Automated backups and disaster recovery verification have been proven via live execution:
- **Nightly Backup Automation**: Systemd timer `algions-backup.timer` triggers `scripts/backup-db.sh`, dumping Neon PostgreSQL as compressed `pg_dump -Fc` with table data, generating SHA-256 checksums, and pushing to S3 bucket `algions-ecommerce-production-backups-777169386035`.
- **Isolated DR Restoration (`playbooks/dr_test.yml`)**: Restores S3 backup archives into an ephemeral disposable container (`algions-dr-verify-isolated`), confirming:
  - `products`: **24 records**
  - `users`: **1 record**
  - `admin_users`: **1 record**
  - `orders`: **3 records**
  - `audit_events`: **1 record**
- **Non-Destructive Guarantee**: Live Neon production database is **never** dropped or reset during verification.

---

## 11. Final Acceptance Gate Closure Matrix

| Acceptance Requirement | Verification Evidence | Status |
| :--- | :--- | :--- |
| **Publicly Trusted IP HTTPS** | Let's Encrypt shortlived profile certificate issued for `54.251.185.17`; verified with `curl` without `-k` | **VERIFIED** |
| **Digest-Only Deployment** | Strict regex requiring `@sha256:` 64-hex digests; mutable tags rejected | **VERIFIED** |
| **GitHub PR Merged** | PR #1 merged cleanly into `main` after all quality & security checks passed | **VERIFIED** |
| **GitHub Actions Deploy** | Run 46304934283 executed on `main` via OIDC & Ansible SSM; all smoke tests passed | **VERIFIED** |
| **Automated Rollback Drill** | Run 46305805238 detected failure, invoked rollback playbook, restored release, and exited non-zero | **VERIFIED** |
| **Zero Infrastructure Drift** | `terraform plan` confirms 0 to add, 0 to change, 0 to destroy | **VERIFIED** |
| **AWS Free Plan Compliance** | Host is `t3.small` (AL2023, 2 GiB RAM, standard CPU credits); 0 billable upgrades | **VERIFIED** |
| **Zero Port 22 SSH** | Port 22 closed; host management exclusively via AWS Systems Manager | **VERIFIED** |
| **Neon Database Integrity** | All 24 catalog products intact; least-privilege role `algions_app` enforced | **VERIFIED** |
| **Telemetry Protection** | Edge endpoint `/api/v1/metrics` returns HTTP 403 Forbidden to external callers | **VERIFIED** |
| **Observability & Alerts** | CloudWatch alarms in OK state; SNS alert topic operational | **VERIFIED** |
