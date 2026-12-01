#!/bin/bash
set -euo pipefail

# Algions Platform — Automated TLS Certificate Renewal Runner
# Renews Let's Encrypt custom domain (algions.weareeb.tech) and short-lived IP certificates.
# Runs via systemd timer twice daily.

LOG_FILE="/var/log/algions-cert-renewal.log"
exec >> "$LOG_FILE" 2>&1
echo "=== Certificate Renewal Check: $(date -u +'%Y-%m-%dT%H:%M:%SZ') ==="

/opt/certbot/bin/certbot renew \
  --webroot \
  -w "/var/lib/docker/volumes/algions_certbot_www/_data" \
  --deploy-hook "/opt/algions/scripts/cert-deploy-hook.sh"

if [ -f "/opt/algions/infra/nginx/ssl/live/fullchain.pem" ]; then
    DOMAIN_EXP=$(openssl x509 -enddate -noout -in "/opt/algions/infra/nginx/ssl/live/fullchain.pem" | cut -d= -f2)
    echo "Active domain certificate expires on: ${DOMAIN_EXP}"
fi

if [ -f "/opt/algions/infra/nginx/ssl/ip/fullchain.pem" ]; then
    IP_EXP=$(openssl x509 -enddate -noout -in "/opt/algions/infra/nginx/ssl/ip/fullchain.pem" | cut -d= -f2)
    echo "Preserved IP certificate expires on: ${IP_EXP}"
fi

echo "=== Renewal Check Completed Successfully ==="
