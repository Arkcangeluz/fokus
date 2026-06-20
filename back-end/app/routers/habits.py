from fastapi import APIRouter, Depends, HTTPException, status
from typing import List
from datetime import datetime
from bson.objectid import ObjectId
from .. import auth
from ..db import get_database
from ..models.habit import Habit, HabitCreate

router = APIRouter(prefix="/api/v1/habits", tags=["habits"])


def serialize(h: dict) -> dict:
    h["_id"] = str(h["_id"])
    for f in ["created_at", "last_completed"]:
        if f in h and h[f]:
            h[f] = h[f].isoformat()
    return h


@router.get("", response_model=List[Habit])
async def list_habits(
    current_user: dict = Depends(auth.get_current_active_user),
    database=Depends(get_database),
):
    habits = []
    async for h in (
        database.habits.find({"user_id": current_user["_id"]}).sort("name", 1)
    ):
        habits.append(serialize(h))
    return habits


@router.post("", response_model=Habit, status_code=status.HTTP_201_CREATED)
async def create_habit(
    body: HabitCreate,
    current_user: dict = Depends(auth.get_current_active_user),
    database=Depends(get_database),
):
    hd = body.model_dump()
    hd["user_id"] = current_user["_id"]
    hd["created_at"] = datetime.utcnow()
    hd["streak"] = 0
    r = await database.habits.insert_one(hd)
    hd["_id"] = str(r.inserted_id)
    return serialize(hd)


@router.put("/{habit_id}", response_model=Habit)
async def update_habit(
    habit_id: str,
    body: HabitCreate,
    current_user: dict = Depends(auth.get_current_active_user),
    database=Depends(get_database),
):
    h = await database.habits.find_one(
        {"_id": ObjectId(habit_id), "user_id": current_user["_id"]}
    )
    if not h:
        raise HTTPException(404, "Habit not found")
    d = body.model_dump(exclude_unset=True)
    await database.habits.update_one({"_id": ObjectId(habit_id)}, {"$set": d})
    h = await database.habits.find_one({"_id": ObjectId(habit_id)})
    return serialize(h)


@router.put("/{habit_id}/complete", response_model=Habit)
async def complete_habit(
    habit_id: str,
    current_user: dict = Depends(auth.get_current_active_user),
    database=Depends(get_database),
):
    h = await database.habits.find_one(
        {"_id": ObjectId(habit_id), "user_id": current_user["_id"]}
    )
    if not h:
        raise HTTPException(404, "Habit not found")
    now = datetime.utcnow()
    last = h.get("last_completed")
    streak = h.get("streak", 0)
    if last and (now - last).days <= 1:
        streak += 1
    else:
        streak = 1
    await database.habits.update_one(
        {"_id": ObjectId(habit_id)},
        {"$set": {"last_completed": now, "streak": streak, "updated_at": now}},
    )
    await database.users.update_one(
        {"_id": ObjectId(current_user["_id"])},
        {"$inc": {"mana": h.get("mana_reward", 5)}},
    )
    h = await database.habits.find_one({"_id": ObjectId(habit_id)})
    return serialize(h)


@router.delete("/{habit_id}")
async def delete_habit(
    habit_id: str,
    current_user: dict = Depends(auth.get_current_active_user),
    database=Depends(get_database),
):
    h = await database.habits.find_one(
        {"_id": ObjectId(habit_id), "user_id": current_user["_id"]}
    )
    if not h:
        raise HTTPException(404, "Habit not found")
    await database.habits.delete_one({"_id": ObjectId(habit_id)})
    return {"message": "Habit deleted"}
