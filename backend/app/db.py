from motor.motor_asyncio import AsyncIOMotorClient
from pymongo.collation import Collation, CollationStrength
import os
from dotenv import load_dotenv

load_dotenv()

MONGO_URI = os.getenv("MONGO_URI", "mongodb://localhost:27017")
client = AsyncIOMotorClient(MONGO_URI)
db = client.fokus  # database name

def get_database():
    return db

# Spanish collation for proper sorting and searching with accents and ñ
# strength=2: case and accent insensitive
spanish_collation = Collation(locale="es", strength=CollationStrength.SECONDARY)