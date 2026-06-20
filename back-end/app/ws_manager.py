from fastapi import WebSocket
from typing import Dict, Set, Optional
import json
from jose import JWTError, jwt
from .config import settings
from .db import get_database


class ConnectionManager:
    def __init__(self):
        self.workspace_connections: Dict[str, Set[WebSocket]] = {}

    async def connect(self, websocket: WebSocket, workspace_id: str):
        await websocket.accept()
        if workspace_id not in self.workspace_connections:
            self.workspace_connections[workspace_id] = set()
        self.workspace_connections[workspace_id].add(websocket)

    def disconnect(self, websocket: WebSocket, workspace_id: str):
        if workspace_id in self.workspace_connections:
            self.workspace_connections[workspace_id].discard(websocket)
            if not self.workspace_connections[workspace_id]:
                del self.workspace_connections[workspace_id]

    async def broadcast(self, workspace_id: str, message: dict):
        if workspace_id not in self.workspace_connections:
            return
        stale = set()
        for ws in self.workspace_connections[workspace_id]:
            try:
                await ws.send_json(message)
            except Exception:
                stale.add(ws)
        for ws in stale:
            self.workspace_connections[workspace_id].discard(ws)
        if workspace_id in self.workspace_connections and not self.workspace_connections[workspace_id]:
            del self.workspace_connections[workspace_id]


manager = ConnectionManager()


async def verify_ws_token(token: str) -> Optional[dict]:
    try:
        payload = jwt.decode(token, settings.SECRET_KEY, algorithms=[settings.ALGORITHM])
        if payload.get("type") != "access":
            return None
        email = payload.get("sub")
        if not email:
            return None
        db = get_database()
        user = await db.users.find_one({"email": email})
        if user:
            user["_id"] = str(user["_id"])
            return user
        return None
    except JWTError:
        return None
