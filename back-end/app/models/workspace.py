from pydantic import BaseModel, Field
from typing import Optional, List
from datetime import datetime
from enum import Enum


class WorkspaceRole(str, Enum):
    owner = "owner"
    admin = "admin"
    member = "member"
    viewer = "viewer"


class WorkspacePlan(str, Enum):
    free = "free"
    pro = "pro"
    enterprise = "enterprise"


class WorkspaceMember(BaseModel):
    user_id: str
    role: WorkspaceRole = WorkspaceRole.member
    joined_at: datetime = Field(default_factory=datetime.utcnow)


class WorkspaceBase(BaseModel):
    name: str
    description: Optional[str] = None


class WorkspaceCreate(WorkspaceBase):
    pass


class WorkspaceInDB(WorkspaceBase):
    id: str = Field(alias="_id")
    owner_id: str
    members: List[WorkspaceMember] = []
    plan: WorkspacePlan = WorkspacePlan.free
    created_at: datetime = Field(default_factory=datetime.utcnow)


class Workspace(WorkspaceBase):
    id: str = Field(alias="_id")
    owner_id: str
    members: List[WorkspaceMember] = []
    plan: WorkspacePlan = WorkspacePlan.free
    created_at: datetime
    member_count: int = 0


class WorkspaceUpdate(BaseModel):
    name: Optional[str] = None
    description: Optional[str] = None


class AddMemberRequest(BaseModel):
    email: str
    role: WorkspaceRole = WorkspaceRole.member


class UpdateMemberRoleRequest(BaseModel):
    role: WorkspaceRole
