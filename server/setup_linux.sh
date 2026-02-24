#!/bin/bash
# MCP Log Collector - Linux Server Setup Script
# Automates the full server installation including Cloudflare Tunnel

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
CYAN='\033[0;36m'
NC='\033[0m' # No Color

# Configuration
INSTALL_DIR="/opt/mcp-log-collector"
TUNNEL_NAME="log-collector"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

echo -e "${CYAN}==========================================================================="
echo "MCP Log Collector - Linux Server Setup"
echo -e "===========================================================================${NC}"
echo ""

# Check if running as root
if [ "$EUID" -ne 0 ]; then 
    echo -e "${RED}Please run as root (use sudo)${NC}"
    echo "Example: sudo bash setup_linux.sh"
    exit 1
fi

# Get the actual user who called sudo
ACTUAL_USER=${SUDO_USER:-$USER}
ACTUAL_HOME=$(eval echo ~$ACTUAL_USER)

echo "Installation will be performed for user: $ACTUAL_USER"
echo "Installation directory: $INSTALL_DIR"
echo ""

# Ask for setup type
echo -e "${YELLOW}Select installation type:${NC}"
echo "  1) Local network only (no Cloudflare Tunnel)"
echo "  2) Production with Cloudflare Tunnel (recommended)"
echo ""
read -p "Enter choice (1 or 2): " SETUP_TYPE

USE_CLOUDFLARE=false
if [ "$SETUP_TYPE" == "2" ]; then
    USE_CLOUDFLARE=true
    echo ""
    read -p "Enter your domain for Cloudflare Tunnel (e.g., logs.yourdomain.com): " CF_DOMAIN
    if [ -z "$CF_DOMAIN" ]; then
        echo -e "${RED}Domain is required for Cloudflare Tunnel setup!${NC}"
        exit 1
    fi
fi

echo ""
echo -e "${YELLOW}[1/6] Installing system dependencies...${NC}"

# Detect OS and install dependencies
if [ -f /etc/debian_version ]; then
    echo "  Detected Debian/Ubuntu system"
    apt-get update -qq
    apt-get install -y python3 python3-pip curl jq > /dev/null 2>&1
    echo -e "  ${GREEN}✓ Dependencies installed${NC}"
elif [ -f /etc/redhat-release ]; then
    echo "  Detected RHEL/CentOS system"
    yum install -y python3 python3-pip curl jq > /dev/null 2>&1
    echo -e "  ${GREEN}✓ Dependencies installed${NC}"
else
    echo -e "  ${YELLOW}! Unknown OS, make sure python3, pip3, curl, and jq are installed${NC}"
fi

# Install MCP Server
echo ""
echo -e "${YELLOW}[2/6] Installing MCP server...${NC}"

mkdir -p $INSTALL_DIR
cp "$SCRIPT_DIR/server.py" "$SCRIPT_DIR/config.yaml" "$SCRIPT_DIR/.env" "$SCRIPT_DIR/requirements.txt" $INSTALL_DIR/
chmod +x $INSTALL_DIR/server.py

echo "  Creating Python virtual environment..."
python3 -m venv $INSTALL_DIR/venv

echo "  Installing Python dependencies..."
$INSTALL_DIR/venv/bin/pip install -r $INSTALL_DIR/requirements.txt --quiet
echo -e "  ${GREEN}✓ MCP server installed with virtual environment${NC}"

# Configure server
echo ""
echo -e "${YELLOW}[3/6] Configuring server...${NC}"

# Update .env with appropriate settings
if [ "$USE_CLOUDFLARE" = true ]; then
    cat > $INSTALL_DIR/.env <<EOF
# MCP Log Collector Server Configuration
SERVER_HOST=127.0.0.1
SERVER_PORT=8000

# API Authentication (optional)
# API_KEY=your-secret-key-here
EOF
    echo -e "  ${GREEN}✓ Configured for Cloudflare Tunnel (localhost only)${NC}"
else
    cat > $INSTALL_DIR/.env <<EOF
# MCP Log Collector Server Configuration
SERVER_HOST=0.0.0.0
SERVER_PORT=8000

# API Authentication (optional)
# API_KEY=your-secret-key-here
EOF
    echo -e "  ${GREEN}✓ Configured for local network access${NC}"
fi

# Setup sample log configuration
echo ""
read -p "Do you want to configure log files now? (Y/n): " CONFIG_LOGS
if [ "$CONFIG_LOGS" != "n" ] && [ "$CONFIG_LOGS" != "N" ]; then
    echo ""
    echo "Sample configuration has been created in: $INSTALL_DIR/config.yaml"
    echo "Edit it to add/remove log files you want to collect"
    echo ""
    read -p "Press Enter to edit config.yaml now or Ctrl+C to skip..." 
    ${EDITOR:-nano} $INSTALL_DIR/config.yaml
fi

# Setup systemd service
echo ""
echo -e "${YELLOW}[4/6] Setting up systemd service...${NC}"

cat > /etc/systemd/system/log-collector.service <<EOF
[Unit]
Description=MCP Log Collector Server
After=network.target

[Service]
Type=simple
User=root
WorkingDirectory=$INSTALL_DIR
Environment="PATH=$INSTALL_DIR/venv/bin:/usr/local/bin:/usr/bin:/bin"
ExecStart=$INSTALL_DIR/venv/bin/python3 $INSTALL_DIR/server.py
Restart=always
RestartSec=10

[Install]
WantedBy=multi-user.target
EOF

systemctl daemon-reload
systemctl enable log-collector.service
echo -e "  ${GREEN}✓ Systemd service configured${NC}"

# Configure firewall (only if not using Cloudflare)
if [ "$USE_CLOUDFLARE" = false ]; then
    echo ""
    echo -e "${YELLOW}[5/6] Configuring firewall...${NC}"
    
    if command -v ufw &> /dev/null; then
        ufw allow 8000/tcp > /dev/null 2>&1
        echo -e "  ${GREEN}✓ UFW: Allowed port 8000${NC}"
    elif command -v firewall-cmd &> /dev/null; then
        firewall-cmd --permanent --add-port=8000/tcp > /dev/null 2>&1
        firewall-cmd --reload > /dev/null 2>&1
        echo -e "  ${GREEN}✓ Firewalld: Allowed port 8000${NC}"
    else
        echo -e "  ${YELLOW}! No firewall detected (ufw or firewalld)${NC}"
    fi
else
    echo ""
    echo -e "${YELLOW}[5/6] Setting up Cloudflare Tunnel...${NC}"
    
    # Install cloudflared
    echo "  Installing cloudflared..."
    if [ -f /etc/debian_version ]; then
        curl -L --output /tmp/cloudflared.deb https://github.com/cloudflare/cloudflared/releases/latest/download/cloudflared-linux-amd64.deb 2>/dev/null
        dpkg -i /tmp/cloudflared.deb > /dev/null 2>&1
        rm /tmp/cloudflared.deb
    elif [ -f /etc/redhat-release ]; then
        curl -L --output /tmp/cloudflared.rpm https://github.com/cloudflare/cloudflared/releases/latest/download/cloudflared-linux-x86_64.rpm 2>/dev/null
        rpm -i /tmp/cloudflared.rpm > /dev/null 2>&1
        rm /tmp/cloudflared.rpm
    fi
    echo -e "  ${GREEN}✓ cloudflared installed${NC}"
    
    # Authenticate with Cloudflare
    echo ""
    echo -e "  ${CYAN}Opening browser for Cloudflare authentication...${NC}"
    echo -e "  ${YELLOW}Please log in to your Cloudflare account in the browser window${NC}"
    echo ""
    
    sudo -u $ACTUAL_USER cloudflared tunnel login
    
    if [ $? -ne 0 ]; then
        echo -e "${RED}✗ Cloudflare authentication failed!${NC}"
        exit 1
    fi
    
    echo -e "  ${GREEN}✓ Authenticated with Cloudflare${NC}"
    
    # Create tunnel
    echo "  Creating tunnel '$TUNNEL_NAME'..."
    sudo -u $ACTUAL_USER cloudflared tunnel create $TUNNEL_NAME > /dev/null 2>&1
    
    # Get tunnel ID
    TUNNEL_ID=$(sudo -u $ACTUAL_USER cloudflared tunnel info $TUNNEL_NAME -o json 2>/dev/null | jq -r '.id')
    
    if [ -z "$TUNNEL_ID" ]; then
        echo -e "${RED}✗ Failed to create tunnel!${NC}"
        exit 1
    fi
    
    echo -e "  ${GREEN}✓ Tunnel created (ID: $TUNNEL_ID)${NC}"
    
    # Create tunnel configuration
    echo "  Configuring tunnel..."
    mkdir -p $ACTUAL_HOME/.cloudflared
    
    cat > $ACTUAL_HOME/.cloudflared/config.yml <<EOF
tunnel: $TUNNEL_NAME
credentials-file: $ACTUAL_HOME/.cloudflared/$TUNNEL_ID.json

ingress:
  - hostname: $CF_DOMAIN
    service: http://localhost:8000
  - service: http_status:404
EOF
    
    chown -R $ACTUAL_USER:$ACTUAL_USER $ACTUAL_HOME/.cloudflared
    echo -e "  ${GREEN}✓ Tunnel configured${NC}"
    
    # Create DNS record
    echo "  Creating DNS record..."
    sudo -u $ACTUAL_USER cloudflared tunnel route dns $TUNNEL_NAME $CF_DOMAIN > /dev/null 2>&1
    echo -e "  ${GREEN}✓ DNS record created for $CF_DOMAIN${NC}"
    
    # Install cloudflared as service
    echo "  Installing cloudflared service..."
    cloudflared service install > /dev/null 2>&1
    systemctl enable cloudflared > /dev/null 2>&1
    echo -e "  ${GREEN}✓ Cloudflared service installed${NC}"
fi

# Start services
echo ""
echo -e "${YELLOW}[6/6] Starting services...${NC}"

systemctl start log-collector.service
sleep 2

if systemctl is-active --quiet log-collector.service; then
    echo -e "  ${GREEN}✓ MCP server started${NC}"
else
    echo -e "  ${RED}✗ MCP server failed to start${NC}"
    echo "  Check logs: sudo journalctl -u log-collector.service -n 50"
    exit 1
fi

if [ "$USE_CLOUDFLARE" = true ]; then
    systemctl start cloudflared
    sleep 2
    
    if systemctl is-active --quiet cloudflared; then
        echo -e "  ${GREEN}✓ Cloudflare Tunnel started${NC}"
    else
        echo -e "  ${RED}✗ Cloudflare Tunnel failed to start${NC}"
        echo "  Check logs: sudo journalctl -u cloudflared -n 50"
        exit 1
    fi
fi

# Test server
echo ""
echo -e "${YELLOW}Testing server...${NC}"
sleep 2

if curl -s http://localhost:8000/health > /dev/null 2>&1; then
    echo -e "  ${GREEN}✓ Server is responding${NC}"
else
    echo -e "  ${RED}✗ Server health check failed${NC}"
fi

# Display summary
echo ""
echo -e "${CYAN}==========================================================================="
echo "Setup Complete!"
echo -e "===========================================================================${NC}"
echo ""
echo -e "${GREEN}✓ Installation successful!${NC}"
echo ""

if [ "$USE_CLOUDFLARE" = true ]; then
    echo -e "${YELLOW}Server Access:${NC}"
    echo "  Public URL:  https://$CF_DOMAIN"
    echo "  Local URL:   http://localhost:8000"
    echo ""
    echo -e "${YELLOW}Windows Client Configuration:${NC}"
    echo "  Add to .env file:"
    echo "  REMOTE_SERVER_URL=https://$CF_DOMAIN"
else
    SERVER_IP=$(hostname -I | awk '{print $1}')
    echo -e "${YELLOW}Server Access:${NC}"
    echo "  Local:       http://localhost:8000"
    echo "  Network:     http://$SERVER_IP:8000"
    echo ""
    echo -e "${YELLOW}Windows Client Configuration:${NC}"
    echo "  Add to .env file:"
    echo "  REMOTE_SERVER_URL=http://$SERVER_IP:8000"
fi

echo ""
echo -e "${YELLOW}Useful Commands:${NC}"
echo "  Status:      sudo systemctl status log-collector.service"
echo "  Logs:        sudo journalctl -u log-collector.service -f"
echo "  Restart:     sudo systemctl restart log-collector.service"
echo "  Stop:        sudo systemctl stop log-collector.service"

if [ "$USE_CLOUDFLARE" = true ]; then
    echo ""
    echo "  Tunnel status:  sudo systemctl status cloudflared"
    echo "  Tunnel logs:    sudo journalctl -u cloudflared -f"
    echo "  Tunnel info:    cloudflared tunnel info $TUNNEL_NAME"
fi

echo ""
echo -e "${YELLOW}Configuration Files:${NC}"
echo "  Server:      $INSTALL_DIR/.env"
echo "  Log files:   $INSTALL_DIR/config.yaml"

if [ "$USE_CLOUDFLARE" = true ]; then
    echo "  Tunnel:      $ACTUAL_HOME/.cloudflared/config.yml"
fi

echo ""
echo -e "${YELLOW}Next Steps:${NC}"
echo "  1. Edit log configuration: sudo nano $INSTALL_DIR/config.yaml"
echo "  2. Configure sudo access if needed (see documentation)"
echo "  3. Test from Windows client: python test_client.py"
echo ""
echo -e "${CYAN}===========================================================================${NC}"
