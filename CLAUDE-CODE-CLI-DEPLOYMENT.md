# Claude Code CLI Deployment on Nexus & sOs

## Overview

Deploy Claude Code CLI on both Nexus and sOs to enable:
- **Remote Claude Code sessions** via SSH over Tailscale
- **Collaborative development** across nodes
- **Infrastructure integration** (memory, agents, shared context)
- **Always-on development** on sOs
- **Primary orchestration** on Nexus

## Architecture

```
Your Local Machine (with Tailscale)
  ├─ SSH to Nexus (100.115.66.75)
  │  └─ claude code → Claude Code sessions
  │     - Access to memory-agent, npm, etc.
  │     - Shared /mnt/shared-context
  │
  └─ SSH to sOs (100.67.229.94)
     └─ claude code → Claude Code sessions
        - Always-on development environment
        - Separate from Nexus
        - Same /mnt/shared-context (NFS)
```

## Deployment Options

### Option 1: Simple Installation (Recommended for Getting Started)

Installs Claude Code CLI directly on the host system. Best for:
- Quick setup
- Direct access to system tools
- Testing and development

### Option 2: Podman Quadlet (Production)

Containerized Claude Code CLI with systemd integration. Best for:
- Isolation from host system
- Consistent environment across nodes
- Future orchestration

### Option 3: Hybrid

Run direct installation first, then containerize when stable.

---

## Option 1: Simple Installation (Direct)

### On Nexus

```bash
# SSH into Nexus
ssh root@shannonjlove.tail179603.ts.net

# Install Claude Code CLI
cd ~/nginx-proxy-manager
sudo bash scripts/install-claude-code-cli.sh
```

**What it does:**
1. Detects server (Nexus via IP 100.115.66.75)
2. Installs Claude Code CLI binary
3. Creates systemd service
4. Enables auto-start
5. Displays Tailscale access info

**Expected output:**
```
==> Claude Code CLI Installation
==> Detected server: nexus (Tailscale IP: 100.115.66.75)
==> Installing Claude Code CLI...
✅ Claude Code CLI installed successfully
==> Creating systemd service...
✅ Claude Code CLI service started
==> Installation complete!

Access Claude Code CLI:
  ssh -i ~/.ssh/id_ed25519 root@claude-code.nexus
  Or: ssh root@100.115.66.75
  
  Start session: claude code
```

### On sOs

```bash
# SSH into sOs
ssh root@100.67.229.94

# Install Claude Code CLI
cd ~/nginx-proxy-manager
sudo bash scripts/install-claude-code-cli.sh
```

**Server detection:** Automatically detects sOs via IP 100.67.229.94

---

## Option 2: Podman Quadlet (Containerized)

### On Nexus

```bash
# SSH into Nexus
ssh root@shannonjlove.tail179603.ts.net

# Copy Quadlet to systemd
sudo cp ~/nginx-proxy-manager/01-DEPLOYMENT/hostinger/quadlets/claude-code-cli-nexus.container \
  /etc/containers/systemd/claude-code-cli.container

# Reload and start
sudo systemctl daemon-reload
sudo systemctl start claude-code-cli.service
sudo systemctl enable claude-code-cli.service

# Verify
sudo systemctl status claude-code-cli.service
```

### On sOs

```bash
# SSH into sOs
ssh root@100.67.229.94

# Copy Quadlet to systemd
sudo cp ~/nginx-proxy-manager/01-DEPLOYMENT/oracle/quadlets/claude-code-cli-sos.container \
  /etc/containers/systemd/claude-code-cli.container

# Reload and start
sudo systemctl daemon-reload
sudo systemctl start claude-code-cli.service
sudo systemctl enable claude-code-cli.service

# Verify
sudo systemctl status claude-code-cli.service
```

---

## Using Claude Code CLI Remotely

### From Your Local Machine

```bash
# SSH into Nexus
ssh root@100.115.66.75

# Or via Tailscale hostname
ssh root@claude-code.nexus

# Start Claude Code session
claude code

# Start Claude Code for a specific repository
cd /mnt/shared-context/some-project
claude code
```

### Common Workflows

#### 1. Development on Nexus (Primary)

```bash
# SSH into Nexus
ssh root@100.115.66.75

# Navigate to project
cd /mnt/shared-context/nginx-proxy-manager

# Start Claude Code session
claude code

# Inside session:
# - Edit files
# - Run git commands
# - Execute deployment scripts
# - Access memory-agent, npm, etc.
```

#### 2. Development on sOs (Always-On)

```bash
# SSH into sOs
ssh root@100.67.229.94

# Start Claude Code
claude code

# Benefits:
# - Always available (doesn't restart like Nexus)
# - Access to /mnt/shared-context via NFS
# - Isolated from Nexus operations
# - Perfect for long-running tasks
```

#### 3. Collaborative Sessions

```bash
# Developer 1: SSH to Nexus
ssh root@100.115.66.75
cd /mnt/shared-context/project
claude code

# Developer 2: SSH to sOs (or vice versa)
ssh root@100.67.229.94
cd /mnt/shared-context/project
claude code

# Both can access same shared files
# Changes sync via NFS
```

---

## Service Management

### Check Status

```bash
# On any server
systemctl status claude-code-cli.service

# View logs
journalctl -u claude-code-cli -f

# Check process
ps aux | grep claude
```

### Restart Service

```bash
sudo systemctl restart claude-code-cli.service
```

### Stop Service

```bash
sudo systemctl stop claude-code-cli.service
```

### Enable/Disable Auto-Start

```bash
# Enable (auto-start on boot)
sudo systemctl enable claude-code-cli.service

# Disable (don't auto-start)
sudo systemctl disable claude-code-cli.service
```

---

## Accessing Shared Resources

### /mnt/shared-context

Both servers can access the same shared storage:

```bash
# On either server
ls -la /mnt/shared-context/

# Contents available:
# - npm/              (Nginx Proxy Manager config)
# - memory-agent/     (Memory service data)
# - claude-memories/  (MCP memory storage)
# - Your projects     (sync across nodes)
```

### SSH Between Nodes

From within a Claude Code session on one server, SSH to another:

```bash
# Session on Nexus, connect to sOs
ssh root@sOs

# Or from sOs to Nexus
ssh root@100.115.66.75
```

### Git Repositories

Clone repositories to `/mnt/shared-context` for shared access:

```bash
cd /mnt/shared-context
git clone https://github.com/your/repo.git

# Both Nexus and sOs can now access the same repo
```

---

## Integration with Infrastructure

### Memory Services

Access memory-agent from Claude Code CLI:

```bash
# From Claude Code session on Nexus
curl http://localhost:8100/memories/list

# Or via IP (if on different server)
curl http://100.115.66.75:8100/memories/list
```

### Nginx Proxy Manager

Manage proxy hosts:

```bash
# Access NPM admin UI
# From Nexus: http://localhost:81
# From sOs: http://100.115.66.75:81
# Via Tailscale: http://npm.shannonjlove.cloud
```

### Local Agent (Ollama)

Run LLM-backed operations:

```bash
# From Claude Code session on Nexus
curl http://localhost:8101/chat -X POST -d '{"message": "hello"}'
```

---

## Troubleshooting

### Service won't start

```bash
# Check logs
journalctl -u claude-code-cli -n 50

# Check if port is in use
sudo lsof -i :7777

# Manually run claude
/usr/local/bin/claude server --listen 0.0.0.0:7777
```

### Can't SSH via Tailscale hostname

```bash
# Verify Tailscale is running
sudo tailscale status

# Check DNS resolution
nslookup claude-code.nexus
nslookup claude-code.sos

# If not resolving, use IP directly:
ssh root@100.115.66.75
```

### Permission denied when connecting

```bash
# Ensure you have proper SSH key
ssh -i ~/.ssh/id_ed25519 root@100.115.66.75

# Check SSH permissions on remote
ssh root@100.115.66.75 ls -la ~/.ssh/
```

### Can't access /mnt/shared-context on sOs

```bash
# Check NFS mount
mount | grep shared-context

# If not mounted, check:
sudo systemctl status nfs-client.service
sudo mount -t nfs 100.115.66.75:/mnt/shared-context /mnt/shared-context
```

---

## Advanced Setup

### Custom Environment Variables

Edit systemd service:

```bash
sudo systemctl edit claude-code-cli.service
```

Add to `[Service]` section:

```ini
Environment="CLAUDE_PROJECTS_PATH=/mnt/shared-context"
Environment="CLAUDE_CACHE_DIR=/var/cache/claude-code"
```

Restart service:

```bash
sudo systemctl daemon-reload
sudo systemctl restart claude-code-cli.service
```

### Resource Limits

For Podman Quadlet, edit the `.container` file:

```ini
[Container]
Memory=2g
MemorySwap=4g
CPUQuota=50000
```

### Reverse Proxy via NPM

Add proxy host for Claude Code CLI:

1. Go to **Hosts** → **Proxy Hosts** → **Add Proxy Host**
2. Fill in:
   - **Domain Names:** `claude-code.shannonjlove.cloud`
   - **Scheme:** `http`
   - **Forward Hostname/IP:** `127.0.0.1` (or `100.67.229.94` for sOs)
   - **Forward Port:** `7777`
3. Save

Access from anywhere:
```bash
# Direct SSH (recommended)
ssh root@100.115.66.75

# Or via web interface (if configured)
http://claude-code.shannonjlove.cloud
```

---

## Security Considerations

### SSH Access Control

Restrict to Tailscale network only:

```bash
# On the server
sudo ufw allow from 100.64.0.0/10 to any port 22
sudo ufw deny from any to any port 22 except from 100.64.0.0/10
```

### Firewall Rules

Claude Code CLI listens on port 7777 (if using Quadlet):

```bash
# Allow only from Tailscale subnet
sudo ufw allow from 100.64.0.0/10 to any port 7777
sudo ufw deny from any to any port 7777
```

### SSH Key Management

Use SSH keys, not passwords:

```bash
# Generate key on local machine (if not already done)
ssh-keygen -t ed25519 -f ~/.ssh/id_ed25519

# Copy public key to servers
ssh-copy-id -i ~/.ssh/id_ed25519.pub root@100.115.66.75
ssh-copy-id -i ~/.ssh/id_ed25519.pub root@100.67.229.94
```

---

## Deployment Checklist

- [ ] Run installation script on Nexus
- [ ] Run installation script on sOs
- [ ] Verify services started: `systemctl status claude-code-cli`
- [ ] Test SSH access: `ssh root@100.115.66.75`
- [ ] Test Claude Code: `claude code`
- [ ] Verify /mnt/shared-context accessibility
- [ ] Test inter-node communication
- [ ] Configure SSH keys for passwordless access
- [ ] Set up firewall rules (if needed)
- [ ] Test memory-agent integration
- [ ] Document any custom configurations

---

## Next Steps

1. **Deploy now:**
   ```bash
   ssh root@100.115.66.75
   cd ~/nginx-proxy-manager
   sudo bash scripts/install-claude-code-cli.sh
   ```

2. **Deploy to sOs:**
   ```bash
   ssh root@100.67.229.94
   cd ~/nginx-proxy-manager
   sudo bash scripts/install-claude-code-cli.sh
   ```

3. **Start using:**
   ```bash
   ssh root@100.115.66.75
   claude code
   ```

---

**Status:** Ready to deploy ✅

All scripts committed to branch: `claude/nginx-proxy-manager-deploy-v3ol26`
