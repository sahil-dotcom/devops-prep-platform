# Throwaway stand-in for the Example App, only for offline timing.
import os, psycopg
from flask import Flask, jsonify, request
app = Flask(__name__)
def db(): return psycopg.connect(os.environ["DATABASE_URL"])
@app.get("/health")
def health(): return "ok"
@app.get("/items")
def items():
    with db() as c:
        c.execute("create table if not exists items(name text)")
        return jsonify([r[0] for r in c.execute("select name from items")])
@app.post("/items")
def add():
    with db() as c:
        c.execute("create table if not exists items(name text)")
        c.execute("insert into items values (%s)", (request.json["name"],))
    return "", 201
