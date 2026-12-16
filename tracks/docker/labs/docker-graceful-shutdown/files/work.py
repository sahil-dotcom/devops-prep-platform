"""The Example App plus /work, a request that takes 2 s, standing in for a slow report or upload."""
import time

from app import app


@app.get("/work")
def work():
    time.sleep(2)
    return "done\n"
