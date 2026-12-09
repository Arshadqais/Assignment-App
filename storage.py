"""SQLite persistence for core records, retaining nested payload compatibility."""

import json
import sqlite3
from contextlib import closing
from pathlib import Path


SCHEMA = """
CREATE TABLE IF NOT EXISTS users (id TEXT PRIMARY KEY, payload TEXT NOT NULL);
CREATE TABLE IF NOT EXISTS classes (
    id TEXT PRIMARY KEY, owner TEXT REFERENCES users(id), payload TEXT NOT NULL
);
CREATE TABLE IF NOT EXISTS memberships (
    id INTEGER PRIMARY KEY, class_id TEXT REFERENCES classes(id),
    student_id TEXT REFERENCES users(id), payload TEXT NOT NULL
);
CREATE TABLE IF NOT EXISTS assignments (
    id TEXT PRIMARY KEY, class_id TEXT REFERENCES classes(id), payload TEXT NOT NULL
);
CREATE TABLE IF NOT EXISTS submissions (
    id TEXT PRIMARY KEY, assignment_id TEXT REFERENCES assignments(id),
    student_id TEXT REFERENCES users(id), payload TEXT NOT NULL
);
CREATE TABLE IF NOT EXISTS attachments (
    id TEXT PRIMARY KEY, owner TEXT REFERENCES users(id),
    assignment_id TEXT REFERENCES assignments(id),
    submission_id TEXT REFERENCES submissions(id), payload TEXT NOT NULL
);
CREATE TABLE IF NOT EXISTS sessions (
    id TEXT PRIMARY KEY, user_id TEXT REFERENCES users(id), payload TEXT NOT NULL
);
CREATE TABLE IF NOT EXISTS settings (id TEXT PRIMARY KEY, payload TEXT NOT NULL);
CREATE UNIQUE INDEX IF NOT EXISTS unique_membership ON memberships(class_id, student_id);
CREATE UNIQUE INDEX IF NOT EXISTS unique_submission ON submissions(assignment_id, student_id);
CREATE INDEX IF NOT EXISTS assignments_by_class ON assignments(class_id);
CREATE INDEX IF NOT EXISTS attachments_by_submission ON attachments(submission_id);
"""

LISTS = ("users", "classes", "memberships", "assignments", "submissions")
MAPS = ("attachments", "sessions")


def database_path(json_path):
    return json_path.with_suffix(".sqlite3")


def connection(database):
    db = sqlite3.connect(database, timeout=10)
    db.execute("PRAGMA foreign_keys = ON")
    db.executescript(SCHEMA)
    return db


def read(database):
    with closing(connection(database)) as db:
        with db:
            db.execute("BEGIN")
            state = {key: json.loads(value) for key, value in db.execute("SELECT id, payload FROM settings")}
            for table in LISTS:
                state[table] = [json.loads(value) for (value,) in db.execute(
                    f"SELECT payload FROM {table} ORDER BY rowid"
                )]
            for table in MAPS:
                state[table] = {key: json.loads(value) for key, value in db.execute(
                    f"SELECT id, payload FROM {table} ORDER BY rowid"
                )}
    return state


def write(database, state):
    database.parent.mkdir(parents=True, exist_ok=True)
    lists = {table: state.get(table, []) for table in LISTS}
    ids = {table: {row.get("id") for row in lists[table]} for table in LISTS if table != "memberships"}

    def foreign(value, table):
        # Keep legacy payloads intact even when older versions omitted linked records.
        return value if value in ids[table] else None

    def payload(row):
        return json.dumps(row, ensure_ascii=False)

    def records(table):
        for index, row in enumerate(lists[table]):
            identifier = row.get("id") or f"legacy-{table}-{index}"
            yield identifier, row

    with closing(connection(database)) as db:
        with db:
            for table in (*reversed(MAPS), *reversed(LISTS), "settings"):
                db.execute(f"DELETE FROM {table}")
            db.executemany("INSERT INTO users VALUES (?, ?)",
                           ((key, payload(row)) for key, row in records("users")))
            db.executemany("INSERT INTO classes VALUES (?, ?, ?)", (
                (key, foreign(row.get("teacher"), "users"), payload(row))
                for key, row in records("classes")
            ))
            seen = set()
            for index, row in enumerate(lists["memberships"]):
                room = foreign(row.get("class_id"), "classes")
                student = foreign(row.get("student"), "users")
                pair = (room, student)
                # Preserve duplicates from a legacy export without indexing them as active links.
                db.execute("INSERT INTO memberships VALUES (?, ?, ?, ?)",
                           (index, room, student if pair not in seen else None, payload(row)))
                seen.add(pair)
            db.executemany("INSERT INTO assignments VALUES (?, ?, ?)", (
                (key, foreign(row.get("class_id"), "classes"), payload(row))
                for key, row in records("assignments")
            ))
            seen.clear()
            for key, row in records("submissions"):
                assignment = foreign(row.get("assignment"), "assignments")
                student = foreign(row.get("student_id"), "users")
                pair = (assignment, student)
                db.execute("INSERT INTO submissions VALUES (?, ?, ?, ?)",
                           (key, assignment, student if pair not in seen else None, payload(row)))
                seen.add(pair)
            db.executemany("INSERT INTO attachments VALUES (?, ?, ?, ?, ?)", (
                (key, foreign(row.get("owner"), "users"), foreign(row.get("assignment"), "assignments"),
                 foreign(row.get("submission"), "submissions"), payload(row))
                for key, row in state.get("attachments", {}).items()
            ))
            db.executemany("INSERT INTO sessions VALUES (?, ?, ?)", (
                (key, foreign(row.get("user"), "users"), payload(row))
                for key, row in state.get("sessions", {}).items()
            ))
            db.executemany("INSERT INTO settings VALUES (?, ?)", (
                (key, payload(value)) for key, value in state.items() if key not in (*LISTS, *MAPS)
            ))


def migrate(source):
    source = Path(source)
    target = database_path(source)
    if target.exists():
        raise FileExistsError(f"SQLite already exists at {target}")
    with source.open("rb") as stream:
        raw = stream.read()
    state = json.loads(raw)
    if not isinstance(state, dict):
        raise ValueError("Expected a JSON data store object.")
    backup = source.with_suffix(".json.bak")
    if backup.exists() and backup.read_bytes() != raw:
        raise FileExistsError(f"A different backup already exists at {backup}")
    if not backup.exists():
        with backup.open("xb") as stream:
            stream.write(raw)
    temporary = target.with_suffix(".sqlite3.migrating")
    try:
        with temporary.open("xb"):
            pass
    except FileExistsError as error:
        raise FileExistsError(f"Resolve the previous migration file at {temporary}") from error
    try:
        write(temporary, state)
        restored = read(temporary)
        if any(restored.get(key) != value for key, value in state.items()):
            raise ValueError("Migration validation returned different data.")
        # Create the final path without overwriting an existing database.
        target.hardlink_to(temporary)
    finally:
        temporary.unlink(missing_ok=True)
    return target, backup
