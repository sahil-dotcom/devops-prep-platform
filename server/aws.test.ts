// Runs against the real Docker engine with Sysbox, with a fake AssumeRole: these tests never call AWS. Needs `docker compose up -d hubmirror`.
import { test, type TestContext } from 'node:test'
import assert from 'node:assert/strict'
import Docker from 'dockerode'
import { cpSync, mkdtempSync, rmSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { join } from 'node:path'
import { PassThrough } from 'node:stream'
import { setTimeout as sleep } from 'node:timers/promises'
import type WebSocket from 'ws'
import { testApp } from './test-helpers.ts'
import { buildApp, type AppOptions } from './app.ts'
import type { AssumeRole } from './aws.ts'
import { loadLabs } from './content.ts'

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
  ({ profile: 'tftrack-admin', accountId: ACCOUNT, region: 'us-east-1', assumeRole })
const BUCKET = `tftrack-state-${ACCOUNT}-us-east-1`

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
  // Session 0 is the startup sweep's.
  assert.match(aws.sessions[1], /^attempt-[0-9a-f]{8}-1$/, 'session name attempt-<install id>-<attempt row id>')
  const attemptId = aws.sessions[1].slice('attempt-'.length)

  const ws = await app.injectWS(`/api/attempts/${attempt.id}/terminal`, { headers: { host: 'localhost' } })
  t.after(() => ws.terminate())
  const out = await terminalUntil(ws, 'stat -c "mode=%a" /root/.aws/credentials; env | grep -E "^(AWS_|TF_)" | sort; cat setup-saw; aws configure get aws_access_key_id; echo done-$((40+2))\n', /done-42/, 120_000) // the AWS CLI (Python) starts slowly on a busy host
  assert.match(out, /mode=600/)
  assert.match(out, /AWS_REGION=us-east-1/)
  assert.match(out, new RegExp(`TF_VAR_attempt=${attemptId}\\b`))
  assert.match(out, new RegExp(`TF_VAR_account_id=${ACCOUNT}`))
  assert.match(out, new RegExp(`TF_VAR_state_bucket=${BUCKET}\\b`), 'derived, and set whether or not the bucket exists')
  assert.match(out, /TF_AWS_DEFAULT_TAGS_Track=terraform/)
  assert.match(out, new RegExp(`TF_AWS_DEFAULT_TAGS_AttemptId=${attemptId}\\b`))
  assert.doesNotMatch(out, /TF_IN_AUTOMATION=/, 'only scripts get TF_IN_AUTOMATION')
  assert.doesNotMatch(out, /AWS_ACCESS_KEY_ID|AWS_SESSION_TOKEN/, 'credentials are a file, not environment variables')
  assert.match(out, new RegExp(`automation=1 attempt=${attemptId}`), 'setup got the script environment')
  assert.match(out, /creds 600/, 'the credentials file was written before setup')
  assert.match(out, /AKIAFAKE00000002/, 'the AWS CLI reads the file')
  assert.deepEqual((await app.inject(`/api/attempts/${attempt.id}/files`)).json(), { 'main.tf': '# empty\n' }, 'the credentials are not an editor file')

  const check = (await app.inject({ method: 'POST', url: `/api/attempts/${attempt.id}/check` })).json()
  assert.deepEqual(check.results.map((r: { pass: boolean }) => r.pass), [true], check.log)
  assert.equal(aws.sessions.length, 3, 'Check writes fresh credentials first')
  assert.equal(aws.sessions[2], aws.sessions[1])
})

/** Run `sh -c cmd` in an Attempt's running sandbox; its stdout and stderr. */
async function sh(instance: string, attemptId: number, cmd: string) {
  const [box] = await docker.listContainers({ filters: { label: [`dip.instance=${instance}`, `dip.attempt=${attemptId}`] } })
  const exec = await docker.getContainer(box.Id).exec({ Cmd: ['sh', '-c', cmd], AttachStdout: true, AttachStderr: true })
  const stream = await exec.start({})
  const out = new PassThrough(), chunks: Buffer[] = []
  out.on('data', (b) => chunks.push(b))
  docker.modem.demuxStream(stream, out, out)
  await new Promise((r) => stream.on('end', r))
  return Buffer.concat(chunks).toString()
}

test('the credentials file is rewritten every 45 minutes while the sandbox exists', async (t) => {
  t.mock.timers.enable({ apis: ['setInterval'] })
  const aws = fakeAws()
  const { app, instance } = await tfApp(t, { aws: awsOptions(aws.assumeRole) })
  const attempt = (await open(app)).json()
  assert.equal(attempt.state, 'Active')
  const keyId = async () => /aws_access_key_id\s*=\s*(\S+)/.exec(await sh(instance, attempt.id, 'cat /root/.aws/credentials'))?.[1]
  assert.equal(await keyId(), 'AKIAFAKE00000002') // 1 went to the startup sweep
  t.mock.timers.tick(44 * 60_000)
  await sleep(500)
  assert.equal(await keyId(), 'AKIAFAKE00000002', 'not before 45 minutes')
  t.mock.timers.tick(60_000)
  for (let i = 0; i < 50 && (await keyId()) === 'AKIAFAKE00000002'; i++) await sleep(100)
  assert.equal(await keyId(), 'AKIAFAKE00000003')
})

test('every terraform.tfstate in /lab survives leaving an Active Attempt and coming back, before setup reruns, and is never an editor file', async (t) => {
  const { app, instance } = await tfApp(t, { aws: awsOptions(fakeAws().assumeRole) })
  const attempt = (await open(app)).json()
  assert.equal(attempt.state, 'Active')
  await sh(instance, attempt.id, `cd /lab && echo '{"serial":7}' > terraform.tfstate && mkdir -p envs/dev .terraform && echo dev > envs/dev/terraform.tfstate && echo backend > .terraform/terraform.tfstate`)
  assert.equal((await app.inject({ method: 'POST', url: '/api/labs/fixture-tf-other/attempts' })).json().state, 'Active')
  assert.equal((await open(app)).json().state, 'Active')
  const out = await sh(instance, attempt.id, 'cat /lab/setup-saw; cat /lab/envs/dev/terraform.tfstate; ls /lab/.terraform 2>&1')
  assert.match(out, /state=\{"serial":7\}/, 'put back before setup reran')
  assert.match(out, /^dev$/m, 'state in a subfolder too')
  assert.match(out, /No such file/, ".terraform/ is Terraform's backend cache, not state")
  assert.deepEqual((await app.inject(`/api/attempts/${attempt.id}/files`)).json(), { 'main.tf': '# empty\n' }, 'not an editor file')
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
  const [, first, , second] = aws.sessions // each start's sweep, then the Attempt
  assert.match(second, /-1$/, 'the same attempt row id')
  assert.notEqual(first, second)
})

test('a Terraform Lab without teardown.sh is hidden, with the reason in the startup log', async (t) => {
  const warnings: string[] = []
  const labs = loadLabs(join(import.meta.dirname, 'fixtures', 'aws'), (m) => warnings.push(m))
  assert.deepEqual([...labs.keys()].sort(), ['fixture-tf', 'fixture-tf-other', 'fixture-tf-state'])
  assert.deepEqual(warnings, ['Lab hidden: terraform/fixture-tf-no-teardown: teardown.sh is missing'])
  const { app } = await tfApp(t, {})
  assert.equal((await app.inject('/api/labs/fixture-tf-no-teardown')).statusCode, 404)
})

// The fixture's teardown.sh prints what it saw and fails when main.tf says fail-teardown: only a failure shows its log, so that is how these tests see it ran.
const failTeardown = (app: Awaited<ReturnType<typeof testApp>>['app'], id: number) =>
  app.inject({ method: 'PUT', url: `/api/attempts/${id}/files`, payload: { path: 'main.tf', content: '# fail-teardown\n' } })

test('Reset runs teardown first, with the script environment and fresh credentials; a failure is shown and Passed stays Passed', async (t) => {
  const aws = fakeAws()
  const { app } = await tfApp(t, { aws: awsOptions(aws.assumeRole) })
  const attempt = (await open(app)).json()
  assert.equal((await app.inject({ method: 'POST', url: `/api/attempts/${attempt.id}/check` })).json().attempt.state, 'Passed')
  assert.equal((await failTeardown(app, attempt.id)).statusCode, 204)
  const reset = (await app.inject({ method: 'POST', url: `/api/attempts/${attempt.id}/reset` })).json()
  assert.equal(reset.state, 'Passed')
  const attemptId = aws.sessions[1].slice('attempt-'.length)
  // Session 4: the startup sweep, open and Check took the first three. It saw the Learner's main.tf, so it ran before setup rewrote it.
  assert.match(reset.teardownLog, new RegExp(`teardown ran: attempt=${attemptId} automation=1 aws_access_key_id = AKIAFAKE00000004`))
  assert.match(reset.teardownLog, /\[teardown exited with code 1\]/)
  assert.equal(reset.setupFailed, undefined)

  const again = (await app.inject({ method: 'POST', url: `/api/attempts/${attempt.id}/reset` })).json()
  assert.equal(again.teardownLog, undefined, 'a teardown that succeeds clears the failure')
  assert.equal(again.state, 'Passed')
})

test('leaving a Passed Attempt runs teardown before its sandbox goes; leaving an Active one does not', async (t) => {
  const { app } = await tfApp(t, { aws: awsOptions(fakeAws().assumeRole) })
  const openOther = () => app.inject({ method: 'POST', url: '/api/labs/fixture-tf-other/attempts' })
  const attempt = (await open(app)).json()
  assert.equal((await failTeardown(app, attempt.id)).statusCode, 204)
  assert.equal((await openOther()).json().state, 'Active')
  const back = (await open(app)).json()
  assert.equal(back.state, 'Active')
  assert.equal(back.teardownLog, undefined, 'no teardown on leaving an Active Attempt')
  assert.deepEqual((await app.inject(`/api/attempts/${attempt.id}/files`)).json(), { 'main.tf': '# fail-teardown\n' })

  const check = (await app.inject({ method: 'POST', url: `/api/attempts/${attempt.id}/check` })).json()
  assert.equal(check.attempt.state, 'Passed', check.log)
  await openOther()
  const passed = (await open(app)).json()
  assert.equal(passed.state, 'Passed', 'a failed teardown never changes Passed')
  assert.equal(passed.sandbox, false)
  assert.match(passed.teardownLog, /teardown ran: .*\[teardown exited with code 1\]/s)
})

test('starting a new Attempt runs teardown for the Gave up one it replaces', async (t) => {
  const { app } = await tfApp(t, { aws: awsOptions(fakeAws().assumeRole) })
  const attempt = (await open(app)).json()
  assert.equal((await failTeardown(app, attempt.id)).statusCode, 204)
  const gaveUp = (await app.inject({ method: 'POST', url: `/api/attempts/${attempt.id}/give-up` })).json()
  assert.equal(gaveUp.teardownLog, undefined, 'giving up keeps the sandbox, so no teardown yet')
  const next = (await app.inject({ method: 'POST', url: '/api/labs/fixture-tf/attempts/new' })).json()
  assert.equal(next.number, 2)
  const old = (await app.inject(`/api/attempts/${attempt.id}`)).json()
  assert.equal(old.state, 'Gave up')
  assert.match(old.teardownLog, /teardown ran: .*\[teardown exited with code 1\]/s)
})

test('leaving a Gave up Attempt runs teardown before its sandbox goes', async (t) => {
  const { app } = await tfApp(t, { aws: awsOptions(fakeAws().assumeRole) })
  const attempt = (await open(app)).json()
  await failTeardown(app, attempt.id)
  assert.equal((await app.inject({ method: 'POST', url: `/api/attempts/${attempt.id}/give-up` })).json().state, 'Gave up')
  assert.equal((await app.inject({ method: 'POST', url: '/api/labs/fixture-tf-other/attempts' })).json().state, 'Active')
  const back = (await open(app)).json()
  assert.equal(back.state, 'Gave up', 'a failed teardown never changes Gave up')
  assert.equal(back.sandbox, false)
  assert.match(back.teardownLog, /teardown ran: .*\[teardown exited with code 1\]/s)
})

test('starting a new Attempt runs teardown for the Passed one it replaces', async (t) => {
  const { app } = await tfApp(t, { aws: awsOptions(fakeAws().assumeRole) })
  const attempt = (await open(app)).json()
  assert.equal((await app.inject({ method: 'POST', url: `/api/attempts/${attempt.id}/check` })).json().attempt.state, 'Passed')
  await failTeardown(app, attempt.id)
  const next = (await app.inject({ method: 'POST', url: '/api/labs/fixture-tf/attempts/new' })).json()
  assert.equal(next.number, 2)
  const old = (await app.inject(`/api/attempts/${attempt.id}`)).json()
  assert.equal(old.state, 'Passed')
  assert.match(old.teardownLog, /teardown ran: .*\[teardown exited with code 1\]/s)
  assert.equal(next.teardownLog, undefined)
  assert.equal(next.replacedTeardownLog, old.teardownLog, "the new Attempt's page shows the failure too")
})

/** The app again on another app's files, with its info and warn messages recorded from startup on: that is where the sweep reports. */
async function restart(t: TestContext, { dbPath, contentDir, instance }: { dbPath: string; contentDir: string; instance: string }, aws?: AppOptions['aws']) {
  const app = buildApp({ dbPath, contentDir, instance, aws })
  t.after(() => app.close())
  const logs: string[] = []
  for (const level of ['info', 'warn'] as const) t.mock.method(app.log, level, (msg: unknown) => { logs.push(String(msg)) })
  await app.ready()
  return { app, logs: () => logs.filter((l) => l.startsWith('Startup sweep')) }
}

test('the startup sweep is skipped without AWS or without Terraform Labs, and a refused sweep does not stop the app', async (t) => {
  const first = await tfApp(t, {})
  await first.app.close()
  const unset = await restart(t, first)
  assert.deepEqual(unset.logs(), ['Startup sweep skipped: AWS is not configured'])

  const aws = fakeAws()
  await testApp(t, { aws: awsOptions(aws.assumeRole) }) // the MVP fixture Tracks: no terraform Labs
  assert.deepEqual(aws.sessions, [], 'no credentials asked for, so no sweep')

  const wrong = await restart(t, first, awsOptions(fakeAws('999988887777').assumeRole))
  assert.equal(wrong.logs().length, 1)
  assert.match(wrong.logs()[0], /^Startup sweep failed\b.*999988887777/s)
  assert.equal((await wrong.app.inject('/api/health')).statusCode, 200)
})

test('the startup sweep runs in a Terraform sandbox with fresh credentials, given exactly the Active and Starting AttemptIds', async (t) => {
  const aws = fakeAws()
  let refuse = false
  const assumeRole: AssumeRole = async (session) => { if (refuse) throw new Error('refused once'); return aws.assumeRole(session) }
  const first = await tfApp(t, { aws: awsOptions(assumeRole) })
  const { app } = first
  const install = aws.sessions[0].match(/^attempt-([0-9a-f]{8})-sweep$/)?.[1]
  assert.ok(install, `the first session is the sweep's: ${aws.sessions[0]}`)
  const passed = (await open(app)).json()
  assert.equal((await app.inject({ method: 'POST', url: `/api/attempts/${passed.id}/check` })).json().attempt.state, 'Passed')
  const gaveUp = (await app.inject({ method: 'POST', url: '/api/labs/fixture-tf/attempts/new' })).json()
  assert.equal((await app.inject({ method: 'POST', url: `/api/attempts/${gaveUp.id}/give-up` })).json().state, 'Gave up')
  const active = (await app.inject({ method: 'POST', url: '/api/labs/fixture-tf/attempts/new' })).json()
  assert.equal(active.state, 'Active')
  refuse = true // the row stays in Starting, as after an expired sign-in
  assert.equal((await app.inject({ method: 'POST', url: '/api/labs/fixture-tf-other/attempts' })).statusCode, 409)
  refuse = false
  await app.close()

  const before = aws.sessions.length
  const { logs } = await restart(t, first, awsOptions(assumeRole))
  assert.equal(aws.sessions[before], `attempt-${install}-sweep`)
  assert.deepEqual(logs(), [`Startup sweep: keep=${install}-${active.id} ${install}-${active.id + 1} region=us-east-1 bucket=${BUCKET} exists=0 aws_access_key_id = AKIAFAKE${String(before + 1).padStart(8, '0')}`])
})

test('a successful startup sweep clears the teardown failure of the Attempts it swept, and keeps the Active ones', async (t) => {
  const aws = fakeAws()
  const first = await tfApp(t, { aws: awsOptions(aws.assumeRole) })
  const { app } = first
  const gaveUp = (await open(app)).json()
  await failTeardown(app, gaveUp.id)
  await app.inject({ method: 'POST', url: `/api/attempts/${gaveUp.id}/give-up` })
  const active = (await app.inject({ method: 'POST', url: '/api/labs/fixture-tf/attempts/new' })).json()
  assert.match((await app.inject(`/api/attempts/${gaveUp.id}`)).json().teardownLog, /teardown exited with code 1/)
  await failTeardown(app, active.id)
  const reset = (await app.inject({ method: 'POST', url: `/api/attempts/${active.id}/reset` })).json()
  assert.equal(reset.state, 'Active')
  assert.match(reset.teardownLog, /teardown exited with code 1/)
  await app.close()

  const { app: again } = await restart(t, first, awsOptions(aws.assumeRole))
  assert.equal((await again.inject(`/api/attempts/${gaveUp.id}`)).json().teardownLog, undefined, 'the sweep removed its resources')
  assert.match((await again.inject(`/api/attempts/${active.id}`)).json().teardownLog, /teardown exited with code 1/, 'kept, so not swept')
})

test('a stateBucket Lab is refused until the state bucket is created, and Delete is refused while its Attempt is unfinished or still has its sandbox', async (t) => {
  const aws = fakeAws()
  const first = await tfApp(t, { aws: awsOptions(aws.assumeRole) })
  const { app } = first
  const openState = () => app.inject({ method: 'POST', url: '/api/labs/fixture-tf-state/attempts' })
  const bucket = (method: 'POST' | 'DELETE') => app.inject({ method, url: '/api/tracks/terraform/state-bucket' })
  const exists = async () => (await app.inject('/api/tracks/terraform')).json().stateBucket
  assert.equal(await exists(), false)
  const refused = await openState()
  assert.equal(refused.statusCode, 409)
  assert.equal(refused.json().error, 'Create the state bucket on the Terraform Track page first')

  const created = await bucket('POST')
  assert.equal(created.statusCode, 200, created.body)
  assert.match(created.json().log, new RegExp(`^state-bucket create bucket=${BUCKET} region=us-east-1 aws_access_key_id = AKIAFAKE`))
  assert.equal(created.json().stateBucket, true)
  assert.equal(await exists(), true, 'recorded, so the page needs no AWS call')
  const attempt = (await openState()).json()
  assert.equal(attempt.state, 'Active')

  const busy = await bucket('DELETE')
  assert.equal(busy.statusCode, 409)
  assert.match(busy.json().error, /Fixture: a Terraform Lab that uses the state bucket/)
  assert.equal((await app.inject({ method: 'POST', url: `/api/attempts/${attempt.id}/check` })).json().attempt.state, 'Passed')
  const kept = await bucket('DELETE')
  assert.equal(kept.statusCode, 409, 'a Passed Attempt keeps its sandbox until left: its teardown needs the state in the bucket')
  assert.match(kept.json().error, /Fixture: a Terraform Lab that uses the state bucket/)
  assert.equal((await app.inject({ method: 'POST', url: '/api/labs/fixture-tf-other/attempts' })).json().state, 'Active')
  const deleted = await bucket('DELETE')
  assert.equal(deleted.statusCode, 200, deleted.body)
  assert.match(deleted.json().log, new RegExp(`^state-bucket delete bucket=${BUCKET}`))
  assert.equal(await exists(), false)
  assert.equal((await openState()).json().state, 'Passed', 'a finished Attempt still shows without the bucket')

  await bucket('POST')
  await app.close()
  const { logs } = await restart(t, first, awsOptions(aws.assumeRole))
  assert.match(logs()[0], new RegExp(`bucket=${BUCKET} exists=1 `), 'the sweep deletes state keys only while the bucket exists')

  const { app: unset } = await tfApp(t, {})
  const r = await unset.inject({ method: 'POST', url: '/api/tracks/terraform/state-bucket' })
  assert.equal(r.statusCode, 409)
  assert.match(r.json().error, /Terraform Track setup/)
})
