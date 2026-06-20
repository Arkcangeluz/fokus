from ..config import settings

STRIPE_CONFIG = {
    "secret_key": settings.STRIPE_SECRET_KEY,
    "webhook_secret": settings.STRIPE_WEBHOOK_SECRET,
}
