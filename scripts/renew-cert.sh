#!/bin/bash
set -euo pipefail

# Algions Platform — Automated TLS Certificate Renewal Runner
# Renews Let's Encrypt short-lived (6-day) IP address certificates.
# Runs via systemd timer twice daily; renews when < 3 days remaining.

LOG_FILE="/var/log/algions-cert-renewal.log"
exec >> "$LOG_FILE" 2>&1
echo "=== Certificate Renewal Check: $(date -u +'%Y-%m-%dT%H:%M:%SZ') ==="

/opt/certbot/bin/certbot renew \
  --webroot \
  --deploy-hook "/opt/algions/scripts/cert-deploy-hook.sh"

EXP_DATE=$(openssl x509 -enddate -noout -in "/opt/algions/infra/nginx/ssl/live/fullchain.pem" | cut -d= -f2)
echo "Current active certificate expires on: ${EXP_DATE}"
echo "=== Renewal Check Completed Successfully ==="
