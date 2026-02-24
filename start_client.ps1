# MCP Log Collector - Start Windows Client
# Checks configuration and starts the MCP client

param(
    [switch]$Test = $false
)

$ErrorActionPreference = "Stop"
$ScriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path

Write-Host "===========================================================================" -ForegroundColor Cyan
Write-Host "MCP Log Collector - Client Startup" -ForegroundColor Cyan
Write-Host "===========================================================================" -ForegroundColor Cyan
Write-Host ""

# Check if .env exists
$envFile = Join-Path $ScriptDir ".env"
if (-not (Test-Path $envFile)) {
    Write-Host "ERROR: Configuration file not found!" -ForegroundColor Red
    Write-Host "Please run setup first: .\setup_windows.ps1" -ForegroundColor Yellow
    Write-Host ""
    pause
    exit 1
}

# Display configuration
Write-Host "Configuration:" -ForegroundColor Yellow
$serverUrl = Get-Content $envFile | Where-Object { $_ -match "^REMOTE_SERVER_URL=" } | ForEach-Object { $_.Split('=')[1] }
if ($serverUrl) {
    Write-Host "  Server URL: $serverUrl" -ForegroundColor White
} else {
    Write-Host "  ERROR: REMOTE_SERVER_URL not found in .env" -ForegroundColor Red
    exit 1
}
Write-Host ""

# Check Python
try {
    $pythonVersion = python --version 2>&1
    Write-Host "Python: $pythonVersion" -ForegroundColor Green
} catch {
    Write-Host "ERROR: Python not found!" -ForegroundColor Red
    Write-Host "Please install Python from https://www.python.org/downloads/" -ForegroundColor Yellow
    pause
    exit 1
}
Write-Host ""

# Test connection if requested or if starting for first time
if ($Test -or -not (Test-Path (Join-Path $ScriptDir ".client_started"))) {
    Write-Host "Testing connection to server..." -ForegroundColor Yellow
    
    try {
        python (Join-Path $ScriptDir "test_client.py") 2>&1 | Out-Null
        if ($LASTEXITCODE -eq 0) {
            Write-Host "  Connection test: PASSED" -ForegroundColor Green
            # Mark that connection test passed
            "1" | Out-File -FilePath (Join-Path $ScriptDir ".client_started") -Force
        } else {
            Write-Host "  Connection test: FAILED" -ForegroundColor Red
            Write-Host ""
            Write-Host "Please verify:" -ForegroundColor Yellow
            Write-Host "  1. Server is running on Linux system" -ForegroundColor White
            Write-Host "  2. Server URL in .env is correct" -ForegroundColor White
            Write-Host "  3. Firewall allows connections" -ForegroundColor White
            Write-Host ""
            $continue = Read-Host "Continue anyway? (y/N)"
            if ($continue -ne "y" -and $continue -ne "Y") {
                exit 1
            }
        }
    } catch {
        Write-Host "  Connection test: ERROR - $_" -ForegroundColor Red
        Write-Host ""
        $continue = Read-Host "Continue anyway? (y/N)"
        if ($continue -ne "y" -and $continue -ne "Y") {
            exit 1
        }
    }
    Write-Host ""
}

# Check dependencies
Write-Host "Checking dependencies..." -ForegroundColor Yellow
$requirementsFile = Join-Path $ScriptDir "requirements.txt"
if (Test-Path $requirementsFile) {
    try {
        # Try importing key packages
        python -c "import httpx, mcp" 2>$null
        if ($LASTEXITCODE -eq 0) {
            Write-Host "  Dependencies: OK" -ForegroundColor Green
        } else {
            Write-Host "  Installing missing dependencies..." -ForegroundColor Yellow
            pip install -r $requirementsFile --quiet
            if ($LASTEXITCODE -eq 0) {
                Write-Host "  Dependencies: INSTALLED" -ForegroundColor Green
            } else {
                Write-Host "  Dependencies: INSTALL FAILED" -ForegroundColor Red
                Write-Host "  Try manually: pip install -r requirements.txt" -ForegroundColor Yellow
            }
        }
    } catch {
        Write-Host "  Dependencies check: SKIPPED" -ForegroundColor Yellow
    }
} else {
    Write-Host "  requirements.txt not found, skipping dependency check" -ForegroundColor Yellow
}
Write-Host ""

# Start client
Write-Host "===========================================================================" -ForegroundColor Cyan
Write-Host "Starting MCP Client..." -ForegroundColor Green
Write-Host "===========================================================================" -ForegroundColor Cyan
Write-Host ""
Write-Host "The client is now running. You can use it with Claude Desktop or other MCP clients." -ForegroundColor Yellow
Write-Host "Press Ctrl+C to stop the client." -ForegroundColor Yellow
Write-Host ""

Set-Location $ScriptDir

try {
    python client.py
} catch {
    Write-Host ""
    Write-Host "Client stopped with error: $_" -ForegroundColor Red
    pause
    exit 1
}
