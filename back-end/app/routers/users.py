from fastapi import APIRouter, Depends, HTTPException
from typing import List
from .. import auth
from ..db import get_database
from ..models.user import User, UserPublic

router = APIRouter(prefix="/api/v1/users", tags=["users"])


@router.get("", response_model=List[UserPublic])
async def list_users(
    current_user: dict = Depends(auth.get_current_active_user),
    database=Depends(get_database),
):
    users = []
    async for u in database.users.find({}).sort("full_name", 1):
        users.append(
            {
                "id": str(u["_id"]),
                "email": u["email"],
                "full_name": u.get("full_name"),
                "mana": u.get("mana", 0),
            }
        )
    return users


@router.get("/search", response_model=List[UserPublic])
async def search_users(
    q: str = "",
    current_user: dict = Depends(auth.get_current_active_user),
    database=Depends(get_database),
):
    import re
    from bson.objectid import ObjectId

    users = []
    regex = re.compile(re.escape(q), re.IGNORECASE)
    async for u in database.users.find(
        {"$or": [{"email": regex}, {"full_name": regex}]}
    ).limit(20):
        users.append(
            {
                "id": str(u["_id"]),
                "email": u["email"],
                "full_name": u.get("full_name"),
                "mana": u.get("mana", 0),
            }
        )
    return users
