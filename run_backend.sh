#!/bin/bash
cd /home/ark696/workspace/proyectos/taskmanager/backend
source venv/bin/activate
exec /home/ark696/workspace/proyectos/taskmanager/backend/venv/bin/uvicorn app.main:app --host 0.0.0.0 --port 8000