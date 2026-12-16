// Needs hadolint v2.16.1 and tflint v0.66.0 on PATH (or HADOLINT=/path/to/hadolint, TFLINT=/path/to/tflint); the app image bakes them in.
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

test('validation returns tflint findings for .tf files, with line and column', async (t) => {
  const { app } = await testApp(t)
  const lint = async (path: string, content: string) => {
    const res = await app.inject({ method: 'POST', url: '/api/validate', payload: { path, content } })
    assert.equal(res.statusCode, 200, res.body)
    return res.json()
  }

  assert.deepEqual(await lint('infra/main.tf', 'terraform {\n}\n\nvariable "name" {\n  type = string\n}\n'), [{
    id: 'terraform_required_version', title: 'terraform_required_version (warning)', pass: false, file: 'infra/main.tf', line: 1, column: 1,
    message: 'terraform "required_version" attribute is required',
  }, {
    id: 'terraform_unused_declarations', title: 'terraform_unused_declarations (warning)', pass: false, file: 'infra/main.tf', line: 4, column: 1,
    message: 'variable "name" is declared but not used',
  }])
  assert.deepEqual((await lint('main.tf', 'resource "x" "y" {\n  a = \n}\nfoo {\n')).map((r: { title: string; line: number }) => [r.title, r.line]), [['HCL syntax', 2]], 'one error for an unparseable buffer')
  assert.deepEqual(await lint('main.tf', 'terraform {\n  required_version = ">= 1.10"\n}\n'), [], 'a clean .tf file')
  assert.deepEqual(await lint('prod.tfvars', 'name = 1\n'), [], '.tfvars files are not linted')
})
