import os, random, string, shutil
from fastapi import APIRouter, Depends, HTTPException, UploadFile, File, status
from typing import List
from datetime import datetime
from bson.objectid import ObjectId
from .. import auth
from ..db import get_database
from ..models.task import Task, TaskCreate, TaskUpdate, TaskMove, CommentCreate, Attachment
from ..models.notification import NotificationCreate, NotificationType
from ..ws_manager import manager

UPLOAD_DIR = os.path.join(os.path.dirname(os.path.dirname(__file__)), "..", "uploads")
os.makedirs(UPLOAD_DIR, exist_ok=True)


async def require_project_participant(workspace_id: str, project_id: str, database, user_id: str):
    p = await database.projects.find_one(
        {"_id": ObjectId(project_id), "workspace_id": workspace_id},
        {"participants": 1},
    )
    if not p:
        raise HTTPException(404, "Project not found")
    if p.get("participants") and not any(pt["user_id"] == user_id for pt in p["participants"]):
        raise HTTPException(403, "Not a project participant")

router = APIRouter(
    prefix="/api/v1/workspaces/{workspace_id}/projects/{project_id}/tasks",
    tags=["tasks"],
)


def _id() -> str:
    return ''.join(random.choices(string.ascii_lowercase + string.digits, k=12))


def serialize(t: dict) -> dict:
    t["_id"] = str(t["_id"])
    for f in ["created_at", "updated_at", "due_date", "todo_started_at", "in_progress_started_at", "done_at"]:
        if f in t and t[f]:
            t[f] = t[f].isoformat()
    for arr in ["activity_log", "comments"]:
        if arr in t:
            for ev in t[arr]:
                if "timestamp" in ev and ev["timestamp"]:
                    ev["timestamp"] = ev["timestamp"].isoformat()
                if "created_at" in ev and ev["created_at"]:
                    ev["created_at"] = ev["created_at"].isoformat()
    return t


async def get_column_name(db, column_id: str) -> str:
    if not column_id:
        return ""
    col = await db.columns.find_one({"_id": ObjectId(column_id)})
    return col["name"] if col else column_id


def make_activity(user: dict, action: str, **kw) -> dict:
    return {
        "user_id": user["_id"],
        "user_name": user.get("full_name") or user.get("email", "unknown"),
        "action": action,
        "timestamp": datetime.utcnow(),
        **kw,
    }


async def notify_followers(db, task: dict, commenter_name: str, comment_preview: str, exclude_user_id: str):
    project = await db.projects.find_one({"_id": ObjectId(task["project_id"])}, {"name": 1})
    project_name = project["name"] if project else "Unknown"
    for f in task.get("followers", []):
        if f["user_id"] == exclude_user_id:
            continue
        notif = NotificationCreate(
            user_id=f["user_id"],
            type=NotificationType.mention,
            title=f"New comment on {task.get('title', 'task')}",
            message=f"{commenter_name}: {comment_preview[:100]}",
        ).model_dump()
        notif["is_read"] = False
        notif["created_at"] = datetime.utcnow()
        notif["project_id"] = task.get("project_id")
        notif["project_name"] = project_name
        notif["task_id"] = str(task["_id"])
        notif["task_name"] = task.get("title", "")
        await db.notifications.insert_one(notif)


async def broadcast_task_event(workspace_id: str, project_id: str, event: str, task_id: str = None, data: dict = None):
    payload = {
        "type": "task_event",
        "event": event,
        "workspace_id": workspace_id,
        "project_id": project_id,
        "task_id": task_id,
    }
    if data:
        payload["data"] = {
            "_id": data.get("_id"),
            "title": data.get("title"),
            "column_id": data.get("column_id"),
            "status": data.get("status"),
            "priority": data.get("priority"),
            "assigned_to": data.get("assigned_to"),
            "assigned_to_name": data.get("assigned_to_name"),
        }
    await manager.broadcast(workspace_id, payload)


@router.get("", response_model=List[Task])
async def list_tasks(
    workspace_id: str,
    project_id: str,
    status: str = None,
    column_id: str = None,
    assignee_id: str = None,
    show_archived: bool = False,
    skip: int = 0,
    limit: int = 100,
    current_user: dict = Depends(auth.get_current_active_user),
    database=Depends(get_database),
):
    await require_project_participant(workspace_id, project_id, database, current_user["_id"])
    query = {"project_id": project_id, "workspace_id": workspace_id}
    if not show_archived:
        query["archived"] = {"$ne": True}
    if status:
        query["status"] = status
    if column_id:
        query["column_id"] = column_id
    if assignee_id:
        query["assigned_to"] = assignee_id
    tasks = []
    async for t in (
        database.tasks.find(query).sort("position", 1).skip(skip).limit(limit)
    ):
        tasks.append(serialize(t))
    return tasks


@router.post("", response_model=Task, status_code=status.HTTP_201_CREATED)
async def create_task(
    workspace_id: str,
    project_id: str,
    body: TaskCreate,
    current_user: dict = Depends(auth.get_current_active_user),
    database=Depends(get_database),
):
    await require_project_participant(workspace_id, project_id, database, current_user["_id"])
    td = body.model_dump()
    td["project_id"] = project_id
    td["workspace_id"] = workspace_id
    td["created_by"] = current_user["_id"]
    user_name = current_user.get("full_name") or current_user.get("email", "")
    td["created_by_name"] = user_name
    td["activity_log"] = [make_activity(current_user, "created")]
    td["followers"] = [{"user_id": current_user["_id"], "user_name": user_name}]
    td["comments"] = []
    td["created_at"] = datetime.utcnow()
    td["updated_at"] = datetime.utcnow()
    now = datetime.utcnow()
    # Auto-set todo_started_at if task created directly in a todo column
    if td.get("column_id"):
        col = await database.columns.find_one({"_id": ObjectId(td["column_id"])})
        if col:
            cat = col.get("category", "")
            if cat == "todo":
                td["todo_started_at"] = now
            elif cat == "in_progress":
                td["todo_started_at"] = now
                td["in_progress_started_at"] = now
            elif cat == "done":
                td["todo_started_at"] = now
                td["in_progress_started_at"] = now
                td["done_at"] = now
    if td.get("position") is None:
        last = await database.tasks.find_one(
            {"project_id": project_id}, sort=[("position", -1)]
        )
        td["position"] = (last["position"] if last else 0) + 1000
    r = await database.tasks.insert_one(td)
    td["_id"] = str(r.inserted_id)
    result = serialize(td)
    await broadcast_task_event(workspace_id, project_id, "created", task_id=str(r.inserted_id), data=result)
    return result


@router.get("/{task_id}", response_model=Task)
async def get_task(
    workspace_id: str,
    project_id: str,
    task_id: str,
    current_user: dict = Depends(auth.get_current_active_user),
    database=Depends(get_database),
):
    await require_project_participant(workspace_id, project_id, database, current_user["_id"])
    t = await database.tasks.find_one(
        {"_id": ObjectId(task_id), "project_id": project_id}
    )
    if not t:
        raise HTTPException(404, "Task not found")
    return serialize(t)


@router.put("/{task_id}", response_model=Task)
async def update_task(
    workspace_id: str,
    project_id: str,
    task_id: str,
    body: TaskUpdate,
    current_user: dict = Depends(auth.get_current_active_user),
    database=Depends(get_database),
):
    await require_project_participant(workspace_id, project_id, database, current_user["_id"])
    t = await database.tasks.find_one(
        {"_id": ObjectId(task_id), "project_id": project_id}
    )
    if not t:
        raise HTTPException(404, "Task not found")
    d = body.model_dump(exclude_unset=True)
    d["updated_at"] = datetime.utcnow()

    user_name = current_user.get("full_name") or current_user.get("email", "")

    # Handle assignment with follower
    if "assigned_to" in d:
        activity_log = t.get("activity_log", [])
        old_assigned = t.get("assigned_to_name")
        new_assigned = d.get("assigned_to_name", "")
        activity_log.append(make_activity(current_user, "assigned", detail=f"{old_assigned or 'unassigned'} → {new_assigned or 'unassigned'}"))
        d["activity_log"] = activity_log

        # Add assignee as follower
        if d.get("assigned_to"):
            followers = t.get("followers", [])
            if not any(f["user_id"] == d["assigned_to"] for f in followers):
                followers.append({"user_id": d["assigned_to"], "user_name": new_assigned})
                d["followers"] = followers

    if d:
        await database.tasks.update_one({"_id": ObjectId(task_id)}, {"$set": d})
    t = await database.tasks.find_one({"_id": ObjectId(task_id)})
    result = serialize(t)
    await broadcast_task_event(workspace_id, project_id, "updated", task_id=task_id, data=result)
    return result


@router.delete("/{task_id}", response_model=Task)
async def delete_task(
    workspace_id: str,
    project_id: str,
    task_id: str,
    current_user: dict = Depends(auth.get_current_active_user),
    database=Depends(get_database),
):
    await require_project_participant(workspace_id, project_id, database, current_user["_id"])
    t = await database.tasks.find_one(
        {"_id": ObjectId(task_id), "project_id": project_id}
    )
    if not t:
        raise HTTPException(404, "Task not found")
    await database.tasks.delete_one({"_id": ObjectId(task_id)})
    await broadcast_task_event(workspace_id, project_id, "deleted", task_id=task_id)
    return {"message": "Task deleted"}


@router.put("/{task_id}/complete", response_model=Task)
async def complete_task(
    workspace_id: str,
    project_id: str,
    task_id: str,
    current_user: dict = Depends(auth.get_current_active_user),
    database=Depends(get_database),
):
    await require_project_participant(workspace_id, project_id, database, current_user["_id"])
    t = await database.tasks.find_one(
        {"_id": ObjectId(task_id), "project_id": project_id}
    )
    if not t:
        raise HTTPException(404, "Task not found")
    activity_log = t.get("activity_log", [])
    activity_log.append(make_activity(current_user, "completed"))
    await database.tasks.update_one(
        {"_id": ObjectId(task_id)},
        {
            "$set": {
                "is_completed": True,
                "status": "done",
                "activity_log": activity_log,
                "updated_at": datetime.utcnow(),
            }
        },
    )
    t = await database.tasks.find_one({"_id": ObjectId(task_id)})
    result = serialize(t)
    await broadcast_task_event(workspace_id, project_id, "completed", task_id=task_id, data=result)
    return result


@router.patch("/{task_id}/move", response_model=Task)
async def move_task(
    workspace_id: str,
    project_id: str,
    task_id: str,
    body: TaskMove,
    current_user: dict = Depends(auth.get_current_active_user),
    database=Depends(get_database),
):
    await require_project_participant(workspace_id, project_id, database, current_user["_id"])
    t = await database.tasks.find_one(
        {"_id": ObjectId(task_id), "project_id": project_id}
    )
    if not t:
        raise HTTPException(404, "Task not found")
    d = {k: v for k, v in body.model_dump(exclude_unset=True).items() if v is not None}
    d["updated_at"] = datetime.utcnow()

    old_col_name = await get_column_name(database, t.get("column_id", ""))
    new_col_name = await get_column_name(database, d.get("column_id", ""))

    activity_log = t.get("activity_log", [])
    activity_log.append(make_activity(current_user, "moved", from_column=old_col_name or t.get("status", ""), to_column=new_col_name or d.get("status", "")))
    d["activity_log"] = activity_log

    now = datetime.utcnow()

    # Auto-set dates based on target column category
    new_col = await database.columns.find_one({"_id": ObjectId(d.get("column_id", ""))}) if d.get("column_id") else None
    if new_col:
        cat = new_col.get("category", "")
        if cat == "todo" and not t.get("todo_started_at"):
            d["todo_started_at"] = now
        if cat == "in_progress" and not t.get("in_progress_started_at"):
            d["in_progress_started_at"] = now
        if cat == "done" and not t.get("done_at"):
            d["done_at"] = now

    # Auto-assign + follow when moving to in_progress
    user_name = current_user.get("full_name") or current_user.get("email", "")
    if not t.get("assigned_to"):
        if new_col and new_col.get("category") == "in_progress":
            d["assigned_to"] = current_user["_id"]
            d["assigned_to_name"] = user_name
            followers = t.get("followers", [])
            if not any(f["user_id"] == current_user["_id"] for f in followers):
                followers.append({"user_id": current_user["_id"], "user_name": user_name})
                d["followers"] = followers

    if d:
        await database.tasks.update_one({"_id": ObjectId(task_id)}, {"$set": d})
    t = await database.tasks.find_one({"_id": ObjectId(task_id)})
    result = serialize(t)
    await broadcast_task_event(workspace_id, project_id, "moved", task_id=task_id, data=result)
    return result


@router.patch("/{task_id}/archive", response_model=Task)
async def archive_task(
    workspace_id: str,
    project_id: str,
    task_id: str,
    current_user: dict = Depends(auth.get_current_active_user),
    database=Depends(get_database),
):
    await require_project_participant(workspace_id, project_id, database, current_user["_id"])
    t = await database.tasks.find_one({"_id": ObjectId(task_id), "project_id": project_id})
    if not t:
        raise HTTPException(404, "Task not found")
    await database.tasks.update_one({"_id": ObjectId(task_id)}, {"$set": {"archived": True, "updated_at": datetime.utcnow()}})
    t = await database.tasks.find_one({"_id": ObjectId(task_id)})
    result = serialize(t)
    await broadcast_task_event(workspace_id, project_id, "archived", task_id=task_id, data=result)
    return result


@router.patch("/{task_id}/unarchive", response_model=Task)
async def unarchive_task(
    workspace_id: str,
    project_id: str,
    task_id: str,
    current_user: dict = Depends(auth.get_current_active_user),
    database=Depends(get_database),
):
    await require_project_participant(workspace_id, project_id, database, current_user["_id"])
    t = await database.tasks.find_one({"_id": ObjectId(task_id), "project_id": project_id})
    if not t:
        raise HTTPException(404, "Task not found")
    await database.tasks.update_one({"_id": ObjectId(task_id)}, {"$set": {"archived": False, "updated_at": datetime.utcnow()}})
    t = await database.tasks.find_one({"_id": ObjectId(task_id)})
    result = serialize(t)
    await broadcast_task_event(workspace_id, project_id, "unarchived", task_id=task_id, data=result)
    return result


@router.post("/{task_id}/attachments", response_model=Task)
async def upload_attachment(
    workspace_id: str,
    project_id: str,
    task_id: str,
    file: UploadFile = File(...),
    current_user: dict = Depends(auth.get_current_active_user),
    database=Depends(get_database),
):
    await require_project_participant(workspace_id, project_id, database, current_user["_id"])
    t = await database.tasks.find_one({"_id": ObjectId(task_id), "project_id": project_id})
    if not t:
        raise HTTPException(404, "Task not found")
    ext = os.path.splitext(file.filename or "file")[1]
    filename = f"{_id()}{ext}"
    filepath = os.path.join(UPLOAD_DIR, filename)
    with open(filepath, "wb") as f:
        shutil.copyfileobj(file.file, f)
    url = f"/uploads/{filename}"
    user_name = current_user.get("full_name") or current_user.get("email", "")
    attachment = Attachment(
        id=_id(),
        filename=file.filename or filename,
        url=url,
        uploaded_by=current_user["_id"],
        uploaded_by_name=user_name,
    )
    await database.tasks.update_one(
        {"_id": ObjectId(task_id)},
        {"$push": {"attachments": attachment.model_dump()}, "$set": {"updated_at": datetime.utcnow()}},
    )
    t = await database.tasks.find_one({"_id": ObjectId(task_id)})
    result = serialize(t)
    await broadcast_task_event(workspace_id, project_id, "attachment_added", task_id=task_id, data=result)
    return result


@router.delete("/{task_id}/attachments/{attachment_id}", response_model=Task)
async def delete_attachment(
    workspace_id: str,
    project_id: str,
    task_id: str,
    attachment_id: str,
    current_user: dict = Depends(auth.get_current_active_user),
    database=Depends(get_database),
):
    await require_project_participant(workspace_id, project_id, database, current_user["_id"])
    t = await database.tasks.find_one({"_id": ObjectId(task_id), "project_id": project_id})
    if not t:
        raise HTTPException(404, "Task not found")
    att = next((a for a in t.get("attachments", []) if a.get("id") == attachment_id), None)
    if att:
        fpath = os.path.join(UPLOAD_DIR, os.path.basename(att["url"]))
        if os.path.exists(fpath):
            os.remove(fpath)
    await database.tasks.update_one(
        {"_id": ObjectId(task_id)},
        {"$pull": {"attachments": {"id": attachment_id}}, "$set": {"updated_at": datetime.utcnow()}},
    )
    t = await database.tasks.find_one({"_id": ObjectId(task_id)})
    result = serialize(t)
    await broadcast_task_event(workspace_id, project_id, "attachment_removed", task_id=task_id, data=result)
    return result


@router.post("/{task_id}/comments", response_model=Task)
async def add_comment(
    workspace_id: str,
    project_id: str,
    task_id: str,
    body: CommentCreate,
    current_user: dict = Depends(auth.get_current_active_user),
    database=Depends(get_database),
):
    await require_project_participant(workspace_id, project_id, database, current_user["_id"])
    t = await database.tasks.find_one(
        {"_id": ObjectId(task_id), "project_id": project_id}
    )
    if not t:
        raise HTTPException(404, "Task not found")

    user_name = current_user.get("full_name") or current_user.get("email", "")
    comment = {
        "id": _id(),
        "user_id": current_user["_id"],
        "user_name": user_name,
        "content": body.content,
        "created_at": datetime.utcnow(),
    }

    await database.tasks.update_one(
        {"_id": ObjectId(task_id)},
        {"$push": {"comments": comment}},
    )

    # Auto-follow when commenting
    followers = t.get("followers", [])
    if not any(f["user_id"] == current_user["_id"] for f in followers):
        followers.append({"user_id": current_user["_id"], "user_name": user_name})
        await database.tasks.update_one(
            {"_id": ObjectId(task_id)},
            {"$set": {"followers": followers}},
        )

    # Notify other followers
    await notify_followers(database, t if not any(f["user_id"] == current_user["_id"] for f in t.get("followers", [])) else {**t, "followers": followers}, user_name, body.content, current_user["_id"])

    t = await database.tasks.find_one({"_id": ObjectId(task_id)})
    result = serialize(t)
    await broadcast_task_event(workspace_id, project_id, "comment_added", task_id=task_id, data=result)
    return result

# Router for user's followed tasks (feed)
from fastapi import APIRouter as APIRouter2
feed_router = APIRouter(prefix="/api/v1/feed", tags=["feed"])


@feed_router.get("/tasks")
async def followed_tasks_feed(
    current_user: dict = Depends(auth.get_current_active_user),
    database=Depends(get_database),
):
    tasks = []
    async for t in database.tasks.find(
        {"followers.user_id": current_user["_id"]},
        {"title": 1, "comments": 1, "project_id": 1, "workspace_id": 1, "status": 1, "column_id": 1},
    ).sort("updated_at", -1).limit(50):
        t["_id"] = str(t["_id"])
        try:
            project = await database.projects.find_one({"_id": ObjectId(t["project_id"])}, {"name": 1})
            t["project_name"] = project["name"] if project else "Unknown"
        except Exception:
            t["project_name"] = "Unknown"
        for c in t.get("comments", []):
            if "created_at" in c and c["created_at"]:
                c["created_at"] = c["created_at"].isoformat()
        tasks.append(t)
    return tasks
