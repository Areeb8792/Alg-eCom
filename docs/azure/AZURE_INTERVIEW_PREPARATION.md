# Algions Azure & DevSecOps Interview Preparation Guide (AB InBev Digital Core)

---

## 1. Service-by-Service Breakdown (Implemented & Verified)

### 1. Azure Resource Group (`rg-algions-staging-az`)
- **What it is:** Logical lifecycle container grouping all Azure resources for an environment.
- **Why implemented:** Enables single-command auditing, tagging, RBAC scoping, and safe `terraform destroy` without touching AWS.
- **How implemented:** `azurerm_resource_group.main` in [main.tf](file:///home/areeb/my_personal/algions/infra/azure/terraform/main.tf).
- **AWS Equivalent:** AWS Resource Groups / Tagging + CloudFormation Stack boundary.
- **Important Keywords:** `location`, `tags`, `prevent_deletion_if_contains_resources`.
- **Verify:** `az group show -n rg-algions-staging-az`
- **Troubleshoot:** Region errors usually indicate Azure Policy `Allowed resource deployment regions` restrictions.
- **AB InBev Fit:** Governance, environment isolation, and clean operational lifecycle management.

### 2. Azure Virtual Network, Subnet, Public IP & NSG
- **What it is:** Software-defined L3/L4 cloud network (`10.20.0.0/16`) with stateful Network Security Group rules.
- **Why implemented:** Enforces least-privilege network ingress (HTTP 80 public, SSH 22 locked to operator `/32` IP, explicit `Deny-All-Other-Inbound`).
- **How implemented:** [network.tf](file:///home/areeb/my_personal/algions/infra/azure/terraform/network.tf).
- **AWS Equivalent:** Amazon VPC, Subnet, Elastic IP, and Security Group.
- **Important Keywords:** `address_space`, `service_endpoints`, `priority`, `Deny-All-Other-Inbound`, `Standard` SKU Public IP.
- **Verify:** `az network nsg rule list -g rg-algions-staging-az --nsg-name nsg-algions-staging -o table`
- **Troubleshoot:** Connection timeouts on SSH usually mean the operator's dynamic ISP IP changed (`allowed_ssh_cidrs` needs updating).
- **AB InBev Fit:** Core cloud networking and perimeter hardening.

### 3. Azure Linux Virtual Machine (`vm-algions-staging`, `Standard_B1ms`)
- **What it is:** Burstable 1 vCPU / 2 GiB RAM Ubuntu 24.04 LTS IaaS compute host with 30 GB `Standard_LRS` managed OS disk.
- **Why implemented:** Cost-optimized compute host running Dockerized Algions API, Nginx, and isolated PostgreSQL.
- **How implemented:** [compute.tf](file:///home/areeb/my_personal/algions/infra/azure/terraform/compute.tf) + Ansible OS hardening in [provision_and_deploy.yml](file:///home/areeb/my_personal/algions/infra/azure/ansible/playbooks/provision_and_deploy.yml).
- **AWS Equivalent:** Amazon EC2 (`t3.small`) + EBS (`gp3`).
- **Important Keywords:** `disable_password_authentication = true`, `admin_ssh_key`, `Standard_LRS`, `ufw`, `fail2ban`.
- **Verify:** `az vm get-instance-view -g rg-algions-staging-az -n vm-algions-staging` and `ssh` connectivity.
- **Troubleshoot:** Quota/SKU errors (`SkuNotAvailable`) are solved via `az vm list-skus` and `az vm list-usage`. Memory pressure is mitigated with a 2 GB swapfile.
- **AB InBev Fit:** Compute operations, Linux administration, and cost optimization.

### 4. Azure Storage Account & Private Blob Container (`stalgionsyzcf5u`)
- **What it is:** Durable object storage (`Standard_LRS`) with a private container (`algions-backups`) for PostgreSQL disaster-recovery dumps.
- **Why implemented:** Off-site encrypted backup target enforcing TLS 1.2+, HTTPS-only, and zero anonymous public blob access.
- **How implemented:** [storage.tf](file:///home/areeb/my_personal/algions/infra/azure/terraform/storage.tf) and [backup-db-azure.sh](file:///home/areeb/my_personal/algions/scripts/backup-db-azure.sh).
- **AWS Equivalent:** Amazon S3 private bucket with TLS-only policy.
- **Important Keywords:** `min_tls_version = "TLS1_2"`, `https_traffic_only_enabled`, `allow_nested_items_to_be_public = false`, `container_access_type = "private"`.
- **Verify:** `az storage blob list --account-name stalgionsyzcf5u --container-name algions-backups`
- **Troubleshoot:** `403` during upload indicates missing RBAC `Storage Blob Data Contributor` (or stale SAS/account key).
- **AB InBev Fit:** Storage operations, backup/DR, and data security.

### 5. Azure Monitor, Log Analytics Workspace & Alerts (`law-algions-staging-yzcf5u`)
- **What it is:** Centralized log ingestion, KQL analytics workspace (`PerGB2018`, 0.5 GB/day cap), platform metrics, Action Group, and Metric/Scheduled Query alerts.
- **Why implemented:** Provides MTTD visibility into CPU spikes, VM availability, SSH brute-force patterns, `sudo` privilege escalation, and host memory/disk saturation.
- **How implemented:** [monitoring.tf](file:///home/areeb/my_personal/algions/infra/azure/terraform/monitoring.tf) + [azure-log-shipper.py](file:///home/areeb/my_personal/algions/scripts/azure-log-shipper.py).
- **AWS Equivalent:** Amazon CloudWatch Logs, CloudWatch Alarms, and SNS.
- **Important Keywords:** `daily_quota_gb`, `retention_in_days`, `data_collection_rule`, `scheduled_query_rules_alert_v2`, `KQL`.
- **Verify:** `az monitor log-analytics query -w <WORKSPACE_ID> --analytics-query "AlgionsAuth_CL | take 5"`
- **Troubleshoot:** Custom tables take 1–2 minutes for initial schema indexing; Scheduled Query Rules require regions that support `microsoft.insights/scheduledqueryrules`.
- **AB InBev Fit:** Security monitoring, KQL threat hunting, and infrastructure observability.

### 6. Microsoft Defender for Cloud (Free CSPM Baseline)
- **What it is:** Built-in Cloud Security Posture Management (`FoundationalCspm` and `Discovery`).
- **Why implemented:** Evaluates resource misconfigurations without enabling paid Defender plans.
- **How implemented:** Registered `Microsoft.Security` and verified pricing tiers via `az security pricing list`.
- **AWS Equivalent:** AWS Security Hub / IAM Access Analyzer (baseline posture checks).
- **Verify:** `az security pricing list -o table` and `az security assessment list -o table`.

---

## 2. 22 Interview Questions & Concise Answers

1. **Q: How did you extend Algions to Azure without risking AWS production?**  
   **A:** I used a separate Git branch (`feature/azure-integration`), a separate Terraform root (`infra/azure/terraform/`) with isolated state, an isolated local PostgreSQL container (`docker-compose.azure.yml`), and never touched AWS resources or the Neon production database.

2. **Q: Why did you deploy to `indiasouthcentral` instead of `southeastasia`?**  
   **A:** Running `az policy assignment list` revealed an `Azure for Students` policy restricting deployments to 5 regions (`indiasouthcentral`, `malaysiawest`, `indonesiacentral`, `koreacentral`, `uaenorth`). I checked quotas (`az vm list-usage`) and SKU availability (`az vm list-skus`) and selected `indiasouthcentral` where `Standard_B1ms` was unrestricted.

3. **Q: What real Entra ID limitation did you encounter, and how did you troubleshoot it?**  
   **A:** `terraform apply` failed with `FailedIdentityOperation` because the university Entra ID tenant exceeded its directory-object quota. I parameterized `enable_managed_identity = false` in Terraform and implemented an HTTPS HMAC-SHA256 Log Analytics shipper (`azure-log-shipper.py`) so real auth/syslog/perf telemetry still reached Log Analytics.

4. **Q: Why did the Nginx container enter a restart loop initially, and how did you fix it?**  
   **A:** `docker logs algions-az-nginx` showed `/docker-entrypoint.sh` failing to write `/etc/nginx/conf.d/default.conf` on a read-only mount. I set `entrypoint: ["nginx", "-g", "daemon off;"]` in `docker-compose.azure.yml` so Nginx booted directly with our Azure HTTP config.

5. **Q: How did you secure SSH and network access on the Azure VM?**  
   **A:** NSG `nsg-algions-staging` allows TCP 80 publicly, restricts TCP 22 to my `/32` IP, and ends with an explicit `Deny-All-Other-Inbound` rule (priority 4096). Inside the VM, Ansible enforces `PasswordAuthentication no`, `PermitRootLogin no`, UFW, and `fail2ban`.

6. **Q: Why didn't you enable HTTPS on the Azure endpoint?**  
   **A:** No public domain or valid CA certificate was bound to the staging Azure IP; claiming HTTPS with an untrusted self-signed cert would be misleading, so Nginx cleanly serves HTTP on port 80 and documents HTTPS as pending DNS/TLS.

7. **Q: How do you protect the Prometheus `/api/v1/metrics` endpoint?**  
   **A:** Nginx explicitly matches `location = /api/v1/metrics` and returns `403 Forbidden`, verified via `curl` returning `metrics_status=403`.

8. **Q: How does KQL threat hunting work in your Azure setup?**  
   **A:** `azure-log-shipper.py` ships `/var/log/auth.log`, `/var/log/syslog`, and host metrics to `AlgionsAuth_CL`, `AlgionsSyslog_CL`, and `AlgionsPerf_CL`. KQL queries hunt for failed SSH logins, brute-force bursts, `sudo` privilege escalation, daemon crashes, and CPU/memory/disk saturation.

9. **Q: How did you validate your SSH threat detection query safely?**  
   **A:** I injected a harmless `logger` marker (`SYNTHETIC_TEST Failed password for invalid user threat_hunt_probe from 203.0.113.99`) on the isolated Azure VM, shipped it to Log Analytics, and verified KQL returned the event—clearly distinguishing synthetic test data from real `sudo` events.

10. **Q: What are the detection gaps in your current telemetry pipeline?**  
    **A:** Three key gaps: (1) NSG-dropped packets aren't logged without NSG Flow Logs, (2) Docker `json-file` container stdout isn't ingested into Log Analytics yet, and (3) direct kernel exploits bypassing `sudo`/PAM need `auditd` or eBPF.

11. **Q: What is the difference between MTTD and MTTR, and how do you measure them?**  
    **A:** MTTD (Mean Time to Detect) is the delay between event timestamp (`TimeGenerated`) and alert firing (`FiredDateTime`), bounded here by our 5-minute alert window. MTTR (Mean Time to Respond) is alert-to-recovery time, shortened by our Ansible `rollback.yml` playbook.

12. **Q: Why did the Scheduled Query Rule fail in `indiasouthcentral`?**  
    **A:** Azure returned `LocationNotAvailableForResourceType` for `microsoft.insights/scheduledqueryrules` in `indiasouthcentral`. I configured `scheduled_query_location = "malaysiawest"` (allowed by policy and supporting the resource type) with `skip_query_validation = true`.

13. **Q: How did you harden the Azure Storage Account?**  
    **A:** Enforced `min_tls_version = "TLS1_2"`, `https_traffic_only_enabled = true`, `allow_nested_items_to_be_public = false`, 7-day soft delete, and `container_access_type = "private"` for `algions-backups`.

14. **Q: How do you control Azure costs in this architecture?**  
    **A:** Used `Standard_B1ms`, `Standard_LRS` disks/storage, 0.5 GB/day Log Analytics ingestion cap, zero paid Defender plans, no Bastion/Firewall/AKS, resource tagging, and `az vm deallocate` / `terraform destroy` cleanup commands.

15. **Q: Do Azure budget alerts automatically stop charges?**  
    **A:** No. Budget alerts only send notifications/trigger action groups unless explicitly wired to an automation runbook that stops/deallocates resources.

16. **Q: How is the Azure CI/CD workflow secured?**  
    **A:** `infra/azure/ci/azure-deploy.yml` uses `id-token: write` for passwordless Azure OIDC login (`azure/login@v2`), runs `terraform fmt/validate`, `ansible-playbook --syntax-check`, Trivy container scanning, and gates `apply`/`rollback` behind a manual-approval `azure-production` environment.

17. **Q: How does your rollback mechanism work if a bad container image is deployed?**  
    **A:** `provision_and_deploy.yml` rotates `releases/current.json` to `releases/previous.json`. Running `rollback.yml` reads the previous immutable `@sha256:` image digests, updates `.env`, restarts Docker Compose, and polls `/api/v1/health/ready`.

18. **Q: Why do you pin GHCR images by SHA256 digest instead of `:latest`?**  
    **A:** Mutable tags like `:latest` can drift or be overwritten, breaking reproducibility and rollback guarantees. SHA256 digests guarantee exact cryptographic immutability across AWS and Azure.

19. **Q: Walk me through your Incident Response steps for a suspected SSH brute-force attack.**  
    **A:** Detect via `alert-algions-staging-ssh-failures` or KQL -> Investigate `SourceIP` and `Accepted` logins -> Contain by tightening NSG port 22 and `fail2ban` -> Remediate by rotating SSH keys and verifying `sshd_config` -> Recover & verify zero unauthorized sessions -> Document in post-mortem.

20. **Q: What is the difference between Liveness (`/health/live`) and Readiness (`/health/ready`) probes?**  
    **A:** `/health/live` confirms the Node.js Express event loop is running; `/health/ready` runs a live PostgreSQL query (`responseTimeMs: 0-2ms`) to confirm the API can actually serve database-backed traffic.

21. **Q: Why did you add a 2 GB swapfile on `Standard_B1ms`?**  
    **A:** `Standard_B1ms` has 2 GiB RAM; running Postgres + Node.js + Nginx + Docker builds/pulls can cause transient memory spikes. A 2 GB swapfile with `vm.swappiness=10` prevents OOM kills without hurting steady-state latency.

22. **Q: How does `terraform` in `infra/azure/terraform/` compare to `infra/terraform/`?**  
    **A:** Both follow modular separation (`network.tf`, `compute.tf`, `storage.tf`, `monitoring.tf`, `variables.tf`, `outputs.tf`) with zero shared state—ensuring AWS `ap-southeast-1` production cannot be mutated by Azure operations.
