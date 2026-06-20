from fastapi import APIRouter, Depends, HTTPException, status
from typing import List
from datetime import datetime
from bson.objectid import ObjectId
from .. import auth
from ..db import get_database
from ..models.objective import Objective, ObjectiveCreate

router = APIRouter(
    prefix="/api/v1/workspaces/{workspace_id}/projects/{project_id}/objectives",
    tags=["objectives"],
)


def serialize(o: dict) -> dict:
    o["_id"] = str(o["_id"])
    if "created_at" in o and o["created_at"]:
        o["created_at"] = o["created_at"].isoformat()
    return o


@router.get("", response_model=List[Objective])
async def list_objectives(
    workspace_id: str,
    project_id: str,
    current_user: dict = Depends(auth.get_current_active_user),
    database=Depends(get_database),
):
    objs = []
    async for o in database.objectives.find({"project_id": project_id}).sort("title", 1):
        objs.append(serialize(o))
    return objs


@router.post("", response_model=Objective, status_code=status.HTTP_201_CREATED)
async def create_objective(
    workspace_id: str,
    project_id: str,
    body: ObjectiveCreate,
    current_user: dict = Depends(auth.get_current_active_user),
    database=Depends(get_database),
):
    od = body.model_dump()
    od["project_id"] = project_id
    od["workspace_id"] = workspace_id
    od["user_id"] = current_user["_id"]
    od["created_at"] = datetime.utcnow()
    od["is_completed"] = False
    r = await database.objectives.insert_one(od)
    od["_id"] = str(r.inserted_id)
    return serialize(od)


@router.put("/{objective_id}", response_model=Objective)
async def update_objective(
    workspace_id: str,
    project_id: str,
    objective_id: str,
    body: ObjectiveCreate,
    current_user: dict = Depends(auth.get_current_active_user),
    database=Depends(get_database),
):
    o = await database.objectives.find_one(
        {"_id": ObjectId(objective_id), "project_id": project_id}
    )
    if not o:
        raise HTTPException(404, "Objective not found")
    d = body.model_dump(exclude_unset=True)
    await database.objectives.update_one({"_id": ObjectId(objective_id)}, {"$set": d})
    o = await database.objectives.find_one({"_id": ObjectId(objective_id)})
    return serialize(o)


@router.put("/{objective_id}/complete", response_model=Objective)
async def complete_objective(
    workspace_id: str,
    project_id: str,
    objective_id: str,
    current_user: dict = Depends(auth.get_current_active_user),
    database=Depends(get_database),
):
    o = await database.objectives.find_one(
        {
            "_id": ObjectId(objective_id),
            "project_id": project_id,
            "user_id": current_user["_id"],
        }
    )
    if not o:
        raise HTTPException(404, "Objective not found")
    await database.objectives.update_one(
        {"_id": ObjectId(objective_id)},
        {"$set": {"is_completed": True, "updated_at": datetime.utcnow()}},
    )
    await database.users.update_one(
        {"_id": ObjectId(current_user["_id"])},
        {"$inc": {"mana": o.get("mana_reward", 50)}},
    )
    o = await database.objectives.find_one({"_id": ObjectId(objective_id)})
    return serialize(o)


@router.delete("/{objective_id}")
async def delete_objective(
    workspace_id: str,
    project_id: str,
    objective_id: str,
    current_user: dict = Depends(auth.get_current_active_user),
    database=Depends(get_database),
):
    o = await database.objectives.find_one(
        {"_id": ObjectId(objective_id), "project_id": project_id}
    )
    if not o:
        raise HTTPException(404, "Objective not found")
    await database.objectives.delete_one({"_id": ObjectId(objective_id)})
    return {"message": "Objective deleted"}
