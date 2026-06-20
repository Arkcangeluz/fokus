from fastapi import FastAPI, Depends, HTTPException, status, Request
from fastapi.security import OAuth2PasswordRequestForm
from fastapi.middleware.cors import CORSMiddleware
from fastapi.staticfiles import StaticFiles
from fastapi.responses import FileResponse
from . import models, auth, db
from .db import spanish_collation
from datetime import datetime, timedelta
from typing import List
from bson.objectid import ObjectId
import os

app = FastAPI(title="Fokus API")

app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

def get_database():
    return db.get_database()

# ---- Helpers ----

async def get_project_or_404(project_id: str, database):
    try:
        oid = ObjectId(project_id)
    except:
        raise HTTPException(status_code=400, detail="Invalid project ID")
    project = await database.projects.find_one({"_id": oid})
    if not project:
        raise HTTPException(status_code=404, detail="Project not found")
    project["_id"] = str(project["_id"])
    return project

async def is_project_member(project_id: str, user_id: str, database) -> bool:
    count = await database.groups.count_documents({
        "project_id": project_id, "members.user_id": user_id
    })
    return count > 0

async def is_project_admin(project_id: str, user_id: str, database) -> bool:
    count = await database.groups.count_documents({
        "project_id": project_id,
        "members": {"$elemMatch": {"user_id": user_id, "role": "admin"}}
    })
    return count > 0

def serialize_datetimes(d: dict, fields: list) -> dict:
    for f in fields:
        if f in d and d[f] and isinstance(d[f], datetime):
            d[f] = d[f].isoformat()
    return d

# ---- User endpoints ----

@app.post("/users/", response_model=models.User, status_code=status.HTTP_201_CREATED)
async def create_user(user: models.UserCreate, database = Depends(get_database)):
    existing = await database.users.find_one({"email": user.email})
    if existing:
        raise HTTPException(400, "Email already registered")
    hashed = auth.get_password_hash(user.password)
    ud = user.dict()
    del ud["password"]
    ud["hashed_password"] = hashed
    r = await database.users.insert_one(ud)
    ud["_id"] = str(r.inserted_id)
    return models.User(**ud)

@app.post("/token", response_model=models.Token)
async def login(form_data: OAuth2PasswordRequestForm = Depends(), database = Depends(get_database)):
    user = await auth.authenticate_user(form_data.username, form_data.password)
    if not user:
        raise HTTPException(401, "Incorrect email or password", headers={"WWW-Authenticate": "Bearer"})
    token = auth.create_access_token(data={"sub": user.email}, expires_delta=timedelta(minutes=auth.ACCESS_TOKEN_EXPIRE_MINUTES))
    return {"access_token": token, "token_type": "bearer"}

@app.get("/users/me/", response_model=models.User)
async def read_users_me(current_user: models.User = Depends(auth.get_current_active_user)):
    return {"email": current_user.email, "full_name": current_user.full_name, "is_active": current_user.is_active, "mana": current_user.mana, "_id": current_user.id}

@app.get("/users/", response_model=List[models.User])
async def read_users(current_user: models.User = Depends(auth.get_current_active_user), database = Depends(get_database)):
    users = []
    async for u in database.users.find({}).sort("full_name", 1).collation(spanish_collation):
        users.append({"email": u["email"], "full_name": u.get("full_name"), "is_active": u.get("is_active", True), "mana": u.get("mana", 0), "_id": str(u["_id"])})
    return users

# ---- Project endpoints ----

@app.get("/projects/", response_model=List[models.Project])
async def read_user_projects(current_user: models.User = Depends(auth.get_current_active_user), database = Depends(get_database)):
    pids = await database.groups.distinct("project_id", {"members.user_id": current_user.id})
    valid = [ObjectId(pid) for pid in pids if ObjectId.is_valid(pid)]
    projects = []
    async for p in database.projects.find({"_id": {"$in": valid}} if valid else {}).sort("name", 1).collation(spanish_collation):
        p["_id"] = str(p["_id"])
        serialize_datetimes(p, ["created_at"])
        projects.append(p)
    return projects

@app.post("/projects/", response_model=models.Project, status_code=status.HTTP_201_CREATED)
async def create_project(project: models.ProjectCreate, current_user: models.User = Depends(auth.get_current_active_user), database = Depends(get_database)):
    pd = project.dict()
    pd["created_by"] = current_user.id
    pd["created_at"] = datetime.utcnow()
    r = await database.projects.insert_one(pd)
    pd["_id"] = str(r.inserted_id)
    await database.groups.insert_one({
        "project_id": pd["_id"],
        "name": f"{pd['name']} - Principal",
        "description": f"Grupo principal del proyecto {pd['name']}",
        "members": [{"user_id": current_user.id, "role": "admin"}],
        "created_at": datetime.utcnow()
    })
    serialize_datetimes(pd, ["created_at"])
    return pd

@app.get("/projects/{project_id}", response_model=models.Project)
async def read_project(project_id: str, current_user: models.User = Depends(auth.get_current_active_user), database = Depends(get_database)):
    p = await get_project_or_404(project_id, database)
    if not await is_project_member(project_id, current_user.id, database) and p["created_by"] != current_user.id:
        raise HTTPException(403, "Not a member of this project")
    serialize_datetimes(p, ["created_at"])
    return p

@app.put("/projects/{project_id}", response_model=models.Project)
async def update_project(project_id: str, update: models.ProjectCreate, current_user: models.User = Depends(auth.get_current_active_user), database = Depends(get_database)):
    if not await is_project_admin(project_id, current_user.id, database):
        raise HTTPException(403, "Not authorized")
    await get_project_or_404(project_id, database)
    await database.projects.update_one({"_id": ObjectId(project_id)}, {"$set": update.dict(exclude_unset=True)})
    p = await database.projects.find_one({"_id": ObjectId(project_id)})
    p["_id"] = str(p["_id"])
    serialize_datetimes(p, ["created_at"])
    return p

@app.delete("/projects/{project_id}")
async def delete_project(project_id: str, current_user: models.User = Depends(auth.get_current_active_user), database = Depends(get_database)):
    if not await is_project_admin(project_id, current_user.id, database):
        raise HTTPException(403, "Not authorized")
    await get_project_or_404(project_id, database)
    oid = ObjectId(project_id)
    await database.projects.delete_one({"_id": oid})
    await database.groups.delete_many({"project_id": project_id})
    await database.tasks.delete_many({"project_id": project_id})
    await database.objectives.delete_many({"project_id": project_id})
    return {"message": "Project deleted"}

# ---- Group endpoints (project-scoped) ----

@app.get("/projects/{project_id}/groups/", response_model=List[models.Group])
async def read_project_groups(project_id: str, current_user: models.User = Depends(auth.get_current_active_user), database = Depends(get_database)):
    if not await is_project_member(project_id, current_user.id, database):
        raise HTTPException(403, "Not a member")
    groups = []
    async for g in database.groups.find({"project_id": project_id}).sort("name", 1).collation(spanish_collation):
        g["_id"] = str(g["_id"])
        serialize_datetimes(g, ["created_at"])
        groups.append(g)
    return groups

@app.post("/projects/{project_id}/groups/", response_model=models.Group, status_code=status.HTTP_201_CREATED)
async def create_project_group(project_id: str, group: models.GroupCreate, current_user: models.User = Depends(auth.get_current_active_user), database = Depends(get_database)):
    if not await is_project_admin(project_id, current_user.id, database):
        raise HTTPException(403, "Not authorized")
    await get_project_or_404(project_id, database)
    gd = group.dict()
    gd["project_id"] = project_id
    gd["members"] = [{"user_id": current_user.id, "role": "admin"}]
    gd["created_at"] = datetime.utcnow()
    r = await database.groups.insert_one(gd)
    gd["_id"] = str(r.inserted_id)
    serialize_datetimes(gd, ["created_at"])
    return gd

@app.put("/projects/{project_id}/groups/{group_id}", response_model=models.Group)
async def update_project_group(project_id: str, group_id: str, update: models.GroupCreate, current_user: models.User = Depends(auth.get_current_active_user), database = Depends(get_database)):
    if not await is_project_admin(project_id, current_user.id, database):
        raise HTTPException(403, "Not authorized")
    g = await database.groups.find_one({"_id": ObjectId(group_id), "project_id": project_id})
    if not g:
        raise HTTPException(404, "Group not found")
    d = update.dict(exclude_unset=True)
    d.pop("project_id", None)
    await database.groups.update_one({"_id": ObjectId(group_id)}, {"$set": d})
    g = await database.groups.find_one({"_id": ObjectId(group_id)})
    g["_id"] = str(g["_id"])
    serialize_datetimes(g, ["created_at"])
    return g

@app.delete("/projects/{project_id}/groups/{group_id}")
async def delete_project_group(project_id: str, group_id: str, current_user: models.User = Depends(auth.get_current_active_user), database = Depends(get_database)):
    if not await is_project_admin(project_id, current_user.id, database):
        raise HTTPException(403, "Not authorized")
    g = await database.groups.find_one({"_id": ObjectId(group_id), "project_id": project_id})
    if not g:
        raise HTTPException(404, "Group not found")
    await database.groups.delete_one({"_id": ObjectId(group_id)})
    return {"message": "Group deleted"}

@app.post("/projects/{project_id}/groups/{group_id}/members/")
async def add_member(project_id: str, group_id: str, body: dict, current_user: models.User = Depends(auth.get_current_active_user), database = Depends(get_database)):
    if not await is_project_admin(project_id, current_user.id, database):
        raise HTTPException(403, "Not authorized")
    g = await database.groups.find_one({"_id": ObjectId(group_id), "project_id": project_id})
    if not g:
        raise HTTPException(404, "Group not found")
    uid = body.get("user_id")
    role = body.get("role", "operator")
    if role not in ["admin", "supervisor", "operator", "visitor"]:
        raise HTTPException(400, "Invalid role")
    try:
        if not await database.users.find_one({"_id": ObjectId(uid)}):
            raise HTTPException(404, "User not found")
    except:
        raise HTTPException(400, "Invalid user ID")
    await database.groups.update_one({"_id": ObjectId(group_id)}, {"$pull": {"members": {"user_id": uid}}})
    await database.groups.update_one({"_id": ObjectId(group_id)}, {"$push": {"members": {"user_id": uid, "role": role}}})
    return {"message": "Member added", "user_id": uid, "role": role}

@app.put("/projects/{project_id}/groups/{group_id}/members/{user_id}")
async def update_member_role(project_id: str, group_id: str, user_id: str, body: dict, current_user: models.User = Depends(auth.get_current_active_user), database = Depends(get_database)):
    if not await is_project_admin(project_id, current_user.id, database):
        raise HTTPException(403, "Not authorized")
    g = await database.groups.find_one({"_id": ObjectId(group_id), "project_id": project_id})
    if not g:
        raise HTTPException(404, "Group not found")
    role = body.get("role", "operator")
    if role not in ["admin", "supervisor", "operator", "visitor"]:
        raise HTTPException(400, "Invalid role")
    r = await database.groups.update_one(
        {"_id": ObjectId(group_id), "members.user_id": user_id},
        {"$set": {"members.$.role": role}}
    )
    if r.modified_count == 0:
        raise HTTPException(404, "Member not found")
    return {"message": "Role updated", "role": role}

@app.delete("/projects/{project_id}/groups/{group_id}/members/{user_id}")
async def remove_member(project_id: str, group_id: str, user_id: str, current_user: models.User = Depends(auth.get_current_active_user), database = Depends(get_database)):
    if not await is_project_admin(project_id, current_user.id, database):
        raise HTTPException(403, "Not authorized")
    g = await database.groups.find_one({"_id": ObjectId(group_id), "project_id": project_id})
    if not g:
        raise HTTPException(404, "Group not found")
    m = next((x for x in g.get("members", []) if x["user_id"] == user_id), None)
    if not m:
        raise HTTPException(404, "Member not found")
    if m["role"] == "admin":
        raise HTTPException(400, "Cannot remove an admin. Change role first.")
    await database.groups.update_one({"_id": ObjectId(group_id)}, {"$pull": {"members": {"user_id": user_id}}})
    return {"message": "Member removed"}

# ---- Task endpoints (project-scoped) ----

@app.get("/projects/{project_id}/tasks/", response_model=List[models.Task])
async def read_project_tasks(project_id: str, skip: int = 0, limit: int = 100, current_user: models.User = Depends(auth.get_current_active_user), database = Depends(get_database)):
    if not await is_project_member(project_id, current_user.id, database):
        raise HTTPException(403, "Not a member")
    tasks = []
    async for t in database.tasks.find({"project_id": project_id}).sort("title", 1).collation(spanish_collation).skip(skip).limit(limit):
        t["_id"] = str(t["_id"])
        serialize_datetimes(t, ["created_at", "updated_at", "due_date"])
        tasks.append(t)
    return tasks

@app.post("/projects/{project_id}/tasks/", response_model=models.Task, status_code=status.HTTP_201_CREATED)
async def create_project_task(project_id: str, task: models.TaskCreate, current_user: models.User = Depends(auth.get_current_active_user), database = Depends(get_database)):
    if not await is_project_member(project_id, current_user.id, database):
        raise HTTPException(403, "Not a member")
    await get_project_or_404(project_id, database)
    td = task.dict()
    td["project_id"] = project_id
    td["created_by"] = current_user.id
    td["created_at"] = datetime.utcnow()
    td["updated_at"] = datetime.utcnow()
    r = await database.tasks.insert_one(td)
    td["_id"] = str(r.inserted_id)
    serialize_datetimes(td, ["created_at", "updated_at", "due_date"])
    return td

@app.put("/projects/{project_id}/tasks/{task_id}", response_model=models.Task)
async def update_project_task(project_id: str, task_id: str, update: models.TaskCreate, current_user: models.User = Depends(auth.get_current_active_user), database = Depends(get_database)):
    if not await is_project_member(project_id, current_user.id, database):
        raise HTTPException(403, "Not a member")
    t = await database.tasks.find_one({"_id": ObjectId(task_id), "project_id": project_id})
    if not t:
        raise HTTPException(404, "Task not found")
    if t["assigned_to"] != current_user.id and t["created_by"] != current_user.id:
        raise HTTPException(403, "Not authorized")
    d = update.dict(exclude_unset=True)
    d["updated_at"] = datetime.utcnow()
    await database.tasks.update_one({"_id": ObjectId(task_id)}, {"$set": d})
    t = await database.tasks.find_one({"_id": ObjectId(task_id)})
    t["_id"] = str(t["_id"])
    serialize_datetimes(t, ["created_at", "updated_at", "due_date"])
    return t

@app.put("/projects/{project_id}/tasks/{task_id}/complete", response_model=models.Task)
async def complete_project_task(project_id: str, task_id: str, current_user: models.User = Depends(auth.get_current_active_user), database = Depends(get_database)):
    if not await is_project_member(project_id, current_user.id, database):
        raise HTTPException(403, "Not a member")
    t = await database.tasks.find_one({"_id": ObjectId(task_id), "project_id": project_id})
    if not t:
        raise HTTPException(404, "Task not found")
    if t["assigned_to"] != current_user.id and t["created_by"] != current_user.id:
        raise HTTPException(403, "Not authorized")
    await database.tasks.update_one({"_id": ObjectId(task_id)}, {"$set": {"is_completed": True, "updated_at": datetime.utcnow()}})
    await database.users.update_one({"_id": ObjectId(current_user.id)}, {"$inc": {"mana": t.get("mana_reward", 10)}})
    t = await database.tasks.find_one({"_id": ObjectId(task_id)})
    t["_id"] = str(t["_id"])
    serialize_datetimes(t, ["created_at", "updated_at", "due_date"])
    return t

@app.delete("/projects/{project_id}/tasks/{task_id}")
async def delete_project_task(project_id: str, task_id: str, current_user: models.User = Depends(auth.get_current_active_user), database = Depends(get_database)):
    if not await is_project_member(project_id, current_user.id, database):
        raise HTTPException(403, "Not a member")
    t = await database.tasks.find_one({"_id": ObjectId(task_id), "project_id": project_id})
    if not t:
        raise HTTPException(404, "Task not found")
    if t["assigned_to"] != current_user.id and t["created_by"] != current_user.id:
        raise HTTPException(403, "Not authorized")
    await database.tasks.delete_one({"_id": ObjectId(task_id)})
    return {"message": "Task deleted"}

# ---- Objective endpoints (project-scoped) ----

@app.get("/projects/{project_id}/objectives/", response_model=List[models.Objective])
async def read_project_objectives(project_id: str, current_user: models.User = Depends(auth.get_current_active_user), database = Depends(get_database)):
    if not await is_project_member(project_id, current_user.id, database):
        raise HTTPException(403, "Not a member")
    objs = []
    async for o in database.objectives.find({"project_id": project_id}).sort("title", 1).collation(spanish_collation):
        o["_id"] = str(o["_id"])
        serialize_datetimes(o, ["created_at"])
        objs.append(o)
    return objs

@app.post("/projects/{project_id}/objectives/", response_model=models.Objective, status_code=status.HTTP_201_CREATED)
async def create_project_objective(project_id: str, obj: models.ObjectiveCreate, current_user: models.User = Depends(auth.get_current_active_user), database = Depends(get_database)):
    if not await is_project_member(project_id, current_user.id, database):
        raise HTTPException(403, "Not a member")
    await get_project_or_404(project_id, database)
    od = obj.dict()
    od["project_id"] = project_id
    od["user_id"] = current_user.id
    od["created_at"] = datetime.utcnow()
    od["is_completed"] = False
    r = await database.objectives.insert_one(od)
    od["_id"] = str(r.inserted_id)
    serialize_datetimes(od, ["created_at"])
    return od

@app.put("/projects/{project_id}/objectives/{objective_id}/complete", response_model=models.Objective)
async def complete_project_objective(project_id: str, objective_id: str, current_user: models.User = Depends(auth.get_current_active_user), database = Depends(get_database)):
    if not await is_project_member(project_id, current_user.id, database):
        raise HTTPException(403, "Not a member")
    o = await database.objectives.find_one({"_id": ObjectId(objective_id), "project_id": project_id, "user_id": current_user.id})
    if not o:
        raise HTTPException(404, "Objective not found")
    await database.objectives.update_one({"_id": ObjectId(objective_id)}, {"$set": {"is_completed": True, "updated_at": datetime.utcnow()}})
    await database.users.update_one({"_id": ObjectId(current_user.id)}, {"$inc": {"mana": o.get("mana_reward", 50)}})
    o = await database.objectives.find_one({"_id": ObjectId(objective_id)})
    o["_id"] = str(o["_id"])
    serialize_datetimes(o, ["created_at"])
    return o

@app.put("/projects/{project_id}/objectives/{objective_id}", response_model=models.Objective)
async def update_project_objective(project_id: str, objective_id: str, update: models.ObjectiveCreate, current_user: models.User = Depends(auth.get_current_active_user), database = Depends(get_database)):
    if not await is_project_member(project_id, current_user.id, database):
        raise HTTPException(403, "Not a member")
    o = await database.objectives.find_one({"_id": ObjectId(objective_id), "project_id": project_id, "user_id": current_user.id})
    if not o:
        raise HTTPException(404, "Objective not found")
    await database.objectives.update_one({"_id": ObjectId(objective_id)}, {"$set": update.dict(exclude_unset=True)})
    o = await database.objectives.find_one({"_id": ObjectId(objective_id)})
    o["_id"] = str(o["_id"])
    serialize_datetimes(o, ["created_at"])
    return o

@app.delete("/projects/{project_id}/objectives/{objective_id}")
async def delete_project_objective(project_id: str, objective_id: str, current_user: models.User = Depends(auth.get_current_active_user), database = Depends(get_database)):
    if not await is_project_member(project_id, current_user.id, database):
        raise HTTPException(403, "Not a member")
    o = await database.objectives.find_one({"_id": ObjectId(objective_id), "project_id": project_id, "user_id": current_user.id})
    if not o:
        raise HTTPException(404, "Objective not found")
    await database.objectives.delete_one({"_id": ObjectId(objective_id)})
    return {"message": "Objective deleted"}

# ---- Habit endpoints (personal, unchanged) ----

@app.post("/habits/", response_model=models.Habit, status_code=status.HTTP_201_CREATED)
async def create_habit(habit: models.HabitCreate, current_user: models.User = Depends(auth.get_current_active_user), database = Depends(get_database)):
    hd = habit.dict()
    hd["user_id"] = current_user.id
    hd["created_at"] = datetime.utcnow()
    hd["streak"] = 0
    r = await database.habits.insert_one(hd)
    hd["_id"] = str(r.inserted_id)
    return hd

@app.get("/habits/")
async def read_user_habits(current_user: models.User = Depends(auth.get_current_active_user), database = Depends(get_database)):
    habits = []
    async for h in database.habits.find({"user_id": current_user.id}).sort("name", 1).collation(spanish_collation):
        h["_id"] = str(h["_id"])
        serialize_datetimes(h, ["created_at", "last_completed"])
        habits.append(h)
    return habits

@app.put("/habits/{habit_id}/complete", response_model=models.Habit)
async def complete_habit(habit_id: str, current_user: models.User = Depends(auth.get_current_active_user), database = Depends(get_database)):
    h = await database.habits.find_one({"_id": ObjectId(habit_id), "user_id": current_user.id})
    if not h:
        raise HTTPException(404, "Habit not found")
    now = datetime.utcnow()
    last = h.get("last_completed")
    streak = h.get("streak", 0)
    if last and (now - last).days <= 1:
        streak += 1
    else:
        streak = 1
    await database.habits.update_one({"_id": ObjectId(habit_id)}, {"$set": {"last_completed": now, "streak": streak, "updated_at": now}})
    await database.users.update_one({"_id": ObjectId(current_user.id)}, {"$inc": {"mana": h.get("mana_reward", 5)}})
    h = await database.habits.find_one({"_id": ObjectId(habit_id)})
    h["_id"] = str(h["_id"])
    serialize_datetimes(h, ["created_at", "last_completed"])
    return h

@app.put("/habits/{habit_id}", response_model=models.Habit)
async def update_habit(habit_id: str, update: models.HabitCreate, current_user: models.User = Depends(auth.get_current_active_user), database = Depends(get_database)):
    h = await database.habits.find_one({"_id": ObjectId(habit_id), "user_id": current_user.id})
    if not h:
        raise HTTPException(404, "Habit not found")
    await database.habits.update_one({"_id": ObjectId(habit_id)}, {"$set": update.dict(exclude_unset=True)})
    h = await database.habits.find_one({"_id": ObjectId(habit_id)})
    h["_id"] = str(h["_id"])
    serialize_datetimes(h, ["created_at", "last_completed"])
    return h

@app.delete("/habits/{habit_id}")
async def delete_habit(habit_id: str, current_user: models.User = Depends(auth.get_current_active_user), database = Depends(get_database)):
    h = await database.habits.find_one({"_id": ObjectId(habit_id), "user_id": current_user.id})
    if not h:
        raise HTTPException(404, "Habit not found")
    await database.habits.delete_one({"_id": ObjectId(habit_id)})
    return {"message": "Habit deleted"}

# ---- SPA serving ----

frontend_path = os.path.join(os.path.dirname(__file__), "../../frontend/build/web")
frontend_index = os.path.join(frontend_path, "index.html")

if os.path.exists(frontend_path):
    app.mount("/assets", StaticFiles(directory=os.path.join(frontend_path, "assets")), name="assets")
    app.mount("/canvaskit", StaticFiles(directory=os.path.join(frontend_path, "canvaskit")), name="canvaskit")

    @app.get("/{full_path:path}")
    async def serve_frontend(full_path: str):
        fp = os.path.join(frontend_path, full_path)
        if os.path.isfile(fp):
            return FileResponse(fp)
        return FileResponse(frontend_index)

if __name__ == "__main__":
    import uvicorn
    uvicorn.run(app, host="0.0.0.0", port=8000)
