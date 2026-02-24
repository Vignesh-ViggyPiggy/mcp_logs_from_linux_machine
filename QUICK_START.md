# Quick Start Scripts

This directory contains quick start scripts for running the MCP Log Collector system.

---

## Windows Client Scripts

### Start Client
```cmd
start_client.bat
```
or
```powershell
.\start_client.ps1
```

**What it does:**
- ✅ Checks configuration (.env file)
- ✅ Verifies Python installation
- ✅ Tests connection to server
- ✅ Checks dependencies
- ✅ Starts the MCP client

**Options:**
```powershell
# Force connection test
.\start_client.ps1 -Test
```

---

## Linux Server Scripts

### Start Services
```bash
cd server
sudo bash start_server.sh start
```

### Check Status
```bash
sudo bash start_server.sh status
```

**Output example:**
```
Service Status:

  MCP Server:         ● RUNNING
  Cloudflare Tunnel:  ● RUNNING

  Health Check:       ● HEALTHY
  Server Response:    1.0.0

Access URLs:
  Local:     http://localhost:8000
  Network:   http://192.168.1.100:8000
  Public:    https://logs.yourdomain.com
```

### View Live Logs
```bash
sudo bash start_server.sh logs
```

### Restart Services
```bash
sudo bash start_server.sh restart
```

### Stop Services
```bash
sudo bash start_server.sh stop
```

### Quick Wrappers
```bash
# These are shortcuts to the main script
sudo bash stop_server.sh      # stops services
sudo bash restart_server.sh   # restarts services
sudo bash status_server.sh    # shows status (no root needed)
```

---

## Usage Examples

### First Time Startup

**Linux Server:**
```bash
# 1. Setup first (one time)
cd server
sudo bash setup_linux.sh

# 2. Start server
sudo bash start_server.sh start

# 3. Check it's running
sudo bash start_server.sh status
```

**Windows Client:**
```cmd
REM 1. Setup first (one time)
setup_windows.bat

REM 2. Start client
start_client.bat
```

### Daily Usage

**Linux Server:**
```bash
# Start services when server boots (already done by systemd)
# Or manually:
sudo bash start_server.sh start

# Check status anytime
sudo bash status_server.sh

# View logs if needed
sudo bash start_server.sh logs
```

**Windows Client:**
```cmd
REM Just double-click start_client.bat
REM Or from command line:
start_client.bat
```

### Troubleshooting

**Linux - Service won't start:**
```bash
# Check status
sudo bash start_server.sh status

# View logs
sudo bash start_server.sh logs

# Restart services
sudo bash start_server.sh restart

# Check systemd directly
sudo systemctl status log-collector.service
sudo journalctl -u log-collector.service -n 50
```

**Windows - Connection fails:**
```powershell
# Test connection
.\test_connection.ps1

# Check server URL in .env
notepad .env

# Start with forced test
.\start_client.ps1 -Test
```

---

## Features

### Windows Client Features
- 🔍 Pre-flight checks (Python, dependencies, configuration)
- 🌐 Automatic connection testing
- 📦 Missing dependency detection and installation
- ⚙️ Configuration validation
- 🎯 Clear error messages

### Linux Server Features
- 🚦 Service status monitoring
- 💚 Health check testing
- 🌐 Automatic URL detection (local, network, public)
- 📊 Live log streaming
- 🔄 Easy restart/stop controls
- 🎨 Color-coded output

---

## Script Reference

### Windows

| Script | Purpose |
|--------|---------|
| `start_client.ps1` | Main client startup script |
| `start_client.bat` | Batch wrapper for easy double-click |
| `test_connection.ps1` | Test server connection |
| `setup_windows.ps1` | Initial setup (one-time) |

### Linux

| Script | Purpose |
|--------|---------|
| `start_server.sh` | Main server management script |
| `stop_server.sh` | Quick stop wrapper |
| `restart_server.sh` | Quick restart wrapper |
| `status_server.sh` | Quick status check |
| `setup_linux.sh` | Initial setup (one-time) |

---

## Automatic Startup

### Linux - Services Auto-start on Boot
The setup script already configured auto-start:
```bash
# Services start automatically on boot
# To disable:
sudo systemctl disable log-collector.service
sudo systemctl disable cloudflared

# To re-enable:
sudo systemctl enable log-collector.service
sudo systemctl enable cloudflared
```

### Windows - Auto-start Client
To run client automatically on Windows startup:

**Option 1: Task Scheduler**
1. Open Task Scheduler
2. Create Basic Task
3. Trigger: "When I log on"
4. Action: Start a program
5. Program: `powershell.exe`
6. Arguments: `-ExecutionPolicy Bypass -File "C:\path\to\start_client.ps1"`

**Option 2: Startup Folder**
1. Press `Win+R`, type `shell:startup`
2. Create shortcut to `start_client.bat`

---

## Integration with Claude Desktop

The client runs as a standalone MCP server. To use with Claude Desktop:

**Add to `claude_desktop_config.json`:**
```json
{
  "mcpServers": {
    "log-collector": {
      "command": "python",
      "args": ["C:/path/to/mcp-2/client.py"]
    }
  }
}
```

Claude Desktop will automatically start the client when needed.

---

## Performance Tips

### Linux Server
- Check log file sizes: `du -sh /var/log/*`
- Rotate logs if too large: `sudo logrotate -f /etc/logrotate.conf`
- Monitor service memory: `sudo systemctl status log-collector.service`

### Windows Client
- Close client when not in use (Ctrl+C)
- Client uses minimal resources when idle
- Connection test adds 1-2 seconds to startup (can skip with `.client_started` marker)

---

## Security Notes

1. **Never expose port 8000** directly to internet without Cloudflare Tunnel
2. **Use API keys** in production (uncomment in `.env` files)
3. **Review log files** in config.yaml - only include what's needed
4. **Keep scripts updated** - check for security patches
5. **Use HTTPS** - Cloudflare Tunnel provides this automatically

---

## Uninstall

### Stop and Remove Linux Services
```bash
# Stop services
sudo bash stop_server.sh

# Disable auto-start
sudo systemctl disable log-collector.service
sudo systemctl disable cloudflared

# Remove files
sudo rm -rf /opt/mcp-log-collector
sudo rm /etc/systemd/system/log-collector.service

# Remove Cloudflare (if installed)
cloudflared service uninstall
cloudflared tunnel delete log-collector
```

### Remove Windows Client
```powershell
# Just delete the folder
# No system-wide changes were made
```

---

## Support & Updates

For issues:
1. Check logs: `start_server.sh logs` or Windows error output
2. Review [SETUP_GUIDE.md](SETUP_GUIDE.md)
3. Verify configuration files (.env, config.yaml)
4. Test connectivity manually

For updates:
- Replace script files with new versions
- No configuration changes needed
- Services will use new code on next restart
