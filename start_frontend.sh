#!/bin/bash
# Start the Next.js frontend dev server
PROJECT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
cd "$PROJECT_DIR/front-end"
exec npx next dev --port 3000
