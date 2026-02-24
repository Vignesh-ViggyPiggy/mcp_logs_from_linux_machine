@echo off
REM MCP Log Collector - Windows Client Setup (Batch wrapper)
REM This runs the PowerShell setup script

echo ==========================================================================
echo MCP Log Collector - Windows Client Setup
echo ==========================================================================
echo.

REM Check if PowerShell is available
where powershell >nul 2>&1
if %errorlevel% neq 0 (
    echo ERROR: PowerShell not found!
    echo Please ensure PowerShell is installed.
    pause
    exit /b 1
)

REM Run the PowerShell setup script
powershell -ExecutionPolicy Bypass -File "%~dp0setup_windows.ps1"

pause
