# Algions Multi-Cloud Extension: Microsoft Azure & DevSecOps Implementation Report

**Date:** 9 December 2026  
**Branch:** `feature/azure-integration`  
**Environment:** `staging` (Isolated from AWS Production & Neon Production DB)  
**Region:** `indiasouthcentral` (Selected per Azure for Students allowed-locations policy; Scheduled Query Rule in `malaysiawest`)

---

## 1. Executive Summary

The Algions e-commerce platform was extended from a single-cloud AWS deployment into a multi-cloud AWS + Microsoft Azure architecture without modifying, interrupting, or risking existing AWS production (`https://algions.weareeb.tech`). Using isolated Terraform state (`infra/azure/terraform/`) and Ansible automation (`infra/azure/ansible/`), a hardened Ubuntu 24.04 LTS Azure VM (`Standard_B1ms`), Virtual Network, Network Security Group, private Azure Blob Storage account, Log Analytics workspace, and Azure Monitor alerting stack were provisioned and verified.

The production-pinned GHCR container images (`alg-ecom/api` and `alg-ecom/web` at `v1.0.5`) were deployed onto the Azure VM alongside an isolated PostgreSQL 16 container (`algions-az-postgres`). Live HTTP health endpoints (`/`, `/api/v1/health/live`, `/api/v1/health/ready`) returned `200 OK` (and `/api/v1/metrics` returned `403 Forbidden`), real host telemetry (`AlgionsAuth_CL`, `AlgionsSyslog_CL`, `AlgionsPerf_CL`) was ingested into Log Analytics, and KQL threat hunting queries were executed against actual telemetry.

---

## 2. AWS vs. Azure Architecture Comparison

| Layer | AWS Production (`ap-southeast-1`) | Azure Staging (`indiasouthcentral`) |
| :--- | :--- | :--- |
| **IaC & State** | Terraform (`infra/terraform/`, S3 remote state) | Terraform (`infra/azure/terraform/`, isolated local state) |
| **Compute** | EC2 `t3.small` (Amazon Linux 2023) | Azure Linux VM `Standard_B1ms` (Ubuntu 24.04 LTS, 30 GB `Standard_LRS` OS disk) |
| **Networking** | VPC (`10.0.0.0/16`), Public Subnet, IGW, Security Group | VNet (`10.20.0.0/16`), Subnet (`10.20.1.0/24`), Static Standard Public IP, NSG |
| **Ingress / SSH** | HTTP/HTTPS (80/443), zero SSH (SSM Session Manager) | HTTP (80), SSH (22) restricted to operator `/32` IP, explicit Deny-All rule |
| **Database** | Managed Neon PostgreSQL (Singapore) | Isolated `postgres:16-alpine` container (`pgdata_azure` Docker volume) |
| **Edge Proxy** | Nginx with Let's Encrypt TLS (HTTPS) | Nginx HTTP reverse proxy (`infra/azure/nginx/default.conf`, no TLS cert claimed) |
| **Object Storage** | Encrypted private S3 bucket (`backups`) | Private Storage Account (`stalgionsyzcf5u`, TLS 1.2, HTTPS-only, `algions-backups`) |
| **Monitoring & Logs** | CloudWatch Logs + CloudWatch Metric Alarms + SNS | Log Analytics Workspace (`law-algions-staging-yzcf5u`) + DCR + Action Group + Metric & KQL Alerts |
| **Security Posture** | IAM Least-Privilege + IMDSv2 + Trivy | Microsoft Defender for Cloud (Free `FoundationalCspm`) + UFW + `fail2ban` + SSH key-only |
| **CI/CD** | GitHub Actions AWS OIDC workflows | GitHub Actions Azure OIDC workflow template (`infra/azure/ci/azure-deploy.yml`) |

---

## 3. Multi-Cloud Architecture Diagram

```mermaid
flowchart LR
    User["Operator / User Browser"] -->|"HTTP :80"| PIP["Azure Public IP (pip-algions-staging)"]
    User -.->|"SSH :22 (Operator /32 Only)"| NSG["Azure NSG (nsg-algions-staging)"]
    PIP --> NSG
    NSG --> NIC["NIC (10.20.1.4)"]
    NIC --> VM["Azure VM (vm-algions-staging / Standard_B1ms)"]

    subgraph VM_Stack["Ubuntu 24.04 LTS + UFW + fail2ban + Docker"]
        Nginx["algions-az-nginx (GHCR web v1.0.5)"] -->|"Proxy /api/"| API["algions-az-api (GHCR api v1.0.5)"]
        API -->|"TCP 5432 (internal_network)"| PG["algions-az-postgres (postgres:16-alpine)"]
        Shipper["azure-log-shipper.py (cron */2)"]
    end

    Shipper -->|"HTTPS HMAC-SHA256"| LAW["Log Analytics (law-algions-staging-yzcf5u)"]
    LAW --> Alerts["Azure Monitor Alerts & KQL Hunting"]
    PG -->|"pg_dump gzip"| Blob["Azure Storage Private Container (algions-backups)"]

    AWS["Existing AWS Prod (https://algions.weareeb.tech)"] ---|"Untouched & Isolated"| Neon["Neon Prod DB"]
```

---

## 4. Verification Status Matrix

| Capability | Status | Notes / Evidence |
| :--- | :--- | :--- |
| Azure CLI auth & subscription check | **Implemented and verified** | `Azure for Students` active; providers registered; policy & quotas verified |
| Azure VNet, Subnet, NSG, Public IP, NIC | **Implemented and verified** | Provisioned via Terraform; NSG restricts SSH to operator `/32` and HTTP to 80 |
| Azure Linux VM (`Standard_B1ms`, Ubuntu 24.04) | **Implemented and verified** | SSH key-only auth; password & root login disabled; 2 GB swap configured |
| Storage Account & Private Blob Container | **Implemented and verified** | TLS 1.2 enforced; public blob access disabled (`stalgionsyzcf5u` / `algions-backups`); backup script deployed |
| System-Assigned Managed Identity & RBAC | **Blocked by permissions, quotas, cost or time** | Blocked by university Entra ID tenant directory-object quota (`FailedIdentityOperation`); code retained behind `enable_managed_identity` toggle |
| Algions Docker deployment & DB migration | **Implemented and verified** | Isolated `postgres:16-alpine`, GHCR `api` & `web` (`v1.0.5`), HTTP 200 on `/` & `/api/v1/health/ready`, 403 on `/api/v1/metrics` |
| Log Analytics Workspace & Alert Rules | **Implemented and verified** | `law-algions-staging-yzcf5u` (0.5 GB/day cap), `ag-algions-staging`, High CPU & Availability metric alerts, SSH KQL Scheduled Query Rule |
| Azure Monitor Linux Agent (AMA) extension | **Blocked by permissions, quotas, cost or time** | AMA requires Managed Identity (blocked by tenant quota); replaced by verified HTTPS Data Collector API shipper (`azure-log-shipper.py`) |
| Live KQL telemetry & threat hunting queries | **Implemented and verified** | Executed against `AlgionsAuth_CL` (480 rows), `AlgionsSyslog_CL` (300 rows), `AlgionsPerf_CL` (6 rows) |
| Microsoft Defender for Cloud (Free CSPM) | **Implemented and verified** | `FoundationalCspm` & `Discovery` active at zero paid cost; paid plans kept `Free` |
| Microsoft Sentinel onboarding & rules | **Not implemented** | Replaced by equivalent Log Analytics KQL + Scheduled Query Rule alert (`alert-algions-staging-ssh-failures`) |
| GitHub Actions Azure OIDC workflow | **Implemented but awaiting verification** | [azure-deploy.yml](file:///home/areeb/my_personal/algions/infra/azure/ci/azure-deploy.yml) created & validated locally; staged in `infra/azure/ci/` because local `gh` OAuth token lacks `workflow` scope to push to `.github/workflows/` |

---

## 5. Infrastructure Resource Inventory & File Locations

### Provisioned Azure Resources (`rg-algions-staging-az`)
- **Virtual Network / Subnet:** `vnet-algions-staging` (`10.20.0.0/16`), `snet-algions-staging-app` (`10.20.1.0/24`)
- **NSG & NIC:** `nsg-algions-staging`, `nic-algions-staging` (`10.20.1.4`)
- **Public IP:** `pip-algions-staging` (`172.128.34.245`, Standard Static)
- **Compute & Disk:** `vm-algions-staging` (`Standard_B1ms`), `osdisk-algions-staging` (30 GB `Standard_LRS`)
- **Storage:** `stalgionsyzcf5u` (`Standard_LRS`, private container `algions-backups`)
- **Monitoring:** `law-algions-staging-yzcf5u` (`PerGB2018`, 30d retention, 0.5 GB/day quota), `dcr-algions-staging-linux`, `ag-algions-staging`, `alert-algions-staging-high-cpu`, `alert-algions-staging-vm-unavailable`, `alert-algions-staging-ssh-failures` (`malaysiawest`)

### Repository File Locations
- **Terraform (Azure):** [versions.tf](file:///home/areeb/my_personal/algions/infra/azure/terraform/versions.tf), [variables.tf](file:///home/areeb/my_personal/algions/infra/azure/terraform/variables.tf), [main.tf](file:///home/areeb/my_personal/algions/infra/azure/terraform/main.tf), [network.tf](file:///home/areeb/my_personal/algions/infra/azure/terraform/network.tf), [compute.tf](file:///home/areeb/my_personal/algions/infra/azure/terraform/compute.tf), [storage.tf](file:///home/areeb/my_personal/algions/infra/azure/terraform/storage.tf), [monitoring.tf](file:///home/areeb/my_personal/algions/infra/azure/terraform/monitoring.tf), [outputs.tf](file:///home/areeb/my_personal/algions/infra/azure/terraform/outputs.tf)
- **App & Proxy:** [docker-compose.azure.yml](file:///home/areeb/my_personal/algions/docker-compose.azure.yml), [default.conf](file:///home/areeb/my_personal/algions/infra/azure/nginx/default.conf)
- **Ansible:** [provision_and_deploy.yml](file:///home/areeb/my_personal/algions/infra/azure/ansible/playbooks/provision_and_deploy.yml), [verify.yml](file:///home/areeb/my_personal/algions/infra/azure/ansible/playbooks/verify.yml), [rollback.yml](file:///home/areeb/my_personal/algions/infra/azure/ansible/playbooks/rollback.yml)
- **Scripts & Security:** [azure-log-shipper.py](file:///home/areeb/my_personal/algions/scripts/azure-log-shipper.py), [backup-db-azure.sh](file:///home/areeb/my_personal/algions/scripts/backup-db-azure.sh), [kql_threat_hunting.md](file:///home/areeb/my_personal/algions/infra/azure/security/kql_threat_hunting.md), [incident_response_playbooks.md](file:///home/areeb/my_personal/algions/infra/azure/security/incident_response_playbooks.md)
- **CI/CD:** [azure-deploy.yml](file:///home/areeb/my_personal/algions/infra/azure/ci/azure-deploy.yml)

---

## 6. Application Deployment Verification (Sanitized Live Outputs)

```text
$ curl -fsSI http://172.128.34.245/ | head -n 4
HTTP/1.1 200 OK
Server: nginx/1.31.10
Content-Type: text/html

$ curl -fsS http://172.128.34.245/api/v1/health/ready
{"status":"ok","timestamp":"2026-12-09T13:22:29.391Z","uptimeSeconds":202,"service":"algions-product-order-api","checks":{"database":{"status":"healthy","responseTimeMs":0,"user":"algions_admin"}}}

$ curl -s -o /dev/null -w "metrics_status=%{http_code}\n" http://172.128.34.245/api/v1/metrics
metrics_status=403
```

All three containers (`algions-az-postgres`, `algions-az-api`, `algions-az-nginx`) reported `Up (healthy)`, `nginx -t` passed, and existing AWS production (`https://algions.weareeb.tech/api/v1/health/ready`) remained healthy (`uptimeSeconds: 660707`, `status: ok`) throughout the deployment.

---

## 7. Monitoring, KQL Results & Security Posture

### Live KQL Query Results (Verified Telemetry)

1. **Synthetic Failed SSH Event Detection (`AlgionsAuth_CL` — Synthetic Test Data):**
```kql
AlgionsAuth_CL
| where RawMessage_s has_any ('Failed password', 'Invalid user')
| project TimeGenerated, Computer, RawMessage_s
| take 5
```
*Observed Result:* Returned injected `SYNTHETIC_TEST Failed password for invalid user threat_hunt_probe from 203.0.113.99 port 55555 ssh2` logged on `vm-algions-staging`.

2. **Real Privilege Escalation Audit (`AlgionsAuth_CL` — Real OS Events):**
```kql
AlgionsAuth_CL
| where RawMessage_s has 'sudo:' and RawMessage_s has 'COMMAND='
| summarize SudoCount=count() by Computer
```
*Observed Result:* `vm-algions-staging | SudoCount: 140` (real `sudo` invocations generated during Ansible provisioning).

3. **Real Host Performance Summary (`AlgionsPerf_CL` — Real OS Metrics):**
```kql
AlgionsPerf_CL
| summarize AvgLoad1m=round(avg(Load1m_d),2), AvgMemUsedPct=round(avg(MemUsedPct_d),1), MaxDiskUsedPct=max(DiskUsedPct_d) by Computer
```
*Observed Result:* `vm-algions-staging | AvgLoad1m: 0.77 | AvgMemUsedPct: 34.5 | MaxDiskUsedPct: 19.4`.

4. **Azure Monitor Platform Metrics (`Percentage CPU`):**
Observed 1-minute averages on `vm-algions-staging`: `19.625%`, `10.585%`, `30.955%` during container deployment.

### Defender for Cloud & Security Findings
- `FoundationalCspm` and `Discovery` are active (`Standard` free baseline); all paid Defender plans (`VirtualMachines`, `StorageAccounts`, `Containers`, `CloudPosture`) remain `Free`.
- Newly registered `Microsoft.Security` returned `[]` for `az security assessment list` because initial subscription assessment evaluation requires additional propagation time.
- **Detection Gaps:**
  - NSG Flow Logs are not enabled; external port scans blocked at the NSG never reach `auth.log`.
  - Docker uses bounded `json-file` logs rather than shipping container stdout/stderr to Log Analytics (mitigated by host inspection and Nginx/API health checks).
  - AMA + Managed Identity + Sentinel could not be activated due to university Entra ID tenant directory-object quota and time/cost constraints.

---

## 8. Cost Management, Estimates & Cleanup

- **Estimated Hourly / Monthly Run Rate (Estimated, not actual billed usage):**
  - `Standard_B1ms` VM (1 vCPU, 2 GiB): ~\$0.021/hr (~\$15.11/mo if running 24/7)
  - 30 GB `Standard_LRS` OS Disk: ~\$1.54/mo
  - Standard Static Public IP: ~\$3.65/mo
  - Storage Account (`Standard_LRS`) + Log Analytics (`0.5 GB/day` cap) + 3 Monitor Alerts: ~\$0.50–\$1.50/mo
  - **Total Estimated Cost:** ~\$21–22/month if left running continuously (~< \$0.05 for a 1-hour demo).
- **Important:** Budget alerts notify only and do **not** automatically stop billing. Always deallocate or destroy resources after demos.

### Deallocate VM (Stops Compute Billing, Keeps Disk/IP)
```bash
az vm deallocate -g rg-algions-staging-az -n vm-algions-staging
```

### Full Azure Cleanup (Scoped Exclusively to Azure State)
```bash
export ARM_SUBSCRIPTION_ID=$(az account show --query id -o tsv)
terraform -chdir=infra/azure/terraform destroy -auto-approve
```
*(Never run `destroy` inside `infra/terraform/`, which manages AWS production.)*

---

## 9. Troubleshooting Log (Real Issues Resolved)

1. **Azure Policy Region Block (`southeastasia`):** `Azure for Students` policy restricted regions to `indiasouthcentral`, `uaenorth`, `koreacentral`, `malaysiawest`, `indonesiacentral`. Resolved by deploying compute/storage/LAW in `indiasouthcentral` (with unrestricted `Standard_B1ms` quota).
2. **Entra ID Tenant Directory Object Quota (`FailedIdentityOperation`):** University tenant (`lpu.in`) hit its global directory-object cap, blocking VM System-Assigned Managed Identity and AMA. Resolved by parameterizing `enable_managed_identity = false` and deploying `azure-log-shipper.py` over the Log Analytics HTTP Data Collector API.
3. **Scheduled Query Rule Regional Availability:** `microsoft.insights/scheduledqueryrules` is unavailable in `indiasouthcentral`. Resolved by placing the rule in policy-allowed `malaysiawest` with `skip_query_validation = true`.
4. **Nginx Container Restart Loop:** Custom `/docker-entrypoint.sh` attempted to write `/etc/nginx/conf.d/default.conf` on a `:ro` bind mount. Resolved by setting `entrypoint: ["nginx", "-g", "daemon off;"]` in `docker-compose.azure.yml`.
