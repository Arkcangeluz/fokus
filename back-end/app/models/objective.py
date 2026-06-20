from pydantic import BaseModel, Field
from typing import Optional
from datetime import datetime


class ObjectiveBase(BaseModel):
    title: str
    description: Optional[str] = None
    is_private: bool = False
    mana_reward: int = 50


class ObjectiveCreate(ObjectiveBase):
    project_id: str


class ObjectiveInDB(ObjectiveBase):
    id: str = Field(alias="_id")
    project_id: str
    workspace_id: str
    user_id: str
    created_at: datetime = Field(default_factory=datetime.utcnow)
    is_completed: bool = False


class Objective(ObjectiveBase):
    id: str = Field(alias="_id")
    project_id: str
    workspace_id: str
    user_id: str
    created_at: datetime
    is_completed: bool = False
