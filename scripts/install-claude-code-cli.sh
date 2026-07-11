#!/usr/bin/env bash
# install-claude-code-cli.sh
# Installs Claude Code CLI on Nexus and sOs with Tailscale integration
# Enables remote Claude Code sessions via mesh VPN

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

# Detect which server we're on
detect_server() {
  HOSTNAME=$(hostname)
  TAILSCALE_IP=$(tailscale ip -4 2>/dev/null || echo "unknown")

  if [[ "$TAILSCALE_IP" == "100.115.66.75" ]]; then
    SERVER="nexus"
    TAILSCALE_HOSTNAME="claude-code.nexus"
    TAILSCALE_DNS="claude-code.shannonjlove.tail179603.ts.net"
  elif [[ "$TAILSCALE_IP" == "100.67.229.94" ]]; then
    SERVER="sos"
    TAILSCALE_HOSTNAME="claude-code.sos"
    TAILSCALE_DNS="claude-code-sos.shannonjlove.tail179603.ts.net"
  else
    SERVER="unknown"
    TAILSCALE_HOSTNAME="claude-code-unknown"
    TAILSCALE_DNS="unknown"
    warn "Could not auto-detect server. Tailscale IP: $TAILSCALE_IP"
  fi

  info "Detected server: $SERVER (Tailscale IP: $TAILSCALE_IP)"
}

# Check dependencies
check_deps() {
  log "Checking dependencies..."

  local missing=()

  for cmd in git curl jq tailscale; do
    if ! command -v "$cmd" &> /dev/null; then
      missing+=("$cmd")
    fi
  done

  if [[ ${#missing[@]} -gt 0 ]]; then
    error "Missing required commands: ${missing[*]}"
  fi

  info "✅ All dependencies found"
}

# Install Claude Code CLI
install_claude_code() {
  log "Installing Claude Code CLI..."

  # Check if already installed
  if command -v claude &> /dev/null; then
    info "Claude Code CLI already installed"
    CLAUDE_VERSION=$(claude --version 2>/dev/null || echo "unknown")
    info "Version: $CLAUDE_VERSION"
    return
  fi

  # Download and install
  info "Downloading Claude Code CLI..."
  curl -L https://github.com/anthropics/claude-code/releases/download/latest/claude-code-linux-x64 \
    -o /usr/local/bin/claude || error "Failed to download Claude Code CLI"

  chmod +x /usr/local/bin/claude

  # Verify installation
  if claude --version >/dev/null 2>&1; then
    info "✅ Claude Code CLI installed successfully"
    claude --version
  else
    error "Claude Code CLI installation verification failed"
  fi
}

# Configure Tailscale
configure_tailscale() {
  log "Configuring Tailscale..."

  # Check if Tailscale is running
  if ! systemctl is-active --quiet tailscaled; then
    error "Tailscale daemon not running. Start with: sudo systemctl start tailscaled"
  fi

  # Get current status
  TAILSCALE_STATUS=$(tailscale status 2>/dev/null || echo "offline")
  if [[ "$TAILSCALE_STATUS" == "offline" ]]; then
    warn "Tailscale is offline. Connect with: sudo tailscale up"
    return
  fi

  info "Tailscale is connected"
  info "Tailscale DNS name: $TAILSCALE_DNS"
  info "Access Claude Code CLI from other nodes via Tailscale"
}

# Create systemd service for Claude Code CLI server
create_systemd_service() {
  log "Creating systemd service..."

  # Create directory for Claude Code CLI
  mkdir -p /opt/claude-code

  # Create systemd service file
  cat > /etc/systemd/system/claude-code-cli.service << 'EOF'
[Unit]
Description=Claude Code CLI Server
After=network-online.target tailscaled.service
Wants=network-online.target

[Service]
Type=simple
User=root
WorkingDirectory=/opt/claude-code
Environment="PATH=/usr/local/bin:/usr/bin:/bin"
ExecStart=/usr/local/bin/claude server --listen 0.0.0.0:7777
Restart=on-failure
RestartSec=10s
StandardOutput=journal
StandardError=journal

[Install]
WantedBy=multi-user.target
EOF

  chmod 644 /etc/systemd/system/claude-code-cli.service

  # Reload systemd
  systemctl daemon-reload

  info "✅ Systemd service created"
}

# Start Claude Code CLI service
start_service() {
  log "Starting Claude Code CLI service..."

  if systemctl is-active --quiet claude-code-cli.service; then
    info "Service already running, restarting..."
    systemctl restart claude-code-cli.service
  else
    systemctl start claude-code-cli.service
  fi

  # Wait for service to start
  sleep 2

  if systemctl is-active --quiet claude-code-cli.service; then
    info "✅ Claude Code CLI service started"
    systemctl status claude-code-cli.service --no-pager | head -5
  else
    error "Failed to start Claude Code CLI service"
  fi
}

# Enable auto-start
enable_autostart() {
  log "Enabling auto-start..."

  systemctl enable claude-code-cli.service

  info "✅ Claude Code CLI will auto-start on boot"
}

# Display access information
display_access_info() {
  log "Installation complete!"

  echo ""
  echo "╔════════════════════════════════════════════════════════════════╗"
  echo "║  Claude Code CLI is now available on your infrastructure      ║"
  echo "╚════════════════════════════════════════════════════════════════╝"
  echo ""
  echo "🖥️  Server:              $SERVER"
  echo "📍 Tailscale IP:        $TAILSCALE_IP"
  echo "🔗 Tailscale DNS:       $TAILSCALE_DNS"
  echo "🌐 Local Hostname:      $HOSTNAME"
  echo ""
  echo "📝 Access Claude Code CLI:"
  echo "   From your local machine:"
  echo "     ssh -i ~/.ssh/id_ed25519 root@$TAILSCALE_DNS"
  echo ""
  echo "   Or via Tailscale IP:"
  echo "     ssh -i ~/.ssh/id_ed25519 root@$TAILSCALE_IP"
  echo ""
  echo "   Start Claude Code session:"
  echo "     claude code"
  echo ""
  echo "📊 Service Status:"
  echo "   Check status:     systemctl status claude-code-cli"
  echo "   View logs:        journalctl -u claude-code-cli -f"
  echo "   Restart service:  sudo systemctl restart claude-code-cli"
  echo ""
  echo "🔌 Server Details:"
  echo "   Listening on:     0.0.0.0:7777"
  echo "   Process:          /usr/local/bin/claude server"
  echo "   User:             root"
  echo "   Auto-start:       Enabled"
  echo ""
  echo "════════════════════════════════════════════════════════════════"
  echo ""
}

# Main execution
main() {
  echo ""
  echo "╔════════════════════════════════════════════════════════════════╗"
  echo "║  Claude Code CLI Installation                                 ║"
  echo "╚════════════════════════════════════════════════════════════════╝"
  echo ""

  # Check if running as root
  if [[ $EUID -ne 0 ]]; then
    error "This script must be run as root (use: sudo bash $0)"
  fi

  detect_server
  check_deps
  install_claude_code
  configure_tailscale
  create_systemd_service
  start_service
  enable_autostart
  display_access_info
}

main "$@"
