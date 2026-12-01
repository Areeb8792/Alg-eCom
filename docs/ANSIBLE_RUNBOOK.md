# Algions E-Commerce — Ansible Operations Runbook

**Module**: `infra/ansible/`  
**Transport**: AWS Systems Manager Session Manager (`amazon.aws.aws_ssm`)  
**Target OS**: Amazon Linux 2023  
**Security Boundary**: Port 22 (SSH) blocked; zero static SSH keys.  

---

## 1. Inventory & Connection Architecture

Ansible connects dynamically to the EC2 instance ID discovered via the AWS Systems Manager dynamic inventory plugin (`inventory/aws_ec2.yml`).

```
[Ansible Controller] 
        │ (AWS API over HTTPS :443)
        ▼
[AWS Systems Manager (SSM) Endpoint]
        │ (Amazon Message Protocol)
        ▼
[EC2 Host amazon-ssm-agent]
```

### Prerequisites on Controller Machine:
- `awscli` v2 authenticated (`aws sts get-caller-identity`).
- `session-manager-plugin` installed in system PATH.
- Python packages: `boto3`, `botocore`, `ansible-core >= 2.16`.
- Ansible Collections: `amazon.aws`, `community.aws`, `community.docker`.

---

## 2. Playbook Directory & Roles

| Playbook | Purpose | Target Roles / Tasks |
| :--- | :--- | :--- |
| `playbooks/provision.yml` | Full host baseline & security configuration | `common`, `storage`, `docker`, `secrets`, `database`, `tls`, `monitoring`, `backups`, `systemd` |
| `playbooks/deploy.yml` | Application release delivery & TLS sync | `secrets`, `tls`, `app_deploy` |
| `playbooks/rollback.yml` | Automated emergency rollback | Restores previous release from `releases/previous.json` / `.deployment_history.json` |
| `playbooks/backup.yml` | Manual database backup trigger | Runs `backup-db.sh` and syncs to S3 |
| `playbooks/restore.yml` | Disaster recovery database restore | Prompts for confirmation and executes `restore-db.sh` |

---

## 3. Operational Commands

### Syntax Verification
```bash
cd infra/ansible
export ANSIBLE_CONFIG=ansible.cfg

ansible-playbook --syntax-check playbooks/provision.yml
ansible-playbook --syntax-check playbooks/deploy.yml
ansible-playbook --syntax-check playbooks/rollback.yml
ansible-playbook --syntax-check playbooks/backup.yml
ansible-playbook --syntax-check playbooks/restore.yml
```

### Executing Host Provisioning
```bash
ansible-playbook playbooks/provision.yml
```

### Executing Tag-Specific Tasks (e.g. Updating Backups Only)
```bash
ansible-playbook playbooks/provision.yml --tags backups
```

### Deploying a New Application Release
```bash
ansible-playbook playbooks/deploy.yml \
  -e "release_api_image=ghcr.io/areeb8792/alg-ecom/api:v1.0.3" \
  -e "release_web_image=ghcr.io/areeb8792/alg-ecom/web:v1.0.3" \
  -e "release_commit_sha=$(git rev-parse HEAD)"
```

### Triggering Emergency Rollback
```bash
ansible-playbook playbooks/rollback.yml
```

---

## 4. Troubleshooting SSM Connections

If Ansible reports `Failed to connect to the host via SSM`:

1. **Verify Instance SSM Status**:
   ```bash
   aws ssm describe-instance-information --output table
   ```
   *Confirm `PingStatus` is `Online`.*

2. **Verify Session Manager Plugin**:
   ```bash
   session-manager-plugin
   # Expected: The Session Manager plugin is installed successfully.
   ```

3. **Start an Interactive Shell Session**:
   ```bash
   aws ssm start-session --target <instance_id>
   ```
   *If manual session succeeds, verify AWS IAM permissions for S3 Ansible transfer bucket access.*
