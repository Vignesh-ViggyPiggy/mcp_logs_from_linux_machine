# Server Installation Script for Linux
# Run this on your Linux system to set up the MCP log collector server

echo "MCP Log Collector Server - Installation Script"
echo "================================================"
echo ""

# Check if running as root
if [ "$EUID" -ne 0 ]; then 
  echo "Please run as root (use sudo)"
  exit 1
fi

# Install directory
INSTALL_DIR="/opt/mcp-log-collector"

echo "Installing to: $INSTALL_DIR"
echo ""

# Create installation directory
mkdir -p $INSTALL_DIR

# Copy files (assuming you're running this from the server directory)
echo "Copying server files..."
cp server.py config.yaml .env requirements.txt $INSTALL_DIR/
chmod +x $INSTALL_DIR/server.py

# Install dependencies
echo "Installing Python dependencies..."
pip3 install -r $INSTALL_DIR/requirements.txt

# Setup systemd service
echo "Setting up systemd service..."
cp log-collector.service /etc/systemd/system/
systemctl daemon-reload
systemctl enable log-collector.service

# Configure firewall (detect which one is in use)
echo "Configuring firewall..."
if command -v ufw &> /dev/null; then
    ufw allow 8000/tcp
    echo "UFW: Allowed port 8000"
elif command -v firewall-cmd &> /dev/null; then
    firewall-cmd --permanent --add-port=8000/tcp
    firewall-cmd --reload
    echo "Firewalld: Allowed port 8000"
else
    echo "No firewall detected (ufw or firewalld)"
fi

echo ""
echo "Installation complete!"
echo ""
echo "Next steps:"
echo "1. Edit $INSTALL_DIR/.env to configure server settings"
echo "2. Edit $INSTALL_DIR/config.yaml to configure log files"
echo "3. Start the service: sudo systemctl start log-collector.service"
echo "4. Check status: sudo systemctl status log-collector.service"
echo ""
echo "To test manually: python3 $INSTALL_DIR/server.py"
