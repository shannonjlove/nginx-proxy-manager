#!/usr/bin/env bash
# migrate-docker-to-quadlet.sh
# Safely migrates from Docker NPM to Podman Quadlet NPM
# Backs up old config, deploys new system, verifies functionality

set -euo pipefail

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

log() { echo -e "${GREEN}==> ${1}${NC}"; }
warn() { echo -e "${YELLOW}⚠️  ${1}${NC}"; }
error() { echo -e "${RED}❌ ${1}${NC}"; exit 1; }
info() { echo -e "${BLUE}ℹ️  ${1}${NC}"; }

# Check if running as root
if [[ $EUID -ne 0 ]]; then
  error "This script must be run as root"
fi

# Get script directory
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DEPLOY_SCRIPT="${SCRIPT_DIR}/scripts/deploy-nginx-proxy-manager.sh"
BACKUP_DIR="/mnt/shared-context/backups"
BACKUP_FILE="${BACKUP_DIR}/npm-migration-$(date +%Y%m%d-%H%M%S).tar.gz"

mkdir -p "$BACKUP_DIR"

echo ""
echo "╔════════════════════════════════════════════════════════════════╗"
echo "║  NPM Migration: Docker → Podman Quadlet                        ║"
echo "╚════════════════════════════════════════════════════════════════╝"
echo ""

# Phase 1: Backup
log "PHASE 1: Backing up existing NPM configuration..."
info "Backup location: ${BACKUP_FILE}"

if [[ -d /opt/sjl/npm ]]; then
  log "Backing up /opt/sjl/npm..."
  tar -czf "$BACKUP_FILE" /opt/sjl/npm 2>/dev/null || warn "Partial backup of /opt/sjl/npm"
  ls -lh "$BACKUP_FILE"
else
  info "No /opt/sjl/npm directory found (Docker volumes only)"
fi

# Check for Docker NPM
if docker ps 2>/dev/null | grep -q npm; then
  log "Found running Docker NPM container"
  info "Backing up Docker NPM volumes..."

  # Export Docker volume data
  DOCKER_BACKUP="${BACKUP_DIR}/npm-docker-volumes-$(date +%Y%m%d-%H%M%S).tar.gz"
  docker run --rm -v npm_npm_data:/data -v "$BACKUP_DIR":/backup alpine tar czf /backup/npm-docker-data.tar.gz -C /data . 2>/dev/null || warn "Could not backup Docker volumes"
fi

info "Backups complete. Can restore from: ${BACKUP_DIR}"
echo ""

# Phase 2: Stop Docker NPM
log "PHASE 2: Stopping Docker NPM..."
if command -v docker &> /dev/null; then
  if docker ps 2>/dev/null | grep -q npm; then
    warn "Stopping docker NPM container..."
    docker stop npm 2>/dev/null || true
    sleep 2
    info "Docker NPM stopped"
  else
    info "Docker NPM not running"
  fi
else
  info "Docker not installed (OK if using Podman only)"
fi
echo ""

# Phase 3: Deploy Podman Quadlet NPM
log "PHASE 3: Deploying Podman Quadlet NPM..."
bash "$DEPLOY_SCRIPT" || error "Deployment failed"
echo ""

# Phase 4: Verify Quadlet NPM
log "PHASE 4: Verifying Quadlet NPM..."
sleep 3

if systemctl is-active --quiet npm.service; then
  info "✅ npm.service is active"
else
  error "npm.service is not active. Check: journalctl -u npm.service -n 50"
fi

# Wait for health check
log "Waiting for NPM health check..."
max_attempts=30
attempt=0
while [[ $attempt -lt $max_attempts ]]; do
  if curl -sf http://localhost/api/version >/dev/null 2>&1; then
    info "✅ NPM API is responding"
    break
  fi
  attempt=$((attempt + 1))
  if [[ $attempt -eq $max_attempts ]]; then
    error "NPM did not become healthy. Check logs: journalctl -u npm.service"
  fi
  sleep 2
done
echo ""

# Phase 5: Export old proxy hosts info
log "PHASE 5: Documenting proxy hosts for manual re-import..."
PROXY_INFO="${BACKUP_DIR}/proxy-hosts-to-reimport.txt"
cat > "$PROXY_INFO" << 'EOF'
OLD NPM PROXY HOSTS - MANUAL RE-IMPORT REQUIRED

Log into new NPM at http://localhost:81 and recreate these hosts:

Instructions:
1. Click: Hosts → Proxy Hosts → Add Proxy Host
2. Fill in Domain, Scheme, Forward Host/IP, Port
3. Go to Advanced: Enable WebSocket, Cache Assets if needed
4. Go to SSL: Assign Let's Encrypt certificate, Force SSL
5. Go to Access: Assign access lists if Tailscale-restricted

Common hosts to recreate:
- memory.shannonjlove.cloud → 127.0.0.1:8100 (Tailscale: 100.64.0.0/10)
- npm.shannonjlove.cloud → 127.0.0.1:81
- n8n.shannonjlove.cloud → 127.0.0.1:5678

Check /opt/sjl/npm/data/nginx/proxy_host/*.conf for old configurations.
EOF

cat "$PROXY_INFO"
echo ""

# Phase 6: Stop host nginx
log "PHASE 6: Stopping host nginx..."
if systemctl is-active --quiet nginx; then
  warn "Stopping nginx.service..."
  systemctl stop nginx.service
  systemctl disable nginx.service
  info "nginx.service stopped and disabled"
else
  info "nginx.service is not running"
fi
echo ""

# Phase 7: Verify ports and access
log "PHASE 7: Verifying access..."
echo ""
echo "Port status:"
sudo ss -ltnp | grep -E ':(80|81|443)' || info "Ports in use"
echo ""

# Phase 8: Final checklist
log "PHASE 8: Migration complete!"
echo ""
echo "╔════════════════════════════════════════════════════════════════╗"
echo "║  NEXT STEPS                                                    ║"
echo "╚════════════════════════════════════════════════════════════════╝"
echo ""
echo "✅ Backups saved to:        ${BACKUP_DIR}"
echo "✅ Docker NPM stopped"
echo "✅ Quadlet NPM deployed and running"
echo "✅ Host nginx stopped"
echo ""
echo "🔐 NEXT: Configure new NPM"
echo "   1. Access admin UI: http://localhost:81"
echo "   2. Login: admin@example.com / changeme"
echo "   3. ⚠️  CHANGE PASSWORD IMMEDIATELY"
echo "   4. Create SSL certificate (Let's Encrypt)"
echo "   5. Re-add proxy hosts (see: ${PROXY_INFO})"
echo ""
echo "📋 Useful commands:"
echo "   systemctl status npm.service"
echo "   journalctl -u npm.service -f"
echo "   podman logs npm"
echo ""
echo "⏮️  ROLLBACK (if needed):"
echo "   sudo systemctl stop npm.service"
echo "   sudo tar -xzf ${BACKUP_FILE} -C /"
echo "   docker start npm"
echo ""
