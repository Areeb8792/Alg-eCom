#!/usr/bin/env bash
# ==============================================================================
# Algions Azure PostgreSQL Backup -> Private Azure Blob Storage (Managed Identity)
# Uses Azure VM System-Assigned Managed Identity (IMDS) — zero stored secrets.
# ==============================================================================
set -Eeuo pipefail

STORAGE_ACCOUNT="${1:?Usage: $0 <storage_account_name> [container_name]}"
CONTAINER_NAME="${2:-algions-backups}"
BACKUP_DIR="/opt/algions/backups"
TIMESTAMP="$(date -u +%Y%m%dT%H%M%SZ)"
BACKUP_FILE="${BACKUP_DIR}/algions_az_${TIMESTAMP}.sql.gz"
BLOB_NAME="algions_az_${TIMESTAMP}.sql.gz"

mkdir -p "${BACKUP_DIR}"

echo "[1/3] Dumping isolated Azure PostgreSQL database..."
docker exec algions-az-postgres pg_dump -U algions_admin -d algions_db | gzip > "${BACKUP_FILE}"

echo "[2/3] Requesting Azure Managed Identity access token from IMDS..."
ACCESS_TOKEN="$(curl -fsS -H 'Metadata: true' \
  'http://169.254.169.254/metadata/identity/oauth2/token?api-version=2018-02-01&resource=https://storage.azure.com/' \
  | python3 -c 'import sys, json; print(json.load(sys.stdin)["access_token"])')"

echo "[3/3] Uploading ${BLOB_NAME} to private container ${CONTAINER_NAME} in ${STORAGE_ACCOUNT}..."
curl -fsS -X PUT \
  -H "Authorization: Bearer ${ACCESS_TOKEN}" \
  -H "x-ms-version: 2021-08-06" \
  -H "x-ms-blob-type: BlockBlob" \
  -H "Content-Type: application/gzip" \
  --data-binary "@${BACKUP_FILE}" \
  "https://${STORAGE_ACCOUNT}.blob.core.windows.net/${CONTAINER_NAME}/${BLOB_NAME}"

echo "Backup uploaded successfully: https://${STORAGE_ACCOUNT}.blob.core.windows.net/${CONTAINER_NAME}/${BLOB_NAME}"
