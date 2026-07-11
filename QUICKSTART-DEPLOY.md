# Quick Start: Deploy NPM to Nexus

## One-Command Deployment

```bash
# SSH into Nexus
ssh root@shannonjlove.tail179603.ts.net

# Run deployment
cd ~/nginx-proxy-manager
sudo bash scripts/deploy-nginx-proxy-manager.sh
```

That's it! The script handles:
- ✅ Storage setup
- ✅ Image pull
- ✅ Quadlet installation
- ✅ Service startup
- ✅ Health verification

## After Deployment

### 1. Access Admin UI
```
http://localhost:81
```

Login with:
- **Email:** `admin@example.com`
- **Password:** `changeme`

### 2. Change Admin Password
⚠️ Do this immediately after first login.

### 3. Create SSL Certificate
1. Go to **SSL Certificates** → **Add SSL Certificate**
2. Select **Let's Encrypt**
3. Enter your email
4. Create certificate

### 4. Add Proxy Hosts
Use the admin UI to add proxy hosts for:
- `memory.shannonjlove.cloud` → `localhost:8100` (Tailscale-only via access list)
- `npm.shannonjlove.cloud` → `localhost:81`
- `n8n.shannonjlove.cloud` → `localhost:5678`
- Any other services

See [DEPLOYMENT-NEXUS.md](./DEPLOYMENT-NEXUS.md) for detailed proxy host configuration.

## Service Management

```bash
# View status
systemctl status npm.service

# View logs
journalctl -u npm.service -f

# Restart
sudo systemctl restart npm.service

# Stop
sudo systemctl stop npm.service
```

## Storage Location
```
/mnt/shared-context/npm/
├── data/           # Configuration, databases
└── letsencrypt/    # SSL certificates
```

## Troubleshooting

### Service won't start?
```bash
journalctl -u npm.service -n 100
podman logs npm
```

### Port already in use?
```bash
lsof -i :80 -i :81 -i :443
# Stop conflicting service (e.g., host nginx)
sudo systemctl stop nginx
```

### Can't access admin UI?
```bash
# Check if container is running
podman ps | grep npm

# Check network
curl -v http://localhost:81/api/version

# Check Tailscale (if connecting remotely)
sudo tailscale status
```

## Documentation

For complete deployment guide, see: [DEPLOYMENT-NEXUS.md](./DEPLOYMENT-NEXUS.md)

## Backup

```bash
# Backup NPM data
sudo tar -czf npm-backup-$(date +%Y%m%d).tar.gz /mnt/shared-context/npm/

# Restore from backup
sudo systemctl stop npm.service
sudo tar -xzf npm-backup-YYYYMMDD.tar.gz -C /
sudo systemctl start npm.service
```

## What's Been Created

### Files
- `01-DEPLOYMENT/hostinger/quadlets/npm.container` - Podman Quadlet unit
- `scripts/deploy-nginx-proxy-manager.sh` - Deployment script
- `scripts/configure-npm-infrastructure.sh` - Infrastructure configuration (future)
- `DEPLOYMENT-NEXUS.md` - Comprehensive deployment guide

### Infrastructure
- Storage: `/mnt/shared-context/npm/`
- Ports: 80 (HTTP), 81 (Admin), 443 (HTTPS)
- Service: `npm.service` (systemd)
- Image: `docker.io/jc21/nginx-proxy-manager:latest`

### Integration
- ✅ Podman Quadlet (systemd integration)
- ✅ Tailscale mesh (100.115.66.75)
- ✅ Health checks (auto-restart)
- ✅ SSL/TLS (Let's Encrypt)
- ✅ Persistent storage (NFS-backed)

## Next: Configure Infrastructure Services

After NPM is running, add proxy hosts for:

1. **memory.shannonjlove.cloud** (memory-agent v2)
   - Port: 8100
   - Access: Tailscale only (100.64.0.0/10)

2. **npm.shannonjlove.cloud** (Admin UI)
   - Port: 81
   - Access: Public (with strong password)

3. **n8n.shannonjlove.cloud** (n8n automation)
   - Port: 5678
   - Access: Public or restricted as needed

4. Other services as needed

See [DEPLOYMENT-NEXUS.md](./DEPLOYMENT-NEXUS.md) for detailed instructions.

---

**Status:** Ready to deploy ✅

All files committed to branch: `claude/nginx-proxy-manager-deploy-v3ol26`
