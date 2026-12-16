// Needs hadolint v2.16.1 on PATH (or HADOLINT=/path/to/hadolint); the app image bakes it in.
import { test } from 'node:test'
import assert from 'node:assert/strict'
import { testApp } from './test-helpers.ts'

test('validation returns hadolint and Compose schema findings in the shared result shape, with line and column', async (t) => {
  const { app } = await testApp(t)
  const lint = async (path: string, content: string) => {
    const res = await app.inject({ method: 'POST', url: '/api/validate', payload: { path, content } })
    assert.equal(res.statusCode, 200, res.body)
    return res.json()
  }

  assert.deepEqual(await lint('Dockerfile', 'FROM alpine:latest\nCMD ["true"]\n'), [{
    id: 'DL3007', title: 'DL3007 (warning)', pass: false, file: 'Dockerfile', line: 1, column: 1,
    message: 'Using latest is prone to errors if the image will ever update. Pin the version explicitly to a release tag',
  }])

  const compose = await lint('app/compose.yaml', 'services:\n  web:\n    image: nginx:1.27\n    restart: 5\n    portz: [80]\n')
  assert.deepEqual(compose.map((r: { line: number; column: number; message: string }) => [r.line, r.column, r.message]), [
    [4, 14, '/services/web/restart must be string'],
    [5, 5, '/services/web must NOT have unevaluated properties: portz'],
  ])
  assert.equal(compose[0].id, 'compose-schema')
  assert.equal(compose[0].file, 'app/compose.yaml')
  assert.deepEqual((await lint('compose.yaml', 'services:\n  web: [\n')).map((r: { title: string; line: number }) => [r.title, r.line]), [['YAML syntax', 3]])

  assert.deepEqual(await lint('Dockerfile', 'FROM alpine:3.20\nCMD ["true"]\n'), [], 'a clean Dockerfile')
  assert.deepEqual(await lint('compose.yaml', 'services:\n  web:\n    image: nginx:1.27\n    ports: ["8080:80"]\n'), [], 'a clean compose file')
  assert.deepEqual(await lint('main.go', 'package main'), [], 'other files are not linted')
  assert.equal((await app.inject({ method: 'POST', url: '/api/validate', payload: { path: 'Dockerfile' } })).statusCode, 400)
})
