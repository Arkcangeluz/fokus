from fastapi import APIRouter, WebSocket, WebSocketDisconnect, Query
from ..ws_manager import manager, verify_ws_token

router = APIRouter(tags=["websocket"])


@router.websocket("/api/v1/ws/{workspace_id}")
async def websocket_endpoint(
    websocket: WebSocket,
    workspace_id: str,
    token: str = Query(...),
):
    user = await verify_ws_token(token)
    if not user:
        await websocket.close(code=4001)
        return
    await manager.connect(websocket, workspace_id)
    try:
        while True:
            await websocket.receive_text()
    except WebSocketDisconnect:
        manager.disconnect(websocket, workspace_id)
    except Exception:
        manager.disconnect(websocket, workspace_id)
