# Algions E-Commerce — Application Rollback Strategy & Runbook

---

## 1. Rollback Philosophy & Principles

1. **Containers vs Data Separation**: An application code failure should **never** trigger an automatic restore of an older database backup. Doing so would destroy newly placed orders and valid customer records created between releases.
2. **Deterministic Version Pinning**: Rollback uses the exact immutable image digests or version tags recorded in `/opt/algions/.deployment_history.json`.
3. **Automatic vs Manual Triggering**:
   - **Automatic**: If post-deployment health verification (`/api/v1/health/ready`) fails after 25 attempts, `scripts/deploy.sh` or the Ansible deployment role automatically rolls back to the previous release.
   - **Manual**: Operators can trigger rollback anytime via `scripts/rollback.sh` or `ansible-playbook playbooks/rollback.yml`.

---

## 2. Rollback Execution Commands

### Local or Direct Host Execution:
```bash
bash /opt/algions/scripts/rollback.sh
```

### Remote Execution via Ansible over AWS SSM:
```bash
cd infra/ansible
export ANSIBLE_CONFIG=ansible.cfg
ansible-playbook playbooks/rollback.yml
```

### GitHub Actions Manual Rollback:
Navigate to **Actions > Emergency Application Rollback > Run workflow**.
