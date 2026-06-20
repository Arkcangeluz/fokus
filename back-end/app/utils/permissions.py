from fastapi import Depends, HTTPException
from bson.objectid import ObjectId
from ..db import get_database
from ..auth import get_current_active_user


async def is_workspace_member(workspace_id: str, user_id: str, database) -> bool:
    if not ObjectId.is_valid(workspace_id):
        return False
    ws = await database.workspaces.find_one(
        {"_id": ObjectId(workspace_id), "members.user_id": user_id}
    )
    return ws is not None


async def is_workspace_admin(workspace_id: str, user_id: str, database) -> bool:
    if not ObjectId.is_valid(workspace_id):
        return False
    ws = await database.workspaces.find_one({"_id": ObjectId(workspace_id)})
    if not ws:
        return False
    member = next(
        (m for m in ws.get("members", []) if m["user_id"] == user_id), None
    )
    return member is not None and member["role"] in ("owner", "admin")


async def is_project_member(project_id: str, user_id: str, database) -> bool:
    if not ObjectId.is_valid(project_id):
        return False
    count = await database.groups.count_documents(
        {"project_id": project_id, "members.user_id": user_id}
    )
    return count > 0


async def is_project_admin(project_id: str, user_id: str, database) -> bool:
    if not ObjectId.is_valid(project_id):
        return False
    count = await database.groups.count_documents(
        {
            "project_id": project_id,
            "members": {
                "$elemMatch": {"user_id": user_id, "role": {"$in": ["admin"]}}
            },
        }
    )
    return count > 0
