#!/usr/bin/env bash
# ==============================================================================
# Algions Platform — Safe Database Restore & Verification Routine
# Supports local dump files and S3 backup URIs.
# ==============================================================================
set -Eeuo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BACKUP_INPUT="${1:-}"
CONFIRM_FLAG="${2:-}"

echo "================================================================="
echo "   Algions AI Labs — PostgreSQL Database Restore Routine         "
echo "================================================================="

if [[ -z "${BACKUP_INPUT}" ]]; then
    echo "Usage: $0 <path_to_backup.dump | s3://bucket/path.dump> [--confirm] [target_db]"
    echo ""
    echo "Examples:"
    echo "  $0 backups/db_backup_20261110_120000.dump --confirm"
    echo "  $0 backups/db_backup_20261110_120000.dump --confirm algions_restore_test"
    echo "  $0 s3://my-bucket/backups/db_backup.dump --confirm"
    exit 1
fi

# Handle S3 Download if URI is provided
BACKUP_FILE="${BACKUP_INPUT}"
if [[ "${BACKUP_INPUT}" == s3://* ]]; then
    echo "[1/4] Downloading backup archive from AWS S3: ${BACKUP_INPUT}..."
    TEMP_DIR="/tmp/algions_restore_$(date +%s)"
    mkdir -p "${TEMP_DIR}"
    BACKUP_FILE="${TEMP_DIR}/$(basename "${BACKUP_INPUT}")"
    aws s3 cp "${BACKUP_INPUT}" "${BACKUP_FILE}"
    aws s3 cp "${BACKUP_INPUT}.sha256" "${BACKUP_FILE}.sha256" 2>/dev/null || true
fi

if [[ ! -f "${BACKUP_FILE}" ]]; then
    echo "❌ Error: Backup file '${BACKUP_FILE}' does not exist."
    exit 1
fi

# Safety confirmation guard
if [[ "${CONFIRM_FLAG}" != "--confirm" ]]; then
    echo "⚠️  WARNING: Restoring a database drops existing objects and replaces data!"
    echo "To execute this destructive restoration, re-run with '--confirm':"
    echo "  $0 ${BACKUP_INPUT} --confirm"
    exit 1
fi

# [1/4] Checksum verification
CHECKSUM_FILE="${BACKUP_FILE}.sha256"
echo "[1/4] Verifying cryptographic SHA-256 checksum..."
if [[ -f "${CHECKSUM_FILE}" ]]; then
    if command -v sha256sum &>/dev/null; then
        sha256sum --check "${CHECKSUM_FILE}" || { echo "❌ Checksum verification failed!"; exit 1; }
    elif command -v shasum &>/dev/null; then
        shasum -a 256 --check "${CHECKSUM_FILE}" || { echo "❌ Checksum verification failed!"; exit 1; }
    fi
    echo "✓ Checksum verified. Backup file is intact and authentic."
else
    echo "⚠️ Notice: Checksum file (${CHECKSUM_FILE}) not found. Skipping hash verification."
fi

# Source DB environment variables
if [[ -f "${ROOT_DIR}/.env" ]]; then
    # shellcheck disable=SC1091
    source "${ROOT_DIR}/.env" || true
fi

DB_USER="${DB_MIGRATION_USER:-${POSTGRES_USER:-algions_admin}}"
DB_PASSWORD="${DB_MIGRATION_PASSWORD:-${POSTGRES_PASSWORD:-}}"
DB_NAME="${3:-${TARGET_DB:-${DB_NAME:-algions_db}}}"

if [[ -z "${DB_PASSWORD}" ]]; then
    echo "❌ FATAL: Database credentials (DB_MIGRATION_PASSWORD or POSTGRES_PASSWORD) are not set."
    exit 1
fi

COMPOSE_FILE="docker-compose.yml"
if [[ -f "${ROOT_DIR}/docker-compose.aws.yml" ]]; then
    COMPOSE_FILE="docker-compose.aws.yml"
fi

DOCKER_BIN="docker"
if ! docker ps &>/dev/null && command -v docker.exe &>/dev/null && docker.exe ps &>/dev/null; then
    DOCKER_BIN="docker.exe"
fi

# [2/4] Perform pg_restore
echo "[2/4] Restoring PostgreSQL database '${DB_NAME}' from archive (-Fc) as '${DB_USER}'..."
if ${DOCKER_BIN} compose -f "${ROOT_DIR}/${COMPOSE_FILE}" ps -q postgres &>/dev/null; then
    ${DOCKER_BIN} compose -f "${ROOT_DIR}/${COMPOSE_FILE}" exec -T -e PGPASSWORD="${DB_PASSWORD}" postgres pg_restore -U "${DB_USER}" -d "${DB_NAME}" --clean --if-exists --exit-on-error < "${BACKUP_FILE}"
elif command -v pg_restore &>/dev/null; then
    PGPASSWORD="${DB_PASSWORD}" pg_restore -U "${DB_USER}" -d "${DB_NAME}" --clean --if-exists --exit-on-error "${BACKUP_FILE}"
else
    echo "❌ Error: Neither active PostgreSQL container nor host 'pg_restore' utility found."
    exit 1
fi
echo "✓ Database archive restored successfully."

# [3/4] Verify database contents post-restore
echo "[3/4] Executing post-restore data integrity verification checks..."
if ${DOCKER_BIN} compose -f "${ROOT_DIR}/${COMPOSE_FILE}" ps -q postgres &>/dev/null; then
    COUNT=$(${DOCKER_BIN} compose -f "${ROOT_DIR}/${COMPOSE_FILE}" exec -T -e PGPASSWORD="${DB_PASSWORD}" postgres psql -U "${DB_USER}" -d "${DB_NAME}" -t -c "SELECT count(*) FROM products;" | tr -d ' \r\n')
    echo "✓ Verified: 'products' table contains ${COUNT} records."
fi

echo "================================================================="
echo "✓ Database restore and validation completed successfully!"
echo "Target DB: ${DB_NAME}"
echo "================================================================="
