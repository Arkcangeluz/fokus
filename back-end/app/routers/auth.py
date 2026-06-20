from fastapi import APIRouter, Depends, HTTPException, status, UploadFile, File
from datetime import timedelta
import os
import aiofiles
from bson.objectid import ObjectId
from .. import auth
from ..db import get_database
from ..models.user import UserCreate, User, Token, LoginRequest, TokenRefresh

router = APIRouter(prefix="/api/v1/auth", tags=["auth"])


@router.post("/register", response_model=User, status_code=status.HTTP_201_CREATED)
async def register(user: UserCreate, database=Depends(get_database)):
    existing = await database.users.find_one({"email": user.email})
    if existing:
        raise HTTPException(400, "Email already registered")
    hashed = auth.get_password_hash(user.password)
    ud = user.model_dump()
    del ud["password"]
    ud["hashed_password"] = hashed
    ud["mana"] = 0
    ud["is_active"] = True
    ud["created_at"] = __import__("datetime").datetime.utcnow()
    r = await database.users.insert_one(ud)
    ud["_id"] = str(r.inserted_id)
    return ud


@router.post("/login", response_model=Token)
async def login(body: LoginRequest, database=Depends(get_database)):
    user = await auth.authenticate_user(body.email, body.password)
    if not user:
        raise HTTPException(401, "Incorrect email or password")
    access = auth.create_access_token(
        data={"sub": user["email"]},
        expires_delta=timedelta(minutes=auth.settings.ACCESS_TOKEN_EXPIRE_MINUTES),
    )
    refresh = auth.create_refresh_token(data={"sub": user["email"]})
    return {"access_token": access, "refresh_token": refresh, "token_type": "bearer"}


@router.post("/refresh", response_model=Token)
async def refresh_token(body: TokenRefresh, database=Depends(get_database)):
    from jose import JWTError, jwt

    credentials_exception = HTTPException(401, "Invalid refresh token")
    try:
        payload = jwt.decode(
            body.refresh_token,
            auth.settings.SECRET_KEY,
            algorithms=[auth.settings.ALGORITHM],
        )
        email: str = payload.get("sub")
        token_type: str = payload.get("type")
        if email is None or token_type != "refresh":
            raise credentials_exception
    except JWTError:
        raise credentials_exception
    user = await auth.get_user_by_email(email)
    if not user:
        raise credentials_exception
    access = auth.create_access_token(data={"sub": email})
    refresh = auth.create_refresh_token(data={"sub": email})
    return {"access_token": access, "refresh_token": refresh, "token_type": "bearer"}


@router.get("/me", response_model=User)
async def me(current_user: dict = Depends(auth.get_current_active_user)):
    return current_user


@router.post("/avatar", response_model=User)
async def upload_avatar(
    file: UploadFile = File(...),
    current_user: dict = Depends(auth.get_current_active_user),
    database=Depends(get_database),
):
    if file.content_type not in ("image/jpeg", "image/png", "image/gif", "image/webp"):
        raise HTTPException(400, "Only JPEG, PNG, GIF and WebP images are allowed")
    avatars_dir = os.path.join(os.path.dirname(__file__), "..", "..", "uploads", "avatars")
    os.makedirs(avatars_dir, exist_ok=True)
    ext = os.path.splitext(file.filename)[1] or ".jpg"
    filename = f"{current_user['_id']}{ext}"
    filepath = os.path.join(avatars_dir, filename)
    async with aiofiles.open(filepath, "wb") as f:
        content = await file.read()
        await f.write(content)
    avatar_url = f"/uploads/avatars/{filename}"
    await database.users.update_one({"_id": ObjectId(current_user["_id"])}, {"$set": {"avatar_url": avatar_url}})
    current_user["avatar_url"] = avatar_url
    return current_user


@router.delete("/avatar", response_model=User)
async def delete_avatar(
    current_user: dict = Depends(auth.get_current_active_user),
    database=Depends(get_database),
):
    if current_user.get("avatar_url"):
        filepath = os.path.join(
            os.path.dirname(__file__), "..", "..",
            current_user["avatar_url"].lstrip("/"),
        )
        if os.path.exists(filepath):
            os.remove(filepath)
    await database.users.update_one({"_id": ObjectId(current_user["_id"])}, {"$unset": {"avatar_url": ""}})
    current_user["avatar_url"] = None
    return current_user
