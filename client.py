#!/usr/bin/env python3
"""
MCP Client for collecting logs from remote server.
Runs on Windows and connects to the Linux server via HTTP.
"""
import asyncio
import os
import logging
import json
from pathlib import Path
from typing import Optional
import httpx
from dotenv import load_dotenv
from mcp.server.models import InitializationOptions
from mcp.server import NotificationOptions, Server
import mcp.types as types
import mcp.server.stdio

# Load environment variables
load_dotenv(Path(__file__).parent / ".env")

# Configure logging
logging.basicConfig(level=logging.INFO)
logger = logging.getLogger(__name__)


class LogCollectorClient:
    """MCP Client for collecting logs from remote server."""
    
    def __init__(self):
        self.server = Server("log-collector-client")
        self.remote_url = os.getenv("REMOTE_SERVER_URL", "http://localhost:8000")
        self._setup_handlers()
        
    def _setup_handlers(self):
        """Setup MCP request handlers."""
        
        @self.server.list_tools()
        async def handle_list_tools() -> list[types.Tool]:
            """List available tools."""
            return [
                types.Tool(
                    name="collect_logs",
                    description="Collect last N logs from configured log files on remote Linux system",
                    inputSchema={
                        "type": "object",
                        "properties": {
                            "num_lines": {
                                "type": "integer",
                                "description": "Number of log lines to collect from each file (default: 10)",
                                "default": 10
                            },
                            "stream": {
                                "type": "boolean",
                                "description": "Use streaming mode for real-time updates (default: false)",
                                "default": False
                            }
                        }
                    }
                ),
                types.Tool(
                    name="list_configured_logs",
                    description="List all log files configured for collection on remote server",
                    inputSchema={
                        "type": "object",
                        "properties": {}
                    }
                )
            ]
        
        @self.server.call_tool()
        async def handle_call_tool(
            name: str, arguments: dict | None
        ) -> list[types.TextContent | types.ImageContent | types.EmbeddedResource]:
            """Handle tool execution requests."""
            
            if name == "collect_logs":
                num_lines = (arguments or {}).get("num_lines", 10)
                use_stream = (arguments or {}).get("stream", False)
                
                if use_stream:
                    result = await self._collect_logs_stream(num_lines)
                else:
                    result = await self._collect_logs(num_lines)
                    
                return [types.TextContent(type="text", text=result)]
            
            elif name == "list_configured_logs":
                result = await self._list_configured_logs()
                return [types.TextContent(type="text", text=result)]
            
            else:
                raise ValueError(f"Unknown tool: {name}")
    
    async def _list_configured_logs(self) -> str:
        """List all configured log files from remote server."""
        try:
            async with httpx.AsyncClient(timeout=30.0) as client:
                response = await client.get(f"{self.remote_url}/logs/list")
                response.raise_for_status()
                data = response.json()
                return data.get("result", "No data returned")
        except httpx.HTTPError as e:
            logger.error(f"HTTP error: {e}")
            return f"ERROR: Failed to connect to server - {str(e)}"
        except Exception as e:
            logger.error(f"Error listing logs: {e}")
            return f"ERROR: {str(e)}"
    
    async def _collect_logs(self, num_lines: int = 10) -> str:
        """Collect logs from remote server (non-streaming)."""
        try:
            async with httpx.AsyncClient(timeout=60.0) as client:
                response = await client.post(
                    f"{self.remote_url}/logs/collect",
                    json={"num_lines": num_lines}
                )
                response.raise_for_status()
                data = response.json()
                return data.get("result", "No data returned")
        except httpx.HTTPError as e:
            logger.error(f"HTTP error: {e}")
            return f"ERROR: Failed to connect to server - {str(e)}"
        except Exception as e:
            logger.error(f"Error collecting logs: {e}")
            return f"ERROR: {str(e)}"
    
    async def _collect_logs_stream(self, num_lines: int = 10) -> str:
        """Collect logs from remote server using streaming."""
        try:
            output = ""
            current_path = None
            
            async with httpx.AsyncClient(timeout=120.0) as client:
                async with client.stream(
                    "POST",
                    f"{self.remote_url}/logs/collect/stream",
                    json={"num_lines": num_lines}
                ) as response:
                    response.raise_for_status()
                    
                    async for line in response.aiter_lines():
                        if not line or not line.startswith("data: "):
                            continue
                        
                        # Parse SSE data
                        data_str = line[6:]  # Remove "data: " prefix
                        try:
                            data = json.loads(data_str)
                            
                            if data.get('type') == 'start':
                                output += data.get('message', '') + "\n"
                                output += "=" * 80 + "\n\n"
                            
                            elif data.get('type') == 'header':
                                output += "=" * 80 + "\n"
                                output += f"{data.get('path')}\n"
                                if data.get('description'):
                                    output += f"Description: {data.get('description')}\n"
                                output += "=" * 80 + "\n"
                                current_path = data.get('path')
                            
                            elif data.get('type') == 'content':
                                output += data.get('content', '') + "\n\n"
                            
                            elif data.get('type') == 'complete':
                                pass  # Stream finished
                                
                            elif data.get('error'):
                                return f"ERROR: {data.get('error')}"
                                
                        except json.JSONDecodeError:
                            continue
            
            return output if output else "No data received from stream"
            
        except httpx.HTTPError as e:
            logger.error(f"HTTP error: {e}")
            return f"ERROR: Failed to connect to server - {str(e)}"
        except Exception as e:
            logger.error(f"Error collecting logs: {e}")
            return f"ERROR: {str(e)}"
    
    async def run(self):
        """Run the MCP client."""
        async with mcp.server.stdio.stdio_server() as (read_stream, write_stream):
            await self.server.run(
                read_stream,
                write_stream,
                InitializationOptions(
                    server_name="log-collector-client",
                    server_version="0.1.0",
                    capabilities=self.server.get_capabilities(
                        notification_options=NotificationOptions(),
                        experimental_capabilities={},
                    ),
                ),
            )


def main():
    """Main entry point."""
    client = LogCollectorClient()
    asyncio.run(client.run())


if __name__ == "__main__":
    main()
