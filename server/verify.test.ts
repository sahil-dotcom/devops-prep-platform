// Runs against the real Docker engine with Sysbox. Needs `docker compose up -d hubmirror` (it creates labnet).
import { test } from 'node:test'
import assert from 'node:assert/strict'
import Docker from 'dockerode'
import { appendFileSync, cpSync, mkdtempSync, rmSync, writeFileSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { join } from 'node:path'
import { randomUUID } from 'node:crypto'
import { fixturesDir, markVerified, testApp } from './test-helpers.ts'
import { buildApp } from './app.ts'
import { loadLab, unverified, type Lab } from './content.ts'
import { sandboxes } from './sandbox.ts'
import { selfTest } from './selftest.ts'

test('a Lab is verified only when its selftest.json passed for its current content', (t) => {
  const contentDir = mkdtempSync(join(tmpdir(), 'dip-verify-'))
  t.after(() => rmSync(contentDir, { recursive: true, force: true }))
  cpSync(fixturesDir, contentDir, { recursive: true })
  const dir = join(contentDir, 'docker', 'labs', 'fixture-basic')
  const lab = loadLab(dir, 'docker', 'fixture-basic') as Lab
  assert.equal(unverified(lab), 'never self-tested')
  writeFileSync(join(dir, 'selftest.json'), '{')
  assert.match(unverified(lab)!, /^selftest\.json unreadable/)
  markVerified(contentDir)
  assert.equal(unverified(lab), undefined)
  appendFileSync(join(dir, 'lab.md'), 'edited\n')
  assert.equal(unverified(lab), 'its content changed since its last self-test')
  writeFileSync(join(dir, 'selftest.json'), JSON.stringify({ passed: false, contentHash: 'x', ranAt: '', warnings: [] }))
  assert.equal(unverified(lab), 'its last self-test failed')
})

test('editing the Terraform sandbox image, sweep.sh or teardown.sh makes a verified Terraform Lab stale', (t) => {
  const contentDir = mkdtempSync(join(tmpdir(), 'dip-verify-'))
  t.after(() => rmSync(contentDir, { recursive: true, force: true }))
  const track = join(contentDir, 'terraform'), dir = join(track, 'labs', 'st-terraform')
  cpSync(join(import.meta.dirname, 'fixtures', 'selftest', 'terraform', 'labs', 'st-terraform'), dir, { recursive: true })
  cpSync(join(import.meta.dirname, '..', 'tracks', 'terraform', 'sandbox'), join(track, 'sandbox'), { recursive: true })
  cpSync(join(import.meta.dirname, '..', 'tracks', 'terraform', 'sweep.sh'), join(track, 'sweep.sh'))
  const lab = loadLab(dir, 'terraform', 'st-terraform') as Lab
  for (const f of [join(track, 'sandbox', 'Dockerfile'), join(track, 'sweep.sh'), join(dir, 'teardown.sh')]) {
    markVerified(contentDir)
    assert.equal(unverified(lab), undefined)
    appendFileSync(f, '\n# edited\n')
    assert.equal(unverified(lab), 'its content changed since its last self-test', f)
  }
})

test('a Lab edited after self-test is hidden, then reappears with its Attempts after self-test runs again', async (t) => {
  const { app, dbPath, instance, contentDir } = await testApp(t)
  const a = (await app.inject({ method: 'POST', url: '/api/labs/fixture-basic/attempts' })).json().id
  await app.close()

  appendFileSync(join(contentDir, 'docker', 'labs', 'fixture-basic', 'lab.md'), '\nEdited after self-test.\n')
  const restart = async () => { const s = buildApp({ dbPath, contentDir, instance }); t.after(() => s.close()); await s.ready(); return s }
  const stale = await restart()
  const ids = async () => (await stale.inject('/api/labs')).json().map((l: { id: string }) => l.id)
  assert.ok(!(await ids()).includes('fixture-basic'), 'not listed')
  assert.ok((await ids()).includes('fixture-check-silent'), 'verified Labs still are')
  assert.equal((await stale.inject('/api/labs/fixture-basic')).statusCode, 404)
  assert.equal((await stale.inject({ method: 'POST', url: '/api/labs/fixture-basic/attempts' })).statusCode, 404, 'opening it is refused')
  assert.equal((await stale.inject({ method: 'POST', url: `/api/attempts/${a}/reset` })).statusCode, 404, 'so is acting on its Attempt')
  assert.notEqual((await stale.inject('/api/tracks/docker')).json().nextUp?.id, 'fixture-basic')
  await stale.close()

  const boxes = sandboxes({ docker: new Docker(), instance: `test-${randomUUID().slice(0, 8)}`, isolation: 'sysbox' })
  t.after(() => boxes.cleanup())
  assert.equal((await selfTest(boxes, contentDir, 'fixture-basic'))[0].passed, true)
  const fresh = await restart()
  assert.ok((await fresh.inject('/api/labs')).json().some((l: { id: string }) => l.id === 'fixture-basic'))
  assert.equal((await fresh.inject({ method: 'POST', url: '/api/labs/fixture-basic/attempts' })).json().id, a, 'the same Attempt comes back')
})
