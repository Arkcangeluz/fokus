from fastapi import APIRouter, Depends, HTTPException, status
from typing import List
from datetime import datetime
from bson.objectid import ObjectId
from .. import auth
from ..db import get_database
from ..models.project import Project, ProjectCreate, ProjectUpdate, Participant
from ..utils.permissions import is_workspace_member

router = APIRouter(prefix="/api/v1/workspaces/{workspace_id}/projects", tags=["projects"])


def serialize(p: dict) -> dict:
    p["_id"] = str(p["_id"])
    if "created_at" in p and p["created_at"]:
        p["created_at"] = p["created_at"].isoformat()
    return p


async def get_project_or_404(database, workspace_id: str, project_id: str):
    p = await database.projects.find_one(
        {"_id": ObjectId(project_id), "workspace_id": workspace_id}
    )
    if not p:
        raise HTTPException(404, "Project not found")
    return p


def is_owner(p: dict, user_id: str) -> bool:
    participants = p.get("participants")
    if participants:
        return any(pt["user_id"] == user_id and pt.get("role") == "owner" for pt in participants)
    return p.get("created_by") == user_id


@router.get("", response_model=List[Project])
async def list_projects(
    workspace_id: str,
    current_user: dict = Depends(auth.get_current_active_user),
    database=Depends(get_database),
):
    if not await is_workspace_member(workspace_id, current_user["_id"], database):
        raise HTTPException(403, "Not a member")
    projects = []
    async for p in database.projects.find(
        {"workspace_id": workspace_id, "$or": [{"participants.user_id": current_user["_id"]}, {"participants": {"$exists": False}}]}
    ).sort("name", 1):
        projects.append(serialize(p))
    return projects


@router.post("", response_model=Project, status_code=status.HTTP_201_CREATED)
async def create_project(
    workspace_id: str,
    body: ProjectCreate,
    current_user: dict = Depends(auth.get_current_active_user),
    database=Depends(get_database),
):
    if not await is_workspace_member(workspace_id, current_user["_id"], database):
        raise HTTPException(403, "Not a member")
    user_name = current_user.get("full_name") or current_user.get("email", "")
    pd = body.model_dump()
    pd["workspace_id"] = workspace_id
    pd["created_by"] = current_user["_id"]
    pd["created_at"] = datetime.utcnow()
    pd["participants"] = [{"user_id": current_user["_id"], "user_name": user_name, "role": "owner"}]
    r = await database.projects.insert_one(pd)
    pd["_id"] = str(r.inserted_id)
    await database.groups.insert_one(
        {
            "project_id": pd["_id"],
            "name": f"{pd['name']} - Team",
            "description": f"Default team for {pd['name']}",
            "members": [{"user_id": current_user["_id"], "role": "admin"}],
            "created_at": datetime.utcnow(),
        }
    )
    return pd


@router.get("/{project_id}", response_model=Project)
async def get_project(
    workspace_id: str,
    project_id: str,
    current_user: dict = Depends(auth.get_current_active_user),
    database=Depends(get_database),
):
    p = await get_project_or_404(database, workspace_id, project_id)
    if not any(pt["user_id"] == current_user["_id"] for pt in p.get("participants", [])):
        raise HTTPException(403, "Not a participant")
    return serialize(p)


@router.put("/{project_id}", response_model=Project)
async def update_project(
    workspace_id: str,
    project_id: str,
    body: ProjectUpdate,
    current_user: dict = Depends(auth.get_current_active_user),
    database=Depends(get_database),
):
    p = await get_project_or_404(database, workspace_id, project_id)
    if not is_owner(p, current_user["_id"]):
        raise HTTPException(403, "Only the project owner can update")
    d = body.model_dump(exclude_unset=True)
    if d:
        await database.projects.update_one({"_id": ObjectId(project_id)}, {"$set": d})
    p = await database.projects.find_one({"_id": ObjectId(project_id)})
    return serialize(p)


@router.patch("/{project_id}/participants", response_model=Project)
async def update_participants(
    workspace_id: str,
    project_id: str,
    body: List[Participant],
    current_user: dict = Depends(auth.get_current_active_user),
    database=Depends(get_database),
):
    p = await get_project_or_404(database, workspace_id, project_id)
    if not is_owner(p, current_user["_id"]):
        raise HTTPException(403, "Only the project owner can manage participants")
    new_participants = [b.model_dump() for b in body]
    # Preserve the owner role from the original participants
    existing_owner = next((pt for pt in (p.get("participants") or []) if pt.get("role") == "owner"), None)
    # For legacy projects without participants, the creator is the owner
    if not existing_owner:
        existing_owner = {"user_id": p["created_by"], "user_name": "", "role": "owner"}
    if existing_owner:
        for np in new_participants:
            if np["user_id"] == existing_owner["user_id"]:
                np["role"] = "owner"
                break
        else:
            new_participants.append(existing_owner)
        for np in new_participants:
            if np["user_id"] == existing_owner["user_id"]:
                np["role"] = "owner"
                break
        else:
            new_participants.append(existing_owner)
    await database.projects.update_one(
        {"_id": ObjectId(project_id)},
        {"$set": {"participants": new_participants}},
    )
    p = await database.projects.find_one({"_id": ObjectId(project_id)})
    return serialize(p)


@router.delete("/{project_id}")
async def delete_project(
    workspace_id: str,
    project_id: str,
    current_user: dict = Depends(auth.get_current_active_user),
    database=Depends(get_database),
):
    p = await get_project_or_404(database, workspace_id, project_id)
    if not is_owner(p, current_user["_id"]):
        raise HTTPException(403, "Only the project owner can delete")
    oid = ObjectId(project_id)
    await database.projects.delete_one({"_id": oid})
    await database.groups.delete_many({"project_id": project_id})
    await database.tasks.delete_many({"project_id": project_id})
    return {"message": "Project deleted"}
