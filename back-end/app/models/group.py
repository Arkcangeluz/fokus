from pydantic import BaseModel, Field
from typing import Optional, List
from datetime import datetime
from enum import Enum


class MemberRole(str, Enum):
    admin = "admin"
    supervisor = "supervisor"
    operator = "operator"
    visitor = "visitor"


class GroupMember(BaseModel):
    user_id: str
    role: MemberRole = MemberRole.operator


class GroupBase(BaseModel):
    name: str
    description: Optional[str] = None


class GroupCreate(GroupBase):
    pass


class GroupInDB(GroupBase):
    id: str = Field(alias="_id")
    project_id: str
    members: List[GroupMember] = []
    created_at: datetime = Field(default_factory=datetime.utcnow)


class Group(GroupBase):
    id: str = Field(alias="_id")
    project_id: str
    members: List[GroupMember] = []
    created_at: datetime
