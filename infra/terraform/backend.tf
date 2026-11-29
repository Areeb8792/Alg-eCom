# ==============================================================================
# Algions Platform — Terraform Remote State Configuration
# Modern Native S3 Locking (use_lockfile = true) with Server-Side Encryption.
# Bucket and region are injected during `terraform init -backend-config=...`
# ==============================================================================

terraform {
  backend "s3" {
    key          = "ecommerce/production.tfstate"
    encrypt      = true
    use_lockfile = true # Native S3 state locking via object conditional writes (Terraform 1.10+)
  }
}
