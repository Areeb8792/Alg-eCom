# Algions E-Commerce — CI/CD Pipeline & GitHub OIDC Integration

**Repository**: `https://github.com/Areeb8792/Alg-eCom`  
**Authentication**: GitHub OpenID Connect (OIDC) Federation  
**Security Standard**: Zero static AWS access keys; short-lived STS tokens only.  

---

## 1. Automated Pipelines Overview

```
[Developer Push to 'main']
        │
        ├── 1. CI Quality Gates (.github/workflows/ci.yml)
        │      • Gitleaks secret scan
        │      • ESLint static analysis
        │      • TypeScript strict typecheck
        │      • 103 Vitest unit & concurrency tests
        │      • 8 Playwright E2E browser tests
        │      • Aqua Security Trivy 0-CVE container scan
        │
        ├── 2. Multi-Arch Release (.github/workflows/release.yml)
        │      • Build amd64 & arm64 images
        │      • Tag with Git SHA, version, and latest
        │      • Publish to ghcr.io/areeb8792/alg-ecom
        │      • Generate cryptographic provenance & SBOM
        │
        ├── 3. Terraform Validation (.github/workflows/terraform-plan.yml)
        │      • Formatting check (terraform fmt -check)
        │      • Schema validation (terraform validate)
        │
        └── 4. Production Delivery (.github/workflows/deploy.yml)
               • Assume AWS IAM Deploy Role via OIDC
               • Verify target EC2 is Online in SSM
               • Execute Ansible over SSM
               • Run one-shot database migration
               • Start / update containers
               • Verify readiness probe (HTTP 200)
               • Auto-rollback on failure
```

---

## 2. GitHub Secrets Configuration Checklist

To authorize GitHub Actions pipelines to deploy onto AWS without permanent access keys, configure the following repository secrets under **Settings > Secrets and variables > Actions**:

| Secret Name | Description | Example Value |
| :--- | :--- | :--- |
| `AWS_INFRA_ROLE_ARN` | IAM Role ARN for Terraform operations | `arn:aws:iam::123456789012:role/algions-ecommerce-production-github-infra-role` |
| `AWS_DEPLOY_ROLE_ARN` | IAM Role ARN for Ansible deployment | `arn:aws:iam::123456789012:role/algions-ecommerce-production-github-deploy-role` |
| `AWS_REGION` | Target AWS deployment region | `us-east-1` |
| `TF_STATE_BUCKET` | S3 bucket created during bootstrap | `algions-ecommerce-production-tfstate-123456789012` |
