@echo off
REM MCP Log Collector - Start Windows Client (Batch wrapper)

powershell -ExecutionPolicy Bypass -File "%~dp0start_client.ps1"
