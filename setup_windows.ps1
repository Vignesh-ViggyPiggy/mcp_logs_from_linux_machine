# MCP Log Collector - Windows Client Setup Script
# Automates the client installation and configuration

param(
    [string]$ServerURL = "",
    [string]$ApiKey = ""
)

Write-Host "===========================================================================" -ForegroundColor Cyan
Write-Host "MCP Log Collector - Windows Client Setup" -ForegroundColor Cyan
Write-Host "===========================================================================" -ForegroundColor Cyan
Write-Host ""

$ErrorActionPreference = "Stop"
$ScriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path

# Check if Python is installed
Write-Host "[1/5] Checking Python installation..." -ForegroundColor Yellow
try {
    $pythonVersion = python --version 2>&1
    Write-Host "  ✓ Python found: $pythonVersion" -ForegroundColor Green
} catch {
    Write-Host "  ✗ Python not found! Please install Python 3.8+ first." -ForegroundColor Red
    Write-Host "  Download from: https://www.python.org/downloads/" -ForegroundColor Yellow
    exit 1
}

# Check if pip is available
try {
    $pipVersion = pip --version 2>&1
    Write-Host "  ✓ pip found: $pipVersion" -ForegroundColor Green
} catch {
    Write-Host "  ✗ pip not found! Please install pip." -ForegroundColor Red
    exit 1
}

# Install dependencies
Write-Host ""
Write-Host "[2/5] Installing Python dependencies..." -ForegroundColor Yellow
try {
    Set-Location $ScriptDir
    pip install -r requirements.txt --quiet
    Write-Host "  ✓ Dependencies installed successfully" -ForegroundColor Green
} catch {
    Write-Host "  ✗ Failed to install dependencies: $_" -ForegroundColor Red
    exit 1
}

# Configure .env file
Write-Host ""
Write-Host "[3/5] Configuring environment..." -ForegroundColor Yellow

$envFile = Join-Path $ScriptDir ".env"

if (Test-Path $envFile) {
    Write-Host "  ! .env file already exists" -ForegroundColor Yellow
    $overwrite = Read-Host "  Do you want to overwrite it? (y/N)"
    if ($overwrite -ne "y" -and $overwrite -ne "Y") {
        Write-Host "  Keeping existing .env file" -ForegroundColor Cyan
        $ServerURL = ""
    }
}

if ($ServerURL -eq "" -and (-not (Test-Path $envFile) -or $overwrite -eq "y")) {
    Write-Host ""
    Write-Host "  Enter your Linux server information:" -ForegroundColor Cyan
    Write-Host "  Examples:" -ForegroundColor Gray
    Write-Host "    - Local network: http://192.168.1.100:8000" -ForegroundColor Gray
    Write-Host "    - Cloudflare Tunnel: https://logs.yourdomain.com" -ForegroundColor Gray
    Write-Host ""
    $ServerURL = Read-Host "  Server URL"
    
    if ($ServerURL -eq "") {
        Write-Host "  ✗ Server URL is required!" -ForegroundColor Red
        exit 1
    }
}

if ($ServerURL -ne "") {
    # Create .env file
    $envContent = @"
# MCP Log Collector Client Configuration
# Generated on $(Get-Date -Format "yyyy-MM-dd HH:mm:ss")

# Remote server URL (Linux system running the MCP server)
REMOTE_SERVER_URL=$ServerURL

# Number of log lines to collect from each file
NUM_LINES=10
"@

    if ($ApiKey -ne "") {
        $envContent += "`n`n# API authentication`n"
        $envContent += "API_KEY=$ApiKey"
    }

    $envContent | Out-File -FilePath $envFile -Encoding UTF8 -Force
    Write-Host "  ✓ Environment configured" -ForegroundColor Green
}

# Test connection
Write-Host ""
Write-Host "[4/5] Testing connection to server..." -ForegroundColor Yellow

try {
    python test_client.py
    Write-Host "  ✓ Connection test successful" -ForegroundColor Green
} catch {
    Write-Host "  ✗ Connection test failed!" -ForegroundColor Red
    Write-Host "  Please verify:" -ForegroundColor Yellow
    Write-Host "    1. Server is running on Linux system" -ForegroundColor Yellow
    Write-Host "    2. Server URL in .env is correct" -ForegroundColor Yellow
    Write-Host "    3. Firewall allows connections" -ForegroundColor Yellow
    Write-Host ""
    Write-Host "  You can test manually later: python test_client.py" -ForegroundColor Cyan
}

# Create helper scripts
Write-Host ""
Write-Host "[5/5] Creating helper scripts..." -ForegroundColor Yellow

# Run client script
$runClientScript = @"
# Run MCP Log Collector Client
cd `"$ScriptDir`"
python client.py
"@
$runClientScript | Out-File -FilePath (Join-Path $ScriptDir "run_client.ps1") -Encoding UTF8 -Force

# Test connection script
$testScript = @"
# Test connection to MCP server
cd `"$ScriptDir`"
python test_client.py
"@
$testScript | Out-File -FilePath (Join-Path $ScriptDir "test_connection.ps1") -Encoding UTF8 -Force

Write-Host "  ✓ Created run_client.ps1" -ForegroundColor Green
Write-Host "  ✓ Created test_connection.ps1" -ForegroundColor Green

# Summary
Write-Host ""
Write-Host "===========================================================================" -ForegroundColor Cyan
Write-Host "Setup Complete!" -ForegroundColor Green
Write-Host "===========================================================================" -ForegroundColor Cyan
Write-Host ""
Write-Host "Configuration:" -ForegroundColor Yellow
Write-Host "  Location: $ScriptDir" -ForegroundColor White
if (Test-Path $envFile) {
    $envLines = Get-Content $envFile | Where-Object { $_ -match "^REMOTE_SERVER_URL=" }
    Write-Host "  $envLines" -ForegroundColor White
}
Write-Host ""
Write-Host "Next Steps:" -ForegroundColor Yellow
Write-Host "  1. Test connection:  .\test_connection.ps1" -ForegroundColor White
Write-Host "  2. Run client:       .\run_client.ps1" -ForegroundColor White
Write-Host "  3. Or run directly:  python client.py" -ForegroundColor White
Write-Host ""
Write-Host "Claude Desktop Integration:" -ForegroundColor Yellow
Write-Host "  Add to claude_desktop_config.json:" -ForegroundColor White
Write-Host '  "log-collector": {' -ForegroundColor Gray
Write-Host '    "command": "python",' -ForegroundColor Gray
Write-Host "    `"args`": [`"$ScriptDir\client.py`"]" -ForegroundColor Gray
Write-Host '  }' -ForegroundColor Gray
Write-Host ""
Write-Host "===========================================================================" -ForegroundColor Cyan
