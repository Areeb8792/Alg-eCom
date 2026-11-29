#!/bin/bash
set -euo pipefail

# Algions Platform — ACME Certificate Deploy Hook
# Called by Certbot upon successful certificate renewal

CERT_NAME="${1:-54.251.185.17}"
LIVE_DIR="/etc/letsencrypt/live/${CERT_NAME}"
NGINX_SSL_DIR="/opt/algions/infra/nginx/ssl/live"

echo "Deploying renewed certificates for ${CERT_NAME} to Nginx SSL directory..."
cp -L "${LIVE_DIR}/fullchain.pem" "${NGINX_SSL_DIR}/fullchain.pem"
cp -L "${LIVE_DIR}/privkey.pem" "${NGINX_SSL_DIR}/privkey.pem"
chown -R algions:algions "${NGINX_SSL_DIR}"
chmod 644 "${NGINX_SSL_DIR}/fullchain.pem"
chmod 600 "${NGINX_SSL_DIR}/privkey.pem"

if docker ps --format '{{.Names}}' | grep -q "algions-nginx"; then
    echo "Reloading Nginx edge proxy container..."
    docker exec algions-nginx nginx -t
    docker exec algions-nginx nginx -s reload
    echo "✓ Nginx reloaded with renewed certificate."
fi
