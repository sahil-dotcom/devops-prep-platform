// The learning path is derived from raw Attempt rows, so these tests write rows directly instead of running sandboxes.
// The real pass through Check is covered in attempts.test.ts ("after Passed: ... Next up moves on").
import { test, type TestContext } from 'node:test'
import assert from 'node:assert/strict'
import { DatabaseSync } from 'node:sqlite'
import { cpSync, mkdtempSync, rmSync, writeFileSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { join } from 'node:path'
import { fixturesDir, markVerified, testApp } from './test-helpers.ts'
import { buildApp } from './app.ts'

type Path = { nextUp: { id: string } | null; review: { id: string; reason: string }[]; levels: { level: string; complete: boolean; labs: { id: string; passed: boolean; attempts: number; bestSeconds: number | null }[] }[] }

/** The fixtures with a track.yaml listing two Labs first; the other beginner fixtures follow by id. */
async function setup(t: TestContext) {
  const contentDir = mkdtempSync(join(tmpdir(), 'dip-content-'))
  t.after(() => rmSync(contentDir, { recursive: true, force: true }))
  cpSync(fixturesDir, contentDir, { recursive: true })
  writeFileSync(join(contentDir, 'docker', 'track.yaml'), 'title: Docker\nlabs: [fixture-setup-slow, fixture-basic, no-such-lab]\n')
  const env = await testApp(t, { contentDir })
  const db = new DatabaseSync(env.dbPath)
  t.after(() => db.close())
  const attempt = (lab: string, state: string, activeSeconds = 0, hints = 0) =>
    db.prepare(`insert into attempts (lab_id, state, started_at, active_seconds, hints_used) values (?, ?, '2026-12-13T00:00:00Z', ?, ?)`).run(lab, state, activeSeconds, hints)
  const path = async (app: Pick<typeof env.app, 'inject'> = env.app) => (await app.inject('/api/tracks/docker')).json() as Path
  return { ...env, attempt, path }
}
const beginner = (p: Path) => p.levels.find((l) => l.level === 'beginner')!
const beginnerIds = ['fixture-setup-slow', 'fixture-basic', 'fixture-check-silent', 'fixture-check-slow', 'fixture-setup-fails']

test('the Track lists its Levels in order with visible Labs in content order, nothing passed yet', async (t) => {
  const { app, path } = await setup(t)
  assert.deepEqual((await app.inject('/api/tracks')).json(), [{ id: 'docker', title: 'Docker' }])
  assert.equal((await app.inject('/api/tracks/nope')).statusCode, 404)
  const p = await path()
  assert.deepEqual(p.levels.map((l) => [l.level, l.complete, l.labs.length]), [['beginner', false, 5], ['intermediate', false, 0], ['senior', false, 0]])
  assert.deepEqual(beginner(p).labs.map((l) => l.id), beginnerIds, 'track.yaml order, then unlisted Labs by id; the invalid fixture is not there')
  assert.deepEqual(beginner(p).labs[0], { id: 'fixture-setup-slow', title: 'Fixture: setup times out', kind: 'lab', passed: false, attempts: 0, bestSeconds: null, review: null })
  assert.equal(p.nextUp?.id, 'fixture-setup-slow')
  assert.deepEqual(p.review, [])
})

test('stats come from the Attempts; Next up advances on a pass, and a later Gave up does not undo it', async (t) => {
  const { attempt, path } = await setup(t)
  attempt('fixture-setup-slow', 'Gave up', 50)
  assert.deepEqual(beginner(await path()).labs[0], { id: 'fixture-setup-slow', title: 'Fixture: setup times out', kind: 'lab', passed: false, attempts: 1, bestSeconds: null, review: 'gave-up' })
  assert.equal((await path()).nextUp?.id, 'fixture-setup-slow', 'giving up is not passing')

  attempt('fixture-setup-slow', 'Passed', 300)
  attempt('fixture-setup-slow', 'Passed', 200)
  attempt('fixture-setup-slow', 'Gave up', 10)
  const lab = beginner(await path()).labs[0]
  assert.deepEqual([lab.passed, lab.attempts, lab.bestSeconds], [true, 4, 200], 'passed stays passed; best time is the fastest pass')
  assert.equal((await path()).nextUp?.id, 'fixture-basic')
})

test('a completed Level becomes incomplete again when a new Lab in it verifies', async (t) => {
  const { app, dbPath, instance, contentDir, attempt, path } = await setup(t)
  for (const id of beginnerIds.filter((id) => id !== 'fixture-basic')) attempt(id, 'Passed', 60)
  await app.close()
  rmSync(join(contentDir, 'docker', 'labs', 'fixture-basic', 'selftest.json'))
  const restart = async () => { const s = buildApp({ dbPath, contentDir, instance }); t.after(() => s.close()); await s.ready(); return s }

  const hidden = await restart()
  assert.deepEqual([beginner(await path(hidden)).complete, (await path(hidden)).nextUp], [true, null], 'every visible Lab is passed')
  await hidden.close()

  markVerified(contentDir)
  const shown = await restart()
  assert.deepEqual([beginner(await path(shown)).complete, (await path(shown)).nextUp?.id], [false, 'fixture-basic'])
})

test('the Review list: each way onto it and off it, visible Labs only', async (t) => {
  const { attempt, path } = await setup(t)
  const review = async () => (await path()).review.map((r) => `${r.id}:${r.reason}`)
  attempt('fixture-basic', 'Active')
  assert.deepEqual(await review(), [], 'an Attempt in progress is not a weak spot')

  attempt('fixture-basic', 'Gave up')
  assert.deepEqual(await review(), ['fixture-basic:gave-up'], 'given up, not passed since')
  attempt('fixture-basic', 'Passed', 60, 2)
  assert.deepEqual(await review(), ['fixture-basic:hints'], 'a pass with hints moves it to passed only with hints')
  attempt('fixture-basic', 'Passed', 60, 0)
  assert.deepEqual(await review(), [], 'a later pass without hints clears it')
  attempt('fixture-basic', 'Gave up')
  assert.deepEqual(await review(), ['fixture-basic:gave-up'], 'giving up after a clean pass puts it back')
  attempt('fixture-basic', 'Passed', 60, 0)
  assert.deepEqual(await review(), [])

  attempt('fixture-setup-slow', 'Passed', 60, 1)
  attempt('fixture-check-silent', 'Gave up')
  attempt('fixture-bad-yaml', 'Gave up') // a hidden Lab
  attempt('no-such-lab', 'Gave up')
  assert.deepEqual(await review(), ['fixture-setup-slow:hints', 'fixture-check-silent:gave-up'], 'in path order; hidden Labs never appear')
})
