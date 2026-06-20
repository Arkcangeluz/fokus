from pydantic import BaseModel, Field
from typing import Optional, Any
from datetime import datetime
from enum import Enum


class NotificationType(str, Enum):
    task_assigned = "task_assigned"
    task_completed = "task_completed"
    member_added = "member_added"
    mention = "mention"
    system = "system"


class NotificationBase(BaseModel):
    type: NotificationType
    title: str
    message: str
    data: Optional[dict[str, Any]] = None


class NotificationCreate(NotificationBase):
    user_id: str


class NotificationInDB(NotificationBase):
    id: str = Field(alias="_id")
    user_id: str
    is_read: bool = False
    created_at: datetime = Field(default_factory=datetime.utcnow)


class Notification(NotificationBase):
    id: str = Field(alias="_id")
    user_id: str
    is_read: bool
    created_at: datetime
