# Using Cloudflare Tunnel with MCP Log Collector

This guide shows how to securely expose your Linux log collector server to the internet using Cloudflare Tunnel (formerly Argo Tunnel), enabling access from anywhere without opening firewall ports or exposing your server's IP.

## Why Cloudflare Tunnel?

- ✅ **No open ports** - No firewall configuration needed
- ✅ **Free HTTPS** - Automatic SSL/TLS encryption
- ✅ **No public IP** - Server stays behind NAT/firewall
- ✅ **DDoS protection** - Built-in Cloudflare protection
- ✅ **Access from anywhere** - Secure remote access

## Architecture with Cloudflare Tunnel

```
[Windows Client] ──HTTPS──> [Cloudflare Edge] ──Tunnel──> [Linux Server]
     (Anywhere)              (Global CDN)       (No ports)   (localhost:8000)
```

---

## Setup Instructions

### Part 1: Install Cloudflare Tunnel on Linux Server

#### 1. Install cloudflared

**For Debian/Ubuntu:**
```bash
curl -L --output cloudflared.deb https://github.com/cloudflare/cloudflared/releases/latest/download/cloudflared-linux-amd64.deb
sudo dpkg -i cloudflared.deb
```

**For RHEL/CentOS:**
```bash
curl -L --output cloudflared.rpm https://github.com/cloudflare/cloudflared/releases/latest/download/cloudflared-linux-x86_64.rpm
sudo rpm -i cloudflared.rpm
```

#### 2. Authenticate with Cloudflare

```bash
cloudflared tunnel login
```

This opens a browser to authenticate. Log in to your Cloudflare account and select a domain.

#### 3. Create a Tunnel

```bash
# Create tunnel named "log-collector"
cloudflared tunnel create log-collector

# Note the Tunnel ID that's displayed (e.g., abcd1234-5678-90ef-ghij-klmnopqrstuv)
```

#### 4. Create Tunnel Configuration

Create `/root/.cloudflared/config.yml`:

```yaml
tunnel: log-collector
credentials-file: /root/.cloudflared/<TUNNEL-ID>.json

ingress:
  # Route logs.yourdomain.com to local server
  - hostname: logs.yourdomain.com
    service: http://localhost:8000
  
  # Catch-all rule (required)
  - service: http_status:404
```

Replace `<TUNNEL-ID>` with your actual tunnel ID and `logs.yourdomain.com` with your subdomain.

#### 5. Create DNS Record

```bash
cloudflared tunnel route dns log-collector logs.yourdomain.com
```

This creates a CNAME record pointing `logs.yourdomain.com` to your tunnel.

#### 6. Start the Tunnel

**Test mode:**
```bash
cloudflared tunnel run log-collector
```

**Production (as service):**
```bash
sudo cloudflared service install
sudo systemctl start cloudflared
sudo systemctl enable cloudflared
```

#### 7. Verify Tunnel is Running

```bash
# Check tunnel status
cloudflared tunnel info log-collector

# Check service status
sudo systemctl status cloudflared

# Test access
curl https://logs.yourdomain.com/health
```

---

### Part 2: Update Windows Client

#### Update `.env` with Cloudflare URL

Edit `mcp-no-ssh/.env`:

```env
# Use your Cloudflare Tunnel URL (HTTPS automatically enabled)
REMOTE_SERVER_URL=https://logs.yourdomain.com
```

#### Test Connection

```bash
cd mcp-no-ssh
python test_client.py
```

You should now be able to access your logs from anywhere!

---

## Security Enhancements

### 1. Add Access Control with Cloudflare Access (Optional)

Protect your tunnel with authentication:

```bash
# In Cloudflare Dashboard:
# 1. Go to Zero Trust > Access > Applications
# 2. Add application for logs.yourdomain.com
# 3. Configure authentication (email, GitHub, Google, etc.)
# 4. Set access policies (who can access)
```

### 2. Add API Key Authentication

Update [server.py](server/server.py) to require API keys:

```python
from fastapi import Header, HTTPException

API_KEY = os.getenv("API_KEY", "your-secret-key")

async def verify_api_key(x_api_key: str = Header(None)):
    if x_api_key != API_KEY:
        raise HTTPException(status_code=401, detail="Invalid API Key")
    return x_api_key

# Add dependency to endpoints
@app.post("/logs/collect", dependencies=[Depends(verify_api_key)])
async def collect_logs(request: LogRequest):
    # ... existing code
```

Update client to send API key:

```python
# In client.py
async with httpx.AsyncClient(timeout=60.0, headers={"X-API-Key": os.getenv("API_KEY")}) as client:
    # ... existing code
```

---

## Advanced Configuration

### Multiple Tunnels (Different Servers)

Create different tunnels for different log servers:

```yaml
# ~/.cloudflared/config.yml
tunnel: log-collector-prod
credentials-file: /root/.cloudflared/<TUNNEL-ID>.json

ingress:
  - hostname: logs-prod.yourdomain.com
    service: http://localhost:8000
  
  - hostname: logs-staging.yourdomain.com
    service: http://localhost:8001
  
  - service: http_status:404
```

### Load Balancing

Use Cloudflare Load Balancer for high availability:

```bash
# Create multiple tunnels
cloudflared tunnel create log-collector-1
cloudflared tunnel create log-collector-2

# Configure load balancer in Cloudflare Dashboard
```

### Rate Limiting

Add rate limiting in Cloudflare Dashboard:
- Go to Security > WAF > Rate limiting rules
- Create rule for `logs.yourdomain.com`
- Set limits (e.g., 100 requests/minute)

---

## Monitoring

### Check Tunnel Logs

```bash
# If running as service
sudo journalctl -u cloudflared -f

# Check tunnel metrics
cloudflared tunnel info log-collector
```

### Cloudflare Analytics

View traffic analytics in Cloudflare Dashboard:
- Zero Trust > Access > Applications > Your App > Analytics

---

## Troubleshooting

### Tunnel Not Connecting

```bash
# Check cloudflared status
sudo systemctl status cloudflared

# Restart tunnel
sudo systemctl restart cloudflared

# Check DNS
nslookup logs.yourdomain.com
```

### 502 Bad Gateway

- Verify MCP server is running: `curl http://localhost:8000/health`
- Check tunnel config points to correct port
- Restart cloudflared service

### Slow Performance

- Enable HTTP/2 in tunnel config
- Use Cloudflare caching for static responses
- Consider deploying closer to your clients

---

## Cost

- ✅ **Cloudflare Tunnel**: Free (unlimited bandwidth)
- ✅ **Basic DDoS protection**: Free
- ⚠️ **Cloudflare Access**: Free for up to 50 users
- ⚠️ **Load Balancing**: Requires paid plan

---

## Alternative: Quick Tunnel (No Domain Required)

For testing without a domain:

```bash
# Run quick tunnel (generates random URL)
cloudflared tunnel --url http://localhost:8000
```

This gives you a temporary URL like `https://abc-123.trycloudflare.com` for testing.

**Note:** Quick tunnels are temporary and URL changes each time. Not recommended for production.

---

## Complete Setup Script

Save as `setup_cloudflare_tunnel.sh` on Linux server:

```bash
#!/bin/bash

TUNNEL_NAME="log-collector"
DOMAIN="logs.yourdomain.com"

echo "Setting up Cloudflare Tunnel..."

# Install cloudflared
curl -L --output cloudflared.deb https://github.com/cloudflare/cloudflared/releases/latest/download/cloudflared-linux-amd64.deb
sudo dpkg -i cloudflared.deb

# Authenticate (opens browser)
echo "Please authenticate in the browser window..."
cloudflared tunnel login

# Create tunnel
echo "Creating tunnel..."
cloudflared tunnel create $TUNNEL_NAME

# Get tunnel ID
TUNNEL_ID=$(cloudflared tunnel info $TUNNEL_NAME -o json | jq -r '.id')

# Create config
sudo mkdir -p /root/.cloudflared
cat > /tmp/config.yml <<EOF
tunnel: $TUNNEL_NAME
credentials-file: /root/.cloudflared/$TUNNEL_ID.json

ingress:
  - hostname: $DOMAIN
    service: http://localhost:8000
  - service: http_status:404
EOF
sudo mv /tmp/config.yml /root/.cloudflared/config.yml

# Create DNS record
echo "Creating DNS record..."
cloudflared tunnel route dns $TUNNEL_NAME $DOMAIN

# Install as service
echo "Installing as systemd service..."
sudo cloudflared service install
sudo systemctl start cloudflared
sudo systemctl enable cloudflared

echo ""
echo "✓ Cloudflare Tunnel setup complete!"
echo "Your log collector is now accessible at: https://$DOMAIN"
echo ""
echo "Test it with: curl https://$DOMAIN/health"
```

---

## Summary

With Cloudflare Tunnel, your MCP log collector is now:
- 🌐 **Accessible from anywhere** with HTTPS
- 🔒 **Secure** without exposing ports or IP
- ⚡ **Fast** with Cloudflare's global CDN
- 💰 **Free** with no bandwidth limits

Update your client's `.env`:
```env
REMOTE_SERVER_URL=https://logs.yourdomain.com
```

And you're done! 🎉
