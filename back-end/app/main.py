from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware
from fastapi.staticfiles import StaticFiles
import os
from .config import settings
from .routers import (
    auth,
    users,
    workspaces,
    projects,
    groups,
    tasks,
    objectives,
    habits,
    columns,
    metrics,
    notifications,
    subscriptions,
    webhooks,
    ws,
)
from .routers.tasks import feed_router

app = FastAPI(title="Fokus API", version="2.0.0")

app.add_middleware(
    CORSMiddleware,
    allow_origins=[settings.FRONTEND_URL, "http://localhost:3000", "http://localhost:5173"],
    allow_methods=["*"],
    allow_headers=["*"],
)

app.include_router(auth.router)
app.include_router(users.router)
app.include_router(workspaces.router)
app.include_router(projects.router)
app.include_router(groups.router)
app.include_router(tasks.router)
app.include_router(objectives.router)
app.include_router(habits.router)
app.include_router(columns.router)
app.include_router(metrics.router)
app.include_router(notifications.router)
app.include_router(subscriptions.router)
app.include_router(webhooks.router)
app.include_router(feed_router)
app.include_router(ws.router)

uploads_dir = os.path.join(os.path.dirname(__file__), "..", "uploads")
os.makedirs(uploads_dir, exist_ok=True)
app.mount("/uploads", StaticFiles(directory=uploads_dir), name="uploads")


@app.get("/api/v1/health")
async def health():
    return {"status": "ok", "version": "2.0.0"}
