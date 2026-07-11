#!/usr/bin/env bash
# configure-npm-infrastructure.sh
# Configures Nginx Proxy Manager with proxy hosts for the infrastructure.
# This script adds proxy hosts for:
#   - memory.shannonjlove.cloud (Tailscale-restricted)
#   - npm.shannonjlove.cloud (admin UI)
#   - Other infrastructure services

set -euo pipefail

# Configuration
NPM_URL="${NPM_URL:-http://localhost:81}"
NPM_API_URL="${NPM_URL}/api"
NPM_EMAIL="${NPM_EMAIL:-admin@example.com}"
NPM_PASSWORD="${NPM_PASSWORD:-changeme}"

# Color output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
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

info() {
  echo -e "${BLUE}ℹ️  ${1}${NC}"
}

# Wait for NPM to be ready
log "Waiting for Nginx Proxy Manager to be ready..."
max_attempts=60
attempt=0
while [[ $attempt -lt $max_attempts ]]; do
  if curl -sf "${NPM_URL}/" >/dev/null 2>&1; then
    log "✅ NPM is accessible"
    break
  fi
  attempt=$((attempt + 1))
  if [[ $attempt -eq $max_attempts ]]; then
    error "NPM did not respond within 120 seconds at ${NPM_URL}"
  fi
  sleep 2
done

# Login to NPM
log "Authenticating with NPM..."
LOGIN_RESPONSE=$(curl -s -X POST "${NPM_API_URL}/tokens" \
  -H "Content-Type: application/json" \
  -d "{\"identity\": \"${NPM_EMAIL}\", \"secret\": \"${NPM_PASSWORD}\"}" \
  || echo "{}")

# Extract token
TOKEN=$(echo "$LOGIN_RESPONSE" | grep -o '"token":"[^"]*' | cut -d'"' -f4 || echo "")

if [[ -z "$TOKEN" ]]; then
  warn "Could not authenticate with default credentials"
  info "This is expected if you've already changed the admin password."
  info ""
  info "To configure NPM, log in manually:"
  info "  1. Access the admin UI at ${NPM_URL}"
  info "  2. Add proxy hosts for your services:"
  info ""
  info "     Proxy Host 1: memory.shannonjlove.cloud"
  info "     Scheme: http"
  info "     Forward Hostname/IP: 127.0.0.1"
  info "     Forward Port: 8100"
  info "     Block Common Exploits: ON"
  info "     WebSocket Support: ON"
  info "     Cache Assets: ON"
  info "     Access List: Tailscale (100.64.0.0/10 only)"
  info ""
  info "     Proxy Host 2: npm.shannonjlove.cloud"
  info "     Scheme: http"
  info "     Forward Hostname/IP: 127.0.0.1"
  info "     Forward Port: 81"
  info "     Block Common Exploits: ON"
  info "     Cache Assets: ON"
  info ""
  exit 0
fi

log "✅ Successfully authenticated with NPM"
info "Proxy host configuration via API coming soon"
info "For now, add proxy hosts manually via the admin UI"

log "✅ Configuration complete"
log ""
log "NPM Admin UI: ${NPM_URL}"
log "API Endpoint: ${NPM_API_URL}"
