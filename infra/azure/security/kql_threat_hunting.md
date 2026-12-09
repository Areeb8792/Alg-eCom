# Algions Azure Threat Hunting & KQL Detection Library

This library provides operational KQL queries for Azure Monitor Log Analytics (`Syslog`, `Perf`, `Heartbeat`, `AzureActivity`) tailored to the Algions Azure Linux VM and infrastructure stack.

---

## 1. Failed SSH Authentication Attempts

- **Security Hypothesis:** External scanners or unauthorized actors are attempting SSH credential guessing or key probing against the Azure Linux VM.
- **Data Source:** `Syslog` (`Facility in ("auth", "authpriv")`)
- **Suspicious Behavior:** `Failed password`, `Invalid user`, `Connection closed by authenticating user`, or `Disconnected from invalid user`.
- **False Positives:** Operator using the wrong SSH username (e.g., `root` or `ubuntu` instead of `azureuser`) or wrong SSH private key during manual maintenance.
- **Recommended Incident Response:** Confirm source IP against authorized operator CIDR (`allowed_ssh_cidrs`), verify NSG inbound rule `Allow-SSH-Restricted`, and ensure `fail2ban` jailed the IP if repeated.
- **Detection Gaps:** If the attacker is blocked at the Azure NSG layer before reaching `sshd`, `Syslog` records nothing unless NSG Flow Logs are enabled.

```kql
Syslog
| where TimeGenerated > ago(24h)
| where Facility in ("auth", "authpriv")
| where SyslogMessage has_any ("Failed password", "Invalid user", "Disconnected from authenticating user", "Disconnected from invalid user")
| extend SourceIP = extract(@"from\s+([0-9]+\.[0-9]+\.[0-9]+\.[0-9]+)", 1, SyslogMessage)
| project TimeGenerated, Computer, HostIP, ProcessName, SourceIP, SyslogMessage
| order by TimeGenerated desc
```

---

## 2. Repeated Authentication Failures (Brute-Force / Password Spraying)

- **Security Hypothesis:** Automated brute-force tooling is issuing high-frequency authentication attempts within a short time window from one or more source IPs.
- **Data Source:** `Syslog` (`Facility in ("auth", "authpriv")`)
- **Suspicious Behavior:** Three or more failed authentication events within 5 minutes grouped by `Computer` and `SourceIP`.
- **False Positives:** Misconfigured automated Ansible/CI deployment script retrying SSH with an expired or mismatched key.
- **Recommended Incident Response:** Check `fail2ban` status (`fail2ban-client status sshd`), tighten NSG port 22 CIDR to `/32`, and rotate SSH key pair if compromise is suspected.
- **Detection Gaps:** Distributed slow-and-low spraying (< 3 attempts per 5m per IP) evades short-window thresholds unless evaluated over 24h windows.

```kql
Syslog
| where TimeGenerated > ago(24h)
| where Facility in ("auth", "authpriv")
| where SyslogMessage has_any ("Failed password", "Invalid user", "authentication failure")
| extend SourceIP = coalesce(extract(@"from\s+([0-9]+\.[0-9]+\.[0-9]+\.[0-9]+)", 1, SyslogMessage), extract(@"rhost=([0-9]+\.[0-9]+\.[0-9]+\.[0-9]+)", 1, SyslogMessage), "unknown")
| summarize FailureCount = count(), FirstSeen = min(TimeGenerated), LastSeen = max(TimeGenerated) by bin(TimeGenerated, 5m), Computer, SourceIP
| where FailureCount >= 3
| order by LastSeen desc
```

---

## 3. Unusual Privilege Escalation Events (`sudo` / `su`)

- **Security Hypothesis:** A compromised non-privileged user or container breakout is attempting `sudo`, `su`, or unauthorized `NOPASSWD` root execution.
- **Data Source:** `Syslog` (`ProcessName in ("sudo", "su")`)
- **Suspicious Behavior:** `COMMAND=` executions outside expected Ansible maintenance windows, `user NOT in sudoers`, or `su: FAILED` / `session opened for user root`.
- **False Positives:** Legitimate Ansible provisioning (`become: true`) or operator debugging sessions.
- **Recommended Incident Response:** Correlate `TTY`/`USER`/`COMMAND` with known change windows; inspect `/etc/sudoers.d/` and `~/.ssh/authorized_keys`; isolate VM via NSG if unauthorized.
- **Detection Gaps:** Direct root exploitation of a kernel/service vulnerability that bypasses `sudo`/`PAM` will not appear in `authpriv` logs (requires auditd/eBPF).

```kql
Syslog
| where TimeGenerated > ago(24h)
| where ProcessName in ("sudo", "su", "pkexec")
| where SyslogMessage has_any ("COMMAND=", "NOT in sudoers", "incorrect password", "session opened for user root")
| project TimeGenerated, Computer, ProcessName, SeverityLevel, SyslogMessage
| order by TimeGenerated desc
```

---

## 4. Unexpected Service Failures (`systemd`, `docker`, `sshd`)

- **Security Hypothesis:** Critical host daemons (`docker`, `containerd`, `nginx`, `ssh`, `rsyslog`) crashed or were stopped due to OOM kills, misconfiguration, or tampering.
- **Data Source:** `Syslog` (`Facility in ("daemon", "syslog", "kern")`)
- **Suspicious Behavior:** `Failed with result`, `Out of memory`, `Killed process`, `Stopped Docker`, or `Main process exited`.
- **False Positives:** Planned container restarts during `docker compose up -d` deployments or Ansible handler restarts.
- **Recommended Incident Response:** Inspect `journalctl -u <service>` and `docker ps -a`; verify swap and memory headroom; execute rollback playbook if triggered by a new deployment.
- **Detection Gaps:** Container-internal crash loops that restart cleanly within Docker may not emit host `systemd` errors unless Docker `json-file` logs are also shipped.

```kql
Syslog
| where TimeGenerated > ago(24h)
| where Facility in ("daemon", "syslog", "kern")
| where SeverityLevel in ("Error", "Critical", "Alert", "Emergency") or SyslogMessage has_any ("Failed with result", "Out of memory", "Killed process", "oom-killer")
| project TimeGenerated, Computer, Facility, ProcessName, SeverityLevel, SyslogMessage
| order by TimeGenerated desc
```

---

## 5. Application & Web Reverse Proxy Errors

- **Security Hypothesis:** Application instability, database connection failures, or exploitation attempts (4xx/5xx bursts) are impacting Algions API or Nginx.
- **Data Source:** `Syslog` (when Docker/Nginx forwards to syslog) or host `daemon` logs; complemented by container log inspection when Container Insights/file collection is disabled for cost control.
- **Suspicious Behavior:** Repeated HTTP 500/502/503 responses, database connection timeouts, or anomalous error spikes.
- **False Positives:** Transient startup errors while PostgreSQL initializes during initial compose boot.
- **Recommended Incident Response:** Run `docker compose -f docker-compose.azure.yml logs --tail=100 api nginx postgres` and verify `/api/v1/health/ready`.
- **Detection Gaps:** Because Docker uses bounded `json-file` logging (not syslog forwarding) in the minimal-cost baseline, container stdout/stderr requires either a DCR custom text log table or host `docker logs` inspection.

```kql
Syslog
| where TimeGenerated > ago(24h)
| where SyslogMessage has_any ("algions", "502 Bad Gateway", "504 Gateway", "ECONNREFUSED", "health/ready")
| project TimeGenerated, Computer, ProcessName, SeverityLevel, SyslogMessage
| order by TimeGenerated desc
```

---

## 6. Infrastructure Availability & Resource Saturation

- **Security Hypothesis:** CPU exhaustion, memory starvation, or agent silence indicates either a denial-of-service condition, cryptomining, or VM downtime.
- **Data Source:** `Heartbeat`, `Perf`
- **Suspicious Behavior:** Missing `Heartbeat` > 5 minutes, `Processor % Processor Time > 80%`, `Available MBytes Memory < 200 MB`, or `LogicalDisk % Used Space > 85%`.
- **False Positives:** Initial Docker image pull and apt upgrade spikes during Ansible provisioning.
- **Recommended Incident Response:** Check Azure Monitor VM availability metric, inspect `top`/`docker stats`, check disk usage (`df -h`), and deallocate/resize or block abusive traffic if DoS.
- **Detection Gaps:** `Perf` sampling interval is 60 seconds; sub-minute CPU micro-bursts are averaged out.

```kql
Perf
| where TimeGenerated > ago(6h)
| where ObjectName in ("Processor", "Memory", "LogicalDisk")
| where CounterName in ("% Processor Time", "Available MBytes Memory", "% Used Space")
| summarize AvgValue = round(avg(CounterValue), 2), MaxValue = round(max(CounterValue), 2), MinValue = round(min(CounterValue), 2) by Computer, ObjectName, CounterName
| order by ObjectName asc
```

```kql
Heartbeat
| where TimeGenerated > ago(6h)
| summarize LastHeartbeat = max(TimeGenerated), TotalHeartbeats = count() by Computer, OSType, OSName, Version
| extend MinutesSinceLastHeartbeat = datetime_diff('minute', now(), LastHeartbeat)
```

---

## 7. Suspicious Administrative Activity

- **Security Hypothesis:** Unauthorized Azure control-plane operations (role assignments, NSG edits, VM deletions, SSH key resets) are being executed.
- **Data Source:** `AzureActivity` (when Diagnostic Settings route Activity Logs to Log Analytics)
- **Suspicious Behavior:** `Write` or `Delete` operations on `Microsoft.Network/networkSecurityGroups`, `Microsoft.Authorization/roleAssignments`, or `Microsoft.Compute/virtualMachines/runCommand`.
- **False Positives:** Authorized Terraform applies or operator troubleshooting via `az vm run-command`.
- **Recommended Incident Response:** Verify `Caller` identity and `CallerIpAddress` against change ticket; revoke compromised credentials/tokens and re-apply Terraform desired state.
- **Detection Gaps:** Subscription Activity Log diagnostic setting must be explicitly routed to the Log Analytics workspace; otherwise query Azure Activity Log directly via `az monitor activity-log list`.

```kql
AzureActivity
| where TimeGenerated > ago(24h)
| where OperationNameValue has_any ("networkSecurityGroups/write", "roleAssignments/write", "virtualMachines/write", "virtualMachines/delete", "runCommand/action")
| where ActivityStatusValue in ("Success", "Succeeded", "Start")
| project TimeGenerated, Caller, CallerIpAddress, OperationNameValue, ActivityStatusValue, ResourceGroup, Resource
| order by TimeGenerated desc
```

---

## 8. Azure Resource Configuration Changes

- **Security Hypothesis:** Infrastructure drift or unauthorized modification of storage public access, firewall rules, or monitoring rules occurred outside Terraform.
- **Data Source:** `AzureActivity`
- **Suspicious Behavior:** Changes to `storageAccounts/write`, `dataCollectionRules/write`, or `scheduledQueryRules/write` not initiated by the authorized Terraform identity.
- **False Positives:** Planned Terraform runs or Azure Policy remediation tasks.
- **Recommended Incident Response:** Run `terraform plan` in `infra/azure/terraform` to detect configuration drift, restore approved state, and audit Entra ID sign-in logs.
- **Detection Gaps:** Data-plane blob reads/writes require Storage Diagnostic Settings (`StorageRead`, `StorageWrite`) and are not captured by control-plane `AzureActivity`.

```kql
AzureActivity
| where TimeGenerated > ago(7d)
| where OperationNameValue endswith "/write" or OperationNameValue endswith "/delete"
| summarize ChangeCount = count(), LastChange = max(TimeGenerated) by Caller, OperationNameValue, ResourceGroup
| order by LastChange desc
```
