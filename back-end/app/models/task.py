from pydantic import BaseModel, Field
from typing import Optional, List
from datetime import datetime
from enum import Enum


class PriorityEnum(str, Enum):
    low = "low"
    medium = "medium"
    high = "high"
    critical = "critical"


class TaskStatus(str, Enum):
    backlog = "backlog"
    todo = "todo"
    in_progress = "in_progress"
    review = "review"
    done = "done"


class ServiceClass(str, Enum):
    standard = "standard"
    fixed_date = "fixed_date"
    expedite = "expedite"


class ActivityEvent(BaseModel):
    user_id: str
    user_name: str
    action: str  # created | moved | assigned
    from_column: Optional[str] = None
    to_column: Optional[str] = None
    detail: Optional[str] = None
    timestamp: datetime


class Follower(BaseModel):
    user_id: str
    user_name: str


class Comment(BaseModel):
    id: str = ""
    user_id: str
    user_name: str
    content: str
    created_at: datetime


class ChecklistItem(BaseModel):
    id: str = ""
    text: str
    checked: bool = False


class Attachment(BaseModel):
    id: str = ""
    filename: str
    url: str
    uploaded_by: str
    uploaded_by_name: str = ""
    uploaded_at: datetime = Field(default_factory=datetime.utcnow)


class TaskBase(BaseModel):
    title: str
    description: Optional[str] = None
    priority: PriorityEnum = PriorityEnum.medium
    service_class: ServiceClass = ServiceClass.standard
    assigned_to: Optional[str] = None
    assigned_to_name: Optional[str] = None
    created_by_name: Optional[str] = None
    is_completed: bool = False
    status: TaskStatus = TaskStatus.backlog
    position: float = 0.0
    column_id: Optional[str] = None
    labels: list[str] = []
    activity_log: List[ActivityEvent] = []
    followers: List[Follower] = []
    comments: List[Comment] = []
    checklist: List[ChecklistItem] = []
    attachments: List[Attachment] = []
    archived: bool = False
    due_date: Optional[datetime] = None
    todo_started_at: Optional[datetime] = None
    in_progress_started_at: Optional[datetime] = None
    done_at: Optional[datetime] = None


class TaskCreate(TaskBase):
    pass


class TaskUpdate(BaseModel):
    title: Optional[str] = None
    description: Optional[str] = None
    priority: Optional[PriorityEnum] = None
    service_class: Optional[ServiceClass] = None
    assigned_to: Optional[str] = None
    assigned_to_name: Optional[str] = None
    is_completed: Optional[bool] = None
    status: Optional[TaskStatus] = None
    position: Optional[float] = None
    column_id: Optional[str] = None
    labels: Optional[list[str]] = None
    created_by_name: Optional[str] = None
    followers: Optional[List[Follower]] = None
    comments: Optional[List[Comment]] = None
    checklist: Optional[List[ChecklistItem]] = None
    attachments: Optional[List[Attachment]] = None
    archived: Optional[bool] = None
    due_date: Optional[datetime] = None


class TaskInDB(TaskBase):
    id: str = Field(alias="_id")
    project_id: str
    workspace_id: str
    created_by: str
    created_at: datetime = Field(default_factory=datetime.utcnow)
    updated_at: datetime = Field(default_factory=datetime.utcnow)


class Task(TaskBase):
    id: str = Field(alias="_id")
    project_id: str
    workspace_id: str
    created_by: str
    created_at: datetime
    updated_at: datetime


class TaskMove(BaseModel):
    status: Optional[TaskStatus] = None
    column_id: Optional[str] = None
    position: Optional[float] = None


class CommentCreate(BaseModel):
    content: str
