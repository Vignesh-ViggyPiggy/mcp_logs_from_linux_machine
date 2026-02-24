# Automated Setup Scripts

This directory contains automated setup scripts for quick deployment of the MCP Log Collector system.

## Windows Client Setup (Automated)

### Quick Start

**Option 1: Using Batch File**
```cmd
setup_windows.bat
```

**Option 2: Using PowerShell Directly**
```powershell
.\setup_windows.ps1
```

**Option 3: With Parameters**
```powershell
.\setup_windows.ps1 -ServerURL "https://logs.yourdomain.com" -ApiKey "your-secret-key"
```

### What It Does

1. ✅ Checks Python and pip installation
2. ✅ Installs required Python packages
3. ✅ Configures `.env` file with server URL
4. ✅ Tests connection to the server
5. ✅ Creates helper scripts (`run_client.ps1`, `test_connection.ps1`)
6. ✅ Displays Claude Desktop configuration

### Requirements

- Windows 10/11
- Python 3.8 or higher
- Internet connection for package installation

### Generated Files

- `.env` - Server configuration
- `run_client.ps1` - Quick script to run the client
- `test_connection.ps1` - Test server connection

---

## Linux Server Setup (Automated)

### Quick Start

**Standard Installation:**
```bash
cd server
chmod +x setup_linux.sh
sudo bash setup_linux.sh
```

### Interactive Setup

The script will ask you to choose:

1. **Local Network Only** - Server accessible on your local network
   - Opens port 8000 on firewall
   - Accessible via `http://<server-ip>:8000`

2. **Production with Cloudflare Tunnel** (Recommended)
   - No firewall configuration needed
   - Accessible via `https://logs.yourdomain.com`
   - Free HTTPS and DDoS protection

### What It Does

#### For Both Setup Types:
1. ✅ Installs system dependencies (Python, curl, jq)
2. ✅ Installs MCP server to `/opt/mcp-log-collector`
3. ✅ Installs Python packages
4. ✅ Configures systemd service for auto-start
5. ✅ Starts and enables the service
6. ✅ Tests server health

#### For Cloudflare Tunnel Setup (Option 2):
1. ✅ Installs cloudflared
2. ✅ Authenticates with Cloudflare (opens browser)
3. ✅ Creates tunnel named "log-collector"
4. ✅ Configures DNS record for your domain
5. ✅ Installs cloudflared as systemd service
6. ✅ Starts tunnel service

### Requirements

- Linux (Debian/Ubuntu or RHEL/CentOS)
- Root access (sudo)
- For Cloudflare Tunnel: Domain managed by Cloudflare

### Installation Locations

- Server files: `/opt/mcp-log-collector/`
- Systemd service: `/etc/systemd/system/log-collector.service`
- Cloudflare config: `~/.cloudflared/` (if using Cloudflare)

---

## Step-by-Step Example

### 1. Setup Linux Server

```bash
# On your Linux server
cd /path/to/mcp-2/server
sudo bash setup_linux.sh

# Follow the prompts:
# - Choose setup type (1 or 2)
# - If Cloudflare: enter your domain
# - Authenticate in browser
# - Configure log files
```

### 2. Setup Windows Client

```cmd
# On your Windows machine
cd C:\path\to\mcp-2
setup_windows.bat

# Follow the prompts:
# - Enter server URL (from Linux setup output)
# - Wait for connection test
```

### 3. Test the Connection

```powershell
# On Windows
.\test_connection.ps1
```

### 4. Run the Client

```powershell
# On Windows
.\start_client.bat
```

---

## Manual Setup vs Automated

| Task | Manual | Automated |
|------|--------|-----------|
| Server installation | 15-20 minutes | 3-5 minutes |
| Cloudflare Tunnel | 20-30 minutes | 5-7 minutes |
| Client setup | 5-10 minutes | 2-3 minutes |
| Configuration errors | Common | Rare |

---

## Troubleshooting

### Linux Script Issues

**Permission denied:**
```bash
chmod +x setup_linux.sh
sudo bash setup_linux.sh
```

**Cloudflare authentication fails:**
- Make sure you have a Cloudflare account
- Ensure domain is added to Cloudflare
- Check browser opens correctly

**Service won't start:**
```bash
# Check logs
sudo journalctl -u log-collector.service -n 50
```

### Windows Script Issues

**Execution policy error:**
```powershell
Set-ExecutionPolicy -ExecutionPolicy Bypass -Scope Process
.\setup_windows.ps1
```

**Python not found:**
- Install Python from https://python.org
- Ensure "Add to PATH" is checked during installation

**Connection test fails:**
- Verify server is running: `sudo systemctl status log-collector.service`
- Check firewall allows connections
- Verify URL in `.env` is correct

---

## Post-Installation

### Useful Commands

**Linux Server:**
```bash
# Start services
cd server
sudo bash start_server.sh start

# Check status
sudo bash start_server.sh status

# View logs (live)
sudo bash start_server.sh logs

# Restart services
sudo bash start_server.sh restart

# Stop services
sudo bash start_server.sh stop

# Or use systemctl directly
sudo systemctl status log-collector.service
sudo systemctl status cloudflared  # if using Cloudflare

# Edit configuration
sudo nano /opt/mcp-log-collector/config.yaml
sudo nano /opt/mcp-log-collector/.env
```

**Windows Client:**
```powershell
# Start client
.\start_client.bat
# or
.\start_client.ps1

# Test connection
.\test_connection.ps1

# Or directly
python client.py
python test_client.py
```

### Updating Configuration

**Add more log files (Linux):**
```bash
sudo nano /opt/mcp-log-collector/config.yaml
sudo systemctl restart log-collector.service
```

**Change server URL (Windows):**
```bash
notepad .env
# Edit REMOTE_SERVER_URL
# Restart client
```

---

## Security Notes

1. **API Keys**: Generate strong API keys and add to both server and client `.env` files
2. **Firewall**: Only open port 8000 if not using Cloudflare Tunnel
3. **Sudo Access**: Configure passwordless sudo only for specific commands
4. **HTTPS**: Always use HTTPS in production (Cloudflare Tunnel provides this)
5. **Access Control**: Consider using Cloudflare Access for additional authentication

---

## Uninstallation

### Linux
```bash
# Stop services
sudo systemctl stop log-collector.service
sudo systemctl stop cloudflared

# Disable services
sudo systemctl disable log-collector.service
sudo systemctl disable cloudflared

# Remove files
sudo rm -rf /opt/mcp-log-collector
sudo rm /etc/systemd/system/log-collector.service
cloudflared service uninstall

# Remove Cloudflare tunnel (if used)
cloudflared tunnel delete log-collector
```

### Windows
```powershell
# Just delete the folder
# No system-wide changes are made
```

---

## Support

For issues or questions:
1. Check the main README.md
2. Review CLOUDFLARE_TUNNEL.md for Cloudflare-specific help
3. Check service logs for error messages
