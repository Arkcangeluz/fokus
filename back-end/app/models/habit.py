from pydantic import BaseModel, Field
from typing import Optional
from datetime import datetime
from enum import Enum


class FrequencyEnum(str, Enum):
    daily = "daily"
    weekly = "weekly"
    monthly = "monthly"


class HabitBase(BaseModel):
    name: str
    description: Optional[str] = None
    frequency: FrequencyEnum
    mana_reward: int = 5
    mana_penalty: int = 3


class HabitCreate(HabitBase):
    pass


class HabitInDB(HabitBase):
    id: str = Field(alias="_id")
    user_id: str
    created_at: datetime = Field(default_factory=datetime.utcnow)
    streak: int = 0
    last_completed: Optional[datetime] = None


class Habit(HabitBase):
    id: str = Field(alias="_id")
    user_id: str
    created_at: datetime
    streak: int
    last_completed: Optional[datetime] = None
