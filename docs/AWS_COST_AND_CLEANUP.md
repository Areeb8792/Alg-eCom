# Algions E-Commerce — AWS Cost Analysis, Operational Economics & Safe Cleanup

**Target Sizing**: Single EC2 Instance (`t3.medium`) + gp3 EBS Storage  
**Design Philosophy**: Student portfolio and technical demonstration budget-friendly.  

---

## 1. Estimated Monthly AWS Cost Breakdown

| AWS Resource | Sizing & Specifications | Estimated Cost / Month (USD) |
| :--- | :--- | :--- |
| **EC2 Compute (`t3.medium`)** | 2 vCPU, 4GB RAM (Amazon Linux 2023) | ~$30.37 (On-Demand, us-east-1) |
| **Root EBS Volume** | 30GB gp3 (3,000 IOPS, 125 MB/s) | ~$2.40 ($0.08 / GB-month) |
| **Database EBS Volume** | 20GB gp3 (Encrypted, decoupled) | ~$1.60 ($0.08 / GB-month) |
| **Elastic IP (In Use)** | 1 Public IPv4 address attached to running instance | ~$3.65 ($0.005 / hour) |
| **S3 Backup Storage** | ~5GB compressed backups with 30-day lifecycle | ~$0.12 ($0.023 / GB-month) |
| **CloudWatch Logs & Metrics** | 1 log group (14-day retention) + 2 standard alarms | ~$0.30 |
| **AWS Secrets Manager** | 1 secret container | ~$0.40 ($0.40 / secret-month) |
| **AWS Systems Manager** | Standard Session Manager & Command channels | **$0.00 (Free Tier)** |
| **Total Estimated Run Cost** | **Continuous 24/7 Production Operation** | **~$38.84 / month** |

---

## 2. What Continues Incurring Charges When EC2 Is Stopped?

If you stop the EC2 instance (`aws ec2 stop-instances`):
1. **Compute charges STOP immediately ($0.00 for CPU/RAM).**
2. **EBS volumes CONTINUE to be billed**: The 30GB root volume and 20GB database volume remain allocated (~$4.00/month).
3. **Unattached Elastic IP**: AWS charges $0.005/hour for an Elastic IP allocated but *not attached to a running instance* (~$3.65/month).

### Cost-Saving Temporary Pause Procedure
```bash
# Stop compute when not actively demonstrating:
INSTANCE_ID=$(aws ec2 describe-instances --filters "Name=tag:Application,Values=algions-ecommerce" "Name=instance-state-name,Values=running" --query "Reservations[0].Instances[0].InstanceId" --output text)
aws ec2 stop-instances --instance-ids "${INSTANCE_ID}"
```

---

## 3. Safe Infrastructure Teardown & Destruction Runbook

When the demonstration period or interview assessment concludes, destroy all provisioned cloud resources to prevent ongoing billing:

```bash
# 1. Clean up application infrastructure via Terraform
cd infra/terraform
terraform destroy -auto-approve

# 2. Clean up remote state bootstrap S3 bucket
cd bootstrap
terraform destroy -auto-approve

# 3. Confirm zero remaining active EC2 instances or unattached Elastic IPs
aws ec2 describe-instances --filters "Name=tag:Application,Values=algions-ecommerce" "Name=instance-state-name,Values=running" --output table
aws ec2 describe-addresses --output table
```
