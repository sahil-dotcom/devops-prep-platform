// Needs hadolint v2.16.1, tflint v0.66.0 and actionlint 1.7.12 on PATH (or HADOLINT= / TFLINT= / ACTIONLINT= paths); the app image bakes them in.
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

test('workflow validation returns actionlint findings for the workflow, with its line', async (t) => {
  const { app } = await testApp(t)
  const res = await app.inject({ method: 'POST', url: '/api/validate', payload: {
    path: '.github/workflows/ci.yml',
    content: 'on: push\njobs:\n  t:\n    runs-on: ubuntu-latest\n    steps:\n      - run: echo ${{ github.foo }}\n',
  } })
  assert.equal(res.statusCode, 200, res.body)
  assert.deepEqual(res.json().map((r: { id: string; file: string; line: number; column: number }) => [r.id, r.file, r.line, r.column]), [['expression', '.github/workflows/ci.yml', 6, 23]])
})

test('workflow validation checks callers against the local reusable workflows and actions sent with it', async (t) => {
  const { app } = await testApp(t)
  const lint = async (path: string, content: string, files?: { path: string; content: string }[]) => {
    const res = await app.inject({ method: 'POST', url: '/api/validate', payload: { path, content, files } })
    assert.equal(res.statusCode, 200, res.body)
    return res.json() as { id: string; file: string; line: number; message: string }[]
  }
  const callee = { path: '.github/workflows/python-ci.yml', content: 'on:\n  workflow_call:\n    inputs:\n      python-version: { type: string, required: true }\njobs:\n  j:\n    runs-on: ubuntu-latest\n    steps: [{ run: echo }]\n' }
  const caller = 'on: push\njobs:\n  ci:\n    uses: ./.github/workflows/python-ci.yml\n'
  assert.deepEqual((await lint('.github/workflows/ci.yml', caller)).map((r) => r.message),
    ['could not read reusable workflow file for "./.github/workflows/python-ci.yml": open .github/workflows/python-ci.yml: no such file or directory'], 'without the callee the call is not checked')
  assert.deepEqual((await lint('.github/workflows/ci.yml', caller, [callee])).map((r) => [r.id, r.line, r.message]),
    [['workflow-call', 4, 'input "python-version" is required by "./.github/workflows/python-ci.yml" reusable workflow']])

  const user = 'on: push\njobs:\n  t:\n    runs-on: ubuntu-latest\n    steps:\n      - uses: ./.github/actions/setup-app\n        with:\n          pyhton-version: "3.12"\n'
  const action = (meta: string) => ({ path: '.github/actions/setup-app/action.yml', content: `name: setup-app\n${meta}inputs:\n  python-version: { default: "3.12" }\nruns:\n  using: composite\n  steps: [{ run: echo, shell: bash }]\n` })
  assert.deepEqual((await lint('.github/workflows/ci.yml', user, [action('description: d\n')])).map((r) => [r.id, r.line]), [['action', 8]], 'an undefined input of a local composite action, on its with: key')
  const broken = await lint('.github/workflows/ci.yml', user, [action('')])
  assert.deepEqual(broken.map((r) => [r.id, r.line]), [['action', 6], ['action', 8]], 'broken action metadata, on the uses: line')
  assert.match(broken[0].message, /^description is required in metadata of "setup-app" action at "\.github\/actions\/setup-app\/action\.yml"$/, 'repo paths, never the temporary folder')

  assert.deepEqual(await lint('.github/actions/setup-app/action.yml', action('').content, [{ path: '.github/workflows/ci.yml', content: user }]), [], 'an action.yml alone gets no findings')
  assert.equal((await app.inject({ method: 'POST', url: '/api/validate', payload: { path: '.github/workflows/ci.yml', content: caller, files: [{ path: '../escape.yml', content: '' }] } })).statusCode, 400)
})
