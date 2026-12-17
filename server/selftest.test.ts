// Runs against the real Docker engine with Sysbox. Needs `docker compose up -d hubmirror` (it creates labnet).
import { after, test, type TestContext } from 'node:test'
import assert from 'node:assert/strict'
import Docker from 'dockerode'
import { cpSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { join } from 'node:path'
import { randomUUID } from 'node:crypto'
import { fixturesDir } from './test-helpers.ts'
import { contentHash } from './content.ts'
import { sandboxes } from './sandbox.ts'
import { selfTest } from './selftest.ts'

const boxes = sandboxes({ docker: new Docker(), instance: `test-${randomUUID().slice(0, 8)}`, isolation: 'sysbox' })
const tmp = mkdtempSync(join(tmpdir(), 'dip-selftest-'))
after(async () => { await boxes.cleanup(); rmSync(tmp, { recursive: true, force: true }) })

/** Self-test a copy of one fixture Lab, so the committed fixtures never get a selftest.json. */
async function run(id: string, from = join(import.meta.dirname, 'fixtures', 'selftest')) {
  const contentDir = join(tmp, id)
  cpSync(join(from, 'docker', 'labs', id), join(contentDir, 'docker', 'labs', id), { recursive: true })
  const [r] = await selfTest(boxes, contentDir, id)
  return { ...r, dir: join(contentDir, 'docker', 'labs', id) }
}

test('a good Lab passes and gets a selftest.json whose hash covers its files', async () => {
  const r = await run('fixture-basic', fixturesDir)
  assert.equal(r.reason, undefined)
  const written = JSON.parse(readFileSync(join(r.dir, 'selftest.json'), 'utf8'))
  assert.deepEqual(Object.keys(written).sort(), ['contentHash', 'passed', 'ranAt', 'warnings'])
  assert.equal(written.passed, true)
  assert.equal(written.contentHash, contentHash(r.dir))
  writeFileSync(join(r.dir, 'solution', 'hello.txt'), 'edited')
  assert.notEqual(contentHash(r.dir), written.contentHash)
})

for (const [id, reason] of [
  ['st-bad-schema', /^step 1: lab\.yaml invalid/],
  ['st-untouched-passes', /^step 3: the untouched state already passes/],
  ['st-malformed', /^step 3: .*malformed line/],
  ['st-solution-fails', /^step 4: the Solution fails answer/],
  ['st-ids-change', /^step 4: criterion ids changed/],
  ['st-second-run-fails', /^step 5: .*second check/],
] as const) {
  test(`${id} is rejected`, async () => {
    const r = await run(id)
    assert.equal(r.passed, false)
    assert.match(r.reason ?? '', reason)
    assert.equal(JSON.parse(readFileSync(join(r.dir, 'selftest.json'), 'utf8')).passed, false)
  })
}

/** Sandboxes on an internal network: they reach the mirror (as hubmirror) and nothing else, as in the offline preload task. */
async function offlineBoxes(t: TestContext) {
  const docker = new Docker()
  const name = `dip-offline-${randomUUID().slice(0, 8)}`
  const net = await docker.createNetwork({ Name: name, Internal: true })
  const [mirror] = await docker.listContainers({ filters: { label: ['com.docker.compose.service=hubmirror'] } })
  assert.ok(mirror, 'needs the hubmirror running: docker compose up -d hubmirror')
  await net.connect({ Container: mirror.Id, EndpointConfig: { Aliases: ['hubmirror'] } })
  const offline = sandboxes({ docker, instance: `test-${randomUUID().slice(0, 8)}`, isolation: 'sysbox', network: name })
  t.after(async () => { await offline.cleanup(); await net.disconnect({ Container: mirror.Id, Force: true }).catch(() => {}); await net.remove() })
  return { docker, offline }
}

test('a Lab using the Example App passes self-test with the network cut, and editing the app makes it stale', async (t) => {
  const { offline } = await offlineBoxes(t)
  const probe = await offline.create(99, 'docker')
  assert.notEqual((await offline.run(probe, ['wget', '-q', '-T', '5', '-O', '/dev/null', 'https://pypi.org'])).code, 0, 'the sandbox has no internet')
  await offline.destroy(99)

  const contentDir = join(tmp, 'example-app')
  cpSync(join(import.meta.dirname, 'fixtures', 'selftest', 'docker', 'labs', 'st-example-app'), join(contentDir, 'docker', 'labs', 'st-example-app'), { recursive: true })
  cpSync(join(import.meta.dirname, '..', 'tracks', 'docker', 'example-app'), join(contentDir, 'docker', 'example-app'), { recursive: true })
  const [r] = await selfTest(offline, contentDir, 'st-example-app')
  assert.equal(r.reason, undefined)
  assert.equal(r.passed, true)

  const dir = join(contentDir, 'docker', 'labs', 'st-example-app'), other = join(contentDir, 'docker', 'labs', 'fixture-basic')
  cpSync(join(fixturesDir, 'docker', 'labs', 'fixture-basic'), other, { recursive: true })
  const otherHash = contentHash(other)
  assert.equal(contentHash(dir), r.contentHash)
  writeFileSync(join(contentDir, 'docker', 'example-app', 'app.py'), '# edited\n', { flag: 'a' })
  assert.notEqual(contentHash(dir), r.contentHash, 'the hash covers the Example App')
  assert.equal(contentHash(other), otherHash, 'a Lab with exampleApp: false is unaffected')
})

test('a Terraform Lab gets the Terraform sandbox: its tools work and init installs the pinned providers with no registry access', async (t) => {
  const { docker, offline } = await offlineBoxes(t)
  const tf = await offline.create(98, 'terraform'), plain = await offline.create(97, 'docker')
  assert.notEqual((await offline.run(tf, ['wget', '-q', '-T', '5', '-O', '/dev/null', 'https://registry.terraform.io'])).code, 0, 'the sandbox cannot reach the registry')
  assert.notEqual((await docker.getContainer(tf).inspect()).Config.Image, 'docker:dind')
  assert.equal((await docker.getContainer(plain).inspect()).Config.Image, 'docker:dind', 'other Tracks keep the plain sandbox')
  await offline.destroy(98); await offline.destroy(97)

  const contentDir = join(tmp, 'terraform')
  cpSync(join(import.meta.dirname, 'fixtures', 'selftest', 'terraform', 'labs', 'st-terraform'), join(contentDir, 'terraform', 'labs', 'st-terraform'), { recursive: true })
  const [r] = await selfTest(offline, contentDir, 'st-terraform')
  assert.equal(r.reason, undefined)
  assert.equal(r.passed, true)
})

test('a CI/CD Lab gets the CI/CD sandbox: actionlint, python3 with PyYAML and git work with the network cut', async (t) => {
  const { docker, offline } = await offlineBoxes(t)
  const box = await offline.create(96, 'cicd')
  assert.notEqual((await docker.getContainer(box).inspect()).Config.Image, 'docker:dind')
  await offline.destroy(96)

  const contentDir = join(tmp, 'cicd')
  cpSync(join(import.meta.dirname, 'fixtures', 'selftest', 'cicd', 'labs', 'st-cicd'), join(contentDir, 'cicd', 'labs', 'st-cicd'), { recursive: true })
  const [r] = await selfTest(offline, contentDir, 'st-cicd')
  assert.equal(r.reason, undefined)
  assert.equal(r.passed, true)
  // Step 6 lints the Solution's workflows as a set: a caller sees its local callee, and a missing required input still warns.
  assert.equal(r.warnings.length, 1, r.warnings.join('\n'))
  assert.match(r.warnings[0], /^\.github\/workflows\/bad-caller\.yml:4 workflow-call: input "python-version" is required/)
})
