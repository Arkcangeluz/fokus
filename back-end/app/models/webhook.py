from pydantic import BaseModel, Field
from typing import Optional, List
from datetime import datetime


class WebhookBase(BaseModel):
    url: str
    events: List[str] = []
    is_active: bool = True


class WebhookCreate(WebhookBase):
    pass


class WebhookInDB(WebhookBase):
    id: str = Field(alias="_id")
    workspace_id: str
    secret: str
    created_by: str
    created_at: datetime = Field(default_factory=datetime.utcnow)


class Webhook(WebhookBase):
    id: str = Field(alias="_id")
    workspace_id: str
    created_by: str
    created_at: datetime
