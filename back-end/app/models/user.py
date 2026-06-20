from pydantic import BaseModel, Field
from typing import Optional
from datetime import datetime


class UserBase(BaseModel):
    email: str
    full_name: Optional[str] = None
    is_active: bool = True
    mana: int = 0
    avatar_url: Optional[str] = None


class UserCreate(UserBase):
    password: str


class UserInDB(UserBase):
    id: str = Field(alias="_id")
    hashed_password: str
    created_at: datetime = Field(default_factory=datetime.utcnow)


class User(UserBase):
    id: str = Field(alias="_id")
    created_at: Optional[datetime] = None


class UserPublic(BaseModel):
    id: str
    email: str
    full_name: Optional[str] = None
    mana: int = 0
    avatar_url: Optional[str] = None


class Token(BaseModel):
    access_token: str
    refresh_token: str
    token_type: str = "bearer"


class TokenRefresh(BaseModel):
    refresh_token: str


class LoginRequest(BaseModel):
    email: str
    password: str
