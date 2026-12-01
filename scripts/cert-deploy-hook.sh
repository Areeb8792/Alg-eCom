#!/bin/bash
set -euo pipefail

# Algions Platform — ACME Certificate Deploy Hook
# Called by Certbot upon successful certificate renewal for domain or IP lineages.

DOMAIN_NAME="${1:-algions.weareeb.tech}"
ELASTIC_IP="${2:-54.251.185.17}"
NGINX_SSL_ROOT="/opt/algions/infra/nginx/ssl"

sync_lineage() {
    local lineage_name="$1"
    local target_subdir="$2"
    local src_dir="/etc/letsencrypt/live/${lineage_name}"
    local dest_dir="${NGINX_SSL_ROOT}/${target_subdir}"

    if [ -f "${src_dir}/fullchain.pem" ] && [ -f "${src_dir}/privkey.pem" ]; then
        mkdir -p "${dest_dir}"
        echo "Deploying renewed certificates for '${lineage_name}' to ${dest_dir}..."
        cp -L "${src_dir}/fullchain.pem" "${dest_dir}/fullchain.pem"
        cp -L "${src_dir}/privkey.pem" "${dest_dir}/privkey.pem"
        chown -R algions:algions "${dest_dir}"
        chmod 644 "${dest_dir}/fullchain.pem"
        chmod 600 "${dest_dir}/privkey.pem"
    fi
}

sync_lineage "${DOMAIN_NAME}" "live"
sync_lineage "${ELASTIC_IP}" "ip"

if docker ps --format '{{.Names}}' | grep -q "^algions-nginx$"; then
    echo "Testing and reloading Nginx edge proxy container..."
    docker exec algions-nginx nginx -t
    docker exec algions-nginx nginx -s reload
    echo "✓ Nginx reloaded with renewed certificate(s)."
fi
