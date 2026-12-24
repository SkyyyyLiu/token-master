#!/bin/bash
set -euo pipefail
PROJECT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
cd "$PROJECT_DIR"
python3 "$PROJECT_DIR/scripts/package_app.py" "$PROJECT_DIR"
