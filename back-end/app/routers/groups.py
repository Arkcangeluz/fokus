from fastapi import APIRouter, Depends, HTTPException, status
from typing import List
from datetime import datetime
from bson.objectid import ObjectId
from .. import auth
from ..db import get_database
from ..models.group import Group, GroupCreate, GroupMember, MemberRole

router = APIRouter(
    prefix="/api/v1/workspaces/{workspace_id}/projects/{project_id}/groups",
    tags=["groups"],
)


def serialize(g: dict) -> dict:
    g["_id"] = str(g["_id"])
    if "created_at" in g and g["created_at"]:
        g["created_at"] = g["created_at"].isoformat()
    return g


@router.get("", response_model=List[Group])
async def list_groups(
    workspace_id: str,
    project_id: str,
    current_user: dict = Depends(auth.get_current_active_user),
    database=Depends(get_database),
):
    groups = []
    async for g in database.groups.find({"project_id": project_id}).sort("name", 1):
        groups.append(serialize(g))
    return groups


@router.post("", response_model=Group, status_code=status.HTTP_201_CREATED)
async def create_group(
    workspace_id: str,
    project_id: str,
    body: GroupCreate,
    current_user: dict = Depends(auth.get_current_active_user),
    database=Depends(get_database),
):
    gd = body.model_dump()
    gd["project_id"] = project_id
    gd["members"] = [{"user_id": current_user["_id"], "role": "admin"}]
    gd["created_at"] = datetime.utcnow()
    r = await database.groups.insert_one(gd)
    gd["_id"] = str(r.inserted_id)
    return gd


@router.put("/{group_id}", response_model=Group)
async def update_group(
    workspace_id: str,
    project_id: str,
    group_id: str,
    body: GroupCreate,
    current_user: dict = Depends(auth.get_current_active_user),
    database=Depends(get_database),
):
    g = await database.groups.find_one(
        {"_id": ObjectId(group_id), "project_id": project_id}
    )
    if not g:
        raise HTTPException(404, "Group not found")
    d = body.model_dump(exclude_unset=True)
    d.pop("project_id", None)
    if d:
        await database.groups.update_one({"_id": ObjectId(group_id)}, {"$set": d})
    g = await database.groups.find_one({"_id": ObjectId(group_id)})
    return serialize(g)


@router.delete("/{group_id}")
async def delete_group(
    workspace_id: str,
    project_id: str,
    group_id: str,
    current_user: dict = Depends(auth.get_current_active_user),
    database=Depends(get_database),
):
    g = await database.groups.find_one(
        {"_id": ObjectId(group_id), "project_id": project_id}
    )
    if not g:
        raise HTTPException(404, "Group not found")
    await database.groups.delete_one({"_id": ObjectId(group_id)})
    return {"message": "Group deleted"}


@router.post("/{group_id}/members")
async def add_member(
    workspace_id: str,
    project_id: str,
    group_id: str,
    body: dict,
    current_user: dict = Depends(auth.get_current_active_user),
    database=Depends(get_database),
):
    g = await database.groups.find_one(
        {"_id": ObjectId(group_id), "project_id": project_id}
    )
    if not g:
        raise HTTPException(404, "Group not found")
    uid = body.get("user_id")
    role = body.get("role", "operator")
    if role not in [r.value for r in MemberRole]:
        raise HTTPException(400, "Invalid role")
    await database.groups.update_one(
        {"_id": ObjectId(group_id)},
        {"$pull": {"members": {"user_id": uid}}},
    )
    await database.groups.update_one(
        {"_id": ObjectId(group_id)},
        {"$push": {"members": {"user_id": uid, "role": role}}},
    )
    return {"message": "Member added", "user_id": uid, "role": role}


@router.put("/{group_id}/members/{user_id}")
async def update_member_role(
    workspace_id: str,
    project_id: str,
    group_id: str,
    user_id: str,
    body: dict,
    current_user: dict = Depends(auth.get_current_active_user),
    database=Depends(get_database),
):
    role = body.get("role", "operator")
    if role not in [r.value for r in MemberRole]:
        raise HTTPException(400, "Invalid role")
    r = await database.groups.update_one(
        {"_id": ObjectId(group_id), "members.user_id": user_id},
        {"$set": {"members.$.role": role}},
    )
    if r.modified_count == 0:
        raise HTTPException(404, "Member not found")
    return {"message": "Role updated", "role": role}


@router.delete("/{group_id}/members/{user_id}")
async def remove_member(
    workspace_id: str,
    project_id: str,
    group_id: str,
    user_id: str,
    current_user: dict = Depends(auth.get_current_active_user),
    database=Depends(get_database),
):
    g = await database.groups.find_one(
        {"_id": ObjectId(group_id), "project_id": project_id}
    )
    if not g:
        raise HTTPException(404, "Group not found")
    m = next((x for x in g.get("members", []) if x["user_id"] == user_id), None)
    if not m:
        raise HTTPException(404, "Member not found")
    if m["role"] == "admin":
        raise HTTPException(400, "Cannot remove an admin. Change role first.")
    await database.groups.update_one(
        {"_id": ObjectId(group_id)},
        {"$pull": {"members": {"user_id": user_id}}},
    )
    return {"message": "Member removed"}
