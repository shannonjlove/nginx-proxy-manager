#!/usr/bin/env bash
# deploy-nginx-proxy-manager.sh
# Deploys Nginx Proxy Manager as a Podman Quadlet on Nexus.
# Handles storage setup, Quadlet installation, and initial configuration.

set -euo pipefail

# Configuration
REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
QUADLET_SOURCE="${REPO_ROOT}/01-DEPLOYMENT/hostinger/quadlets/npm.container"
QUADLET_DEST="/etc/containers/systemd/npm.container"
STORAGE_BASE="/mnt/shared-context/npm"
DATA_DIR="${STORAGE_BASE}/data"
LETSENCRYPT_DIR="${STORAGE_BASE}/letsencrypt"
NPM_PORT="81"
NPM_ADMIN_URL="http://localhost:${NPM_PORT}"

# Color output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

log() {
  echo -e "${GREEN}==> ${1}${NC}"
}

warn() {
  echo -e "${YELLOW}⚠️  ${1}${NC}"
}

error() {
  echo -e "${RED}❌ ${1}${NC}"
  exit 1
}

# Check if running as root
if [[ $EUID -ne 0 ]]; then
  error "This script must be run as root (use: sudo bash $0)"
fi

# Step 1: Stop and remove existing NPM if running
log "Checking for existing Nginx Proxy Manager..."
if systemctl is-active --quiet npm.service 2>/dev/null; then
  warn "Stopping existing npm.service..."
  systemctl stop npm.service
  sleep 2
fi

# Remove old Quadlet if different
if [[ -f "$QUADLET_DEST" ]]; then
  warn "Found existing Quadlet at ${QUADLET_DEST}"
  if ! diff -q "$QUADLET_SOURCE" "$QUADLET_DEST" >/dev/null 2>&1; then
    log "Updating Quadlet (configuration changed)..."
  fi
fi

# Step 2: Create storage directories
log "Setting up storage directories..."
mkdir -p "$DATA_DIR" "$LETSENCRYPT_DIR"
chown -R 1000:1000 "$STORAGE_BASE"
chmod -R 755 "$STORAGE_BASE"
log "Storage ready at: ${STORAGE_BASE}"

# Step 3: Pull latest NPM image
log "Pulling Nginx Proxy Manager image (docker.io/jc21/nginx-proxy-manager:latest)..."
podman pull docker.io/jc21/nginx-proxy-manager:latest

# Step 4: Install Quadlet
log "Installing Quadlet to ${QUADLET_DEST}..."
cp "$QUADLET_SOURCE" "$QUADLET_DEST"
chmod 644 "$QUADLET_DEST"

# Step 5: Reload systemd and start service
log "Reloading systemd daemon..."
systemctl daemon-reload

log "Starting Nginx Proxy Manager..."
systemctl start npm.service

# Wait for service to be healthy
log "Waiting for NPM to become healthy..."
max_attempts=30
attempt=0
while [[ $attempt -lt $max_attempts ]]; do
  if curl -sf http://localhost/api/version >/dev/null 2>&1; then
    log "✅ Nginx Proxy Manager is healthy"
    break
  fi
  attempt=$((attempt + 1))
  if [[ $attempt -eq $max_attempts ]]; then
    error "NPM did not become healthy within 60 seconds. Check logs: journalctl -u npm.service -n 50"
  fi
  echo "    Waiting... ($attempt/$max_attempts)"
  sleep 2
done

# Step 6: Enable service
log "Enabling npm.service..."
systemctl enable npm.service

# Step 7: Display status and next steps
echo ""
log "✅ Nginx Proxy Manager deployment complete!"
echo ""
echo "Service Status:"
systemctl status npm.service --no-pager | head -10
echo ""
echo "Access Points:"
echo "  Admin UI:       http://localhost:${NPM_PORT}"
echo "  HTTP:           http://0.0.0.0:80"
echo "  HTTPS:          https://0.0.0.0:443"
echo "  Storage:        ${STORAGE_BASE}"
echo ""
echo "Default Admin Credentials:"
echo "  Email:          admin@example.com"
echo "  Password:       changeme"
echo ""
echo "⚠️  IMPORTANT: Log in immediately and change the admin password!"
echo ""
echo "Next Steps:"
echo "  1. Access admin UI at ${NPM_ADMIN_URL}"
echo "  2. Log in with default credentials"
echo "  3. Change admin password"
echo "  4. Configure SSL certificates (Let's Encrypt)"
echo "  5. Add proxy hosts for your services:"
echo "     - memory.shannonjlove.cloud (Tailscale-restricted) -> localhost:8100"
echo "     - npm.shannonjlove.cloud -> localhost:81"
echo ""
echo "View logs with: journalctl -u npm.service -f"
