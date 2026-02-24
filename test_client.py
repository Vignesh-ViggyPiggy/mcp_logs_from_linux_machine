#!/usr/bin/env python3
"""
Simple test script for the MCP log collector client.
"""
import asyncio
import os
import httpx
from dotenv import load_dotenv
from pathlib import Path

# Load environment variables
load_dotenv(Path(__file__).parent / ".env")

REMOTE_SERVER_URL = os.getenv("REMOTE_SERVER_URL", "http://localhost:8000")


async def test_connection():
    """Test connection to remote server."""
    print("Testing connection to remote server...")
    print(f"Server URL: {REMOTE_SERVER_URL}")
    print("=" * 80)
    
    try:
        async with httpx.AsyncClient(timeout=10.0) as client:
            response = await client.get(f"{REMOTE_SERVER_URL}/health")
            response.raise_for_status()
            print("✓ Server is reachable and healthy!")
            print()
            return True
    except Exception as e:
        print(f"✗ Failed to connect to server: {e}")
        print()
        return False


async def test_list_logs():
    """Test listing configured logs."""
    print("Testing list_configured_logs...")
    print("=" * 80)
    
    try:
        async with httpx.AsyncClient(timeout=10.0) as client:
            response = await client.get(f"{REMOTE_SERVER_URL}/logs/list")
            response.raise_for_status()
            data = response.json()
            print(data.get("result", "No data"))
            print()
    except Exception as e:
        print(f"ERROR: {e}")
        print()


async def test_collect_logs(num_lines: int = 10):
    """Test collecting logs (non-streaming)."""
    print(f"Testing collect_logs (last {num_lines} lines)...")
    print("=" * 80)
    
    try:
        async with httpx.AsyncClient(timeout=60.0) as client:
            response = await client.post(
                f"{REMOTE_SERVER_URL}/logs/collect",
                json={"num_lines": num_lines}
            )
            response.raise_for_status()
            data = response.json()
            print(data.get("result", "No data"))
            print()
    except Exception as e:
        print(f"ERROR: {e}")
        print()


async def test_collect_logs_stream(num_lines: int = 10):
    """Test collecting logs with streaming."""
    print(f"Testing collect_logs with streaming (last {num_lines} lines)...")
    print("=" * 80)
    
    try:
        async with httpx.AsyncClient(timeout=120.0) as client:
            async with client.stream(
                "POST",
                f"{REMOTE_SERVER_URL}/logs/collect/stream",
                json={"num_lines": num_lines}
            ) as response:
                response.raise_for_status()
                
                async for line in response.aiter_lines():
                    if not line or not line.startswith("data: "):
                        continue
                    
                    # Parse SSE data
                    data_str = line[6:]  # Remove "data: " prefix
                    try:
                        import json
                        data = json.loads(data_str)
                        
                        if data.get('type') == 'start':
                            print(data.get('message', ''))
                            print("=" * 80)
                        
                        elif data.get('type') == 'header':
                            print("\n" + "=" * 80)
                            print(data.get('path'))
                            if data.get('description'):
                                print(f"Description: {data.get('description')}")
                            print("=" * 80)
                        
                        elif data.get('type') == 'content':
                            print(data.get('content', ''))
                        
                        elif data.get('type') == 'complete':
                            print("\n✓ Stream completed")
                            
                    except json.JSONDecodeError:
                        continue
        
        print()
    except Exception as e:
        print(f"ERROR: {e}")
        print()


async def main():
    """Main test function."""
    print("MCP Log Collector Client - Test Script")
    print("=" * 80)
    print()
    
    # Test 1: Connection
    if not await test_connection():
        print("⚠ Cannot connect to server. Please check:")
        print("  1. Server is running on the Linux system")
        print("  2. REMOTE_SERVER_URL in .env is correct")
        print("  3. Firewall allows connections to port 8000")
        return
    
    # Test 2: List configured logs
    await test_list_logs()
    
    # Test 3: Collect logs (non-streaming)
    await test_collect_logs(num_lines=10)
    
    # Test 4: Collect logs with streaming
    print("\n" + "=" * 80)
    print("Testing streaming mode...")
    print("=" * 80)
    await test_collect_logs_stream(num_lines=10)
    
    print("\n" + "=" * 80)
    print("Testing complete!")


if __name__ == "__main__":
    asyncio.run(main())
