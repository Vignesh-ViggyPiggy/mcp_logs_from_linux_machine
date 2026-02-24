#!/usr/bin/env python3
"""
Script to collect logs and save to logs.txt file.
"""
import asyncio
import os
from datetime import datetime
from pathlib import Path
import httpx
from dotenv import load_dotenv

# Load environment variables
load_dotenv(Path(__file__).parent / ".env")

REMOTE_SERVER_URL = os.getenv("REMOTE_SERVER_URL", "http://localhost:8000")
OUTPUT_FILE = Path(__file__).parent / "logs.txt"


async def collect_and_save_logs(num_lines: int = 10):
    """Collect logs and save to logs.txt"""
    
    print(f"Collecting logs from {REMOTE_SERVER_URL}...")
    print(f"Output will be saved to: {OUTPUT_FILE}")
    print("=" * 80)
    
    try:
        async with httpx.AsyncClient(timeout=60.0) as client:
            response = await client.post(
                f"{REMOTE_SERVER_URL}/logs/collect",
                json={"num_lines": num_lines}
            )
            response.raise_for_status()
            data = response.json()
            log_content = data.get("result", "No data returned")
            
            # Add timestamp header
            timestamp = datetime.now().strftime("%Y-%m-%d %H:%M:%S")
            header = f"# Log Collection - {timestamp}\n"
            header += f"# Source: {REMOTE_SERVER_URL}\n"
            header += f"# Lines per file: {num_lines}\n"
            header += "=" * 80 + "\n\n"
            
            full_content = header + log_content
            
            # Save to file
            with open(OUTPUT_FILE, 'w', encoding='utf-8') as f:
                f.write(full_content)
            
            print(f"✓ Logs successfully saved to {OUTPUT_FILE}")
            print(f"✓ Total size: {len(full_content)} bytes")
            print()
            
            # Show preview
            lines = full_content.split('\n')
            print("Preview (first 30 lines):")
            print("-" * 80)
            for line in lines[:30]:
                print(line)
            if len(lines) > 30:
                print(f"... ({len(lines) - 30} more lines)")
            
            return True
            
    except httpx.HTTPError as e:
        error_msg = f"ERROR: Failed to connect to server - {str(e)}\n"
        print(error_msg)
        
        # Save error to file
        with open(OUTPUT_FILE, 'w', encoding='utf-8') as f:
            f.write(f"# Error collecting logs - {datetime.now()}\n")
            f.write(error_msg)
        
        return False
        
    except Exception as e:
        error_msg = f"ERROR: {str(e)}\n"
        print(error_msg)
        
        # Save error to file
        with open(OUTPUT_FILE, 'w', encoding='utf-8') as f:
            f.write(f"# Error collecting logs - {datetime.now()}\n")
            f.write(error_msg)
        
        return False


async def main():
    """Main function."""
    print("MCP Log Collector - Save to logs.txt")
    print("=" * 80)
    print()
    
    # Read number of lines from environment variable
    num_lines = int(os.getenv("NUM_LINES", "10"))
    
    success = await collect_and_save_logs(num_lines=num_lines)
    
    if success:
        print()
        print("=" * 80)
        print(f"✓ Complete! Logs saved to: {OUTPUT_FILE.absolute()}")
    else:
        print()
        print("=" * 80)
        print("✗ Failed to collect logs. Check the error above.")


if __name__ == "__main__":
    asyncio.run(main())
