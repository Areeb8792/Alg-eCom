# Algions E-Commerce — Terraform Operations Runbook

**Module**: `infra/terraform/`  
**State Backend**: Encrypted AWS S3 Bucket with Native Lockfile (`use_lockfile = true`)  
**Terraform Version**: `>= 1.10.0`  

---

## 1. Directory Structure

```
infra/terraform/
├── bootstrap/                    # One-time bootstrap for S3 remote state bucket
│   ├── main.tf
│   ├── variables.tf
│   └── outputs.tf
├── versions.tf                   # Provider definitions (AWS ~> 5.0, TLS ~> 4.0)
├── backend.tf                    # S3 backend with native object locking
├── network.tf                    # Custom VPC, public subnet, IGW, security group
├── compute.tf                    # Amazon Linux 2023 EC2, IMDSv2, Elastic IP
├── storage.tf                    # Persistent EBS volume, Backup S3, Ansible S3
├── iam.tf                        # EC2 IAM role, profile, and least-privilege policies
├── oidc.tf                       # GitHub Actions OIDC provider and scoped roles
├── secrets.tf                    # AWS Secrets Manager container
├── monitoring.tf                 # CloudWatch log group, alarms, and SNS topic
├── dns.tf                        # Optional Route 53 DNS records
├── variables.tf                  # Input variables with validation & defaults
├── outputs.tf                    # Machine-readable automation outputs
└── terraform.tfvars.example      # Example environment inputs
```

---

## 2. Standard Operational Commands

### Static Validation & Formatting Checks
```bash
# Check code formatting compliance
terraform fmt -check -recursive

# Auto-format files
terraform fmt -recursive

# Validate syntax and provider schemas (offline)
terraform init -backend=false
terraform validate
```

### State Initialization
```bash
# Initialize with target S3 backend:
terraform init \
  -backend-config="bucket=<state-bucket-name>" \
  -backend-config="region=us-east-1" \
  -backend-config="key=ecommerce/production.tfstate" \
  -backend-config="use_lockfile=true"
```

### Generating Execution Plans
```bash
# Generate deterministic plan file
terraform plan -var-file="terraform.tfvars" -out="tfplan"

# Inspect detailed resource diff
terraform show tfplan
```

### Applying Changes
```bash
# Apply reviewed plan
terraform apply tfplan
```

---

## 3. Persistent EBS Volume Disaster Recovery Procedure

If the EC2 instance must be replaced due to underlying AWS hardware degradation:

1. **Destroy Compute Without Destroying Data**:
   ```bash
   terraform destroy -target=aws_instance.app_server -target=aws_eip.app_eip
   ```
   *Notice that `aws_ebs_volume.postgres_data` remains intact.*

2. **Re-Provision Compute**:
   ```bash
   terraform apply -var-file="terraform.tfvars"
   ```
   *Terraform boots a fresh EC2 instance in the same Availability Zone and attaches the existing persistent EBS volume to `/dev/sdf`.*

3. **Re-Run Ansible Storage Role**:
   ```bash
   ansible-playbook playbooks/provision.yml --tags storage
   ```
   *The storage role detects existing filesystem signatures and mounts the volume without formatting.*

---

## 4. State Locking & Concurrency Management

Terraform 1.10+ uses native S3 conditional writes for distributed state locking (`use_lockfile = true`), eliminating DynamoDB table overhead:
- A `.tflock` file is created atomically alongside the `.tfstate` file in S3 during write operations.
- If a pipeline or operator aborts unexpectedly, the lock can be inspected and released:
  ```bash
  terraform force-unlock <LOCK_ID>
  ```
