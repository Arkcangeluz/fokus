#!/bin/bash
cd /home/ark696/workspace/proyectos/taskmanager/backend
exec /home/ark696/workspace/proyectos/taskmanager/backend/venv/bin/python -m uvicorn app.main:app --host 0.0.0.0 --port 8000