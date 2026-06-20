#!/bin/bash
# Start the backend API server
PROJECT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
cd "$PROJECT_DIR/back-end"
source venv/bin/activate
exec python -m uvicorn app.main:app --host 0.0.0.0 --port 8000 --reload
