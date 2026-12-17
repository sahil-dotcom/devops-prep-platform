import { mkdirSync } from 'node:fs'
import { dirname } from 'node:path'
import { DatabaseSync } from 'node:sqlite'

// Append-only: each entry runs once, tracked by PRAGMA user_version. Never edit a shipped entry.
const migrations = [
  `create table attempts (
     id integer primary key,
     lab_id text not null,
     state text not null,          -- Starting | Active | Passed | Gave up
     started_at text not null,
     ended_at text
   )`,
  `create table file_copies (
     id integer primary key,
     attempt_id integer not null references attempts(id),
     taken_at text not null,
     files text not null           -- JSON {path: content} of the editor files in /lab
   )`,
  `alter table attempts add column reset_count integer not null default 0`,
  `alter table attempts add column hints_used integer not null default 0;   -- hints revealed, always the first N in lab.yaml order
   alter table attempts add column active_seconds integer not null default 0`,
  // File copies taken before reset_at are not restored. (A trailing -- comment here would break the stored table definition.)
  `alter table attempts add column reset_at text`,
  // ticks: JSON array of Key point indexes. score: ticks ÷ Key points, 0 for a reveal without answering. seconds: time spent.
  `create table interview_answers (
     id integer primary key,
     question_id text not null,
     answer text not null,
     ticks text not null,
     score real not null,
     answered_at text not null,
     seconds integer not null
   )`,
  // One row, made with the file: AttemptIds are <install id>-<attempt row id>, so a deleted progress file never reuses an old state key or tag.
  `create table install (id text not null);
   insert into install (id) values (lower(hex(randomblob(4))))`,
  // The last teardown's log when it failed; null when it succeeded or never ran. Never changes the Attempt's state.
  `alter table attempts add column teardown_log text`,
  // 1 after the Terraform Track page created the state bucket, 0 after it deleted it. The page reads this, never AWS.
  `alter table install add column state_bucket integer not null default 0`,
]

export function openDb(path: string) {
  mkdirSync(dirname(path), { recursive: true })
  const db = new DatabaseSync(path)
  const { user_version } = db.prepare('pragma user_version').get() as { user_version: number }
  // Each entry and its version bump in one transaction: a half-applied entry would fail on every later start ("duplicate column").
  for (let v = user_version; v < migrations.length; v++) {
    db.exec('begin')
    try {
      db.exec(migrations[v])
      db.exec(`pragma user_version = ${v + 1}`)
      db.exec('commit')
    } catch (e) { db.exec('rollback'); throw e }
  }
  return db
}
export type Db = ReturnType<typeof openDb>
