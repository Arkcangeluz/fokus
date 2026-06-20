from ..config import settings

SENDGRID_CONFIG = {
    "api_key": settings.SENDGRID_API_KEY,
}


async def send_email(to: str, subject: str, body: str):
    if not settings.SENDGRID_API_KEY:
        return
    import httpx

    async with httpx.AsyncClient() as client:
        await client.post(
            "https://api.sendgrid.com/v3/mail/send",
            headers={
                "Authorization": f"Bearer {settings.SENDGRID_API_KEY}",
                "Content-Type": "application/json",
            },
            json={
                "personalizations": [{"to": [{"email": to}]}],
                "from": {"email": "noreply@fokus.app"},
                "subject": subject,
                "content": [{"type": "text/html", "value": body}],
            },
        )
