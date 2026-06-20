from fastapi import APIRouter, Depends, HTTPException
from typing import List
from datetime import datetime
from bson.objectid import ObjectId
from .. import auth
from ..db import get_database
from ..models.subscription import (
    PlanType,
    SubscriptionStatus,
    PLAN_FEATURES_MAP,
    PlanFeatures,
)

router = APIRouter(prefix="/api/v1", tags=["subscriptions"])


@router.get("/plans")
async def list_plans():
    plans = []
    for plan_type in PlanType:
        features = PLAN_FEATURES_MAP[plan_type]
        plans.append(
            {
                "id": plan_type.value,
                "name": plan_type.value.capitalize(),
                "features": features.model_dump(),
                "price": {"free": 0, "pro": 29, "enterprise": 99}.get(
                    plan_type.value, 0
                ),
            }
        )
    return {"plans": plans}


@router.post("/workspaces/{workspace_id}/subscribe")
async def subscribe(
    workspace_id: str,
    body: dict,
    current_user: dict = Depends(auth.get_current_active_user),
    database=Depends(get_database),
):
    ws = await database.workspaces.find_one({"_id": ObjectId(workspace_id)})
    if not ws:
        raise HTTPException(404, "Workspace not found")
    if ws["owner_id"] != current_user["_id"]:
        raise HTTPException(403, "Only the workspace owner can manage subscriptions")

    plan_str = body.get("plan", "free")
    if plan_str not in [p.value for p in PlanType]:
        raise HTTPException(400, f"Invalid plan: {plan_str}")

    await database.workspaces.update_one(
        {"_id": ObjectId(workspace_id)}, {"$set": {"plan": plan_str}}
    )
    return {"message": f"Workspace updated to {plan_str} plan", "plan": plan_str}


@router.post("/stripe/webhook")
async def stripe_webhook(body: dict, database=Depends(get_database)):
    event_type = body.get("type", "")
    data = body.get("data", {}).get("object", {})
    if event_type == "checkout.session.completed":
        workspace_id = data.get("metadata", {}).get("workspace_id")
        plan = data.get("metadata", {}).get("plan", "free")
        if workspace_id:
            await database.workspaces.update_one(
                {"_id": ObjectId(workspace_id)}, {"$set": {"plan": plan}}
            )
    return {"received": True}


@router.get("/workspaces/{workspace_id}/features")
async def get_workspace_features(
    workspace_id: str,
    current_user: dict = Depends(auth.get_current_active_user),
    database=Depends(get_database),
):
    ws = await database.workspaces.find_one({"_id": ObjectId(workspace_id)})
    if not ws:
        raise HTTPException(404, "Workspace not found")
    plan_str = ws.get("plan", "free")
    plan = PlanType(plan_str)
    features = PLAN_FEATURES_MAP[plan]

    current_counts = {
        "workspaces": 1,
        "members": len(ws.get("members", [])),
        "projects": await database.projects.count_documents(
            {"workspace_id": workspace_id}
        ),
    }
    return {
        "plan": plan.value,
        "features": features.model_dump(),
        "usage": current_counts,
        "limits": {
            "max_workspaces": features.max_workspaces,
            "max_members": features.max_members_per_workspace,
            "max_projects": features.max_projects_per_workspace,
        },
    }
