from fastapi import APIRouter, Depends, HTTPException, status
from typing import List
from datetime import datetime
from bson.objectid import ObjectId
import secrets
from .. import auth
from ..db import get_database
from ..models.webhook import Webhook, WebhookCreate

router = APIRouter(
    prefix="/api/v1/workspaces/{workspace_id}/webhooks",
    tags=["webhooks"],
)


def serialize(w: dict) -> dict:
    w["_id"] = str(w["_id"])
    if "created_at" in w and w["created_at"]:
        w["created_at"] = w["created_at"].isoformat()
    w.pop("secret", None)
    return w


@router.get("", response_model=List[Webhook])
async def list_webhooks(
    workspace_id: str,
    current_user: dict = Depends(auth.get_current_active_user),
    database=Depends(get_database),
):
    hooks = []
    async for w in database.webhooks.find({"workspace_id": workspace_id}).sort(
        "created_at", -1
    ):
        hooks.append(serialize(w))
    return hooks


@router.post("", response_model=Webhook, status_code=status.HTTP_201_CREATED)
async def create_webhook(
    workspace_id: str,
    body: WebhookCreate,
    current_user: dict = Depends(auth.get_current_active_user),
    database=Depends(get_database),
):
    wd = body.model_dump()
    wd["workspace_id"] = workspace_id
    wd["secret"] = secrets.token_hex(32)
    wd["created_by"] = current_user["_id"]
    wd["created_at"] = datetime.utcnow()
    r = await database.webhooks.insert_one(wd)
    wd["_id"] = str(r.inserted_id)
    return serialize(wd)


@router.delete("/{webhook_id}")
async def delete_webhook(
    workspace_id: str,
    webhook_id: str,
    current_user: dict = Depends(auth.get_current_active_user),
    database=Depends(get_database),
):
    w = await database.webhooks.find_one(
        {"_id": ObjectId(webhook_id), "workspace_id": workspace_id}
    )
    if not w:
        raise HTTPException(404, "Webhook not found")
    await database.webhooks.delete_one({"_id": ObjectId(webhook_id)})
    return {"message": "Webhook deleted"}
