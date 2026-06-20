from fastapi import APIRouter, Depends, HTTPException, status
from typing import List
from datetime import datetime
from bson.objectid import ObjectId
from .. import auth
from ..db import get_database
from ..models.column import Column, ColumnCreate, ColumnUpdate
from ..ws_manager import manager

router = APIRouter(
    prefix="/api/v1/workspaces/{workspace_id}/columns",
    tags=["columns"],
)


def serialize(c: dict) -> dict:
    c["_id"] = str(c["_id"])
    if "created_at" in c and c["created_at"]:
        c["created_at"] = c["created_at"].isoformat()
    return c


@router.get("", response_model=List[Column])
async def list_columns(
    workspace_id: str,
    project_id: str = None,
    current_user: dict = Depends(auth.get_current_active_user),
    database=Depends(get_database),
):
    query: dict = {"workspace_id": workspace_id}
    if project_id:
        query["$or"] = [{"project_id": project_id}, {"project_id": {"$exists": False}}]
    columns = []
    async for c in database.columns.find(query).sort("position", 1):
        c["_id"] = str(c["_id"])
        c["item_count"] = await database.tasks.count_documents(
            {"column_id": str(c["_id"]), "workspace_id": workspace_id}
        )
        columns.append(c)
    return columns


@router.post("", response_model=Column, status_code=status.HTTP_201_CREATED)
async def create_column(
    workspace_id: str,
    body: ColumnCreate,
    current_user: dict = Depends(auth.get_current_active_user),
    database=Depends(get_database),
):
    cd = body.model_dump()
    cd["workspace_id"] = workspace_id
    cd["created_at"] = datetime.utcnow()
    r = await database.columns.insert_one(cd)
    cd["_id"] = str(r.inserted_id)
    cd["item_count"] = 0
    await manager.broadcast(workspace_id, {
        "type": "column_event", "event": "created", "workspace_id": workspace_id,
        "project_id": cd.get("project_id"), "data": cd
    })
    return cd


@router.put("/{column_id}", response_model=Column)
async def update_column(
    workspace_id: str,
    column_id: str,
    body: ColumnUpdate,
    current_user: dict = Depends(auth.get_current_active_user),
    database=Depends(get_database),
):
    c = await database.columns.find_one(
        {"_id": ObjectId(column_id), "workspace_id": workspace_id}
    )
    if not c:
        raise HTTPException(404, "Column not found")
    cd = body.model_dump(exclude_unset=True, exclude_none=True)
    if cd:
        await database.columns.update_one({"_id": ObjectId(column_id)}, {"$set": cd})
    c = await database.columns.find_one({"_id": ObjectId(column_id)})
    result = serialize(c)
    await manager.broadcast(workspace_id, {
        "type": "column_event", "event": "updated", "workspace_id": workspace_id,
        "project_id": result.get("project_id"), "data": result
    })
    return result


@router.delete("/{column_id}")
async def delete_column(
    workspace_id: str,
    column_id: str,
    current_user: dict = Depends(auth.get_current_active_user),
    database=Depends(get_database),
):
    c = await database.columns.find_one(
        {"_id": ObjectId(column_id), "workspace_id": workspace_id}
    )
    if not c:
        raise HTTPException(404, "Column not found")
    await database.tasks.update_many(
        {"column_id": column_id}, {"$set": {"column_id": None}}
    )
    await database.columns.delete_one({"_id": ObjectId(column_id)})
    await manager.broadcast(workspace_id, {
        "type": "column_event", "event": "deleted", "workspace_id": workspace_id,
        "project_id": str(c.get("project_id", "")), "column_id": column_id
    })
    return {"message": "Column deleted"}
