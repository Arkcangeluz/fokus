from pydantic import BaseModel, Field
from typing import Optional
from datetime import datetime
from enum import Enum


class PlanType(str, Enum):
    free = "free"
    pro = "pro"
    enterprise = "enterprise"


class SubscriptionStatus(str, Enum):
    active = "active"
    canceled = "canceled"
    past_due = "past_due"
    incomplete = "incomplete"
    trialing = "trialing"


class PlanFeatures(BaseModel):
    max_workspaces: int = 1
    max_members_per_workspace: int = 5
    max_projects_per_workspace: int = 3
    storage_gb: int = 0
    has_priority_support: bool = False
    has_audit_logs: bool = False
    has_api_access: bool = False


PLAN_FEATURES_MAP = {
    PlanType.free: PlanFeatures(),
    PlanType.pro: PlanFeatures(
        max_workspaces=5,
        max_members_per_workspace=25,
        max_projects_per_workspace=50,
        storage_gb=5,
        has_priority_support=True,
        has_api_access=True,
    ),
    PlanType.enterprise: PlanFeatures(
        max_workspaces=999,
        max_members_per_workspace=999,
        max_projects_per_workspace=999,
        storage_gb=50,
        has_priority_support=True,
        has_audit_logs=True,
        has_api_access=True,
    ),
}


class SubscriptionBase(BaseModel):
    workspace_id: str
    plan: PlanType = PlanType.free
    status: SubscriptionStatus = SubscriptionStatus.active


class SubscriptionCreate(SubscriptionBase):
    stripe_customer_id: Optional[str] = None
    stripe_subscription_id: Optional[str] = None


class SubscriptionInDB(SubscriptionBase):
    id: str = Field(alias="_id")
    stripe_customer_id: Optional[str] = None
    stripe_subscription_id: Optional[str] = None
    current_period_start: Optional[datetime] = None
    current_period_end: Optional[datetime] = None
    created_at: datetime = Field(default_factory=datetime.utcnow)
    updated_at: datetime = Field(default_factory=datetime.utcnow)


class Subscription(SubscriptionBase):
    id: str = Field(alias="_id")
    stripe_customer_id: Optional[str] = None
    stripe_subscription_id: Optional[str] = None
    current_period_start: Optional[datetime] = None
    current_period_end: Optional[datetime] = None
    created_at: datetime
    updated_at: datetime
