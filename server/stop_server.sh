#!/bin/bash
# Quick wrapper to stop services
bash "$(dirname "$0")/start_server.sh" stop
