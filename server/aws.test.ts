// Runs against the real Docker engine with Sysbox, with a fake AssumeRole: these tests never call AWS. Needs `docker compose up -d hubmirror`.
import { test, type TestContext } from 'node:test'
import assert from 'node:assert/strict'
import Docker from 'dockerode'
import { cpSync, mkdtempSync, rmSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { join } from 'node:path'
import { setTimeout as sleep } from 'node:timers/promises'
import type WebSocket from 'ws'
import { testApp } from './test-helpers.ts'
import { buildApp, type AppOptions } from './app.ts'
import type { AssumeRole } from './aws.ts'

const docker = new Docker()
const ACCOUNT = '111122223333'

/** A fake AssumeRole: fixed credentials whose access key counts the calls (…0001, …0002), and the session names it was asked for. */
function fakeAws(account = ACCOUNT) {
  const sessions: string[] = []
  const assumeRole: AssumeRole = async (session) => {
    sessions.push(session)
    return { account, credentials: { accessKeyId: `AKIAFAKE${String(sessions.length).padStart(8, '0')}`, secretAccessKey: 'fake-secret', sessionToken: 'fake-token' } }
  }
  return { sessions, assumeRole }
}

const awsOptions = (assumeRole: AssumeRole): AppOptions['aws'] =>
  ({ profile: 'tftrack-admin', accountId: ACCOUNT, region: 'us-east-1', stateBucket: 'tftrack-state-test', assumeRole })

/** An app whose content is a copy of the Terraform fixture Track. */
async function tfApp(t: TestContext, opts: Partial<AppOptions>) {
  const contentDir = mkdtempSync(join(tmpdir(), 'dip-aws-'))
  t.after(() => rmSync(contentDir, { recursive: true, force: true }))
  cpSync(join(import.meta.dirname, 'fixtures', 'aws'), contentDir, { recursive: true })
  return testApp(t, { contentDir, ...opts })
}
const open = (app: Awaited<ReturnType<typeof testApp>>['app']) => app.inject({ method: 'POST', url: '/api/labs/fixture-tf/attempts' })

function terminalUntil(ws: WebSocket, input: string, until: RegExp, ms = 15_000): Promise<string> {
  return new Promise((resolve, reject) => {
    let out = ''
    const timer = setTimeout(() => reject(new Error(`terminal timeout; got: ${JSON.stringify(out)}`)), ms)
    ws.on('message', (m) => {
      const s = m.toString()
      if (s.includes('\x1b[6n')) ws.send('\x1b[1;1R')
      out += s
      if (until.test(out)) { clearTimeout(timer); resolve(out) }
    })
    ws.send(input)
  })
}

test('a Terraform Attempt gets a mode 600 credentials file and the per-Attempt environment in the terminal, setup and Check', async (t) => {
  const aws = fakeAws()
  const { app } = await tfApp(t, { aws: awsOptions(aws.assumeRole) })
  const res = await open(app)
  assert.equal(res.statusCode, 200, res.body)
  const attempt = res.json()
  assert.equal(attempt.state, 'Active', res.body)
  assert.match(aws.sessions[0], /^attempt-[0-9a-f]{8}-1$/, 'session name attempt-<install id>-<attempt row id>')
  const attemptId = aws.sessions[0].slice('attempt-'.length)

  const ws = await app.injectWS(`/api/attempts/${attempt.id}/terminal`, { headers: { host: 'localhost' } })
  t.after(() => ws.terminate())
  const out = await terminalUntil(ws, 'stat -c "mode=%a" /root/.aws/credentials; env | grep -E "^(AWS_|TF_)" | sort; cat setup-saw; aws configure get aws_access_key_id; echo done-$((40+2))\n', /done-42/, 120_000) // the AWS CLI (Python) starts slowly on a busy host
  assert.match(out, /mode=600/)
  assert.match(out, /AWS_REGION=us-east-1/)
  assert.match(out, new RegExp(`TF_VAR_attempt=${attemptId}\\b`))
  assert.match(out, new RegExp(`TF_VAR_account_id=${ACCOUNT}`))
  assert.match(out, /TF_VAR_state_bucket=tftrack-state-test/)
  assert.match(out, /TF_AWS_DEFAULT_TAGS_Track=terraform/)
  assert.match(out, new RegExp(`TF_AWS_DEFAULT_TAGS_AttemptId=${attemptId}\\b`))
  assert.doesNotMatch(out, /TF_IN_AUTOMATION=/, 'only scripts get TF_IN_AUTOMATION')
  assert.doesNotMatch(out, /AWS_ACCESS_KEY_ID|AWS_SESSION_TOKEN/, 'credentials are a file, not environment variables')
  assert.match(out, new RegExp(`automation=1 attempt=${attemptId}`), 'setup got the script environment')
  assert.match(out, /creds 600/, 'the credentials file was written before setup')
  assert.match(out, /AKIAFAKE00000001/, 'the AWS CLI reads the file')
  assert.deepEqual((await app.inject(`/api/attempts/${attempt.id}/files`)).json(), { 'main.tf': '# empty\n' }, 'the credentials are not an editor file')

  const check = (await app.inject({ method: 'POST', url: `/api/attempts/${attempt.id}/check` })).json()
  assert.deepEqual(check.results.map((r: { pass: boolean }) => r.pass), [true], check.log)
  assert.equal(aws.sessions.length, 2, 'Check writes fresh credentials first')
  assert.ok(aws.sessions.every((s) => s === aws.sessions[0]))
})

test('the credentials file is rewritten every 45 minutes while the sandbox exists', async (t) => {
  t.mock.timers.enable({ apis: ['setInterval'] })
  const aws = fakeAws()
  const { app, instance } = await tfApp(t, { aws: awsOptions(aws.assumeRole) })
  const attempt = (await open(app)).json()
  assert.equal(attempt.state, 'Active')
  const [box] = await docker.listContainers({ filters: { label: [`dip.instance=${instance}`, `dip.attempt=${attempt.id}`] } })
  const keyId = async () => {
    const exec = await docker.getContainer(box.Id).exec({ Cmd: ['cat', '/root/.aws/credentials'], AttachStdout: true })
    const out: Buffer[] = []
    const stream = await exec.start({})
    for await (const b of stream) out.push(b)
    return /aws_access_key_id\s*=\s*(\S+)/.exec(Buffer.concat(out).toString())?.[1]
  }
  assert.equal(await keyId(), 'AKIAFAKE00000001')
  t.mock.timers.tick(44 * 60_000)
  await sleep(500)
  assert.equal(await keyId(), 'AKIAFAKE00000001', 'not before 45 minutes')
  t.mock.timers.tick(60_000)
  for (let i = 0; i < 50 && (await keyId()) === 'AKIAFAKE00000001'; i++) await sleep(100)
  assert.equal(await keyId(), 'AKIAFAKE00000002')
})

test('a Terraform Attempt is refused when the role is in another account, or AWS is not set up', async (t) => {
  const { app, instance } = await tfApp(t, { aws: awsOptions(fakeAws('999988887777').assumeRole) })
  const res = await open(app)
  assert.equal(res.statusCode, 409)
  assert.match(res.json().error, new RegExp(`${ACCOUNT}`), 'names the expected account')
  assert.match(res.json().error, /999988887777/)
  assert.equal((await docker.listContainers({ all: true, filters: { label: [`dip.instance=${instance}`, 'dip.attempt'] } })).length, 0, 'no sandbox is started')

  const { app: unset } = await tfApp(t, {})
  const r = await open(unset)
  assert.equal(r.statusCode, 409)
  assert.match(r.json().error, /Terraform Track setup/)
})

test('an expired AWS sign-in refuses the Attempt with the command that fixes it', async (t) => {
  // The SDK's error for an expired IAM Identity Center session (@aws-sdk/credential-provider-sso).
  const expired: AssumeRole = async () => {
    throw Object.assign(new Error('The SSO session associated with this profile has expired. To refresh this SSO session run aws sso login with the corresponding profile.'), { name: 'CredentialsProviderError' })
  }
  const { app } = await tfApp(t, { aws: awsOptions(expired) })
  const res = await open(app)
  assert.equal(res.statusCode, 409)
  assert.match(res.json().error, /run `aws sso login --profile tftrack-admin`/)
})

test('deleting the SQLite file gives a new install id, so AttemptIds are never reused', async (t) => {
  const aws = fakeAws()
  const { app, dbPath, contentDir, instance } = await tfApp(t, { aws: awsOptions(aws.assumeRole) })
  assert.equal((await open(app)).json().state, 'Active')
  await app.close()
  rmSync(dbPath)
  const again = buildApp({ dbPath, contentDir, instance, aws: awsOptions(aws.assumeRole) })
  t.after(() => again.close())
  await again.ready()
  assert.equal((await open(again)).json().state, 'Active')
  const [first, second] = aws.sessions
  assert.match(second, /-1$/, 'the same attempt row id')
  assert.notEqual(first, second)
})
