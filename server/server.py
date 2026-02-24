#!/usr/bin/env python3
"""
MCP Server for collecting logs - runs on Linux system with direct file access.
Exposes FastAPI HTTP endpoints for remote clients.
"""
import os
import logging
from pathlib import Path
from typing import List, Dict, Optional
import yaml
from fastapi import FastAPI, HTTPException
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import StreamingResponse
from pydantic import BaseModel
from dotenv import load_dotenv
import subprocess
import json

# Load environment variables
load_dotenv(Path(__file__).parent / ".env")

# Configure logging
logging.basicConfig(level=logging.INFO)
logger = logging.getLogger(__name__)

# Load configuration
CONFIG_FILE = Path(__file__).parent / "config.yaml"

app = FastAPI(title="MCP Log Collector Server", version="1.0.0")

# Enable CORS for remote clients
app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)


class LogRequest(BaseModel):
    """Request model for log collection."""
    num_lines: Optional[int] = 10


class LogFile(BaseModel):
    """Log file configuration."""
    path: str
    description: str = ""
    requires_sudo: bool = False


def load_config() -> Dict:
    """Load configuration from YAML file."""
    try:
        with open(CONFIG_FILE, 'r') as f:
            return yaml.safe_load(f)
    except FileNotFoundError:
        logger.error(f"Configuration file not found: {CONFIG_FILE}")
        return {"log_files": []}
    except yaml.YAMLError as e:
        logger.error(f"Error parsing configuration file: {e}")
        return {"log_files": []}


def collect_log_file(log_path: str, num_lines: int, requires_sudo: bool) -> str:
    """Collect logs from a single file."""
    try:
        # Build command to get last N lines
        if requires_sudo:
            command = ["sudo", "tail", "-n", str(num_lines), log_path]
        else:
            command = ["tail", "-n", str(num_lines), log_path]
        
        logger.info(f"Executing: {' '.join(command)}")
        
        result = subprocess.run(
            command,
            stdout=subprocess.PIPE,
            stderr=subprocess.PIPE,
            universal_newlines=True,
            timeout=10
        )
        
        if result.returncode == 0:
            return result.stdout
        else:
            error_msg = result.stderr or "(No error message)"
            return f"ERROR: {error_msg}"
            
    except subprocess.TimeoutExpired:
        return "ERROR: Command timed out"
    except Exception as e:
        return f"ERROR: {str(e)}"


@app.get("/")
async def root():
    """Root endpoint."""
    return {
        "service": "MCP Log Collector Server",
        "version": "1.0.0",
        "status": "running"
    }


@app.get("/health")
async def health():
    """Health check endpoint."""
    return {"status": "healthy"}


@app.get("/tools")
async def list_tools():
    """List available MCP tools."""
    return {
        "tools": [
            {
                "name": "collect_logs",
                "description": "Collect last N logs from configured log files",
                "parameters": {
                    "num_lines": {
                        "type": "integer",
                        "description": "Number of lines to collect (default: 10)",
                        "default": 10
                    }
                }
            },
            {
                "name": "list_configured_logs",
                "description": "List all log files configured for collection",
                "parameters": {}
            }
        ]
    }


@app.get("/logs/list")
async def list_configured_logs():
    """List all configured log files."""
    config = load_config()
    log_files = config.get('log_files', [])
    
    output = "Configured Log Files:\n"
    output += "=" * 80 + "\n\n"
    
    for log_file in log_files:
        output += f"Path: {log_file['path']}\n"
        output += f"Description: {log_file.get('description', 'N/A')}\n"
        output += f"Sudo Required: {log_file.get('requires_sudo', False)}\n"
        output += "-" * 80 + "\n"
    
    return {"result": output, "log_files": log_files}


@app.post("/logs/collect")
async def collect_logs(request: LogRequest):
    """Collect logs from all configured log files."""
    config = load_config()
    log_files = config.get('log_files', [])
    
    if not log_files:
        raise HTTPException(status_code=500, detail="No log files configured")
    
    num_lines = request.num_lines or 10
    
    output = f"Log Collection from {os.uname().nodename}\n"
    output += "=" * 80 + "\n\n"
    
    # Collect logs from each configured file
    for log_file in log_files:
        log_path = log_file['path']
        requires_sudo = log_file.get('requires_sudo', False)
        description = log_file.get('description', '')
        
        output += "=" * 80 + "\n"
        output += f"{log_path}\n"
        if description:
            output += f"Description: {description}\n"
        output += "=" * 80 + "\n"
        
        log_content = collect_log_file(log_path, num_lines, requires_sudo)
        
        if log_content:
            output += log_content
        else:
            output += "(No logs found or file is empty)\n"
        
        output += "\n"
    
    return {"result": output}


async def stream_logs_generator(num_lines: int):
    """Generator function for streaming logs."""
    config = load_config()
    log_files = config.get('log_files', [])
    
    if not log_files:
        yield f"data: {json.dumps({'error': 'No log files configured'})}\n\n"
        return
    
    # Send initial message
    yield f"data: {json.dumps({'type': 'start', 'message': f'Log Collection from {os.uname().nodename}'})}\n\n"
    
    # Stream each log file
    for log_file in log_files:
        log_path = log_file['path']
        requires_sudo = log_file.get('requires_sudo', False)
        description = log_file.get('description', '')
        
        # Send log file header
        header_data = {
            'type': 'header',
            'path': log_path,
            'description': description
        }
        yield f"data: {json.dumps(header_data)}\n\n"
        
        # Collect and stream log content
        log_content = collect_log_file(log_path, num_lines, requires_sudo)
        
        content_data = {
            'type': 'content',
            'path': log_path,
            'content': log_content or "(No logs found or file is empty)"
        }
        yield f"data: {json.dumps(content_data)}\n\n"
    
    # Send completion message
    yield f"data: {json.dumps({'type': 'complete', 'message': 'Log collection finished'})}\n\n"


@app.post("/logs/collect/stream")
async def collect_logs_stream(request: LogRequest):
    """Stream logs from all configured log files using Server-Sent Events (SSE)."""
    num_lines = request.num_lines or 10
    return StreamingResponse(
        stream_logs_generator(num_lines),
        media_type="text/event-stream",
        headers={
            "Cache-Control": "no-cache",
            "Connection": "keep-alive",
            "X-Accel-Buffering": "no"  # Disable buffering for nginx
        }
    )


if __name__ == "__main__":
    import uvicorn
    
    host = os.getenv("SERVER_HOST", "0.0.0.0")
    port = int(os.getenv("SERVER_PORT", "8000"))
    
    logger.info(f"Starting MCP Log Collector Server on {host}:{port}")
    uvicorn.run(app, host=host, port=port)
