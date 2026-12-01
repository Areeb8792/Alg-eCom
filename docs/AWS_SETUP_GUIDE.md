# Algions E-Commerce — Step-by-Step AWS Setup & Deployment Guide

This guide provides the exact commands in sequential execution order to provision, configure, and deploy the Algions E-Commerce platform onto Amazon Web Services (AWS).

---

## Phase 0: Controller Environment Preparation (Ubuntu / Debian / WSL2)

Execute these steps on your management workstation (Ubuntu 22.04+, Debian 12+, or Windows WSL2):

```bash
# 1. Clone the repository and checkout the deployment branch
git clone https://github.com/Areeb8792/Alg-eCom.git
cd Alg-eCom
git checkout feature/aws-devops-platform

# 2. Run the automated controller environment setup script
# Installs AWS CLI v2, Session Manager Plugin, Terraform 1.10+, Ansible Core & Python libraries
chmod +x scripts/*.sh
./scripts/setup-controller.sh

# 3. Authenticate with AWS CLI
aws configure
# Enter your AWS Access Key ID, Secret Access Key, and Default Region (e.g. us-east-1)
# Verify identity:
aws sts get-caller-identity
```

---

## Phase 1: Terraform Remote State Bootstrap

Initialize the dedicated, encrypted S3 bucket for Terraform remote state locking (`use_lockfile = true`):

```bash
cd infra/terraform/bootstrap

# Initialize and validate bootstrap configuration
terraform init
terraform fmt -check
terraform validate

# Plan and apply the S3 state bucket
terraform plan -out=bootstrap.tfplan
terraform apply bootstrap.tfplan

# Record the generated S3 bucket name from outputs:
STATE_BUCKET=$(terraform output -raw terraform_state_bucket)
AWS_REGION=$(terraform output -raw aws_region)
echo "State Bucket: ${STATE_BUCKET} (${AWS_REGION})"

cd ../../../
```

---

## Phase 2: Primary Infrastructure Provisioning

Provision the VPC, public subnet, security group, persistent EBS volume, EC2 host, Elastic IP, IAM roles, and CloudWatch alarms:

```bash
cd infra/terraform

# 1. Create your variables configuration file from the example
cp terraform.tfvars.example terraform.tfvars

# 2. Initialize Terraform with the S3 remote backend created in Phase 1
terraform init \
  -backend-config="bucket=${STATE_BUCKET}" \
  -backend-config="region=${AWS_REGION}" \
  -backend-config="key=ecommerce/production.tfstate" \
  -backend-config="use_lockfile=true"

# 3. Validate configuration
terraform fmt -check
terraform validate

# 4. Generate and review execution plan
terraform plan -out=infra.tfplan

# 5. Apply infrastructure (Requires explicit confirmation)
terraform apply infra.tfplan

# Capture critical infrastructure outputs for Ansible & operations:
INSTANCE_ID=$(terraform output -raw instance_id)
ELASTIC_IP=$(terraform output -raw elastic_ip)
SECRETS_NAME=$(terraform output -raw secrets_manager_secret_name)
BACKUP_BUCKET=$(terraform output -raw backup_s3_bucket)

echo "EC2 Instance ID: ${INSTANCE_ID}"
echo "Public Ingress IP: ${ELASTIC_IP}"
echo "Secrets Container: ${SECRETS_NAME}"

cd ../../
```

---

## Phase 3: Secure Secrets Initialization

Initialize application credentials directly in AWS Secrets Manager using the interactive utility:

```bash
# Run the interactive secrets initialization utility
# Prompts for inputs or automatically generates cryptographically secure 24-character passwords
./scripts/init-aws-secrets.sh "${SECRETS_NAME}"
```

---

## Phase 4: Host Provisioning via Ansible & AWS Systems Manager

Configure the newly provisioned Amazon Linux 2023 EC2 host over AWS SSM (Zero SSH / No Port 22):

```bash
# 1. Verify EC2 instance has registered and is reporting 'Online' in AWS Systems Manager
aws ssm describe-instance-information \
  --filters "Key=InstanceIds,Values=${INSTANCE_ID}" \
  --query "InstanceInformationList[0].PingStatus" \
  --output text
# Should return 'Online'. If 'ConnectionLost' or empty, wait 60 seconds for bootstrap to finish.

# 2. Run Ansible host configuration playbook
cd infra/ansible
export ANSIBLE_CONFIG=ansible.cfg

ansible-playbook playbooks/provision.yml

# 3. Verify configuration idempotency by re-running (Expected: changed=0)
ansible-playbook playbooks/provision.yml
```

---

## Phase 5: Application Release Deployment

Deploy the containerized application stack using the versioned release images from GHCR:

```bash
# Deploy latest verified release images
ansible-playbook playbooks/deploy.yml \
  -e "release_api_image=ghcr.io/areeb8792/alg-ecom/api:v1.0.3" \
  -e "release_web_image=ghcr.io/areeb8792/alg-ecom/web:v1.0.3" \
  -e "release_commit_sha=$(git rev-parse HEAD)"

cd ../../
```

---

## Phase 6: Post-Deployment Smoke Test & Verification

Test application availability against the custom production domain (`algions.weareeb.tech`) with strict TLS verification (and preserved Elastic IP fallback):

```bash
DOMAIN="algions.weareeb.tech"

# Verify HTTP -> HTTPS 301 redirect
curl -sI "http://${DOMAIN}/api/v1/health/ready"

# Verify health readiness probe (strict TLS, zero -k)
curl -s "https://${DOMAIN}/api/v1/health/ready" | jq .

# Verify public telemetry endpoint is blocked at Nginx edge (Expected HTTP 403)
curl -sI "https://${DOMAIN}/api/v1/metrics"

# Access the luxury fashion storefront in your browser:
echo "Storefront URL: https://${DOMAIN}"
```

---

## Phase 7: Secure Grafana Administration (SSM Port Forwarding)

Because Grafana is bound exclusively to `127.0.0.1:3001` on the server and is never exposed to the public internet, open a secure SSM port-forwarding tunnel to inspect metrics:

```bash
aws ssm start-session \
  --target "${INSTANCE_ID}" \
  --document-name AWS-StartPortForwardingSession \
  --parameters '{"portNumber":["3001"],"localPortNumber":["3001"]}'

# Open http://localhost:3001 in your local web browser
# Login: admin / GrafanaSecureAdmin2026!
```
