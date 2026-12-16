import { test } from 'node:test'
import assert from 'node:assert/strict'
import { existsSync, mkdtempSync, rmSync, writeFileSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { join } from 'node:path'
import { testApp } from './test-helpers.ts'

test('health answers ok and the SQLite file exists after first start', async (t) => {
  const { app, dbPath } = await testApp(t)
  const res = await app.inject({ method: 'GET', url: '/api/health' })
  assert.equal(res.statusCode, 200)
  assert.deepEqual(res.json(), { ok: true })
  assert.ok(existsSync(dbPath))
})

test('other sites and rebound Host names are refused, the app itself is not', async (t) => {
  const { app } = await testApp(t)
  const evil = { origin: 'https://attacker.example' }
  assert.equal((await app.inject({ method: 'POST', url: '/api/attempts/1/give-up', headers: evil })).statusCode, 403)
  assert.equal((await app.inject({ method: 'GET', url: '/api/health', headers: { host: 'rebind.attacker.example:3300' } })).statusCode, 403)
  await assert.rejects(app.injectWS('/api/attempts/1/terminal', { headers: evil }), /403/)
  assert.equal((await app.inject({ method: 'GET', url: '/api/health', headers: { host: '127.0.0.1:3300', origin: 'http://127.0.0.1:3300' } })).statusCode, 200)
})

test('client routes get the web shell; unknown API routes stay 404', async (t) => {
  const webRoot = mkdtempSync(join(tmpdir(), 'dip-web-'))
  t.after(() => rmSync(webRoot, { recursive: true, force: true }))
  writeFileSync(join(webRoot, 'index.html'), '<div id="root"></div>')
  const { app } = await testApp(t, { webRoot })
  for (const url of ['/', '/tracks/docker']) {
    const res = await app.inject({ method: 'GET', url })
    assert.equal(res.statusCode, 200, url)
    assert.match(res.body, /id="root"/)
  }
  assert.equal((await app.inject({ method: 'GET', url: '/api/nope' })).statusCode, 404)
})
