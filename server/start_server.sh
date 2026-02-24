#!/bin/bash
# MCP Log Collector - Start/Manage Linux Server
# Controls the systemd services for MCP server and Cloudflare Tunnel

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
CYAN='\033[0;36m'
NC='\033[0m' # No Color

# Service names
SERVER_SERVICE="log-collector.service"
TUNNEL_SERVICE="cloudflared.service"

# Check if running as root
check_root() {
    if [ "$EUID" -ne 0 ]; then 
        echo -e "${RED}Please run as root (use sudo)${NC}"
        exit 1
    fi
}

# Check if service exists
service_exists() {
    systemctl list-unit-files | grep -q "^$1"
}

# Get service status
get_status() {
    local service=$1
    if ! service_exists "$service"; then
        echo "not-installed"
        return
    fi
    
    if systemctl is-active --quiet "$service"; then
        echo "running"
    else
        echo "stopped"
    fi
}

# Start services
start_services() {
    echo -e "${CYAN}Starting MCP Log Collector services...${NC}"
    echo ""
    
    # Start MCP server
    echo -n "Starting MCP server... "
    if ! service_exists "$SERVER_SERVICE"; then
        echo -e "${RED}NOT INSTALLED${NC}"
        echo "Run setup_linux.sh first"
        exit 1
    fi
    
    systemctl start $SERVER_SERVICE
    sleep 2
    
    if systemctl is-active --quiet $SERVER_SERVICE; then
        echo -e "${GREEN}OK${NC}"
    else
        echo -e "${RED}FAILED${NC}"
        echo "Check logs: sudo journalctl -u $SERVER_SERVICE -n 50"
        exit 1
    fi
    
    # Start Cloudflare Tunnel if installed
    if service_exists "$TUNNEL_SERVICE"; then
        echo -n "Starting Cloudflare Tunnel... "
        systemctl start $TUNNEL_SERVICE
        sleep 2
        
        if systemctl is-active --quiet $TUNNEL_SERVICE; then
            echo -e "${GREEN}OK${NC}"
        else
            echo -e "${RED}FAILED${NC}"
            echo "Check logs: sudo journalctl -u $TUNNEL_SERVICE -n 50"
        fi
    fi
    
    echo ""
    show_status
}

# Stop services
stop_services() {
    echo -e "${CYAN}Stopping MCP Log Collector services...${NC}"
    echo ""
    
    # Stop MCP server
    if service_exists "$SERVER_SERVICE"; then
        echo -n "Stopping MCP server... "
        systemctl stop $SERVER_SERVICE
        echo -e "${GREEN}OK${NC}"
    fi
    
    # Stop Cloudflare Tunnel if running
    if service_exists "$TUNNEL_SERVICE"; then
        echo -n "Stopping Cloudflare Tunnel... "
        systemctl stop $TUNNEL_SERVICE
        echo -e "${GREEN}OK${NC}"
    fi
    
    echo ""
}

# Restart services
restart_services() {
    echo -e "${CYAN}Restarting MCP Log Collector services...${NC}"
    echo ""
    
    # Restart MCP server
    echo -n "Restarting MCP server... "
    if ! service_exists "$SERVER_SERVICE"; then
        echo -e "${RED}NOT INSTALLED${NC}"
        exit 1
    fi
    
    systemctl restart $SERVER_SERVICE
    sleep 2
    
    if systemctl is-active --quiet $SERVER_SERVICE; then
        echo -e "${GREEN}OK${NC}"
    else
        echo -e "${RED}FAILED${NC}"
        exit 1
    fi
    
    # Restart Cloudflare Tunnel if installed
    if service_exists "$TUNNEL_SERVICE"; then
        echo -n "Restarting Cloudflare Tunnel... "
        systemctl restart $TUNNEL_SERVICE
        sleep 2
        
        if systemctl is-active --quiet $TUNNEL_SERVICE; then
            echo -e "${GREEN}OK${NC}"
        else
            echo -e "${RED}FAILED${NC}"
        fi
    fi
    
    echo ""
    show_status
}

# Show status
show_status() {
    echo -e "${CYAN}Service Status:${NC}"
    echo ""
    
    # MCP Server status
    local server_status=$(get_status "$SERVER_SERVICE")
    echo -n "  MCP Server:         "
    case $server_status in
        "running")
            echo -e "${GREEN}● RUNNING${NC}"
            ;;
        "stopped")
            echo -e "${RED}● STOPPED${NC}"
            ;;
        "not-installed")
            echo -e "${YELLOW}○ NOT INSTALLED${NC}"
            ;;
    esac
    
    # Cloudflare Tunnel status
    if service_exists "$TUNNEL_SERVICE"; then
        local tunnel_status=$(get_status "$TUNNEL_SERVICE")
        echo -n "  Cloudflare Tunnel:  "
        case $tunnel_status in
            "running")
                echo -e "${GREEN}● RUNNING${NC}"
                ;;
            "stopped")
                echo -e "${RED}● STOPPED${NC}"
                ;;
        esac
    fi
    
    # Test server health
    if [ "$server_status" = "running" ]; then
        echo ""
        echo -n "  Health Check:       "
        if curl -s http://localhost:8000/health > /dev/null 2>&1; then
            echo -e "${GREEN}● HEALTHY${NC}"
            
            # Get server info
            local server_info=$(curl -s http://localhost:8000/ 2>/dev/null)
            if [ -n "$server_info" ]; then
                echo "  Server Response:    $(echo $server_info | python3 -m json.tool 2>/dev/null | grep version | awk -F'"' '{print $4}')"
            fi
        else
            echo -e "${RED}● UNHEALTHY${NC}"
        fi
    fi
    
    # Show access URLs
    if [ "$server_status" = "running" ]; then
        echo ""
        echo -e "${CYAN}Access URLs:${NC}"
        echo "  Local:     http://localhost:8000"
        
        # Get server IP
        local server_ip=$(hostname -I | awk '{print $1}')
        if [ -n "$server_ip" ]; then
            echo "  Network:   http://$server_ip:8000"
        fi
        
        # Check for Cloudflare tunnel
        if service_exists "$TUNNEL_SERVICE" && [ "$(get_status "$TUNNEL_SERVICE")" = "running" ]; then
            # Try to get tunnel domain from config
            local cf_config="/root/.cloudflared/config.yml"
            if [ -f "$cf_config" ]; then
                local domain=$(grep "hostname:" "$cf_config" | head -1 | awk '{print $2}')
                if [ -n "$domain" ]; then
                    echo "  Public:    https://$domain"
                fi
            fi
        fi
    fi
    
    echo ""
}

# View logs
view_logs() {
    echo -e "${CYAN}Service Logs (Press Ctrl+C to exit):${NC}"
    echo ""
    
    if service_exists "$TUNNEL_SERVICE"; then
        # Follow both logs
        journalctl -u $SERVER_SERVICE -u $TUNNEL_SERVICE -f
    else
        # Follow only server log
        journalctl -u $SERVER_SERVICE -f
    fi
}

# Show usage
show_usage() {
    echo -e "${CYAN}MCP Log Collector - Server Management${NC}"
    echo ""
    echo "Usage: sudo bash start_server.sh [command]"
    echo ""
    echo "Commands:"
    echo "  start      Start all services"
    echo "  stop       Stop all services"
    echo "  restart    Restart all services"
    echo "  status     Show service status (default)"
    echo "  logs       View service logs (live)"
    echo "  help       Show this help"
    echo ""
    echo "Examples:"
    echo "  sudo bash start_server.sh start"
    echo "  sudo bash start_server.sh status"
    echo "  sudo bash start_server.sh logs"
    echo ""
}

# Main
main() {
    local command=${1:-status}
    
    case $command in
        start)
            check_root
            start_services
            ;;
        stop)
            check_root
            stop_services
            ;;
        restart)
            check_root
            restart_services
            ;;
        status)
            show_status
            ;;
        logs)
            check_root
            view_logs
            ;;
        help|--help|-h)
            show_usage
            ;;
        *)
            echo -e "${RED}Unknown command: $command${NC}"
            echo ""
            show_usage
            exit 1
            ;;
    esac
}

main "$@"
