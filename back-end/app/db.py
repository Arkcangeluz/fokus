from motor.motor_asyncio import AsyncIOMotorClient
from pymongo.collation import Collation, CollationStrength
from .config import settings

client = AsyncIOMotorClient(settings.MONGO_URI)
db = client[settings.DB_NAME]


def get_database():
    return db


spanish_collation = Collation(locale="es", strength=CollationStrength.SECONDARY)
