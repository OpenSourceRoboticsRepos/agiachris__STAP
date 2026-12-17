#!/bin/bash
# Default demo: headless smoke test of the 9 STAP evaluation tasks (no downloads).
set -e
cd "$(dirname "$0")/.."
python docker/smoke_envs.py
