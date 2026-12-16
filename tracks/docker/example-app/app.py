"""The Example App: a small items service with Postgres.

Configured only through the environment:
  DATABASE_URL  a Postgres URL, e.g. postgresql://postgres:pw@db/postgres. Required: the app exits at startup without it.
                The database is not touched until /items is called, so /health works before Postgres is up.
  PORT          gunicorn binds 0.0.0.0:$PORT when it is set (gunicorn's own default), else 127.0.0.1:8000.

Run it with: gunicorn app:app
"""
import os
import sys

import psycopg
from flask import Flask, jsonify, request

DATABASE_URL = os.environ.get("DATABASE_URL")
if not DATABASE_URL:
    sys.exit("DATABASE_URL is not set")

app = Flask(__name__)


def db():
    conn = psycopg.connect(DATABASE_URL)
    conn.execute("create table if not exists items (id serial primary key, name text not null)")
    return conn


@app.get("/health")
def health():
    return "ok"


@app.get("/items")
def list_items():
    with db() as conn:
        rows = conn.execute("select id, name from items order by id").fetchall()
    return jsonify([{"id": i, "name": n} for i, n in rows])


@app.post("/items")
def add_item():
    name = (request.get_json(silent=True) or {}).get("name")
    if not isinstance(name, str) or not name.strip():
        return jsonify(error='send JSON like {"name": "..."}'), 400
    with db() as conn:
        (item_id,) = conn.execute("insert into items (name) values (%s) returning id", (name,)).fetchone()
    return jsonify(id=item_id, name=name), 201
