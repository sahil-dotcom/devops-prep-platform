import { randomUUID } from 'node:crypto'
import { existsSync, readdirSync, readFileSync, statSync, writeFileSync } from 'node:fs'
import { join, resolve } from 'node:path'
import Docker from 'dockerode'
import { contentHash, labDirs, loadLab } from './content.ts'
import { sandboxes, type Sandboxes } from './sandbox.ts'
import { runCheck, runScript, setupLab, type Result } from './attempts.ts'
import { validate } from './validate.ts'

export type SelfTest = { passed: boolean; ranAt: string; contentHash: string; warnings: string[] }
export type SelfTestRun = SelfTest & { track: string; id: string; reason?: string }

const ids = (rs: Result[]) => rs.map((r) => r.id).sort().join(', ')
const failing = (rs: Result[]) => rs.filter((r) => !r.pass).map((r) => r.id).join(', ')

/** Steps 1 to 5 in a fresh sandbox. Returns why the Lab fails, or undefined when it passes. */
async function steps(boxes: Sandboxes, n: number, dir: string, track: string, id: string): Promise<string | undefined> {
  const lab = loadLab(dir, track, id)
  if (typeof lab === 'string') return `step 1: ${lab}`
  const hasOverlay = existsSync(join(dir, 'solution')), hasScript = existsSync(join(dir, 'solution.sh'))
  if (!hasOverlay && !hasScript) return 'step 4: the Lab has no Solution (a solution/ folder or solution.sh)'
  const box = await boxes.create(n, track)
  try {
    const setupLog = await setupLab(boxes, box, lab)
    if (setupLog !== undefined) return `step 2: ${setupLog.trim()}`
    for (const f of lab.editorFiles)
      if ((await boxes.run(box, ['test', '-f', f], { workdir: '/lab' })).code !== 0) return `step 1: editor file ${f} does not exist after setup`

    const untouched = await runCheck(boxes, box, lab)
    if (untouched.error) return `step 3: on the untouched state ${untouched.error}`
    if (untouched.results.every((r) => r.pass)) return 'step 3: the untouched state already passes every criterion'

    if (hasOverlay) await boxes.putDir(box, join(dir, 'solution'), '/lab')
    if (hasScript) {
      const r = await runScript(boxes, box, lab, 'solution.sh', lab.setupTimeoutSeconds ?? 120)
      if (r.code !== 0) return `step 4: solution.sh ${r.timedOut ? 'timed out' : `exited with code ${r.code}`}: ${`${r.stdout}${r.stderr}`.trim()}`
    }

    // Steps 4 and 5: the solved state passes twice, with the untouched state's criterion ids.
    for (const step of [4, 5]) {
      const solved = await runCheck(boxes, box, lab)
      if (solved.error) return `step ${step}: on the solved state ${solved.error}`
      if (ids(solved.results) !== ids(untouched.results)) return `step ${step}: criterion ids changed from [${ids(untouched.results)}] to [${ids(solved.results)}]`
      if (!solved.results.every((r) => r.pass)) return `step ${step}: the Solution fails ${failing(solved.results)}${step === 5 ? ' on a second check' : ''}\n${solved.log.trim()}`
    }
  } finally {
    await boxes.destroy(n)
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

/** Self-test every Lab under contentDir, or only the one with id `only`, and write each Lab's selftest.json. */
export async function selfTest(boxes: Sandboxes, contentDir: string, only?: string): Promise<SelfTestRun[]> {
  const runs: SelfTestRun[] = []
  for (const [n, { track, id, dir }] of labDirs(contentDir).filter((l) => !only || l.id === only).entries()) {
    const hash = contentHash(dir) // before the run, so an edit during the run makes the result stale
    const reason = await steps(boxes, n + 1, dir, track, id)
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
  try { runs = await selfTest(boxes, contentDir, only) } finally { await boxes.cleanup() }
  if (only && runs.length === 0) { console.error(`no Lab ${only} under ${contentDir}`); process.exit(2) }
  for (const r of runs) {
    console.log(`${r.passed ? 'PASS' : 'FAIL'} ${r.track}/${r.id}${r.reason ? `: ${r.reason}` : ''}`)
    for (const w of r.warnings) console.log(`  warning: ${w}`)
  }
  process.exit(runs.every((r) => r.passed) ? 0 : 1)
}
