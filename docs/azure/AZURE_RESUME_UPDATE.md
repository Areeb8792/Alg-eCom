# Algions Azure Integration — Resume & 60-Second Pitch Updates

*(Strict accuracy rule: Mentions only services actually implemented and verified in this session. Claims no unearned Microsoft certifications.)*

---

## 1. Concise Azure Technical Skills Line (1 Line)

`Cloud & Security: AWS (EC2, VPC, S3, CloudWatch), Microsoft Azure (VM, VNet/NSG, Blob Storage, Log Analytics, Azure Monitor, KQL, Defender CSPM), Terraform, Ansible, Docker`

---

## 2. Replacement Algions Project Bullet (34 Words)

> Extended Algions into a multi-cloud AWS/Azure platform using isolated Terraform state and Ansible to provision a hardened Azure VM, VNet/NSG, private Blob backups, Dockerized app/PostgreSQL stack, and Log Analytics KQL threat-hunting alerts.

---

## 3. Updated Algions Technology Stack Line

`TypeScript, Node.js, Express, React, PostgreSQL 16, Docker Compose, Nginx, Terraform, Ansible, GitHub Actions (OIDC), AWS (EC2, VPC, S3, CloudWatch, SSM), Microsoft Azure (VM, VNet, NSG, Blob Storage, Log Analytics, Azure Monitor, KQL, Defender CSPM)`

---

## 4. Four Alternative ATS-Friendly Project Bullets

1. **Infrastructure & Multi-Cloud:** Architected isolated Microsoft Azure staging infrastructure (`VNet`, `NSG`, `Ubuntu VM`, `Blob Storage`) with Terraform and Ansible alongside AWS production, preserving zero-downtime separation and reproducible `docker-compose` deployments.
2. **Security Monitoring & KQL:** Implemented Azure Monitor, Log Analytics (`0.5 GB/day` cap), and custom KQL threat-hunting queries across auth/syslog/perf telemetry to detect SSH brute-force probes, `sudo` escalations, and resource saturation.
3. **Hardening & Posture Management:** Hardened Azure network/host perimeters using `/32`-restricted NSG rules, key-only SSH, `UFW`, `fail2ban`, TLS 1.2 private Blob storage, and Microsoft Defender for Cloud free CSPM posture evaluation.
4. **Automation & Troubleshooting:** Diagnosed and resolved Azure region policies, Entra ID directory-object quotas, and Nginx read-only container entrypoint failures; built an OIDC-based GitHub Actions deployment and rollback pipeline.

---

## 5. 60-Second Interview Explanation

> "I extended my production Algions e-commerce platform from AWS into a multi-cloud AWS and Microsoft Azure deployment while keeping AWS production and its Neon database completely isolated and untouched. On a dedicated Git branch, I created a separate Terraform root for Azure to provision a Virtual Network, a least-privilege Network Security Group locking SSH to my `/32` IP, a `Standard_B1ms` Ubuntu VM, a private TLS-1.2 Blob Storage account for PostgreSQL backups, and a Log Analytics workspace with metric and KQL alerts.
>
> Using Ansible, I hardened the VM with key-only SSH, UFW, and `fail2ban`, deployed the immutable SHA256-pinned GHCR containers alongside an isolated PostgreSQL 16 database, and verified `200 OK` on the frontend and API readiness endpoints while keeping `/api/v1/metrics` blocked at `403`. When the university Entra ID tenant hit its Managed Identity quota, I adapted by deploying a lightweight Log Analytics HTTP Data Collector shipper and ran live KQL threat-hunting queries against real `sudo`, syslog, performance, and synthetic SSH test events."
