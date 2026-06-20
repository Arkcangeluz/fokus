from pydantic import BaseModel, Field
from typing import Optional
from datetime import datetime
from enum import Enum


class ColumnCategory(str, Enum):
    backlog = "backlog"
    todo = "todo"
    in_progress = "in_progress"
    review = "review"
    done = "done"


class ColumnBase(BaseModel):
    name: str
    category: ColumnCategory = ColumnCategory.todo
    position: int = 0
    wip_limit: Optional[int] = None
    entry_criteria: Optional[str] = None
    exit_criteria: Optional[str] = None
    is_backlog: bool = False
    color: str = "#6B7280"


class ColumnCreate(ColumnBase):
    project_id: str


class ColumnUpdate(BaseModel):
    name: Optional[str] = None
    category: Optional[ColumnCategory] = None
    position: Optional[int] = None
    wip_limit: Optional[int] = None
    entry_criteria: Optional[str] = None
    exit_criteria: Optional[str] = None
    is_backlog: Optional[bool] = None
    color: Optional[str] = None


class ColumnInDB(ColumnBase):
    id: str = Field(alias="_id")
    workspace_id: str
    project_id: str
    created_at: datetime = Field(default_factory=datetime.utcnow)


class Column(ColumnBase):
    id: str = Field(alias="_id")
    workspace_id: str
    project_id: Optional[str] = None
    created_at: datetime
    item_count: int = 0
