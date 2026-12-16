"""The Example App with a 16 MB lookup cache that every worker builds when it boots, standing in for a loaded catalogue or model."""
from app import app  # noqa: F401  gunicorn serves wsgi:app

CACHE = b"x" * (16 * 1024 * 1024)
