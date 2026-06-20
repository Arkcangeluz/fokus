from fastapi import APIRouter, Depends, HTTPException
from datetime import datetime, timedelta
from collections import defaultdict
from .. import auth
from ..db import get_database

router = APIRouter(
    prefix="/api/v1/workspaces/{workspace_id}/metrics",
    tags=["metrics"],
)


@router.get("/cfd")
async def cumulative_flow(
    workspace_id: str,
    project_id: str = None,
    days: int = 30,
    current_user: dict = Depends(auth.get_current_active_user),
    database=Depends(get_database),
):
    query = {"workspace_id": workspace_id}
    if project_id:
        query["project_id"] = project_id
    today = datetime.utcnow()
    start = today - timedelta(days=days)
    columns = []
    async for c in database.columns.find(query).sort("position", 1):
        columns.append(c)
    data = []
    for i in range(days + 1):
        date = start + timedelta(days=i)
        counts = {}
        for col in columns:
            col_id = str(col["_id"])
            count = await database.tasks.count_documents(
                {
                    "workspace_id": workspace_id,
                    "column_id": col_id,
                    "created_at": {"$lte": date},
                    "$or": [
                        {"updated_at": {"$gte": date}},
                        {"updated_at": None},
                        {"is_completed": False},
                    ],
                }
            )
            counts[col["name"]] = count
        data.append({"date": date.isoformat(), **counts})
    return {
        "columns": [c["name"] for c in columns],
        "data": data,
    }


@router.get("/cycle-time")
async def cycle_time(
    workspace_id: str,
    project_id: str = None,
    limit: int = 50,
    current_user: dict = Depends(auth.get_current_active_user),
    database=Depends(get_database),
):
    query = {"workspace_id": workspace_id, "is_completed": True}
    if project_id:
        query["project_id"] = project_id
    tasks = []
    async for t in (
        database.tasks.find(query).sort("updated_at", -1).limit(limit)
    ):
        created = t.get("created_at")
        completed = t.get("updated_at")
        if created and completed:
            if isinstance(created, datetime) and isinstance(completed, datetime):
                hours = (completed - created).total_seconds() / 3600
                tasks.append(
                    {
                        "task_id": str(t["_id"]),
                        "title": t.get("title"),
                        "service_class": t.get("service_class", "standard"),
                        "created_at": created.isoformat(),
                        "completed_at": completed.isoformat(),
                        "cycle_time_hours": round(hours, 1),
                    }
                )
    avg = round(sum(t["cycle_time_hours"] for t in tasks) / len(tasks), 1) if tasks else 0
    return {"tasks": tasks, "average_hours": avg}


@router.get("/throughput")
async def throughput(
    workspace_id: str,
    project_id: str = None,
    weeks: int = 12,
    current_user: dict = Depends(auth.get_current_active_user),
    database=Depends(get_database),
):
    query = {"workspace_id": workspace_id, "is_completed": True}
    if project_id:
        query["project_id"] = project_id
    today = datetime.utcnow()
    weekly = defaultdict(int)
    async for t in database.tasks.find(query):
        completed = t.get("updated_at")
        if completed and isinstance(completed, datetime):
            week_start = completed - timedelta(days=completed.weekday())
            week_key = week_start.strftime("%Y-%m-%d")
            if (today - week_start).days <= weeks * 7:
                weekly[week_key] += 1
    sorted_weeks = sorted(weekly.items())
    data = [{"week": w, "completed": c} for w, c in sorted_weeks]
    return {"data": data}
