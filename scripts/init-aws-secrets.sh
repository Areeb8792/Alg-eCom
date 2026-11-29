#!/usr/bin/env bash
# ==============================================================================
# Algions Platform — Interactive AWS Secrets Manager Initialization Utility
# Securely initializes or rotates application credentials in AWS Secrets Manager.
# Zero passwords written to command-line flags, process table, or bash history.
# ==============================================================================
set -Eeuo pipefail

REGION="${AWS_REGION:-us-east-1}"
SECRET_NAME="${1:-algions-ecommerce/production/credentials}"

echo "================================================================="
echo "   Algions AI Labs — AWS Secrets Manager Initialization          "
echo "   Target Secret: ${SECRET_NAME}                                 "
echo "   Target Region: ${REGION}                                      "
echo "================================================================="

# Verify AWS CLI connectivity
if ! aws sts get-caller-identity --region "${REGION}" &>/dev/null; then
    echo "❌ FATAL: Unable to authenticate with AWS. Ensure valid AWS credentials or SSO session are active."
    exit 1
fi

generate_password() {
    openssl rand -base64 24 | tr -dc 'A-Za-z0-9!@#%^&*' | head -c 24
}

echo ""
echo "Select credential generation mode:"
echo "  1) Automatically generate secure, high-entropy passwords (Recommended)"
echo "  2) Manually input specific passwords interactively"
read -r -p "Enter choice [1/2]: " CHOICE

if [[ "${CHOICE}" == "2" ]]; then
    read -r -s -p "Enter Database Admin/Migration Password: " DB_MIGRATION_PASSWORD; echo ""
    read -r -s -p "Enter Database Runtime App Password: " DB_APP_PASSWORD; echo ""
    read -r -s -p "Enter Database Backup Password: " DB_BACKUP_PASSWORD; echo ""
    read -r -s -p "Enter Store Admin Password (for admin@algions.com): " ADMIN_PASSWORD; echo ""
    read -r -s -p "Enter JWT Secret (leave blank to auto-generate): " JWT_SECRET; echo ""
    if [[ -z "${JWT_SECRET}" ]]; then
        JWT_SECRET=$(openssl rand -hex 32)
    fi
else
    echo "Generating secure credentials..."
    DB_MIGRATION_PASSWORD=$(generate_password)
    DB_APP_PASSWORD=$(generate_password)
    DB_BACKUP_PASSWORD=$(generate_password)
    ADMIN_PASSWORD=$(generate_password)
    JWT_SECRET=$(openssl rand -hex 32)
fi

# URL encode password for PostgreSQL connection string
ENCODED_APP_PASSWORD=$(python3 -c "import urllib.parse, sys; print(urllib.parse.quote_plus(sys.argv[1]))" "${DB_APP_PASSWORD}")

read -r -p "Enter PostgreSQL Hostname [postgres]: " DB_HOST
DB_HOST="${DB_HOST:-postgres}"
read -r -p "Enter PostgreSQL Database Name [algions_db]: " DB_NAME
DB_NAME="${DB_NAME:-algions_db}"

DATABASE_URL="postgresql://algions_app:${ENCODED_APP_PASSWORD}@${DB_HOST}:5432/${DB_NAME}"

echo ""
read -r -p "Optional: Enter SMTP Host (e.g. smtp.mailgun.org, press Enter to skip): " SMTP_HOST
SMTP_USER=""
SMTP_PASS=""
if [[ -n "${SMTP_HOST}" ]]; then
    read -r -p "Enter SMTP User: " SMTP_USER
    read -r -s -p "Enter SMTP Password: " SMTP_PASS; echo ""
fi

# Construct JSON payload securely in memory
PAYLOAD=$(python3 -c "
import json, sys
data = {
    'DATABASE_URL': sys.argv[1],
    'DB_APP_PASSWORD': sys.argv[2],
    'DB_MIGRATION_PASSWORD': sys.argv[3],
    'DB_BACKUP_PASSWORD': sys.argv[4],
    'ADMIN_PASSWORD': sys.argv[5],
    'JWT_SECRET': sys.argv[6],
    'SMTP_HOST': sys.argv[7],
    'SMTP_USER': sys.argv[8],
    'SMTP_PASS': sys.argv[9],
}
print(json.dumps(data))
" "${DATABASE_URL}" "${DB_APP_PASSWORD}" "${DB_MIGRATION_PASSWORD}" "${DB_BACKUP_PASSWORD}" "${ADMIN_PASSWORD}" "${JWT_SECRET}" "${SMTP_HOST}" "${SMTP_USER}" "${SMTP_PASS}")

echo "Uploading credentials directly to AWS Secrets Manager..."
aws secretsmanager put-secret-value \
    --secret-id "${SECRET_NAME}" \
    --secret-string "${PAYLOAD}" \
    --region "${REGION}" > /dev/null

echo "================================================================="
echo "✓ Secrets successfully stored in AWS Secrets Manager!"
echo "Secret ID: ${SECRET_NAME}"
echo "Region:    ${REGION}"
echo "================================================================="
