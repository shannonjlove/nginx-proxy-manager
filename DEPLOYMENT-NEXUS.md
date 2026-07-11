# Nginx Proxy Manager Deployment on Nexus

## Overview

This document describes the deployment of Nginx Proxy Manager (NPM) as a **Podman Quadlet** on Nexus, the primary container host in the Hybrid Personal Cloud infrastructure.

**Key Features:**
- ✅ Podman Quadlet-based deployment (systemd integration)
- ✅ Persistent storage at `/mnt/shared-context/npm/`
- ✅ Health checks and automatic restarts
- ✅ SSL/TLS via Let's Encrypt
- ✅ Integration with Tailscale mesh VPN
- ✅ Proxy hosts for infrastructure services

## Prerequisites

### On Nexus:
- Root or sudo access
- Podman installed (`podman --version`)
- Systemd available
- `/mnt/shared-context/` directory accessible
- Internet connectivity for Let's Encrypt and image pulls

### For Configuration:
- curl or HTTP client
- Access to NPM admin UI (port 81)
- Credentials for admin account

## Architecture

```
Nexus (100.115.66.75)
  └── npm (Podman Quadlet)
      ├── Port 80:   HTTP (auto-redirect to HTTPS)
      ├── Port 81:   Admin UI
      ├── Port 443:  HTTPS (Let's Encrypt)
      ├── Storage:   /mnt/shared-context/npm/
      │   ├── data/           (configuration, databases)
      │   └── letsencrypt/    (SSL certificates)
      └── Services:
          ├── memory.shannonjlove.cloud (Tailscale-restricted)
          ├── npm.shannonjlove.cloud
          ├── n8n.shannonjlove.cloud
          └── other infrastructure services
```

## Deployment Steps

### Step 1: Deploy Nginx Proxy Manager

Run the deployment script on Nexus:

```bash
sudo bash /home/user/nginx-proxy-manager/scripts/deploy-nginx-proxy-manager.sh
```

**What this does:**
1. Creates storage directories at `/mnt/shared-context/npm/`
2. Pulls the latest NPM image
3. Installs the Quadlet unit file
4. Starts the service via systemd
5. Enables auto-start
6. Verifies health check

**Expected output:**
```
==> Checking for existing Nginx Proxy Manager...
==> Setting up storage directories...
==> Pulling Nginx Proxy Manager image...
==> Installing Quadlet to /etc/containers/systemd/npm.container...
==> Reloading systemd daemon...
==> Starting Nginx Proxy Manager...
==> Waiting for NPM to become healthy...
✅ Nginx Proxy Manager is healthy

Service Status:
  npm.service - Nginx Proxy Manager
  Loaded: loaded (/etc/containers/systemd/npm.container; ...)
  Active: active (running)

Access Points:
  Admin UI:       http://localhost:81
  HTTP:           http://0.0.0.0:80
  HTTPS:          https://0.0.0.0:443
  Storage:        /mnt/shared-context/npm

Default Admin Credentials:
  Email:          admin@example.com
  Password:       changeme

⚠️  IMPORTANT: Log in immediately and change the admin password!
```

### Step 2: Access the Admin UI

Open a browser and navigate to:
```
http://localhost:81
```

Or via Tailscale from another device:
```
http://100.115.66.75:81
```

Login with:
- Email: `admin@example.com`
- Password: `changeme`

**IMPORTANT:** Change the admin password immediately after first login.

### Step 3: Add SSL Certificate

1. Go to **SSL Certificates** → **Add SSL Certificate**
2. Select **Let's Encrypt**
3. Enter:
   - Email: Your email for certificate notifications
   - DNS Challenge: Enabled
4. Create certificate

### Step 4: Configure Proxy Hosts

Add proxy hosts for your infrastructure services:

#### Example: memory.shannonjlove.cloud (Tailscale-restricted)

1. Go to **Hosts** → **Proxy Hosts** → **Add Proxy Host**
2. Fill in:
   - **Domain Names:** `memory.shannonjlove.cloud`
   - **Scheme:** `http`
   - **Forward Hostname/IP:** `127.0.0.1`
   - **Forward Port:** `8100`
3. Go to **Advanced** tab:
   - **Use WebSocket Support:** ON
   - **Cache Assets:** ON
4. Go to **SSL** tab:
   - **SSL Certificate:** Select your Let's Encrypt certificate
   - **Force SSL:** ON
5. Go to **Access** tab:
   - **Access List:** Create new
     - Name: `Tailscale Only`
     - Satisfied By: `IP Ranges`
     - IP Ranges: `100.64.0.0/10` (Tailscale subnet)
6. Save

#### Example: npm.shannonjlove.cloud (Admin UI)

1. Go to **Hosts** → **Proxy Hosts** → **Add Proxy Host**
2. Fill in:
   - **Domain Names:** `npm.shannonjlove.cloud`
   - **Scheme:** `http`
   - **Forward Hostname/IP:** `127.0.0.1`
   - **Forward Port:** `81`
3. Go to **Advanced** tab:
   - **Cache Assets:** ON
4. Go to **SSL** tab:
   - **SSL Certificate:** Select your Let's Encrypt certificate
   - **Force SSL:** ON
5. Save

#### Example: n8n.shannonjlove.cloud

1. Go to **Hosts** → **Proxy Hosts** → **Add Proxy Host**
2. Fill in:
   - **Domain Names:** `n8n.shannonjlove.cloud`
   - **Scheme:** `http`
   - **Forward Hostname/IP:** `127.0.0.1`
   - **Forward Port:** `5678`
3. Go to **Advanced** tab:
   - **WebSocket Support:** ON
   - **Cache Assets:** ON
4. Go to **SSL** tab:
   - **SSL Certificate:** Select your Let's Encrypt certificate
   - **Force SSL:** ON
5. Save

## Service Management

### View Status
```bash
systemctl status npm.service
```

### View Logs
```bash
# Last 50 lines
journalctl -u npm.service -n 50

# Follow logs (live)
journalctl -u npm.service -f

# Podman logs
podman logs npm
```

### Start/Stop Service
```bash
# Start
sudo systemctl start npm.service

# Stop
sudo systemctl stop npm.service

# Restart
sudo systemctl restart npm.service

# Reload configuration
sudo systemctl reload npm.service
```

### Disable Auto-start
```bash
sudo systemctl disable npm.service
```

## Storage and Backup

### Data Location
```
/mnt/shared-context/npm/
├── data/              # Configuration, databases, proxy hosts
└── letsencrypt/       # SSL certificates
```

### Backup Strategy
```bash
# Backup NPM data
sudo tar -czf npm-backup-$(date +%Y%m%d).tar.gz \
  /mnt/shared-context/npm/

# Verify backup
tar -tzf npm-backup-*.tar.gz | head -20
```

### Restore from Backup
```bash
sudo systemctl stop npm.service
sudo rm -rf /mnt/shared-context/npm
sudo tar -xzf npm-backup-YYYYMMDD.tar.gz -C /
sudo systemctl start npm.service
```

## Troubleshooting

### Service won't start
```bash
# Check logs
journalctl -u npm.service -n 100

# Check Podman
podman ps -a | grep npm
podman logs npm

# Restart systemd
sudo systemctl daemon-reload
sudo systemctl start npm.service
```

### Port already in use
```bash
# Check which process is using port 80, 81, or 443
sudo lsof -i :80
sudo lsof -i :81
sudo lsof -i :443

# Stop the conflicting service
sudo systemctl stop nginx  # if host nginx is running
```

### Let's Encrypt certificate renewal failing
```bash
# Check NPM logs
journalctl -u npm.service -f

# Verify DNS resolution
nslookup memory.shannonjlove.cloud
dig memory.shannonjlove.cloud

# Manually trigger renewal via UI:
# Go to SSL Certificates → Select certificate → Renew Now
```

### Storage permission issues
```bash
# Fix permissions
sudo chown -R 1000:1000 /mnt/shared-context/npm
sudo chmod -R 755 /mnt/shared-context/npm

# Restart service
sudo systemctl restart npm.service
```

## Integration with Infrastructure

### Memory Services
The following services are proxied through NPM:

| Hostname | Forward To | Port | Type | Access |
|----------|-----------|------|------|--------|
| memory.shannonjlove.cloud | localhost | 8100 | memory-agent v2 | Tailscale only |
| npm.shannonjlove.cloud | localhost | 81 | Admin UI | Public (SSL) |
| n8n.shannonjlove.cloud | localhost | 5678 | n8n | Public (SSL) |

### Tailscale Restrictions
The `memory.shannonjlove.cloud` proxy host has an access list restricting traffic to the Tailscale subnet:
- **IP Range:** `100.64.0.0/10` (Tailscale)
- **This ensures:** Only devices connected to Tailscale can access memory services

### DNS
All `*.shannonjlove.cloud` domains resolve to `72.61.74.250` (Nexus public IP) via wildcard DNS record. No new DNS configuration needed when adding new proxy hosts.

## Automatic Updates

The Quadlet unit file includes `AutoUpdate=registry`, which means:
- Podman will check for updates to the NPM image daily
- Updates are pulled but not automatically deployed
- To manually update:

```bash
# Pull latest image
sudo podman pull docker.io/jc21/nginx-proxy-manager:latest

# Restart service (uses new image)
sudo systemctl restart npm.service
```

## Advanced Configuration

### Health Checks
The Quadlet includes health checks that monitor NPM availability:

```bash
# Check health status
podman inspect --format='{{.State.Health.Status}}' npm

# View health history
podman inspect --format='{{range .State.Health.Log}}{{.Output}}{{"\n"}}{{end}}' npm
```

### Environment Variables
To add environment variables, edit the Quadlet:

```bash
sudo nano /etc/containers/systemd/npm.container
```

Then restart:
```bash
sudo systemctl daemon-reload
sudo systemctl restart npm.service
```

### Container Resource Limits
Add to Quadlet if needed:

```ini
[Container]
Memory=1g
MemorySwap=2g
CPUQuota=100000
```

## Security Considerations

### Default Credentials
⚠️ **CRITICAL:** Change the default admin password immediately after deployment.

### Firewall Rules
Ensure ports 80, 81, 443 are accessible from the internet (or Tailscale as needed).

### SSL Certificates
- Let's Encrypt certificates auto-renew 30 days before expiration
- Monitor renewal logs for failures
- NPM handles renewal automatically

### Access Lists
Always use access lists for Tailscale-restricted services:
- Only expose public services without access restrictions
- Restrict infrastructure services to Tailscale subnet

## See Also

- [Nginx Proxy Manager Official Docs](https://nginxproxymanager.com)
- [Podman Quadlet Documentation](https://docs.podman.io/en/latest/markdown/podman-systemd.unit.5.html)
- [Hybrid Personal Cloud Infrastructure](../README.md)
- [Memory Services Documentation](../CLAUDE.md)
