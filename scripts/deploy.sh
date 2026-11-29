#!/usr/bin/env bash
# ==============================================================================
# Algions Platform — Transactional Zero-Downtime Deployment Procedure
# ==============================================================================
set -Eeuo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "${ROOT_DIR}"

IMAGE_TAG="${1:-latest}"
HISTORY_FILE="${ROOT_DIR}/.deployment_history.json"
LOCK_FILE="/tmp/algions-deploy.lock"

echo "================================================================="
echo "   Algions AI Labs — Transactional Deployment Routine            "
echo "   Target Release Version / Tag: ${IMAGE_TAG}                    "
echo "================================================================="

# 1. Acquire Host-Level Deployment Lock
echo "[1/8] Acquiring deployment lock..."
if [[ -f "${LOCK_FILE}" ]]; then
    echo "❌ FATAL: Deployment lock (${LOCK_FILE}) is currently held by another process."
    exit 1
fi
echo "locked_at=$(date -u +"%Y-%m-%dT%H:%M:%SZ") pid=$$" > "${LOCK_FILE}"
trap 'rm -f "${LOCK_FILE}"' EXIT

# 2. Record Last Known-Good Version
CURRENT_TAG="unknown"
if [[ -f "${HISTORY_FILE}" ]]; then
    CURRENT_TAG="$(tail -n 1 "${HISTORY_FILE}" | grep -o '"api_image": "[^"]*' | cut -d'"' -f4 || echo 'unknown')"
fi
echo "Current active release: ${CURRENT_TAG}"

# 3. Source & Validate Production Environment Configuration
echo "[2/8] Validating environment configuration..."
if [[ -f "${ROOT_DIR}/.env" ]]; then
    # shellcheck disable=SC1091
    source "${ROOT_DIR}/.env" || true
else
    echo "❌ FATAL: Production .env configuration not found at ${ROOT_DIR}/.env"
    exit 1
fi

if grep -q "REPLACE_WITH_" "${ROOT_DIR}/.env" 2>/dev/null; then
    echo "❌ FATAL: Placeholder credentials detected in .env. Aborting deployment."
    exit 1
fi

# Detect active Compose specification (AWS vs Local)
COMPOSE_FILE="docker-compose.yml"
if [[ -f "${ROOT_DIR}/docker-compose.aws.yml" ]]; then
    COMPOSE_FILE="docker-compose.aws.yml"
fi

export API_IMAGE="${API_IMAGE_NAME:-ghcr.io/areeb8792/alg-ecom/api}:${IMAGE_TAG}"
export WEB_IMAGE="${WEB_IMAGE_NAME:-ghcr.io/areeb8792/alg-ecom/web}:${IMAGE_TAG}"

# 4. Pull Release Images Before Modifying Containers
echo "[3/8] Pulling container release images..."
docker compose -f "${COMPOSE_FILE}" pull api nginx || true

# 5. Execute Pre-Migration Database Safety Backup
echo "[4/8] Creating pre-migration database safety backup..."
if docker compose -f "${COMPOSE_FILE}" ps -q postgres &>/dev/null; then
    bash "${ROOT_DIR}/scripts/backup-db.sh"
fi

# 6. Run Database Schema Migrations via Dedicated One-Shot Container
echo "[5/8] Running database migrations with algions_admin DDL role..."
if docker compose -f "${COMPOSE_FILE}" ps -q postgres &>/dev/null; then
    if ! docker compose -f "${COMPOSE_FILE}" run --rm migration; then
        echo "❌ FATAL: Database migration failed. Aborting deployment before container update."
        exit 1
    fi
fi

# 7. Start or Update Application Containers
echo "[6/8] Deploying application containers..."
docker compose -f "${COMPOSE_FILE}" up -d --remove-orphans api nginx prometheus grafana

# 8. Post-Deployment Health Verification Probe
echo "[7/8] Verifying application readiness..."
MAX_ATTEMPTS=25
ATTEMPT=0
DEPLOY_SUCCESS=false

while [[ ${ATTEMPT} -lt ${MAX_ATTEMPTS} ]]; do
    STATUS_CODE=$(curl -k -s -o /dev/null -w "%{http_code}" https://localhost/api/v1/health/ready || curl -s -o /dev/null -w "%{http_code}" http://localhost:4000/api/v1/health/ready || echo "000")
    if [[ "${STATUS_CODE}" == "200" ]]; then
        DEPLOY_SUCCESS=true
        break
    fi
    echo "Probing readiness endpoint... (HTTP ${STATUS_CODE}, attempt $((ATTEMPT + 1))/${MAX_ATTEMPTS})"
    sleep 3
    ATTEMPT=$((ATTEMPT + 1))
done

if [[ "${DEPLOY_SUCCESS}" == "true" ]]; then
    echo "[8/8] Recording verified deployment in ledger..."
    echo "{\"timestamp\": \"$(date -u +"%Y-%m-%dT%H:%M:%SZ")\", \"status\": \"SUCCESS\", \"tag\": \"${IMAGE_TAG}\", \"api_image\": \"${API_IMAGE}\", \"web_image\": \"${WEB_IMAGE}\"}" >> "${HISTORY_FILE}"
    echo "================================================================="
    echo "✓ DEPLOYMENT SUCCEEDED & VERIFIED!"
    echo "Release Tag: ${IMAGE_TAG}"
    echo "================================================================="
    exit 0
else
    echo "❌ FATAL: Post-deployment health verification failed!"
    echo "Initiating automatic emergency rollback..."
    bash "${ROOT_DIR}/scripts/rollback.sh"
    exit 1
fi
