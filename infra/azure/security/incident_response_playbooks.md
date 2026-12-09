# Algions Azure Incident Response Playbooks & Security KPIs

---

## Playbook 1: Suspicious Authentication Activity (SSH Brute Force / Unauthorized Access)

1. **Detection:** Azure Monitor Scheduled Query Alert (`alert-algions-staging-ssh-failures`) or KQL `Syslog` query shows >= 3 failed SSH logins in 5 minutes, or `fail2ban` triggers a ban.
2. **Investigation:**
   - Run KQL Query #1 and #2 in Log Analytics to identify `SourceIP`, target username, and timestamps.
   - Check successful logins (`Accepted publickey`) around the same window.
   - Verify NSG rule `Allow-SSH-Restricted` (`az network nsg rule list`).
3. **Containment:**
   - Restrict NSG port 22 `sourceAddressPrefix` to exact operator `/32` IP or temporarily set `Deny`.
   - Ban offending IP via `fail2ban-client set sshd banip <IP>`.
4. **Remediation:**
   - Confirm `PasswordAuthentication no` and `PermitRootLogin no` in `/etc/ssh/sshd_config`.
   - Rotate SSH keys in `~/.ssh/` and update `azurerm_linux_virtual_machine` if key compromise is suspected.
5. **Recovery:**
   - Re-enable authorized operator SSH CIDR and verify `ssh` daemon health.
6. **Verification:**
   - Confirm zero new `Failed password` or unauthorized `Accepted` events in `Syslog`.
7. **Post-Incident Documentation:**
   - Record attacker IP, duration, blocked status, and whether NSG rules need tightening.

---

## Playbook 2: Unauthorized Infrastructure Changes

1. **Detection:** Azure Activity Log (`az monitor activity-log list` / `AzureActivity` KQL #7-#8) or `terraform plan` shows unexpected drift in NSG, RBAC, Storage, or VM configuration.
2. **Investigation:**
   - Identify `Caller`, `CallerIpAddress`, `CorrelationId`, and exact resource modified.
   - Compare live ARM state against `infra/azure/terraform/` using `terraform plan`.
3. **Containment:**
   - Revoke active sessions or disable compromised Service Principal / OIDC federated credential in Entra ID.
   - Lock critical Resource Group (`az lock create --lock-type CanNotDelete`) if active tampering is suspected.
4. **Remediation:**
   - Re-apply approved Terraform configuration (`terraform apply`) to revert unauthorized changes.
   - Audit RBAC assignments (`az role assignment list --resource-group rg-algions-staging-az`).
5. **Recovery:**
   - Validate all services (`nginx`, `api`, `postgres`, `ama`) are healthy after state restoration.
6. **Verification:**
   - Confirm `terraform plan` reports `No changes` and Activity Logs show only authorized operator activity.
7. **Post-Incident Documentation:**
   - Document root cause, exposed permission scope, and RBAC tightening actions.

---

## Playbook 3: Application Downtime (HTTP 5xx / Container Crash / VM Unavailable)

1. **Detection:** Azure Monitor Metric Alert (`alert-algions-staging-vm-unavailable` or `high-cpu`), or `curl http://<VM_IP>/api/v1/health/ready` returns non-200.
2. **Investigation:**
   - Check VM power/health state via `az vm get-instance-view`.
   - SSH to VM and inspect `docker compose -f /opt/algions/docker-compose.azure.yml ps` and `docker logs algions-az-api --tail 100`.
   - Check memory/OOM/disk via `free -m`, `df -h`, and KQL Query #4 and #6.
3. **Containment:**
   - If triggered by a faulty release, stop rollout immediately and prevent further traffic/webhooks.
4. **Remediation:**
   - Execute Ansible rollback (`ansible-playbook infra/azure/ansible/playbooks/rollback.yml`) to revert to `releases/previous.json`.
   - If OOM/disk full, clear unused Docker images (`docker system prune -f`) and verify swap is active.
5. **Recovery:**
   - Restart compose stack (`docker compose -f docker-compose.azure.yml up -d`) and confirm `postgres`, `api`, and `nginx` are `healthy`.
6. **Verification:**
   - Verify HTTP 200 on `/`, `/api/v1/health/live`, and `/api/v1/health/ready`.
7. **Post-Incident Documentation:**
   - Record outage start/end time (MTTR), root cause, and preventative resource/healthcheck improvements.

---

## Playbook 4: Potential Credential Exposure

1. **Detection:** Secret scanner (`gitleaks` / GitHub Secret Scanning) flags a token, `.env` file, private key, or DB password in Git history, logs, or Storage.
2. **Investigation:**
   - Identify exact secret type (JWT secret, Postgres password, SSH key, Azure SP/OIDC secret, GHCR token) and exposure scope (commit SHA, public repo, or log).
   - Check `AzureActivity` and application auth logs for unauthorized usage.
3. **Containment:**
   - Immediately revoke/rotate the exposed credential (generate new `JWT_SECRET`, `POSTGRES_PASSWORD`, `ADMIN_PASSWORD`, or SSH key pair).
   - If a Git commit exposed a secret on a feature branch, rewrite history before merge or revoke immediately since remote pushes are considered compromised.
4. **Remediation:**
   - Update `/opt/algions/.env` with freshly generated secrets (`chmod 600`), restart containers, and update `.gitignore` / `.gitleaks.toml`.
5. **Recovery:**
   - Confirm API accepts newly signed JWTs and old tokens are invalidated (`JWT_SECRET` rotation).
6. **Verification:**
   - Re-run secret scan across repository (`git diff` and `gitleaks`) with zero findings.
7. **Post-Incident Documentation:**
   - Record time-to-revocation, affected systems, and pre-commit / CI secret-scanning rule updates.

---

## Playbook 5: Vulnerability Detection (OS / Container Image / Misconfiguration)

1. **Detection:** Microsoft Defender for Cloud security recommendation, Trivy CI container scan (`CRITICAL`/`HIGH` CVE), or `unattended-upgrades` advisory.
2. **Investigation:**
   - Determine affected layer: Host Ubuntu package, Docker base image (`alg-ecom/api`, `alg-ecom/web`, `postgres:16-alpine`), or Azure resource misconfiguration (NSG/Storage).
   - Check exploitability and internet reachability (e.g., whether vulnerable port/package is exposed via NSG).
3. **Containment:**
   - If actively exploited or critical RCE is internet-exposed, restrict NSG ingress immediately.
4. **Remediation:**
   - Host OS: `sudo apt-get update && sudo apt-get upgrade -y` (or re-run Ansible hardening).
   - Containers: Rebuild/tag patched GHCR image digest in CI and deploy via `releases/manifest.json`.
   - Cloud posture: Fix Terraform property (e.g., `min_tls_version`, `allow_nested_items_to_be_public = false`) and run `terraform apply`.
5. **Recovery:**
   - Verify container health checks and application readiness after patching.
6. **Verification:**
   - Re-run Trivy scan and `az security assessment list` to confirm finding resolution.
7. **Post-Incident Documentation:**
   - Update vulnerability tracking log with CVE ID, severity, patch digest, and SLA adherence.

---

## Security Metrics & KPIs Framework

| KPI | Definition | Measurement Source | Current Baseline / Target |
| :--- | :--- | :--- | :--- |
| **MTTD (Mean Time to Detect)** | Average elapsed time from security/availability event occurrence to alert trigger | Log Analytics `TimeGenerated` vs Alert `FiredDateTime` | Target: <= 5 min (matching 5m alert evaluation frequency) |
| **MTTR (Mean Time to Respond)** | Average elapsed time from alert trigger to containment/remediation completion | Incident log timestamps + Ansible rollback duration | Target: <= 15 min for service rollback / NSG block |
| **Detection Coverage** | Percentage of MITRE ATT&CK / baseline threat scenarios with active telemetry + queries | Active DCR streams (`Syslog`, `Perf`, `Heartbeat`) vs 8 threat hypotheses | Measured against implemented queries and verified gaps |
| **Alert Volume** | Count of fired Azure Monitor metric and log alerts per 24h | `az monitor metrics alert` / Scheduled Query Alert history | Monitored for noise; insufficient long-term traffic for production baseline |
| **False-Positive Rate (FPR)** | Percentage of triggered alerts determined to be benign operator/health activity | Incident triage classification (`True Positive` / `Benign Positive`) | Target: < 10%; not yet statistically meaningful on newly provisioned staging VM |
