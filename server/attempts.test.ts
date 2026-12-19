// Runs against the real Docker engine with Sysbox. Needs `docker compose up -d hubmirror` (it creates labnet).
import { test } from 'node:test'
import assert from 'node:assert/strict'
import Docker from 'dockerode'
import { DatabaseSync } from 'node:sqlite'
import { cpSync, mkdtempSync, rmSync, writeFileSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { join } from 'node:path'
import type WebSocket from 'ws'
import { fixturesDir, testApp } from './test-helpers.ts'
import { buildApp } from './app.ts'
import { parseCheck } from './attempts.ts'

const docker = new Docker()

/** Send input to a terminal and resolve with everything received once `until` matches. */
function terminalUntil(ws: WebSocket, input: string, until: RegExp, ms = 15_000): Promise<string> {
  return new Promise((resolve, reject) => {
    let out = ''
    const timer = setTimeout(() => reject(new Error(`terminal timeout; got: ${JSON.stringify(out)}`)), ms)
    ws.on('message', (m) => {
      const s = m.toString()
      if (s.includes('\x1b[6n')) ws.send('\x1b[1;1R') // answer the shell's cursor-position query, as xterm.js does
      out += s
      if (until.test(out)) { clearTimeout(timer); resolve(out) }
    })
    ws.send(input)
  })
}

test('labs with an invalid lab.yaml are not listed', async (t) => {
  const { app } = await testApp(t)
  const ids = (await app.inject('/api/labs')).json().map((l: { id: string }) => l.id).sort()
  assert.deepEqual(ids, ['fixture-basic', 'fixture-check-silent', 'fixture-check-slow', 'fixture-setup-fails', 'fixture-setup-slow'])
  assert.equal((await app.inject('/api/labs/fixture-bad-yaml')).statusCode, 404)
})

test('opening a Lab twice at once (two tabs, a reload, StrictMode) gives one Attempt with a working sandbox', async (t) => {
  const { app, dbPath, instance } = await testApp(t)
  const open = () => app.inject({ method: 'POST', url: '/api/labs/fixture-basic/attempts' })
  const [a, b] = await Promise.all([open(), open()])
  assert.equal(a.statusCode, 200, a.body)
  assert.equal(b.statusCode, 200, b.body)
  assert.equal(a.json().id, b.json().id)
  assert.equal(b.json().state, 'Active')
  const db = new DatabaseSync(dbPath, { readOnly: true })
  t.after(() => db.close())
  assert.equal((db.prepare('select count(*) as n from attempts').get() as { n: number }).n, 1)
  const boxes = await docker.listContainers({ filters: { label: [`dip.instance=${instance}`] } })
  assert.deepEqual(boxes.map((c) => c.Labels['dip.attempt']), [String(a.json().id)])
  assert.deepEqual((await app.inject(`/api/attempts/${a.json().id}/files`)).json(), { 'hello.txt': 'hello from files\n' })
})

test('starting an Attempt reaches Active in a Sysbox sandbox, and the terminal runs commands in /lab', async (t) => {
  const { app, instance } = await testApp(t)
  const res = await app.inject({ method: 'POST', url: '/api/labs/fixture-basic/attempts' })
  assert.equal(res.statusCode, 200, res.body)
  const attempt = res.json()
  assert.equal(attempt.state, 'Active')
  assert.equal(attempt.isolation, 'sysbox')

  const [box] = await docker.listContainers({ filters: { label: [`dip.instance=${instance}`, `dip.attempt=${attempt.id}`] } })
  const info = await docker.getContainer(box.Id).inspect()
  assert.equal(info.HostConfig.Runtime, 'sysbox-runc')
  assert.equal(info.HostConfig.Privileged, false)
  assert.equal(info.HostConfig.Memory, 1024 ** 3)
  assert.equal(info.HostConfig.NanoCpus, 1e9)
  assert.equal(info.HostConfig.PidsLimit, 1024)
  assert.ok(info.NetworkSettings.Networks.labnet)
  assert.ok(!info.Mounts.some((m) => m.Type === 'bind'), 'no host bind mounts')

  const ws = await app.injectWS(`/api/attempts/${attempt.id}/terminal`, { headers: { host: 'localhost' } })
  t.after(() => ws.terminate())
  const out = await terminalUntil(ws, 'pwd; cat hello.txt setup-ran; ls /run/lab 2>&1 | head -1; docker info --format "dind={{.ServerVersion}}"\n', /dind=\d+/)
  assert.match(out, /\/lab/)
  assert.match(out, /hello from files/)
  assert.match(out, /setup ran in \/lab/)
  assert.match(out, /No such file|can't open|cannot access/, 'setup.sh is deleted after running')

  const again = (await app.inject({ method: 'POST', url: '/api/labs/fixture-basic/attempts' })).json()
  assert.equal(again.id, attempt.id, 'an open Attempt is resumed, not duplicated')
})

test('a failing setup keeps the Attempt in Starting with the log; Retry after a fix makes it Active, not counted as a reset', async (t) => {
  // A copy of the content, so the test can fix setup.sh between the two runs.
  const contentDir = mkdtempSync(join(tmpdir(), 'dip-content-'))
  t.after(() => rmSync(contentDir, { recursive: true, force: true }))
  cpSync(fixturesDir, contentDir, { recursive: true })
  const { app } = await testApp(t, { contentDir })
  const attempt = (await app.inject({ method: 'POST', url: '/api/labs/fixture-setup-fails/attempts' })).json()
  assert.equal(attempt.state, 'Starting')
  assert.equal(attempt.setupFailed, true)
  assert.match(attempt.setupLog, /about to fail/)
  assert.match(attempt.setupLog, /boom/)
  assert.match(attempt.setupLog, /setup exited with code 3/)
  assert.equal((await app.inject({ method: 'POST', url: `/api/attempts/${attempt.id}/check` })).statusCode, 409, 'no Check before setup succeeds')
  assert.equal((await app.inject({ method: 'POST', url: `/api/attempts/${attempt.id}/reset` })).statusCode, 409, 'Reset is for Active Attempts')

  writeFileSync(join(contentDir, 'docker/labs/fixture-setup-fails/setup.sh'), '#!/bin/sh\necho fixed\n')
  const retried = await app.inject({ method: 'POST', url: `/api/attempts/${attempt.id}/retry` })
  assert.equal(retried.statusCode, 200, retried.body)
  assert.equal(retried.json().id, attempt.id, 'Retry keeps the same Attempt')
  assert.equal(retried.json().state, 'Active')
  assert.equal(retried.json().setupFailed, undefined)
  assert.equal(retried.json().resetCount, 0, 'a setup failure never counts against the Learner')
  assert.equal((await app.inject({ method: 'POST', url: `/api/attempts/${attempt.id}/retry` })).statusCode, 409, 'Retry is for Starting Attempts')
})

test('a setup that runs past setupTimeoutSeconds is a setup failure', async (t) => {
  const { app } = await testApp(t)
  const began = Date.now()
  const attempt = (await app.inject({ method: 'POST', url: '/api/labs/fixture-setup-slow/attempts' })).json()
  assert.equal(attempt.state, 'Starting')
  assert.equal(attempt.setupFailed, true)
  assert.match(attempt.setupLog, /starting a slow setup/)
  assert.match(attempt.setupLog, /setup timed out after 1 s/)
  assert.ok(Date.now() - began < 25_000, 'the timeout ends setup, not the sleep')
})

test('Reset rebuilds a messy sandbox from scratch in the same Attempt and counts one reset', async (t) => {
  const { app, dbPath, instance } = await testApp(t)
  const res = await app.inject({ method: 'POST', url: '/api/labs/fixture-basic/attempts' })
  const attempt = res.json()
  assert.equal(attempt.state, 'Active', res.body)
  assert.equal(attempt.resetCount, 0)
  const boxId = async () => (await docker.listContainers({ filters: { label: [`dip.instance=${instance}`, `dip.attempt=${attempt.id}`] } }))[0]?.Id
  const before = await boxId()
  assert.equal((await app.inject({ method: 'PUT', url: `/api/attempts/${attempt.id}/files`, payload: { path: 'hello.txt', content: 'a mess\n' } })).statusCode, 204)

  const reset = await app.inject({ method: 'POST', url: `/api/attempts/${attempt.id}/reset` })
  assert.equal(reset.statusCode, 200, reset.body)
  assert.equal(reset.json().id, attempt.id, 'the Attempt stays the same')
  assert.equal(reset.json().state, 'Active')
  assert.equal(reset.json().resetCount, 1)
  assert.notEqual(await boxId(), before, 'a new sandbox')
  assert.deepEqual((await app.inject(`/api/attempts/${attempt.id}/files`)).json(), { 'hello.txt': 'hello from files\n' }, 'starting files are back')

  const ws = await app.injectWS(`/api/attempts/${attempt.id}/terminal`, { headers: { host: 'localhost' } })
  t.after(() => ws.terminate())
  assert.match(await terminalUntil(ws, 'cat setup-ran; echo done-$((40+2))\n', /done-42/), /setup ran in \/lab/, 'setup ran again')

  await app.inject({ method: 'POST', url: `/api/attempts/${attempt.id}/reset` })
  const db = new DatabaseSync(dbPath, { readOnly: true })
  t.after(() => db.close())
  assert.deepEqual({ ...db.prepare('select count(*) as n, max(reset_count) as resets from attempts').get() }, { n: 1, resets: 2 }, 'the count is stored')
  assert.equal((await app.inject({ method: 'POST', url: '/api/attempts/999/reset' })).statusCode, 404)
})

test('labelled leftover sandboxes of this instance are removed at startup; other instances are left alone', async (t) => {
  const mine = 'test-leftover', other = 'test-other'
  const make = async (instance: string) => {
    const c = await docker.createContainer({ Image: 'docker:dind', Cmd: ['sleep', '300'], Entrypoint: [], Labels: { 'dip.sandbox': '1', 'dip.instance': instance } })
    await c.start(); return c
  }
  const [a, b] = [await make(mine), await make(other)]
  t.after(() => b.remove({ force: true }).catch(() => {}))
  await testApp(t, { instance: mine })
  await assert.rejects(a.inspect(), /no such container/i)
  assert.equal((await b.inspect()).State.Running, true)
})

test('check output is parsed one Result per line; no lines or a malformed line is a check error', () => {
  const ok = parseCheck('{"id":"a","title":"A","pass":true}\n\n  {"id":"b","title":"B","pass":false,"message":"m","file":"Dockerfile","line":3}\n')
  assert.equal(ok.error, undefined)
  assert.deepEqual(ok.results.map((r) => [r.id, r.pass]), [['a', true], ['b', false]])
  assert.match(parseCheck('  \n').error!, /no results/)
  for (const bad of ['not json', '{"criterion":"builds","pass":true}', '{"id":"a","title":"A","pass":"yes"}', '{"id":"a","title":"A","pass":true,"line":0}'])
    assert.match(parseCheck(`{"id":"ok","title":"OK","pass":true}\n${bad}`).error!, /malformed/, bad)
})

const start = async (app: Awaited<ReturnType<typeof testApp>>['app'], lab: string) => {
  const res = await app.inject({ method: 'POST', url: `/api/labs/${lab}/attempts` })
  assert.equal(res.json().state, 'Active', res.body)
  return res.json().id as number
}
const check = async (app: Awaited<ReturnType<typeof testApp>>['app'], id: number) => {
  const res = await app.inject({ method: 'POST', url: `/api/attempts/${id}/check` })
  assert.equal(res.statusCode, 200, res.body)
  return res.json()
}

test('Check fails until every criterion passes, then the Attempt is Passed', async (t) => {
  const { app } = await testApp(t)
  const id = await start(app, 'fixture-basic')

  const failed = await check(app, id)
  assert.equal(failed.checkError, undefined)
  assert.deepEqual(failed.results.map((r: { id: string; pass: boolean }) => [r.id, r.pass]), [['has-hello', true], ['solved', false]])
  assert.deepEqual(failed.results[1], { id: 'solved', title: 'solved exists', pass: false, message: 'create /lab/solved', file: 'solved', line: 1 })
  assert.match(failed.log, /check ran in \/lab/)
  assert.equal(failed.attempt.state, 'Active')

  const ws = await app.injectWS(`/api/attempts/${id}/terminal`, { headers: { host: 'localhost' } })
  t.after(() => ws.terminate())
  const out = await terminalUntil(ws, 'touch solved; ls /run/lab 2>&1 | head -1; echo done-$((40+2))\n', /done-42/)
  assert.match(out, /No such file|can't open|cannot access/, 'check.sh is deleted after running')

  const passed = await check(app, id)
  assert.ok(passed.results.every((r: { pass: boolean }) => r.pass))
  assert.equal(passed.attempt.state, 'Passed')
  assert.equal((await app.inject(`/api/attempts/${id}`)).json().state, 'Passed', 'Passed is stored')
  assert.equal((await app.inject({ method: 'POST', url: '/api/attempts/999/check' })).statusCode, 404)
})

test('a check that prints nothing is a check error, not a fail', async (t) => {
  const { app } = await testApp(t)
  const id = await start(app, 'fixture-check-silent')
  const r = await check(app, id)
  assert.match(r.checkError, /no results/)
  assert.deepEqual(r.results, [])
  assert.match(r.log, /only stderr/)
  assert.equal(r.attempt.state, 'Active')
})

test('a check that runs past checkTimeoutSeconds is a check error', async (t) => {
  const { app } = await testApp(t)
  const id = await start(app, 'fixture-check-slow')
  const began = Date.now()
  const r = await check(app, id)
  assert.match(r.checkError, /timed out after 1 s/)
  assert.ok(Date.now() - began < 15_000, 'the timeout ends the check, not the sleep')
  assert.equal(r.attempt.state, 'Active')
})

test('an autosaved file is visible in the sandbox, terminal edits are read back, and Check stores a copy', async (t) => {
  const { app, dbPath } = await testApp(t)
  const id = await start(app, 'fixture-basic')
  const put = (path: string, content: string) => app.inject({ method: 'PUT', url: `/api/attempts/${id}/files`, payload: { path, content } })

  assert.deepEqual((await app.inject(`/api/attempts/${id}/files`)).json(), { 'hello.txt': 'hello from files\n' })
  assert.equal((await put('hello.txt', 'saved from the editor\n')).statusCode, 204)
  assert.equal((await put('setup-ran', 'x')).statusCode, 400, 'only editorFiles can be written')
  assert.equal((await put('../etc/passwd', 'x')).statusCode, 400)

  const ws = await app.injectWS(`/api/attempts/${id}/terminal`, { headers: { host: 'localhost' } })
  t.after(() => ws.terminate())
  const out = await terminalUntil(ws, 'cat hello.txt; echo from-the-terminal > hello.txt; echo done-$((40+2))\n', /done-42/)
  assert.match(out, /saved from the editor/)
  assert.deepEqual((await app.inject(`/api/attempts/${id}/files`)).json(), { 'hello.txt': 'from-the-terminal\n' })

  await check(app, id)
  const db = new DatabaseSync(dbPath, { readOnly: true })
  t.after(() => db.close())
  const copies = db.prepare('select files from file_copies where attempt_id = ?').all(id) as { files: string }[]
  assert.deepEqual(copies.map((c) => JSON.parse(c.files)), [{ 'hello.txt': 'from-the-terminal\n' }])
  assert.equal((await app.inject({ method: 'PUT', url: '/api/attempts/999/files', payload: { path: 'hello.txt', content: '' } })).statusCode, 404)
})

const post = (app: Awaited<ReturnType<typeof testApp>>['app'], url: string, payload?: object) => app.inject({ method: 'POST', url, payload })

test('hints are revealed one at a time in lab.yaml order and recorded; active time only counts while Active', async (t) => {
  const { app, dbPath } = await testApp(t)
  const id = await start(app, 'fixture-basic')
  assert.deepEqual((await app.inject(`/api/attempts/${id}`)).json().hints, [])
  assert.deepEqual((await post(app, `/api/attempts/${id}/hints`)).json().hints, ['Look at hello.txt'])
  assert.deepEqual((await post(app, `/api/attempts/${id}/hints`)).json().hints, ['Look at hello.txt', 'Create a file named solved'])
  assert.equal((await post(app, `/api/attempts/${id}/hints`)).statusCode, 409, 'no hints left')
  const db = new DatabaseSync(dbPath, { readOnly: true })
  t.after(() => db.close())
  assert.equal((db.prepare('select hints_used from attempts where id = ?').get(id) as { hints_used: number }).hints_used, 2)

  assert.equal((await post(app, `/api/attempts/${id}/active-time`, { seconds: 15 })).statusCode, 204)
  assert.equal((await post(app, `/api/attempts/${id}/active-time`, { seconds: 15 })).statusCode, 204)
  assert.equal((await post(app, `/api/attempts/${id}/active-time`, { seconds: 3600 })).statusCode, 400)
  assert.equal((await app.inject(`/api/attempts/${id}`)).json().activeSeconds, 30)
  assert.equal((await post(app, `/api/attempts/${id}/give-up`)).statusCode, 200)
  await post(app, `/api/attempts/${id}/active-time`, { seconds: 15 })
  assert.equal((await app.inject(`/api/attempts/${id}`)).json().activeSeconds, 30, 'time after the Attempt ended is not counted')
  assert.equal((await post(app, `/api/attempts/${id}/hints`)).statusCode, 409, 'hints are for Active Attempts')
})

test('Give up ends the Attempt and exposes the Solution beside the Learner\'s file; only then can a new Attempt start', async (t) => {
  const { app, instance } = await testApp(t)
  const id = await start(app, 'fixture-basic')
  assert.equal((await app.inject(`/api/attempts/${id}/solution`)).statusCode, 409, 'no Solution while Active')
  assert.equal((await post(app, '/api/labs/fixture-basic/attempts/new')).statusCode, 409, 'no new Attempt while one is Active')
  await app.inject({ method: 'PUT', url: `/api/attempts/${id}/files`, payload: { path: 'hello.txt', content: 'my try\n' } })

  const gaveUp = (await post(app, `/api/attempts/${id}/give-up`)).json()
  assert.equal(gaveUp.state, 'Gave up')
  assert.equal(gaveUp.sandbox, true, 'the sandbox stays for comparing')
  assert.equal((await post(app, `/api/attempts/${id}/give-up`)).statusCode, 409)
  const sol = (await app.inject(`/api/attempts/${id}/solution`)).json()
  assert.match(sol.notes, /Create `solved`/)
  assert.match(sol.check, /solved exists/)
  assert.deepEqual(sol.files, [{ path: 'hello.txt', mine: 'my try\n', solution: 'hello, solved\n' }])

  const reopened = (await post(app, '/api/labs/fixture-basic/attempts')).json()
  assert.deepEqual([reopened.id, reopened.state, reopened.sandbox], [id, 'Gave up', true], 'opening the Lab shows the Gave up Attempt, it does not start a new one')

  const next = await post(app, '/api/labs/fixture-basic/attempts/new')
  assert.equal(next.statusCode, 200, next.body)
  assert.notEqual(next.json().id, id)
  assert.deepEqual([next.json().state, next.json().number, next.json().resetCount, next.json().hints], ['Active', 2, 0, []])
  assert.equal((await docker.listContainers({ filters: { label: [`dip.instance=${instance}`, `dip.attempt=${id}`] } })).length, 0, 'the old sandbox is gone')
  assert.equal((await app.inject(`/api/attempts/${id}`)).json().number, 1)
})

test('after Passed: Reset keeps it Passed, Next up moves on, and a new Attempt can start', async (t) => {
  const { app } = await testApp(t)
  assert.deepEqual((await app.inject('/api/tracks/docker')).json().nextUp, { id: 'fixture-basic', title: 'Fixture: basic' })
  const id = await start(app, 'fixture-basic')
  await app.inject({ method: 'PUT', url: `/api/attempts/${id}/files`, payload: { path: 'hello.txt', content: 'x' } })
  const ws = await app.injectWS(`/api/attempts/${id}/terminal`, { headers: { host: 'localhost' } })
  await terminalUntil(ws, 'touch solved; echo done-$((40+2))\n', /done-42/)
  ws.terminate()
  assert.equal((await check(app, id)).attempt.state, 'Passed')
  assert.equal((await post(app, `/api/attempts/${id}/give-up`)).statusCode, 409, 'Give up is for Active Attempts')
  assert.equal((await app.inject('/api/tracks/docker')).json().nextUp.id, 'fixture-check-silent')

  const reset = (await post(app, `/api/attempts/${id}/reset`)).json()
  assert.deepEqual([reset.state, reset.resetCount], ['Passed', 1], 'Passed stays passed')
  assert.deepEqual((await app.inject(`/api/attempts/${id}/files`)).json(), { 'hello.txt': 'hello from files\n' }, 'a clean sandbox')
  assert.deepEqual((await post(app, '/api/labs/fixture-basic/attempts')).json().state, 'Passed')

  const next = (await post(app, '/api/labs/fixture-basic/attempts/new')).json()
  assert.deepEqual([next.state, next.number], ['Active', 2])
  assert.equal((await app.inject('/api/tracks/docker')).json().nextUp.id, 'fixture-check-silent', 'a pass stays a pass while a new Attempt runs')
})

test('switching Labs leaves exactly one sandbox; returning restores the saved files on the Lab\'s current content', async (t) => {
  // A copy of the content, so the test can edit the Lab while its Attempt is away.
  const contentDir = mkdtempSync(join(tmpdir(), 'dip-content-'))
  t.after(() => rmSync(contentDir, { recursive: true, force: true }))
  cpSync(fixturesDir, contentDir, { recursive: true })
  const { app, dbPath, instance } = await testApp(t, { contentDir })
  const sandboxes = async () => (await docker.listContainers({ all: true, filters: { label: [`dip.instance=${instance}`] } })).map((c) => Number(c.Labels['dip.attempt']))

  const a = await start(app, 'fixture-basic')
  await app.inject({ method: 'PUT', url: `/api/attempts/${a}/files`, payload: { path: 'hello.txt', content: 'edited before leaving\n' } })
  const b = await start(app, 'fixture-check-silent')
  assert.deepEqual(await sandboxes(), [b], 'only the open Lab has a sandbox')
  assert.equal((await app.inject(`/api/attempts/${a}`)).json().state, 'Active', 'the Attempt left behind stays Active')
  const db = new DatabaseSync(dbPath, { readOnly: true })
  t.after(() => db.close())
  assert.deepEqual((db.prepare('select files from file_copies where attempt_id = ?').all(a) as { files: string }[]).map((c) => JSON.parse(c.files)),
    [{ 'hello.txt': 'edited before leaving\n' }], 'a copy is saved on leaving')

  writeFileSync(join(contentDir, 'docker/labs/fixture-basic/setup.sh'), '#!/bin/sh\necho "setup v2" > /lab/setup-ran\n')
  assert.equal(await start(app, 'fixture-basic'), a, 'returning resumes the same Attempt')
  assert.deepEqual(await sandboxes(), [a])
  assert.deepEqual((await app.inject(`/api/attempts/${a}/files`)).json(), { 'hello.txt': 'edited before leaving\n' }, 'the saved file is restored')
  const ws = await app.injectWS(`/api/attempts/${a}/terminal`, { headers: { host: 'localhost' } })
  t.after(() => ws.terminate())
  assert.match(await terminalUntil(ws, 'cat setup-ran; echo done-$((40+2))\n', /done-42/), /setup v2/, 'setup is the Lab\'s current one')

  await post(app, `/api/attempts/${a}/reset`)
  assert.deepEqual((await app.inject(`/api/attempts/${a}/files`)).json(), { 'hello.txt': 'hello from files\n' }, 'Reset does not bring back saved copies')
})

test('stopping the app saves the files of the open Attempt, and they are restored after a restart', async (t) => {
  const { app, dbPath, instance, contentDir } = await testApp(t)
  const a = await start(app, 'fixture-basic')
  await app.inject({ method: 'PUT', url: `/api/attempts/${a}/files`, payload: { path: 'hello.txt', content: 'kept over a restart\n' } })
  await app.close()
  const again = buildApp({ dbPath, contentDir, instance })
  t.after(() => again.close())
  await again.ready()
  assert.equal(await start(again, 'fixture-basic'), a)
  assert.deepEqual((await again.inject(`/api/attempts/${a}/files`)).json(), { 'hello.txt': 'kept over a restart\n' })
})
