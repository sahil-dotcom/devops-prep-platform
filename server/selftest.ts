import { randomUUID } from 'node:crypto'
import { existsSync, readdirSync, readFileSync, statSync, writeFileSync } from 'node:fs'
import { join, resolve } from 'node:path'
import { setTimeout as sleep } from 'node:timers/promises'
import Docker from 'dockerode'
import { contentHash, labDirs, loadLab, type Lab } from './content.ts'
import { sandboxes, type RunResult, type Sandboxes } from './sandbox.ts'
import { runCheck, runScript, setupLab, teardownLab, writeCredentials, type Result } from './attempts.ts'
import { AWS_TRACK, awsFromEnv, labCredentials, labEnv, NO_STATE_BUCKET, Refused, stateBucket, type AwsConfig, type AwsCredentials } from './aws.ts'
import { validate } from './validate.ts'

export type SelfTest = { passed: boolean; ranAt: string; contentHash: string; warnings: string[] }
/**
 * A Terraform Lab that could not run has its message in `reason` and writes no selftest.json. It is `skipped` with no AWS settings,
 * or for a stateBucket Lab with no state bucket; any other refusal (wrong account, expired sign-in) fails it.
 */
export type SelfTestRun = SelfTest & { track: string; id: string; reason?: string; skipped?: true }
/** The ARNs of the resources still tagged with an AttemptId, looked up with `run` (a command in the Lab's sandbox, with its credentials). Tests pass a fake. */
export type Leftovers = (run: (cmd: string[]) => Promise<RunResult>, attemptId: string) => Promise<string[]>
/** Whether the state bucket exists, looked up with `run` like Leftovers. Tests pass a fake. */
export type BucketExists = (run: (cmd: string[]) => Promise<RunResult>, bucket: string) => Promise<boolean>
export type SelfTestOptions = { aws?: AwsConfig; leftovers?: Leftovers; stateBucketExists?: BucketExists }

/** The real lookup: GetResources with the AWS CLI in the sandbox. The Lab role may call it (ADR 0003). */
export const getResources: Leftovers = async (run, attemptId) => {
  const r = await run(['aws', 'resourcegroupstaggingapi', 'get-resources', '--tag-filters', `Key=AttemptId,Values=${attemptId}`,
    '--query', 'ResourceTagMappingList[].ResourceARN', '--output', 'text'])
  if (r.code !== 0) throw new Error(`GetResources failed: ${`${r.stdout}${r.stderr}`.trim()}`)
  return r.stdout.split(/\s+/).filter((a) => a && a !== 'None')
}

/** The real lookup: head-bucket with the AWS CLI in the sandbox. Any failure counts as missing: the run is skipped, never failed. */
export const headBucket: BucketExists = async (run, bucket) => (await run(['aws', 's3api', 'head-bucket', '--bucket', bucket])).code === 0

/** A Terraform run's AttemptId, its Lab-role credentials, and the lookup for step 7. */
type AwsRun = { config: AwsConfig; attemptId: string; credentials: AwsCredentials; leftovers: Leftovers; stateBucketExists: BucketExists }
const LEFTOVER_WINDOW = 15_000

const ids = (rs: Result[]) => rs.map((r) => r.id).sort().join(', ')
const failing = (rs: Result[]) => rs.filter((r) => !r.pass).map((r) => r.id).join(', ')

/** Steps 1 to 5, then step 7 for a Terraform Lab, in a fresh sandbox. Returns why the Lab fails, or undefined when it passes. */
async function steps(boxes: Sandboxes, n: number, dir: string, track: string, id: string, aws?: AwsRun): Promise<string | undefined> {
  const lab = loadLab(dir, track, id)
  if (typeof lab === 'string') return `step 1: ${lab}`
  const hasOverlay = existsSync(join(dir, 'solution')), hasScript = existsSync(join(dir, 'solution.sh'))
  if (!hasOverlay && !hasScript) return 'step 4: the Lab has no Solution (a solution/ folder or solution.sh)'
  const box = await boxes.create(n, track)
  const env = aws && labEnv(aws.config, aws.attemptId, 'script')
  try {
    if (aws) await writeCredentials(boxes, box, aws.credentials)
    // Self-test never creates the Learner's state bucket: a stateBucket Lab is skipped without it, as the app refuses to open one (409).
    if (aws && lab.stateBucket && !await aws.stateBucketExists((cmd) => boxes.run(box, cmd, { env }), stateBucket(aws.config)))
      throw new Refused(NO_STATE_BUCKET)
    let failed: string | undefined, leaked: string | undefined
    // Step 7 runs whatever steps 2 to 5 did (a throw included), so a failed run cleans up too, and its leak is reported beside the first failure.
    try { failed = await solve(boxes, box, lab, hasOverlay, hasScript, env) } finally { if (aws) leaked = await teardown(boxes, box, lab, env!, aws) }
    return [failed, leaked].filter(Boolean).join('\n') || undefined
  } finally {
    await boxes.destroy(n)
  }
}

/** Step 7: teardown.sh exits 0, then the lookup finds nothing tagged with the AttemptId within the retry window. */
async function teardown(boxes: Sandboxes, box: string, lab: Lab, env: string[], { attemptId, leftovers }: AwsRun) {
  const log = await teardownLab(boxes, box, lab, env)
  if (log !== undefined) return `step 7: ${log.trim()}`
  const run = (cmd: string[]) => boxes.run(box, cmd, { env })
  const deadline = Date.now() + LEFTOVER_WINDOW
  try {
    for (;;) {
      const left = await leftovers(run, attemptId)
      if (left.length === 0) return
      if (Date.now() > deadline) return `step 7: teardown left ${left.join(', ')}`
      await sleep(3000) // GetResources is eventually consistent: a deleted resource can be listed for a few seconds
    }
  } catch (e) { return `step 7: ${(e as Error).message}` }
}

/** Steps 2 to 5 in a running sandbox. */
async function solve(boxes: Sandboxes, box: string, lab: Lab, hasOverlay: boolean, hasScript: boolean, env?: string[]): Promise<string | undefined> {
  const setupLog = await setupLab(boxes, box, lab, env)
  if (setupLog !== undefined) return `step 2: ${setupLog.trim()}`
  for (const f of lab.editorFiles)
    if ((await boxes.run(box, ['test', '-f', f], { workdir: '/lab' })).code !== 0) return `step 1: editor file ${f} does not exist after setup`

  const untouched = await runCheck(boxes, box, lab, env)
  if (untouched.error) return `step 3: on the untouched state ${untouched.error}`
  if (untouched.results.every((r) => r.pass)) return 'step 3: the untouched state already passes every criterion'

  if (hasOverlay) await boxes.putDir(box, join(lab.dir, 'solution'), '/lab')
  if (hasScript) {
    const r = await runScript(boxes, box, lab, 'solution.sh', lab.setupTimeoutSeconds ?? 120, env)
    if (r.code !== 0) return `step 4: solution.sh ${r.timedOut ? 'timed out' : `exited with code ${r.code}`}: ${`${r.stdout}${r.stderr}`.trim()}`
  }

  // Steps 4 and 5: the solved state passes twice, with the untouched state's criterion ids.
  for (const step of [4, 5]) {
    const solved = await runCheck(boxes, box, lab, env)
    if (solved.error) return `step ${step}: on the solved state ${solved.error}`
    if (ids(solved.results) !== ids(untouched.results)) return `step ${step}: criterion ids changed from [${ids(untouched.results)}] to [${ids(solved.results)}]`
    if (!solved.results.every((r) => r.pass)) return `step ${step}: the Solution fails ${failing(solved.results)}${step === 5 ? ' on a second check' : ''}\n${solved.log.trim()}`
  }
}

/** Step 6, warnings only: the linters on every file of the Solution folder, workflows as a set. */
async function lint(dir: string) {
  const solution = join(dir, 'solution')
  if (!existsSync(solution)) return []
  const warnings: string[] = []
  const files = (readdirSync(solution, { recursive: true }) as string[]).sort().filter((f) => statSync(join(solution, f)).isFile())
    .map((path) => ({ path, content: readFileSync(join(solution, path), 'utf8') }))
  for (const { path: f, content } of files) {
    try {
      // The other files too, so a workflow is linted with the local callees it calls.
      for (const r of await validate(f, content, files.filter((o) => o.path !== f)))
        warnings.push(`${f}${r.line ? `:${r.line}` : ''} ${r.id}: ${r.message ?? r.title}`)
    } catch (e) { warnings.push(`${f}: could not lint (${(e as Error).message})`) }
  }
  return warnings
}

const notRun = (contentHash: string, track: string, id: string, reason: string, skipped: boolean): SelfTestRun =>
  ({ passed: false, ranAt: new Date().toISOString(), contentHash, warnings: [], track, id, reason, ...(skipped && { skipped: true as const }) })

/**
 * Self-test every Lab under contentDir, or only the one with id `only`, and write each Lab's selftest.json.
 * A Terraform Lab runs on real AWS as a fresh AttemptId with the Lab role. It is skipped with no AWS settings, or when it is a stateBucket Lab
 * and the state bucket does not exist; any other refusal of the Lab role fails it.
 */
export async function selfTest(boxes: Sandboxes, contentDir: string, only?: string, { aws, leftovers = getResources, stateBucketExists = headBucket }: SelfTestOptions = {}): Promise<SelfTestRun[]> {
  const runs: SelfTestRun[] = []
  for (const [n, { track, id, dir }] of labDirs(contentDir).filter((l) => !only || l.id === only).entries()) {
    const hash = contentHash(dir) // before the run, so an edit during the run makes the result stale
    let reason: string | undefined
    try {
      let awsRun: AwsRun | undefined
      if (track === AWS_TRACK) {
        // At most 8 random characters: tf-first-bucket's bucket name is 55 plus the AttemptId's part after the first hyphen, and S3 allows 63.
        const attemptId = `selftest-${randomUUID().slice(0, 8)}`
        awsRun = { config: aws!, attemptId, credentials: await labCredentials(aws, attemptId), leftovers, stateBucketExists }
      }
      reason = await steps(boxes, n + 1, dir, track, id, awsRun)
    } catch (e) {
      if (!(e instanceof Refused)) throw e
      runs.push(notRun(hash, track, id, e.message, !aws || e.message === NO_STATE_BUCKET))
      continue
    }
    const result: SelfTest = { passed: !reason, ranAt: new Date().toISOString(), contentHash: hash, warnings: await lint(dir) }
    writeFileSync(join(dir, 'selftest.json'), JSON.stringify(result, null, 2) + '\n')
    runs.push({ ...result, track, id, reason })
  }
  return runs
}

if (import.meta.main) {
  const only = process.argv[2]
  const contentDir = resolve(process.env.CONTENT_DIR ?? 'tracks')
  const boxes = sandboxes({
    docker: new Docker(), instance: `selftest-${randomUUID().slice(0, 8)}`,
    isolation: process.env.SANDBOX_ISOLATION === 'privileged' ? 'privileged' : 'sysbox',
  })
  let runs: SelfTestRun[] = []
  try { runs = await selfTest(boxes, contentDir, only, { aws: awsFromEnv(process.env) }) } finally { await boxes.cleanup() }
  if (only && runs.length === 0) { console.error(`no Lab ${only} under ${contentDir}`); process.exit(2) }
  for (const r of runs) {
    console.log(`${r.skipped ? 'SKIP' : r.passed ? 'PASS' : 'FAIL'} ${r.track}/${r.id}${r.reason ? `: ${r.reason}` : ''}`)
    for (const w of r.warnings) console.log(`  warning: ${w}`)
  }
  const count = (f: (r: SelfTestRun) => unknown) => runs.filter(f).length
  console.log(`${count((r) => r.passed)} passed, ${count((r) => !r.passed && !r.skipped)} failed, ${count((r) => r.skipped)} skipped`)
  process.exit(runs.every((r) => r.passed || r.skipped) ? 0 : 1)
}
