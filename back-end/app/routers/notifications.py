from fastapi import APIRouter, Depends, HTTPException
from typing import List
from datetime import datetime
from bson.objectid import ObjectId
from .. import auth
from ..db import get_database
from ..models.notification import Notification, NotificationCreate, NotificationType

router = APIRouter(prefix="/api/v1/notifications", tags=["notifications"])


def serialize(n: dict) -> dict:
    n["_id"] = str(n["_id"])
    if "created_at" in n and n["created_at"]:
        n["created_at"] = n["created_at"].isoformat()
    return n


@router.get("", response_model=List[Notification])
async def list_notifications(
    unread_only: bool = False,
    limit: int = 50,
    current_user: dict = Depends(auth.get_current_active_user),
    database=Depends(get_database),
):
    query = {"user_id": current_user["_id"]}
    if unread_only:
        query["is_read"] = False
    notifs = []
    async for n in (
        database.notifications.find(query).sort("created_at", -1).limit(limit)
    ):
        notifs.append(serialize(n))
    return notifs


@router.get("/unread-count")
async def unread_count(
    current_user: dict = Depends(auth.get_current_active_user),
    database=Depends(get_database),
):
    count = await database.notifications.count_documents(
        {"user_id": current_user["_id"], "is_read": False}
    )
    return {"count": count}


@router.put("/{notification_id}/read")
async def mark_as_read(
    notification_id: str,
    current_user: dict = Depends(auth.get_current_active_user),
    database=Depends(get_database),
):
    n = await database.notifications.find_one(
        {"_id": ObjectId(notification_id), "user_id": current_user["_id"]}
    )
    if not n:
        raise HTTPException(404, "Notification not found")
    await database.notifications.update_one(
        {"_id": ObjectId(notification_id)}, {"$set": {"is_read": True}}
    )
    return {"message": "Marked as read"}


@router.put("/read-all")
async def mark_all_read(
    current_user: dict = Depends(auth.get_current_active_user),
    database=Depends(get_database),
):
    r = await database.notifications.update_many(
        {"user_id": current_user["_id"], "is_read": False},
        {"$set": {"is_read": True}},
    )
    return {"message": f"{r.modified_count} notifications marked as read"}
