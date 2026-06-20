from pydantic import BaseModel, Field
from typing import Optional, List
from datetime import datetime
from enum import Enum

class PriorityEnum(str, Enum):
    low = "low"
    medium = "medium"
    high = "high"

class TaskTypeEnum(str, Enum):
    once = "once"
    daily = "daily"
    weekly = "weekly"
    monthly = "monthly"

class MemberRole(str, Enum):
    admin = "admin"
    supervisor = "supervisor"
    operator = "operator"
    visitor = "visitor"

class UserBase(BaseModel):
    email: str
    full_name: Optional[str] = None
    is_active: bool = True
    mana: int = 0

class UserCreate(UserBase):
    password: str

class UserInDB(UserBase):
    id: str = Field(alias="_id")
    hashed_password: str

class User(UserBase):
    id: str = Field(alias="_id")

class Token(BaseModel):
    access_token: str
    token_type: str

class TokenData(BaseModel):
    email: Optional[str] = None

class ProjectBase(BaseModel):
    name: str
    description: Optional[str] = None

class ProjectCreate(ProjectBase):
    pass

class ProjectInDB(ProjectBase):
    id: str = Field(alias="_id")
    created_by: str
    created_at: datetime

class Project(ProjectBase):
    id: str = Field(alias="_id")
    created_by: str
    created_at: datetime

class GroupMember(BaseModel):
    user_id: str
    role: MemberRole = MemberRole.operator

class GroupBase(BaseModel):
    name: str
    description: Optional[str] = None

class GroupCreate(GroupBase):
    project_id: str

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

class TaskBase(BaseModel):
    title: str
    description: Optional[str] = None
    priority: PriorityEnum = PriorityEnum.medium
    task_type: TaskTypeEnum = TaskTypeEnum.once
    due_date: Optional[datetime] = None
    assigned_to: Optional[str] = None
    is_completed: bool = False
    mana_reward: int = 10
    mana_penalty: int = 5

class TaskCreate(TaskBase):
    project_id: str

class TaskInDB(TaskBase):
    id: str = Field(alias="_id")
    project_id: str
    created_by: str
    created_at: datetime = Field(default_factory=datetime.utcnow)
    updated_at: datetime = Field(default_factory=datetime.utcnow)

class Task(TaskBase):
    id: str = Field(alias="_id")
    project_id: str
    created_by: str
    created_at: datetime
    updated_at: datetime

class HabitBase(BaseModel):
    name: str
    description: Optional[str] = None
    frequency: TaskTypeEnum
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
    user_id: str
    created_at: datetime = Field(default_factory=datetime.utcnow)
    is_completed: bool = False

class Objective(ObjectiveBase):
    id: str = Field(alias="_id")
    project_id: str
    user_id: str
    created_at: datetime
    is_completed: bool = False
