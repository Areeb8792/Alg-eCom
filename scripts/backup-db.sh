#!/usr/bin/env bash
# ==============================================================================
# Algions Platform — Database Backup Routine (pg_dump + SHA256 + S3 Upload)
# ==============================================================================
set -Eeuo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BACKUP_DIR="${BACKUP_DIR:-${ROOT_DIR}/backups}"
TIMESTAMP="$(date +"%Y%m%d_%H%M%S")"
BACKUP_FILE="${BACKUP_DIR}/db_backup_${TIMESTAMP}.dump"
CHECKSUM_FILE="${BACKUP_FILE}.sha256"

mkdir -p "${BACKUP_DIR}"

echo "================================================================="
echo "   Algions AI Labs — PostgreSQL Database Backup Routine          "
echo "   Output Destination: ${BACKUP_FILE}                            "
echo "================================================================="

# Source DB environment variables if .env exists
if [[ -f "${ROOT_DIR}/.env" ]]; then
    # shellcheck disable=SC1091
    source "${ROOT_DIR}/.env" || true
fi

DB_BACKUP_USER="${DB_BACKUP_USER:-algions_backup}"
DB_NAME="${DB_NAME:-algions_db}"

if [[ -z "${DB_BACKUP_PASSWORD:-}" ]]; then
    echo "❌ FATAL: DB_BACKUP_PASSWORD is not set. Backup credentials must be explicitly provided in environment or .env."
    exit 1
fi

# Detect active Docker compose configuration (AWS vs Local)
COMPOSE_FILE="docker-compose.yml"
if [[ -f "${ROOT_DIR}/docker-compose.aws.yml" ]]; then
    COMPOSE_FILE="docker-compose.aws.yml"
fi

DOCKER_BIN="docker"
if ! docker ps &>/dev/null && command -v docker.exe &>/dev/null && docker.exe ps &>/dev/null; then
    DOCKER_BIN="docker.exe"
fi

echo "[1/5] Executing pg_dump in compressed custom archive format (-Fc) as role '${DB_BACKUP_USER}'..."

if [[ -n "${DATABASE_BACKUP_URL:-}" ]]; then
    echo "Connecting to configured DATABASE_BACKUP_URL (Neon direct)..."
    BACKUP_CONN_URL="${DATABASE_BACKUP_URL}"
    if command -v "${DOCKER_BIN}" &>/dev/null; then
        "${DOCKER_BIN}" run --rm -v "${BACKUP_DIR}:/backups" postgres:18-alpine pg_dump "${BACKUP_CONN_URL}" -Fc -f "/backups/$(basename "${BACKUP_FILE}")"
    elif command -v pg_dump &>/dev/null; then
        pg_dump "${BACKUP_CONN_URL}" -Fc -f "${BACKUP_FILE}"
    else
        echo "❌ Error: Neither Docker nor 'pg_dump' found to execute backup."
        exit 1
    fi
elif [[ -n "${DATABASE_URL:-}" ]]; then
    echo "Connecting to configured DATABASE_URL (Neon/external)..."
    BACKUP_CONN_URL="${DATABASE_URL}"
    # Remove -pooler because pg_dump does not support PgBouncer transaction pooling
    BACKUP_CONN_URL="${BACKUP_CONN_URL//-pooler./.}"
    if [[ -n "${DB_BACKUP_USER:-}" && -n "${DB_BACKUP_PASSWORD:-}" ]]; then
        BACKUP_CONN_URL=$(echo "${BACKUP_CONN_URL}" | sed -E "s|://[^:]+:[^@]+@|://${DB_BACKUP_USER}:${DB_BACKUP_PASSWORD}@|")
    fi
    if command -v "${DOCKER_BIN}" &>/dev/null; then
        "${DOCKER_BIN}" run --rm -v "${BACKUP_DIR}:/backups" postgres:18-alpine pg_dump "${BACKUP_CONN_URL}" -Fc -f "/backups/$(basename "${BACKUP_FILE}")"
    elif command -v pg_dump &>/dev/null; then
        pg_dump "${BACKUP_CONN_URL}" -Fc -f "${BACKUP_FILE}"
    else
        echo "❌ Error: Neither Docker nor 'pg_dump' found to execute backup."
        exit 1
    fi
elif ${DOCKER_BIN} compose -f "${ROOT_DIR}/${COMPOSE_FILE}" ps -q postgres &>/dev/null; then
    ${DOCKER_BIN} compose -f "${ROOT_DIR}/${COMPOSE_FILE}" exec -T -e PGPASSWORD="${DB_BACKUP_PASSWORD:-}" postgres pg_dump -U "${DB_BACKUP_USER}" -d "${DB_NAME}" -Fc > "${BACKUP_FILE}"
elif command -v pg_dump &>/dev/null; then
    PGPASSWORD="${DB_BACKUP_PASSWORD:-}" pg_dump -U "${DB_BACKUP_USER}" -d "${DB_NAME}" -Fc -f "${BACKUP_FILE}"
else
    echo "❌ Error: Neither active PostgreSQL container nor host 'pg_dump' utility found."
    exit 1
fi

# [2/5] Verify file existence and non-empty status
echo "[2/5] Verifying backup file integrity..."
if [[ ! -s "${BACKUP_FILE}" ]]; then
    echo "❌ Error: Backup file is missing or empty (0 bytes). Aborting."
    rm -f "${BACKUP_FILE}"
    exit 1
fi

FILESIZE=$(wc -c < "${BACKUP_FILE}" | tr -d ' ')
echo "✓ Backup created successfully (${FILESIZE} bytes)."

# [3/5] Generate SHA-256 Checksum
echo "[3/5] Generating cryptographic SHA-256 checksum..."
if command -v sha256sum &>/dev/null; then
    sha256sum "${BACKUP_FILE}" > "${CHECKSUM_FILE}"
elif command -v shasum &>/dev/null; then
    shasum -a 256 "${BACKUP_FILE}" > "${CHECKSUM_FILE}"
else
    openssl dgst -sha256 "${BACKUP_FILE}" > "${CHECKSUM_FILE}"
fi
echo "✓ Checksum recorded: $(cat "${CHECKSUM_FILE}")"

# [4/5] Upload to AWS S3 if backup bucket is configured
S3_BUCKET="${S3_BACKUP_BUCKET:-}"
if [[ -z "${S3_BUCKET}" && -f "${ROOT_DIR}/infra/terraform/terraform.tfstate" ]]; then
    S3_BUCKET=$(grep -o '"backup_s3_bucket": "[^"]*' "${ROOT_DIR}/infra/terraform/terraform.tfstate" 2>/dev/null | cut -d'"' -f4 || true)
fi

if [[ -n "${S3_BUCKET}" ]] && command -v aws &>/dev/null; then
    echo "[4/5] Synchronizing encrypted backup to AWS S3 bucket: s3://${S3_BUCKET}/database-backups/..."
    aws s3 cp "${BACKUP_FILE}" "s3://${S3_BUCKET}/database-backups/$(basename "${BACKUP_FILE}")" --sse AES256
    aws s3 cp "${CHECKSUM_FILE}" "s3://${S3_BUCKET}/database-backups/$(basename "${CHECKSUM_FILE}")" --sse AES256
    echo "✓ S3 synchronization completed successfully."
else
    echo "[4/5] Notice: S3_BACKUP_BUCKET not specified or AWS CLI not installed. Skipping remote S3 upload."
fi

# [5/5] Local retention policy — Retain local backups from last 7 days, prune older
echo "[5/5] Applying local 7-day retention cleanup..."
find "${BACKUP_DIR}" -name "db_backup_*.dump*" -type f -mtime +7 -delete 2>/dev/null || true

echo "================================================================="
echo "✓ Backup process completed successfully!"
echo "File:     ${BACKUP_FILE}"
echo "Checksum: $(cat "${CHECKSUM_FILE}")"
echo "================================================================="
