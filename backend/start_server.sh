#!/bin/bash
echo "Starting Fokus API server..."
uvicorn app.main:app --host 0.0.0.0 --port 8000 --reload
