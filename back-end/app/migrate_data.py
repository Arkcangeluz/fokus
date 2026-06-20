"""
One-time migration: move backlog_items into tasks collection.
Run: python -m app.migrate_data
"""
import asyncio
from motor.motor_asyncio import AsyncIOMotorClient
from .config import settings

client = AsyncIOMotorClient(settings.MONGO_URI)
db = client[settings.DB_NAME]


async def migrate():
    backlog_col = db.backlog_items
    tasks_col = db.tasks
    columns_col = db.columns

    count = await backlog_col.count_documents({})
    print(f"Found {count} backlog items to migrate")

    async for item in backlog_col.find():
        # Find or create a "Backlog" column for this workspace
        col = await columns_col.find_one(
            {"workspace_id": item["workspace_id"], "is_backlog": True}
        )
        if not col:
            col = await columns_col.find_one(
                {"workspace_id": item["workspace_id"], "name": {"$regex": "backlog", "$options": "i"}}
            )
        if not col:
            # Create backlog column
            from datetime import datetime
            r = await columns_col.insert_one({
                "name": "Backlog",
                "category": "backlog",
                "position": 0,
                "wip_limit": None,
                "entry_criteria": None,
                "exit_criteria": None,
                "is_backlog": True,
                "workspace_id": item["workspace_id"],
                "project_id": item.get("project_id"),
                "created_at": datetime.utcnow(),
            })
            col = await columns_col.find_one({"_id": r.inserted_id})
            print(f"  Created Backlog column for workspace {item['workspace_id']}")

        col_id = str(col["_id"])
        status_map = {
            "open": "backlog",
            "refined": "todo",
            "committed": "in_progress",
            "done": "done",
        }

        task = {
            "title": item["title"],
            "description": item.get("description"),
            "priority": "medium",
            "service_class": "standard",
            "status": status_map.get(item.get("status", "open"), "backlog"),
            "position": item.get("position", 0),
            "column_id": col_id,
            "project_id": item.get("project_id"),
            "workspace_id": item["workspace_id"],
            "created_by": item.get("created_by"),
            "assigned_to": item.get("assignee_id"),
            "is_completed": item.get("status") == "done",
            "labels": [],
            "created_at": item.get("created_at"),
            "updated_at": item.get("updated_at") or item.get("created_at"),
        }
        # Remove None project_id so tasks without project still appear
        if not task["project_id"]:
            del task["project_id"]

        await tasks_col.insert_one(task)
        await backlog_col.delete_one({"_id": item["_id"]})
        print(f"  Migrated: {item['title'][:50]}")

    remaining = await backlog_col.count_documents({})
    print(f"\nDone. {remaining} items remaining in backlog_items (should be 0).")


if __name__ == "__main__":
    asyncio.run(migrate())
