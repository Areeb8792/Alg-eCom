#!/usr/bin/env bash
# ==============================================================================
# Algions Platform — Automated Application Rollback Procedure
# ==============================================================================
set -Eeuo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "${ROOT_DIR}"

HISTORY_FILE="${ROOT_DIR}/.deployment_history.json"

echo "================================================================="
echo "   Algions AI Labs — Emergency Rollback Procedure               "
echo "================================================================="

if [[ ! -f "${HISTORY_FILE}" ]]; then
    echo "❌ Error: Deployment history ledger (${HISTORY_FILE}) not found."
    echo "Cannot determine previous known-good image version."
    exit 1
fi

TOTAL_ENTRIES=$(wc -l < "${HISTORY_FILE}" | tr -d ' ')
if [[ "${TOTAL_ENTRIES}" -lt 2 ]]; then
    echo "⚠️ Warning: Only ${TOTAL_ENTRIES} entry in deployment history."
    PREV_RECORD="$(head -n 1 "${HISTORY_FILE}")"
else
    PREV_RECORD="$(tail -n 2 "${HISTORY_FILE}" | head -n 1)"
fi

PREV_API=$(echo "${PREV_RECORD}" | grep -o '"api_image": "[^"]*' | cut -d'"' -f4 || echo "")
PREV_WEB=$(echo "${PREV_RECORD}" | grep -o '"web_image": "[^"]*' | cut -d'"' -f4 || echo "")

if [[ -z "${PREV_API}" ]]; then
    echo "❌ Error: Could not parse previous known-good release from deployment history."
    exit 1
fi

echo "Rolling back to previous known-good release:"
echo "  API: ${PREV_API}"
echo "  Web: ${PREV_WEB}"

COMPOSE_FILE="docker-compose.yml"
if [[ -f "${ROOT_DIR}/docker-compose.aws.yml" ]]; then
    COMPOSE_FILE="docker-compose.aws.yml"
fi

export API_IMAGE="${PREV_API}"
export WEB_IMAGE="${PREV_WEB}"

docker compose -f "${COMPOSE_FILE}" up -d --remove-orphans api nginx

# Verify restored service health
echo "Verifying restored application health..."
ATTEMPT=0
ROLLBACK_SUCCESS=false

while [[ ${ATTEMPT} -lt 20 ]]; do
    STATUS_CODE=$(curl -k -s -o /dev/null -w "%{http_code}" https://localhost/api/v1/health/ready || curl -s -o /dev/null -w "%{http_code}" http://localhost:4000/api/v1/health/ready || echo "000")
    if [[ "${STATUS_CODE}" == "200" ]]; then
        ROLLBACK_SUCCESS=true
        break
    fi
    sleep 2
    ATTEMPT=$((ATTEMPT + 1))
done

if [[ "${ROLLBACK_SUCCESS}" == "true" ]]; then
    echo "✓ Rollback completed successfully! Application restored and healthy."
    echo "{\"timestamp\": \"$(date -u +"%Y-%m-%dT%H:%M:%SZ")\", \"status\": \"ROLLBACK_RESTORED\", \"restored_api\": \"${PREV_API}\"}" >> "${HISTORY_FILE}"
    exit 0
else
    echo "❌ Fatal: Restored image failed health verification."
    docker compose -f "${COMPOSE_FILE}" logs --tail=50 api
    exit 1
fi
