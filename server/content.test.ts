import { after, test } from 'node:test'
import assert from 'node:assert/strict'
import { cpSync, mkdirSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { join } from 'node:path'
import { fixturesDir, markVerified } from './test-helpers.ts'
import { contentHash, loadLabs, unverified, type Lab } from './content.ts'

const tmp = mkdtempSync(join(tmpdir(), 'dip-content-'))
after(() => rmSync(tmp, { recursive: true, force: true }))

/** A copy of fixture-basic in `track`, beside a sandbox/ folder holding a Dockerfile. */
function labWithSandbox(track: string) {
  const dir = join(tmp, track, 'labs', 'fixture-basic'), sandbox = join(tmp, track, 'sandbox')
  cpSync(join(fixturesDir, 'docker', 'labs', 'fixture-basic'), dir, { recursive: true })
  mkdirSync(sandbox)
  writeFileSync(join(sandbox, 'Dockerfile'), 'FROM docker:dind\n')
  return { dir, sandbox }
}

for (const track of ['terraform', 'cicd'])
  test(`editing the sandbox folder of a Track with its own image makes its Labs stale: ${track}`, () => {
    const { dir, sandbox } = labWithSandbox(track)
    const before = contentHash(dir)
    markVerified(tmp)
    const lab = { dir } as Lab // unverified reads only dir; loadLab would refuse fixture-basic outside the docker Track
    assert.equal(unverified(lab), undefined)
    writeFileSync(join(sandbox, 'Dockerfile'), 'RUN true\n', { flag: 'a' })
    assert.equal(unverified(lab), 'its content changed since its last self-test')
    assert.notEqual(contentHash(dir), before)
    writeFileSync(join(sandbox, 'extra.txt'), 'any file counts\n')
    assert.notEqual(contentHash(dir), before)
  })

test("a sandbox folder in a Track without its own image does not change its Labs' hashes", () => {
  const { dir, sandbox } = labWithSandbox('docker')
  assert.equal(contentHash(dir), contentHash(join(fixturesDir, 'docker', 'labs', 'fixture-basic')))
  writeFileSync(join(sandbox, 'Dockerfile'), 'RUN true\n', { flag: 'a' })
  assert.equal(contentHash(dir), contentHash(join(fixturesDir, 'docker', 'labs', 'fixture-basic')))
})

test("every Terraform Lab loads and copies the shared provider.tf and check.sh helpers from the Lab template", () => {
  const tracks = join(import.meta.dirname, '..', 'tracks'), template = join(tracks, 'terraform', 'lab-template')
  const read = (...p: string[]) => readFileSync(join(...p), 'utf8')
  const warnings: string[] = []
  const labs = [...loadLabs(tracks, (m) => warnings.push(m)).values()].filter((l) => l.track === 'terraform')
  assert.deepEqual(warnings, [])
  assert.ok(labs.some((l) => l.id === 'tf-first-bucket'))
  for (const lab of labs) {
    assert.equal(read(lab.dir, 'files', 'provider.tf'), read(template, 'files', 'provider.tf'), `${lab.id}: provider.tf`)
    assert.ok(read(lab.dir, 'check.sh').startsWith(read(template, 'check.sh')), `${lab.id}: check.sh starts with the shared helpers`)
    assert.ok(!lab.editorFiles.includes('provider.tf'), `${lab.id}: provider.tf is not an editor file`)
  }
})
