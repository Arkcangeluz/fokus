# Fokus - Kanban SaaS

## Architecture

```
fokus/
├── back-end/          # FastAPI + MongoDB
├── front-end/         # Next.js 14 + Tailwind + shadcn/ui
├── flutter-app/       # Flutter mobile app
├── docker-compose.yml
├── start_backend.sh
├── start_frontend.sh
└── AGENTS.md
```

## Backend (FastAPI)

### Structure
```
back-end/app/
├── main.py            # FastAPI app with routers
├── config.py          # Pydantic Settings
├── db.py              # MongoDB (Motor)
├── auth.py            # JWT with refresh tokens
├── ws_manager.py      # WebSocket ConnectionManager
├── models/            # Pydantic V2 models
│   ├── user.py
│   ├── workspace.py
│   ├── project.py     # includes Participant model
│   ├── group.py
│   ├── task.py        # includes ChecklistItem, Attachment, Comment, etc.
│   ├── column.py      # includes color, entry_criteria, exit_criteria
│   ├── notification.py
│   ├── subscription.py
│   └── webhook.py
├── routers/
│   ├── auth.py        # /api/v1/auth/*
│   ├── users.py
│   ├── workspaces.py
│   ├── projects.py    # includes participant management
│   ├── groups.py
│   ├── tasks.py       # includes feed_router /api/v1/feed/tasks
│   ├── columns.py
│   ├── metrics.py     # CFD, Cycle Time, Throughput
│   ├── notifications.py
│   ├── subscriptions.py
│   ├── webhooks.py
│   └── ws.py          # WebSocket /api/v1/ws/{workspace_id}
├── services/
│   ├── payment.py     # Stripe
│   └── email.py       # SendGrid
├── utils/
│   └── permissions.py
├── requirements.txt
└── Dockerfile
```

### Key API Endpoints (Kanban-only)
| Method | Endpoint | Description |
|---|---|---|
| POST | /api/v1/auth/register | Register |
| POST | /api/v1/auth/login | Login (JWT) |
| POST | /api/v1/auth/refresh | Refresh token |
| GET | /api/v1/auth/me | Current user |
| GET/POST | /api/v1/workspaces | List/Create |
| GET/PUT/DELETE | /api/v1/workspaces/{id} | CRUD |
| GET/POST/PUT/DELETE | /api/v1/workspaces/{id}/projects/{pid} | Project CRUD |
| PATCH | /api/v1/workspaces/{id}/projects/{pid}/participants | Manage participants |
| GET/POST/PUT/DELETE | /api/v1/workspaces/{id}/members | Members |
| GET/POST/PUT/DELETE | /api/v1/workspaces/{id}/columns?project_id= | Kanban columns |
| GET/POST | /api/v1/workspaces/{id}/projects/{pid}/tasks | Tasks |
| PUT | /api/v1/workspaces/{id}/projects/{pid}/tasks/{tid} | Update task |
| PATCH | /api/v1/workspaces/{id}/projects/{pid}/tasks/{tid}/move | Move between columns |
| PATCH | /api/v1/workspaces/{id}/projects/{pid}/tasks/{tid}/archive | Archive |
| POST | /api/v1/workspaces/{id}/projects/{pid}/tasks/{tid}/comments | Add comment |
| POST | /api/v1/workspaces/{id}/projects/{pid}/tasks/{tid}/attachments | Upload file |
| DELETE | /api/v1/workspaces/{id}/projects/{pid}/tasks/{tid}/attachments/{aid} | Delete attachment |
| GET | /api/v1/feed/tasks | Followed tasks feed |
| GET | /api/v1/notifications | List notifications |
| GET | /api/v1/notifications/unread-count | Unread count |
| GET | /api/v1/workspaces/{id}/metrics/cfd?project_id= | CFD |
| GET | /api/v1/workspaces/{id}/metrics/cycle-time?project_id= | Cycle Time |
| GET | /api/v1/workspaces/{id}/metrics/throughput?project_id= | Throughput |
| WS | /api/v1/ws/{workspace_id}?token= | WebSocket real-time |

### Auth Flow
- JWT access token (1440min/24h) + refresh token (7 days)
- Auto-refresh on 401 via api_service.dart interceptor (retries original request)
- Roles: workspace-level (owner/admin/member/viewer) + project-level (admin/supervisor/operator/visitor) + project participants

### Task Auto-Date Tracking
- `todo_started_at` set on move to column with category "todo" (only if not already set)
- `in_progress_started_at` set on move to column with category "in_progress"
- `done_at` set on move to column with category "done"
- `due_date` is manual

### WebSocket
- Endpoint: `/api/v1/ws/{workspace_id}?token=JWT_TOKEN`
- ConnectionManager in `ws_manager.py` manages workspace-scoped connections
- Broadcasts lightweight payload on task/column mutations (created, updated, moved, deleted)
- Frontend auto-reconnects every 3s; replaces `localhost` with `window.location.hostname`

### Uploads
- Static directory mounted at `/uploads` in main.py
- Directory: `back-end/uploads/`

---

## Frontend (Next.js 14)

### Structure
```
front-end/
├── app/
│   ├── layout.tsx          # Providers (Auth, Theme, Query), h-full
│   ├── page.tsx            # Redirects to /login
│   ├── auth/login/page.tsx
│   ├── auth/register/page.tsx
│   ├── dashboard/page.tsx
│   └── workspaces/[id]/
│       ├── layout.tsx      # Sidebar + WebSocketProvider wrapper
│       ├── page.tsx        # Kanban overview stats
│       ├── board/page.tsx  # Project picker + redirect
│       ├── projects/[pid]/board/page.tsx  # Project-specific board
│       ├── projects/page.tsx
│       ├── metrics/page.tsx
│       ├── members/page.tsx
│       ├── settings/page.tsx
│       └── notifications/page.tsx
├── components/
│   ├── ui/                 # Button, Card, Input, Toast
│   ├── board/
│   │   └── board-content.tsx  # Full kanban board with dnd-kit
├── lib/
│   ├── api-client.ts       # Axios + JWT interceptor
│   ├── auth-context.tsx
│   ├── websocket-provider.tsx
│   ├── query-provider.tsx
│   ├── theme-provider.tsx
│   └── i18n/               # en.json, es.json
└── middleware.ts
```

### Key Features
- Full kanban board with drag & drop (dnd-kit)
- Color-coded columns with configurable color picker
- Task card: left border in column color, priority dot + text
- Collision detection: pointerWithin → closestCorners fallback
- WIP limits on columns
- Task detail: checklist with progress, file uploads, comments, activity log, archive
- Project participant management (owner-only)
- Assignee/follower dropdowns filtered to participants
- Notifications with unread badge (30s polling)
- Metrics: CFD, Cycle Time, Throughput charts (project-selectable)
- WebSocket real-time updates
- i18n: English + Spanish

### Important Notes
- `.next` cache goes stale: run `rm -rf .next && npm run dev` after any `npm run build`
- `animate-in` removed from layout (conflicts with DragOverlay fixed-position)
- DragOverlay uses plain div (not Card) to avoid CSS containing block issues
- WebSocket connects directly to backend port 8000 (not proxied by Next.js)

---

## Flutter App

### Structure
```
flutter-app/
├── lib/
│   ├── main.dart           # MultiProvider + MaterialApp with onGenerateRoute
│   ├── config/api_config.dart
│   ├── services/
│   │   ├── api_service.dart     # Singleton HTTP client with JWT refresh & retry
│   │   └── websocket_service.dart
│   ├── providers/
│   │   ├── auth_provider.dart
│   │   ├── workspace_provider.dart
│   │   ├── project_provider.dart
│   │   ├── board_provider.dart
│   │   ├── member_provider.dart
│   │   └── notification_provider.dart
│   ├── models/
│   │   ├── user.dart
│   │   ├── workspace.dart       # Workspace, Member
│   │   ├── task.dart            # Task, ActivityEvent, Follower, Comment, ChecklistItem, Attachment
│   │   ├── project.dart
│   │   └── board_column.dart
│   ├── screens/
│   │   ├── login_screen.dart
│   │   ├── register_screen.dart
│   │   ├── dashboard_screen.dart
│   │   ├── workspace_detail_screen.dart  # 5-tab bottom nav
│   │   ├── board_screen.dart             # Horizontal kanban + project selector
│   │   ├── project_list_screen.dart
│   │   ├── members_screen.dart
│   │   ├── metrics_screen.dart
│   │   ├── notifications_screen.dart
│   │   └── settings_screen.dart
│   └── widgets/
│       ├── task_card.dart
│       └── task_detail_modal.dart
├── pubspec.yaml
└── android/app/src/main/AndroidManifest.xml  # INTERNET + usesCleartextTraffic
```

### State Management
- Provider: ChangeNotifierProvider for all providers
- ApiService is a singleton (shared across providers)
- AuthProvider loads tokens on init, calls /api/v1/auth/me
- BoardProvider subscribes to WebSocket events for real-time updates

### Route Navigation
- `/login` → LoginScreen
- `/register` → RegisterScreen
- `/dashboard` → DashboardScreen
- `/workspace` → WorkspaceDetailScreen (args: workspace ID via settings)
- **CRITICAL**: `onGenerateRoute` MUST pass `settings: settings` to MaterialPageRoute, otherwise route arguments are lost

### Flutter Features Implemented
- **Drag & Drop on Board**: LongPressDraggable + DragTarget to move tasks between columns with haptic feedback
- **Real-time updates**: WebSocketService connects to backend, BoardProvider subscribes to events and auto-refreshes
- **Task creation from board**: "+ Add task" button per column with inline dialog (title, priority, assignee)
- **Column editing**: Long-press column header to edit name, WIP limit, color (with color picker)
- **Assignee management**: Dropdown filtered to project participants in task detail modal
- **Follower management**: Checkbox list per participant in task detail modal
- **Move-to-column**: Dropdown to move task to any column directly from task detail
- **Pull-to-refresh**: On overview, project list, members, notifications, and board screens
- **Participant management**: Dialog to add/remove project participants from project list screen

### Route Navigation
- `/login` → LoginScreen
- `/register` → RegisterScreen
- `/dashboard` → DashboardScreen
- `/workspace` → WorkspaceDetailScreen (args: workspace ID via settings)
- **CRITICAL**: `onGenerateRoute` MUST pass `settings: settings` to MaterialPageRoute, otherwise route arguments are lost

### API Service Features
- Singleton `ApiService` with auto JWT refresh + retry
- All HTTP methods (`get`, `post`, `put`, `patch`, `delete`) use `_executeWithRetry()`:
  1. Execute request
  2. If 401, refresh token
  3. If refresh succeeds, retry original request
- `uploadFile()` also retries on 401
- `_tryRefresh()` clears tokens on failure
- Public `accessToken` getter for WebSocket service

### Known Fixes (applied 2026-06-20)
- Route arguments were lost because `settings` not passed to MaterialPageRoute → infinite loading spinner
- BoardScreen had infinite rebuild loop (addPostFrameCallback + setState in build)
- WebSocket token was hardcoded to empty string; now uses `api.accessToken`
- All providers had silent `catch (_) {}` — kept but not harmful
- Dropdown null guards added in task_detail_modal.dart
- project_list_screen.dart: create/delete now awaited with feedback
- members_screen.dart: invite/remove now awaited with feedback
- metrics_screen.dart: mounted check in initState callback
- Type fixes: `dynamic` → `Workspace?` / `List<Task>`
- API service: JWT refresh now retries original request after token refresh
- API service: uploadFile now handles 401 with retry
- API service: _tryRefresh clears tokens on failure
- WebSocket service: now properly loads token from ApiService
- WebSocket service: fully integrated with BoardProvider for real-time updates
- Backend broadcasts: added `workspace_id` and `project_id` to all column events; added `workspace_id` to task events
- Flutter BoardProvider: fixed event type matching (`type: "task_event"` + `event: "created"` vs `type: "task_created"`)
- Flutter BoardScreen: fixed project never loading when `initialProjectId` was provided
- Board: LongPressDraggable + DragTarget drag & drop with haptic feedback
- Board: "+ Add task" button per column with dialog
- Board: Column editing on long-press (name, WIP limit, color)
- Task detail: Assignee dropdown, follower checkboxes, move-to-column dropdown
- Pull-to-refresh added to all list screens
- Participant management dialog in project list screen

### Build
```bash
cd /home/ark696/workspace/proyectos/taskmanager/flutter-app
/home/ark696/flutter/bin/flutter build apk --release
```
APK at `build/app/outputs/flutter-apk/app-release.apk`

---

## How to Run

### Development
```bash
# Terminal 1 - MongoDB
mongod --fork --logpath /tmp/mongod.log --dbpath /tmp/mongodb/data

# Terminal 2 - Backend
cd back-end
source venv/bin/activate
python -m uvicorn app.main:app --host 0.0.0.0 --port 8000 --reload

# Terminal 3 - Frontend
cd front-end
rm -rf .next  # after npm run build
npx next dev --port 3000
```

### Production (Docker)
```bash
docker compose up -d
```

---

## Test Users
No users in DB — register first via `/auth/register`

## Current State (2026-06-20)
All systems functional. Flutter app APK buildable. See TODOs below for remaining work.

## Next Steps / TODOs
- [ ] Add email notifications
- [ ] Add time tracking
- [ ] Add CSV/JSON export
- [ ] Add SSO/SAML for Enterprise plan
- [ ] Add audit logs
- [ ] Flutter: Improve metrics charts (real charts instead of placeholder text)
- [ ] Flutter: Add error UI (retry buttons, error banners)
- [ ] Flutter: Optimize for tablet landscape layout
