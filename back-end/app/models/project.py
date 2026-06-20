from pydantic import BaseModel, Field
from typing import Optional, List
from datetime import datetime


class Participant(BaseModel):
    user_id: str
    user_name: str
    role: str = "member"


class ProjectBase(BaseModel):
    name: str
    description: Optional[str] = None
    key: Optional[str] = None


class ProjectCreate(ProjectBase):
    pass


class ProjectUpdate(BaseModel):
    name: Optional[str] = None
    description: Optional[str] = None
    key: Optional[str] = None


class ProjectInDB(ProjectBase):
    id: str = Field(alias="_id")
    workspace_id: str
    created_by: str
    created_at: datetime = Field(default_factory=datetime.utcnow)
    participants: List[Participant] = []


class Project(ProjectBase):
    id: str = Field(alias="_id")
    workspace_id: str
    created_by: str
    created_at: datetime
    participants: List[Participant] = []
