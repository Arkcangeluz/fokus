from fastapi import APIRouter, Depends, HTTPException, status
from typing import List
from datetime import datetime
from bson.objectid import ObjectId
from .. import auth
from ..db import get_database
from ..models.workspace import (
    Workspace,
    WorkspaceCreate,
    WorkspaceUpdate,
    WorkspaceMember,
    AddMemberRequest,
    UpdateMemberRoleRequest,
    WorkspaceRole,
)
from ..models.subscription import PLAN_FEATURES_MAP, PlanType

router = APIRouter(prefix="/api/v1/workspaces", tags=["workspaces"])


def serialize_ws(ws: dict) -> dict:
    ws["_id"] = str(ws["_id"])
    if "created_at" in ws and ws["created_at"]:
        ws["created_at"] = ws["created_at"].isoformat()
    ws["member_count"] = len(ws.get("members", []))
    return ws


@router.get("", response_model=List[Workspace])
async def list_workspaces(
    current_user: dict = Depends(auth.get_current_active_user),
    database=Depends(get_database),
):
    workspaces = []
    async for ws in database.workspaces.find(
        {"members.user_id": current_user["_id"]}
    ).sort("name", 1):
        workspaces.append(serialize_ws(ws))
    return workspaces


@router.post("", response_model=Workspace, status_code=status.HTTP_201_CREATED)
async def create_workspace(
    body: WorkspaceCreate,
    current_user: dict = Depends(auth.get_current_active_user),
    database=Depends(get_database),
):
    user_ws_count = await database.workspaces.count_documents(
        {"owner_id": current_user["_id"]}
    )
    free_features = PLAN_FEATURES_MAP[PlanType.free]
    if user_ws_count >= free_features.max_workspaces:
        raise HTTPException(
            400,
            f"Free plan limited to {free_features.max_workspaces} workspace(s). Upgrade to Pro.",
        )

    wd = body.model_dump()
    wd["owner_id"] = current_user["_id"]
    wd["members"] = [
        {
            "user_id": current_user["_id"],
            "role": WorkspaceRole.owner,
            "joined_at": datetime.utcnow(),
        }
    ]
    wd["plan"] = PlanType.free
    wd["created_at"] = datetime.utcnow()
    r = await database.workspaces.insert_one(wd)
    wd["_id"] = str(r.inserted_id)
    wd["member_count"] = 1
    return wd


@router.get("/{workspace_id}", response_model=Workspace)
async def get_workspace(
    workspace_id: str,
    current_user: dict = Depends(auth.get_current_active_user),
    database=Depends(get_database),
):
    try:
        ws = await database.workspaces.find_one({"_id": ObjectId(workspace_id)})
    except:
        raise HTTPException(400, "Invalid workspace ID")
    if not ws:
        raise HTTPException(404, "Workspace not found")
    if not any(m["user_id"] == current_user["_id"] for m in ws.get("members", [])):
        raise HTTPException(403, "Not a member of this workspace")
    return serialize_ws(ws)


@router.put("/{workspace_id}", response_model=Workspace)
async def update_workspace(
    workspace_id: str,
    body: WorkspaceUpdate,
    current_user: dict = Depends(auth.get_current_active_user),
    database=Depends(get_database),
):
    ws = await database.workspaces.find_one({"_id": ObjectId(workspace_id)})
    if not ws:
        raise HTTPException(404, "Workspace not found")
    member = next(
        (m for m in ws.get("members", []) if m["user_id"] == current_user["_id"]),
        None,
    )
    if not member or member["role"] not in (WorkspaceRole.owner, WorkspaceRole.admin):
        raise HTTPException(403, "Not authorized")
    d = body.model_dump(exclude_unset=True)
    if d:
        await database.workspaces.update_one(
            {"_id": ObjectId(workspace_id)}, {"$set": d}
        )
    ws = await database.workspaces.find_one({"_id": ObjectId(workspace_id)})
    return serialize_ws(ws)


@router.delete("/{workspace_id}")
async def delete_workspace(
    workspace_id: str,
    current_user: dict = Depends(auth.get_current_active_user),
    database=Depends(get_database),
):
    ws = await database.workspaces.find_one({"_id": ObjectId(workspace_id)})
    if not ws:
        raise HTTPException(404, "Workspace not found")
    if ws["owner_id"] != current_user["_id"]:
        raise HTTPException(403, "Only the owner can delete the workspace")
    oid = ObjectId(workspace_id)
    await database.workspaces.delete_one({"_id": oid})
    await database.projects.delete_many({"workspace_id": workspace_id})
    await database.tasks.delete_many({"workspace_id": workspace_id})
    await database.tasks.delete_many({"workspace_id": workspace_id})
    await database.sprints.delete_many({"workspace_id": workspace_id})
    return {"message": "Workspace deleted"}


@router.get("/{workspace_id}/members")
async def list_members(
    workspace_id: str,
    current_user: dict = Depends(auth.get_current_active_user),
    database=Depends(get_database),
):
    ws = await database.workspaces.find_one({"_id": ObjectId(workspace_id)})
    if not ws:
        raise HTTPException(404, "Workspace not found")
    if not any(m["user_id"] == current_user["_id"] for m in ws.get("members", [])):
        raise HTTPException(403, "Not a member")
    members = []
    for m in ws.get("members", []):
        user = await database.users.find_one({"_id": ObjectId(m["user_id"])})
        members.append(
            {
                "user_id": m["user_id"],
                "email": user["email"] if user else "unknown",
                "full_name": user.get("full_name") if user else None,
                "role": m["role"],
                "joined_at": m.get("joined_at").isoformat() if m.get("joined_at") else None,
            }
        )
    return members


@router.post("/{workspace_id}/members")
async def add_member(
    workspace_id: str,
    body: AddMemberRequest,
    current_user: dict = Depends(auth.get_current_active_user),
    database=Depends(get_database),
):
    ws = await database.workspaces.find_one({"_id": ObjectId(workspace_id)})
    if not ws:
        raise HTTPException(404, "Workspace not found")
    member = next(
        (m for m in ws.get("members", []) if m["user_id"] == current_user["_id"]),
        None,
    )
    if not member or member["role"] != WorkspaceRole.owner:
        raise HTTPException(403, "Only the workspace owner can invite members")
    target_user = await database.users.find_one({"email": body.email})
    if not target_user:
        raise HTTPException(404, "User not found")
    target_id = str(target_user["_id"])
    if any(m["user_id"] == target_id for m in ws.get("members", [])):
        raise HTTPException(400, "User is already a member")
    await database.workspaces.update_one(
        {"_id": ObjectId(workspace_id)},
        {
            "$push": {
                "members": {
                    "user_id": target_id,
                    "role": body.role,
                    "joined_at": datetime.utcnow(),
                }
            }
        },
    )
    return {"message": "Member added", "user_id": target_id, "role": body.role}


@router.put("/{workspace_id}/members/{user_id}")
async def update_member_role(
    workspace_id: str,
    user_id: str,
    body: UpdateMemberRoleRequest,
    current_user: dict = Depends(auth.get_current_active_user),
    database=Depends(get_database),
):
    ws = await database.workspaces.find_one({"_id": ObjectId(workspace_id)})
    if not ws:
        raise HTTPException(404, "Workspace not found")
    member = next(
        (m for m in ws.get("members", []) if m["user_id"] == current_user["_id"]),
        None,
    )
    if not member or member["role"] not in (
        WorkspaceRole.owner,
        WorkspaceRole.admin,
    ):
        raise HTTPException(403, "Not authorized")
    if user_id == ws["owner_id"]:
        raise HTTPException(400, "Cannot change the owner's role")
    r = await database.workspaces.update_one(
        {"_id": ObjectId(workspace_id), "members.user_id": user_id},
        {"$set": {"members.$.role": body.role}},
    )
    if r.modified_count == 0:
        raise HTTPException(404, "Member not found")
    return {"message": "Role updated", "role": body.role}


@router.delete("/{workspace_id}/members/{user_id}")
async def remove_member(
    workspace_id: str,
    user_id: str,
    current_user: dict = Depends(auth.get_current_active_user),
    database=Depends(get_database),
):
    ws = await database.workspaces.find_one({"_id": ObjectId(workspace_id)})
    if not ws:
        raise HTTPException(404, "Workspace not found")
    member = next(
        (m for m in ws.get("members", []) if m["user_id"] == current_user["_id"]),
        None,
    )
    if not member or member["role"] not in (
        WorkspaceRole.owner,
        WorkspaceRole.admin,
    ):
        raise HTTPException(403, "Not authorized")
    if user_id == ws["owner_id"]:
        raise HTTPException(400, "Cannot remove the owner")
    if user_id == current_user["_id"]:
        raise HTTPException(400, "Cannot remove yourself")
    await database.workspaces.update_one(
        {"_id": ObjectId(workspace_id)},
        {"$pull": {"members": {"user_id": user_id}}},
    )
    return {"message": "Member removed"}
