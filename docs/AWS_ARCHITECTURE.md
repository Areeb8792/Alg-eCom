# Algions E-Commerce — AWS Cloud Architecture Specification

**Project**: Algions AI Labs – Cloud Deployment & CI/CD E-Commerce Platform  
**Target Infrastructure**: Amazon Web Services (AWS)  
**Architecture Pattern**: Single-Instance Cost-Conscious Production Host with Zero-Trust Security  
**IaC & Automation**: Terraform 1.10+ & Ansible Core over AWS Systems Manager  

---

## 1. Executive Summary & Design Principles

The Algions AWS deployment platform is engineered to balance **production-grade security, repeatability, and operational reliability** with **strict cloud cost containment**. 

Instead of provisioning expensive managed clusters (such as AWS EKS, ECS Fargate, or multi-AZ RDS) that accumulate substantial hourly charges, this architecture concentrates workloads onto a single hardened **Amazon Linux 2023 EC2 host (`t3.medium`)** orchestrated via **Docker Compose**, backed by **persistent EBS storage**, protected by **AWS Secrets Manager**, and managed agentlessly via **AWS Systems Manager (SSM)**.

### Key Architectural Pillars:
1. **Zero Open Ingress (No Public Port 22 SSH)**: Inbound traffic is strictly limited to HTTP (port 80) and HTTPS (port 443). All administration, terminal access, and Ansible configuration occur over encrypted AWS SSM Session Manager channels.
2. **Persistent Storage Decoupling**: Database state resides on an independent encrypted gp3 EBS volume (`/dev/sdf`), decoupled from the EC2 root volume. EC2 instances can be stopped, terminated, or rebuilt without data loss.
3. **Secrets Segregation**: No plaintext passwords or connection strings are stored in Git, Terraform state, or GitHub Secrets. Credentials reside in AWS Secrets Manager and are injected directly on the host using the instance IAM profile.
4. **Disaster Recovery by Default**: Automated nightly compressed PostgreSQL dumps (`pg_dump -Fc`) with cryptographic SHA-256 integrity verification synchronized to an encrypted S3 bucket.
5. **Native S3 State Locking**: Terraform state uses modern Terraform 1.10+ native S3 state locking (`use_lockfile = true`), completely eliminating deprecated DynamoDB lock tables.

---

## 2. End-to-End Architecture Diagram

```mermaid
flowchart TD
    subgraph "Public Internet"
        USER[Public Shoppers]
        GH[GitHub Actions CI/CD Runner]
    end

    subgraph "AWS Cloud (us-east-1)"
        subgraph "Dedicated VPC (10.0.0.0/16)"
            IGW[Internet Gateway]
            subgraph "Public Subnet (10.0.1.0/24)"
                EIP[Elastic IP: Persistent Public IPv4]
                SG[Security Group: Ingress 80/443 Only\nEgress All 0.0.0.0/0]
                
                subgraph "EC2 Host (Amazon Linux 2023 - t3.medium)"
                    SSM_AGENT[AWS SSM Agent]
                    ROOT_EBS[Encrypted gp3 Root EBS: 30GB]
                    
                    subgraph "Docker Compose Application Stack"
                        NGINX["algions-nginx (:80 / :443)\nTLS Termination / Static React SPA"]
                        API["algions-api (:4000)\nExpress / Node.js 24 LTS"]
                        POSTGRES["algions-postgres (:5432)\nPostgreSQL 16 Alpine"]
                        PROM["algions-prometheus (:9090)\nTime-series Telemetry"]
                        GRAFANA["algions-grafana (127.0.0.1:3001)\nPrivate - Loopback Only"]
                    end
                end
            end
        end

        subgraph "Persistent Storage & Backups"
            DB_EBS["Independent Persistent gp3 EBS (20GB)\nMounted at /opt/algions/data/postgres\n[Preserved on EC2 Rebuild]"]
            S3_BAK["Encrypted S3 Backup Bucket\nAES-256 / Versioning / 30d Lifecycle"]
            S3_SSM["S3 Ansible SSM Buffer Bucket\nTransient Files / 1d Lifecycle"]
            S3_STATE["Encrypted S3 Terraform State Bucket\nNative S3 Lock: use_lockfile=true"]
        end

        subgraph "Security & Identity"
            SECRETS["AWS Secrets Manager\nContainer: algions-ecommerce/production/credentials"]
            IAM_EC2["IAM Instance Profile\nSSM + SecretsManager:Get + S3:Put/Get + CW"]
            IAM_OIDC["GitHub Actions OIDC Provider\nScoped Roles: Infra & Deploy"]
        end

        subgraph "Observability & Alerting"
            CW_LOGS["CloudWatch Log Group\n/algions/production/containers (14d retention)"]
            CW_ALARMS["CloudWatch Alarms\n• CPU > 80% (10m)\n• StatusCheckFailed (2m)"]
            SNS["SNS Alert Topic\nEmail / Ops Notifications"]
        end
    end

    USER -->|HTTPS :443| EIP
    EIP --> SG
    SG --> NGINX
    NGINX -->|Proxy /api/| API
    API -->|Port 5432 / least-privilege| POSTGRES
    POSTGRES --- DB_EBS

    GH -->|OIDC Federation| IAM_OIDC
    IAM_OIDC -->|Ansible over SSM| SSM_AGENT
    SSM_AGENT -->|Configure / Deploy| Docker Compose Application Stack

    POSTGRES -.->|Nightly pg_dump| S3_BAK
    EC2 Host -.->|Fetch .env directly| SECRETS
    CW_ALARMS --> SNS
```

---

## 3. Network Architecture & Traffic Flow

### Ingress Flow (Shopper Traffic)
1. Custom domain DNS (`algions.weareeb.tech`) resolves to the persistent **Elastic IP** (`54.251.185.17`) associated with the EC2 host.
2. The **AWS Security Group** filters traffic, permitting only TCP 80 and TCP 443. All other ports (including SSH port 22 and PostgreSQL port 5432) are dropped at the hypervisor boundary.
3. Traffic reaches **Nginx 1.30**:
   - HTTP (80) permits Let's Encrypt ACME HTTP-01 challenge requests under `/.well-known/acme-challenge/` and redirects all other traffic with `301 Moved Permanently` to `https://$host$request_uri`.
   - HTTPS (443) terminates TLS via SNI using the Let's Encrypt domain certificate for `algions.weareeb.tech` (`/etc/nginx/ssl/live/`) while preserving the Let's Encrypt short-lived IP certificate (`/etc/nginx/ssl/ip/`) on the default fallback server block.
   - Static asset requests (`/`, `/assets/*`) are served directly from the compiled React Vite bundle.
   - Dynamic API requests (`/api/*`) are reverse-proxied internally to `api:4000` with proxy headers (`X-Real-IP`, `X-Forwarded-For`, `X-Forwarded-Proto`), while `/api/v1/metrics` is blocked publicly (`403`).

### Control Plane Flow (DevOps Administration & CI/CD)
1. **GitHub Actions** requests a short-lived JSON Web Token from the GitHub OIDC provider.
2. AWS Security Token Service (STS) validates the token against the **GitHub OIDC Identity Provider** in AWS, verifying the repository is `Areeb8792/Alg-eCom`.
3. GitHub Actions assumes the scoped IAM deployment role (`algions-ecommerce-production-github-deploy-role`).
4. **Ansible** connects to the EC2 host using the `amazon.aws.aws_ssm` connection plugin via the AWS Systems Manager control plane.
5. S3 bucket `algions-ecommerce-production-ansible-ssm-<account_id>` is used exclusively as a temporary buffer for staging Ansible module payloads, with an automated 1-day lifecycle purge rule.

---

## 4. Storage Decoupling Architecture

A critical flaw in standard single-instance setups is storing database files on the EC2 root volume. If the instance is rebuilt, terminated, or corrupted, all database records are lost.

In this architecture:
- **Root EBS Volume**: 30GB gp3 encrypted with default KMS. Contains OS packages, Docker engine, and temporary container layers. Configured with `delete_on_termination = true`.
- **Database EBS Volume**: 20GB gp3 encrypted, provisioned as an independent Terraform resource (`aws_ebs_volume.postgres_data`). Attached as `/dev/sdf` and mounted at `/opt/algions/data/postgres`. Configured with `delete_on_termination = false`.
- **Recovery Procedure**: If the EC2 host fails, Terraform or the operator creates a replacement EC2 instance in the same Availability Zone and re-attaches the existing EBS volume. The Ansible `storage` role detects the existing ext4 filesystem, skips formatting, and mounts the volume with full data integrity.

---

## 5. Least-Privilege Database Role Architecture

The PostgreSQL database maintains four distinct permission tiers:
1. **Bootstrap Superuser (`postgres`)**: Exists only during initial engine boot to execute initial DDL.
2. **Migration Admin (`algions_admin`)**: Owns all public schema tables and sequences. Exclusively permitted to run `ALTER TABLE`, migrations, and schema updates via one-shot migration containers.
3. **Runtime Application (`algions_app`)**: Granted `SELECT`, `INSERT`, `UPDATE`, `DELETE` on commerce tables. Crucially, access to `audit_events` is strictly append-only (`INSERT`, `SELECT` only; `UPDATE`, `DELETE`, `TRUNCATE` revoked).
4. **Backup Role (`algions_backup`)**: Possesses read-only `SELECT` permissions across all tables and sequences for non-blocking `pg_dump` operations.

---

## 6. Observability & SRE Runbook Summary

- **CloudWatch Alarms**:
  - `high-cpu`: Triggers if CPU exceeds 80% for 10 minutes.
  - `status-check-failed`: Triggers if hypervisor or OS status check fails.
- **Log Management**:
  - Docker daemon rotates container logs at 50MB with 3 file retention.
  - System messages stream to `/algions/production/containers` with a 14-day bounded retention.
- **Private Dashboards**:
  - Grafana is bound exclusively to `127.0.0.1:3001` on the loopback interface.
  - Operators access Grafana securely using AWS SSM Port-Forwarding:
    ```bash
    aws ssm start-session --target <instance_id> --document-name AWS-StartPortForwardingSession --parameters '{"portNumber":["3001"],"localPortNumber":["3001"]}'
    ```
