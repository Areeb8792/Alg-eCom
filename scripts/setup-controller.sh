#!/usr/bin/env bash
# ==============================================================================
# Algions Platform — Ubuntu WSL2 / Linux Controller Prerequisites Setup
# Installs verified compatible dependencies for Terraform, Ansible & AWS SSM.
# ==============================================================================
set -Eeuo pipefail

echo "================================================================="
echo "   Algions AI Labs — DevOps Controller Environment Setup         "
echo "   Target OS: Ubuntu 22.04+ / Debian / WSL2                      "
echo "================================================================="

echo "[1/5] Updating system packages and installing prerequisites..."
sudo apt-get update -y
sudo apt-get install -y \
    curl \
    git \
    unzip \
    jq \
    python3 \
    python3-pip \
    python3-venv \
    ca-certificates \
    openssl

# [2/5] Install AWS CLI v2 if not present
echo "[2/5] Checking AWS CLI v2..."
if ! command -v aws &>/dev/null; then
    echo "Installing AWS CLI v2..."
    curl -fsSL "https://awscli.amazonaws.com/awscli-exe-linux-x86_64.zip" -o "/tmp/awscliv2.zip"
    unzip -q -o "/tmp/awscliv2.zip" -d "/tmp"
    sudo /tmp/aws/install --update
    rm -rf /tmp/awscliv2.zip /tmp/aws
fi
echo "✓ AWS CLI: $(aws --version)"

# [3/5] Install AWS Session Manager Plugin (Required for Ansible SSM Transport)
echo "[3/5] Checking AWS Session Manager Plugin..."
if ! command -v session-manager-plugin &>/dev/null; then
    echo "Installing AWS Session Manager Plugin..."
    curl -fsSL "https://s3.amazonaws.com/session-manager-downloads/plugin/latest/ubuntu_64bit/session-manager-plugin.deb" -o "/tmp/session-manager-plugin.deb"
    sudo dpkg -i /tmp/session-manager-plugin.deb
    rm -f /tmp/session-manager-plugin.deb
fi
echo "✓ Session Manager Plugin installed."

# [4/5] Install Terraform 1.10+
echo "[4/5] Checking Terraform..."
if ! command -v terraform &>/dev/null; then
    echo "Installing Terraform 1.10.5..."
    curl -fsSL "https://releases.hashicorp.com/terraform/1.10.5/terraform_1.10.5_linux_amd64.zip" -o "/tmp/terraform.zip"
    sudo unzip -q -o "/tmp/terraform.zip" -d "/usr/local/bin"
    sudo chmod +x /usr/local/bin/terraform
    rm -f /tmp/terraform.zip
fi
echo "✓ $(terraform version | head -n 1)"

# [5/5] Install Ansible & Python Dependencies
echo "[5/5] Installing Ansible Core and Python requirements..."
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
pip3 install --user -r "${ROOT_DIR}/infra/ansible/requirements.txt"
ansible-galaxy collection install -r "${ROOT_DIR}/infra/ansible/requirements.yml" --upgrade

echo "================================================================="
echo "✓ Controller environment successfully configured!"
echo "You are ready to manage Algions AWS infrastructure via SSM."
echo "================================================================="
