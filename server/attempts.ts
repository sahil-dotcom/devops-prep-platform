import { basename, join } from 'node:path'
import { existsSync, readFileSync } from 'node:fs'
import type { Db } from './db.ts'
import { exampleAppDir, type Lab } from './content.ts'
import type { Isolation, Sandboxes } from './sandbox.ts'
import { AWS_TRACK, credentialsFile, labCredentials, labEnv, NO_STATE_BUCKET, Refused, stateBucket, type AwsConfig, type EnvKind, type AwsCredentials } from './aws.ts'
import { Ajv } from 'ajv'

export type AttemptState = 'Starting' | 'Active' | 'Passed' | 'Gave up'
type Row = { id: number; lab_id: string; state: AttemptState; reset_count: number; reset_at: string | null; hints_used: number; active_seconds: number; number: number; teardown_log: string | null }
export type AttemptView = {
  id: number; labId: string; state: AttemptState; isolation: Isolation
  /** 1 for the Lab's first Attempt, 2 for the next, and so on. */
  number: number; resetCount: number; activeSeconds: number
  /** The hints revealed so far, in lab.yaml order. */
  hints: string[]
  setupFailed?: boolean; setupLog?: string
  /** The last teardown's log, when it failed: this Attempt's AWS resources may still exist. */
  teardownLog?: string
  /** On Start a new Attempt only: the replaced Attempt's teardown log, when it failed. */
  replacedTeardownLog?: string
  /** False when a Passed or Gave up Attempt's sandbox is gone (after leaving or a restart). */
  sandbox?: boolean
}
export type SolutionView = { notes: string; check: string; files: { path: string; mine: string; solution: string }[] }

/** The shared result shape: one per check criterion (and, later, per linter finding). */
export type Result = { id: string; title: string; pass: boolean; message?: string; file?: string; line?: number; column?: number }
export type CheckView = { attempt: AttemptView; results: Result[]; checkError?: string; log: string }

const isResult = new Ajv().compile({
  type: 'object', additionalProperties: false, required: ['id', 'title', 'pass'],
  properties: {
    id: { type: 'string', minLength: 1 }, title: { type: 'string', minLength: 1 }, pass: { type: 'boolean' },
    message: { type: 'string' }, file: { type: 'string' }, line: { type: 'integer', minimum: 1 }, column: { type: 'integer', minimum: 1 },
  },
})

/** check.sh stdout: one JSON Result per non-blank line. No lines or any malformed line is a check error. */
export function parseCheck(stdout: string): { results: Result[]; error?: string } {
  const lines = stdout.split('\n').map((l) => l.trim()).filter(Boolean)
  if (lines.length === 0) return { results: [], error: 'the check printed no results' }
  const results: Result[] = []
  for (const line of lines) {
    let r: unknown
    try { r = JSON.parse(line) } catch { r = undefined }
    if (!isResult(r)) return { results: [], error: `the check printed a malformed line: ${line.slice(0, 200)}` }
    results.push(r as Result)
  }
  return { results }
}

/** Stream one of the Lab's scripts into /run/lab, run it in /lab, and delete it. */
export async function runScript(boxes: Sandboxes, box: string, lab: Lab, script: string, timeoutSeconds: number, env?: string[]) {
  await boxes.putFile(box, `/run/lab/${script}`, readFileSync(join(lab.dir, script)))
  const r = await boxes.run(box, ['sh', `/run/lab/${script}`], { workdir: '/lab', timeoutSeconds, env })
  await boxes.run(box, ['rm', '-rf', '/run/lab'])
  return r
}

/** A path in /lab that is Terraform state: a terraform.tfstate not under .terraform/ (the backend's cache, which setup's init rewrites). */
const isState = (path: string) => /(^|\/)terraform\.tfstate$/.test(path) && !/(^|\/)\.terraform\//.test(path)
/** The AttemptId of a Track script's throwaway sandbox (the sweep, the state bucket buttons): no Attempt row has it, leaving another Lab skips it, cleanup removes it. */
const TRACK_SCRIPT_BOX = 0

const TEARDOWN_TIMEOUT = 180, SWEEP_TIMEOUT = 600, BUCKET_TIMEOUT = 600
/** The Attempts the startup sweep keeps: Active, and Starting (a failed or refused setup the Learner returns to). */
const unfinished = `state in ('Starting', 'Active')`

/** A failed script's log: its output, then why it failed. */
const failureLog = (r: Awaited<ReturnType<typeof runScript>>, what: string, timeout: number) =>
  `${r.stdout}${r.stderr}\n[${r.timedOut ? `${what} timed out after ${timeout} s` : `${what} exited with code ${r.code}`}]`

/**
 * Starting files into /lab, then the Example App into /lab/app when the Lab opts in, then `state` (saved Terraform state, by path in /lab),
 * then setup.sh. Returns the setup log when it fails, else undefined.
 */
export async function setupLab(boxes: Sandboxes, box: string, lab: Lab, env?: string[], state: Record<string, string> = {}): Promise<string | undefined> {
  const files = join(lab.dir, 'files')
  if (existsSync(files)) await boxes.putDir(box, files, '/lab')
  else await boxes.run(box, ['mkdir', '-p', '/lab'])
  if (lab.exampleApp) await boxes.putDir(box, exampleAppDir(lab.dir), '/lab/app')
  for (const [path, content] of Object.entries(state)) await boxes.putFile(box, `/lab/${path}`, content)
  const timeout = lab.setupTimeoutSeconds ?? 120
  const r = await runScript(boxes, box, lab, 'setup.sh', timeout, env)
  return r.code === 0 ? undefined : failureLog(r, 'setup', timeout)
}

/** Run a Terraform Lab's teardown.sh, which destroys the Attempt's AWS resources. Returns its log when it fails, else undefined. */
export async function teardownLab(boxes: Sandboxes, box: string, lab: Lab, env?: string[]): Promise<string | undefined> {
  const r = await runScript(boxes, box, lab, 'teardown.sh', TEARDOWN_TIMEOUT, env)
  return r.code === 0 ? undefined : failureLog(r, 'teardown', TEARDOWN_TIMEOUT)
}

/** The Lab-role credentials file in a sandbox. Written whole, then renamed, so a running terraform never reads half a file. Never in /lab: not an editor file, never in a saved copy. */
export async function writeCredentials(boxes: Sandboxes, box: string, c: AwsCredentials) {
  const r = await boxes.run(box, ['sh', '-c', 'umask 077 && mkdir -p /root/.aws && cat > /root/.aws/.credentials.new && mv /root/.aws/.credentials.new /root/.aws/credentials'],
    { stdin: Buffer.from(credentialsFile(c)) })
  if (r.code !== 0) throw new Error(`writing the AWS credentials into the sandbox failed: ${r.stderr}`)
}

/** Run check.sh and parse its results. */
export async function runCheck(boxes: Sandboxes, box: string, lab: Lab, env?: string[]): Promise<{ results: Result[]; error?: string; log: string }> {
  const timeout = lab.checkTimeoutSeconds ?? 180
  const r = await runScript(boxes, box, lab, 'check.sh', timeout, env)
  const { results, error } = r.timedOut ? { results: [], error: `the check timed out after ${timeout} s` } : parseCheck(r.stdout)
  return { results, error, log: r.stderr }
}

/** A file of the Lab's content, or undefined when it is not there. */
const readLab = (lab: Lab, ...p: string[]) => existsSync(join(lab.dir, ...p)) ? readFileSync(join(lab.dir, ...p), 'utf8') : undefined

export function attempts({ db, boxes, isolation, labs, aws, warn }: { db: Db; boxes: Sandboxes; isolation: Isolation; labs: Map<string, Lab>; aws?: AwsConfig; warn: (msg: string) => void }) {
  const view = (r: Row, extra: Partial<AttemptView> = {}): AttemptView => ({
    id: r.id, labId: r.lab_id, state: r.state, isolation, number: r.number, resetCount: r.reset_count, activeSeconds: r.active_seconds,
    hints: labs.get(r.lab_id)?.hints.slice(0, r.hints_used) ?? [], ...(r.teardown_log !== null && { teardownLog: r.teardown_log }), ...extra,
  })
  const select = 'select *, (select count(*) from attempts b where b.lab_id = attempts.lab_id and b.id <= attempts.id) as number from attempts'
  const get = (id: number) => db.prepare(`${select} where id = ?`).get(id) as Row | undefined
  const latest = (labId: string) => db.prepare(`${select} where lab_id = ? order by id desc limit 1`).get(labId) as Row | undefined
  const now = () => new Date().toISOString()
  // Terraform state goes into the copy beside the editor files: local state must outlive the sandbox, or its resources are orphaned.
  const saveCopy = async (id: number, lab: Lab, box: string) => db.prepare('insert into file_copies (attempt_id, taken_at, files) values (?, ?, ?)')
    .run(id, now(), JSON.stringify({ ...(lab.track === AWS_TRACK && await readState(box)), ...await readFiles(box, lab) }))
  const newAttempt = (lab: Lab) => {
    requireBucket(lab) // before the row, so a refusal leaves no Starting Attempt that would block Delete
    const { lastInsertRowid } = db.prepare(`insert into attempts (lab_id, state, started_at) values (?, 'Starting', ?)`).run(lab.id, now())
    return build(get(Number(lastInsertRowid))!, lab)
  }
  /** An Attempt's row and its Lab, either undefined when gone. */
  const rowAndLab = (id: number) => { const row = get(id); return { row, lab: row && labs.get(row.lab_id) } }
  const setState = (id: number, state: AttemptState) => db.prepare('update attempts set state = ? where id = ?').run(state, id)

  const install = (db.prepare('select id from install').get() as { id: string }).id
  const attemptId = (id: number) => `${install}-${id}`
  /** Fresh Lab-role credentials for a Terraform Attempt, undefined for other Tracks. Throws Refused. */
  const credentials = (id: number, lab: Lab) => lab.track === AWS_TRACK ? labCredentials(aws, attemptId(id)) : undefined
  /** Rewrite a running Terraform sandbox's credentials: before Check (and teardown), and every 45 min. */
  async function rewriteCredentials(id: number, lab: Lab, box: string) {
    const c = await credentials(id, lab)
    if (c) await writeCredentials(boxes, box, c)
  }
  const bucketExists = () => (db.prepare('select state_bucket from install').get() as { state_bucket: number }).state_bucket === 1
  const setBucket = (exists: boolean) => db.prepare('update install set state_bucket = ?').run(exists ? 1 : 0)
  const requireBucket = (lab: Lab) => { if (lab.stateBucket && !bucketExists()) throw new Refused(NO_STATE_BUCKET) }

  /**
   * One of the Track's own scripts (`script`, a path) in a throwaway Terraform sandbox with fresh credentials for the session `<install id>-<name>`,
   * with AWS_REGION and STATE_BUCKET. Returns its output; throws its log when it fails.
   */
  async function trackScript(script: string, name: string, args: string[], env: string[], timeout: number) {
    const creds = await labCredentials(aws, `${install}-${name}`)
    const box = await boxes.create(TRACK_SCRIPT_BOX, AWS_TRACK)
    try {
      await writeCredentials(boxes, box, creds)
      await boxes.putFile(box, '/run/script.sh', readFileSync(script))
      const r = await boxes.run(box, ['sh', '/run/script.sh', ...args], { workdir: '/run', timeoutSeconds: timeout, env: [`AWS_REGION=${aws!.region}`, `STATE_BUCKET=${stateBucket(aws!)}`, ...env] })
      if (r.code !== 0) throw new Error(failureLog(r, basename(script), timeout))
      return r.stdout
    } finally { await boxes.destroy(TRACK_SCRIPT_BOX) }
  }

  /** The per-Attempt environment of a Terraform Attempt's execs; none for other Tracks. */
  const env = (id: number, lab: Lab, kind: EnvKind) => lab.track === AWS_TRACK && aws ? labEnv(aws, attemptId(id), kind) : undefined

  /**
   * teardown.sh in the Attempt's running sandbox, with fresh credentials; Terraform Attempts only. A failure (credentials included)
   * is recorded on the Attempt and logged, and the caller goes on; a success clears the record.
   */
  async function teardown(id: number, lab: Lab, box: string) {
    if (lab.track !== AWS_TRACK) return
    let failed: string | undefined
    try {
      await rewriteCredentials(id, lab, box)
      failed = await teardownLab(boxes, box, lab, env(id, lab, 'script'))
    } catch (e) { failed = (e as Error).message }
    db.prepare('update attempts set teardown_log = ? where id = ?').run(failed ?? null, id)
    if (failed !== undefined) warn(`Teardown failed for Attempt ${attemptId(id)} (${lab.track}/${lab.id}); its AWS resources may still exist:\n${failed}`)
  }

  /**
   * Fresh sandbox, starting files into /lab, then setup.sh streamed into /run/lab, run, and deleted;
   * then the Learner's files from the latest copy taken since the last Reset (none for a new Attempt or right after a Reset).
   */
  async function build(row: Row, lab: Lab): Promise<AttemptView> {
    requireBucket(lab)
    const creds = await credentials(row.id, lab) // first, so a refused Attempt starts no sandbox
    await boxes.destroy(row.id)
    const box = await boxes.create(row.id, lab.track)
    if (creds) await writeCredentials(boxes, box, creds)
    const copy = db.prepare('select files from file_copies where attempt_id = ? and taken_at > ? order by id desc limit 1').get(row.id, row.reset_at ?? '') as { files: string } | undefined
    const saved = Object.entries<string>(copy ? JSON.parse(copy.files) : {})
    // State before setup, which reruns on it (setup is idempotent). A path with a quote would break putFile's shell quoting, so it is not put back.
    const state = Object.fromEntries(saved.filter(([p]) => isState(p) && !lab.editorFiles.includes(p) && !p.includes("'")))
    const setupLog = await setupLab(boxes, box, lab, env(row.id, lab, 'script'), state)
    if (setupLog !== undefined) return view(row, { setupFailed: true, setupLog })
    // Only files that are still editor files: the Attempt continues on the Lab's current content.
    for (const [path, content] of saved)
      if (lab.editorFiles.includes(path)) await boxes.putFile(box, `/lab/${path}`, content)
    if (row.state === 'Passed') return view(row) // a Reset after Passed: Passed stays passed
    setState(row.id, 'Active')
    return view({ ...row, state: 'Active' })
  }

  /**
   * Leaving: save a copy of the files of every other Active Attempt with a running sandbox, then destroy every sandbox
   * but `keep`'s, so only one runs. Starting ones are not copied: their /lab does not hold the Learner's files yet.
   */
  async function leaveOthers(keep?: number) {
    for (const b of await boxes.list()) {
      if (b.attemptId === keep || b.attemptId === TRACK_SCRIPT_BOX) continue // still working
      const { row, lab } = rowAndLab(b.attemptId)
      if (b.running && row?.state === 'Active' && lab) await saveCopy(row.id, lab, b.id)
      // A finished Attempt's AWS resources go with its sandbox. An Active one's wait for the Learner's return.
      if (b.running && (row?.state === 'Passed' || row?.state === 'Gave up') && lab) await teardown(row.id, lab, b.id)
      await boxes.destroy(b.attemptId)
    }
  }

  /** Every state file (isState) under /lab, by path in /lab. */
  async function readState(box: string) {
    const r = await boxes.run(box, ['find', '.', '-name', 'terraform.tfstate', '-type', 'f', '-print0'], { workdir: '/lab' })
    const files: Record<string, string> = {}
    for (const p of r.stdout.split('\0').map((p) => p.slice(2)).filter(isState)) { // without find's ./
      const c = await boxes.run(box, ['cat', '--', p], { workdir: '/lab' })
      if (c.code === 0) files[p] = c.stdout
    }
    return files
  }

  /** The editor files as they are in /lab. A file that is not there is left out. */
  async function readFiles(box: string, lab: Lab) {
    const files: Record<string, string> = {}
    for (const f of lab.editorFiles) {
      const r = await boxes.run(box, ['cat', '--', f], { workdir: '/lab' })
      if (r.code === 0) files[f] = r.stdout
    }
    return files
  }

  return {
    get: (id: number) => { const r = get(id); return r && view(r) },
    latest: (labId: string) => { const r = latest(labId); return r && view(r) },
    /**
     * Per Lab, derived from its Attempts: passed (ever: a later Gave up does not undo it), Attempt count, best active time of a Passed Attempt,
     * and why it is on the Review list: given up with no pass since ('gave-up'), or passed only with hints ('hints'); null when it is not.
     */
    stats: () => new Map((db.prepare(`select lab_id, count(*) as attempts, max(state = 'Passed') as passed, min(iif(state = 'Passed', active_seconds, null)) as best,
        max(state = 'Passed' and hints_used = 0) as clean, max(iif(state = 'Passed', id, null)) as last_pass, max(iif(state = 'Gave up', id, null)) as last_give_up
      from attempts group by lab_id`).all() as { lab_id: string; attempts: number; passed: number; best: number | null; clean: number; last_pass: number | null; last_give_up: number | null }[])
      .map((r) => [r.lab_id, {
        passed: !!r.passed, attempts: r.attempts, bestSeconds: r.best,
        review: r.last_give_up !== null && (r.last_pass ?? 0) < r.last_give_up ? 'gave-up' as const : r.passed && !r.clean ? 'hints' as const : null,
      }])),
    readFiles,

    /** Autosave. cat over exec (putFile), not docker cp, which fails under Sysbox; unlike tar it keeps the file's mode. */
    writeFile: (box: string, path: string, content: string) => boxes.putFile(box, `/lab/${path}`, content),

    /** Stream check.sh into /run/lab, run it in /lab, delete it, and parse its results. All passing moves Active to Passed. */
    async check(id: number, lab: Lab, box: string): Promise<CheckView> {
      await rewriteCredentials(id, lab, box)
      await saveCopy(id, lab, box)
      const { results, error, log } = await runCheck(boxes, box, lab, env(id, lab, 'script'))
      let row = get(id)!
      if (!error && row.state === 'Active' && results.every((c) => c.pass)) {
        db.prepare(`update attempts set state = 'Passed', ended_at = ? where id = ?`).run(now(), id)
        row = { ...row, state: 'Passed' }
      }
      return { attempt: view(row), results, checkError: error, log }
    },

    /**
     * Opening a Lab: resume its latest Attempt if the sandbox runs, rebuild it if it is still Starting or Active,
     * and show a Passed or Gave up one as it is. A new Attempt starts here only for a Lab never attempted.
     */
    async open(lab: Lab): Promise<AttemptView> {
      const last = latest(lab.id)
      await leaveOthers(last?.id)
      if (!last) return newAttempt(lab)
      const running = !!(await boxes.runningId(last.id))
      if (last.state === 'Passed' || last.state === 'Gave up') return view(last, { sandbox: running })
      if (last.state === 'Active' && running) return view(last)
      // Returning: Starting while it rebuilds, so a failed setup leaves it ready for Retry.
      setState(last.id, 'Starting')
      return build({ ...last, state: 'Starting' }, lab)
    },

    /** The terminal's environment for an Attempt. */
    terminalEnv(id: number) {
      const { lab } = rowAndLab(id)
      return (lab && env(id, lab, 'terminal')) ?? []
    },

    /** Fresh credentials into every running Terraform sandbox. */
    async refreshCredentials() {
      for (const b of await boxes.list()) {
        const { lab } = rowAndLab(b.attemptId)
        if (b.running && lab) await rewriteCredentials(b.attemptId, lab, b.id)
      }
    },

    /** Leave every sandbox, saving Active Attempts' files: on shutdown, and at startup for sandboxes left by a crash. */
    leaveAll: () => leaveOthers(),

    /**
     * The startup sweep: `script` (sweep.sh) in a throwaway Terraform sandbox with fresh credentials, given the AttemptIds to keep
     * as arguments. It deletes every Track-tagged resource and state key of any other Attempt. Returns its output; throws on failure.
     * Starting Attempts are kept too: like Active ones, they are the Lab's unfinished Attempt and the Learner returns to them.
     */
    async sweep(script: string) {
      const keep = (db.prepare(`select id from attempts where ${unfinished} order by id`).all() as { id: number }[]).map((r) => attemptId(r.id))
      // State keys only while the bucket exists: listing a bucket that is not there would fail the sweep.
      const out = await trackScript(script, 'sweep', keep, [`STATE_BUCKET_EXISTS=${bucketExists() ? 1 : 0}`], SWEEP_TIMEOUT)
      // Their resources are gone now, so their pages stop warning.
      db.prepare(`update attempts set teardown_log = null where not (${unfinished})`).run()
      return out
    },

    bucketExists,

    /**
     * The Terraform Track page's buttons: `script` (state-bucket.sh) creates or deletes the state bucket, and the record follows.
     * Delete is refused while a stateBucket Lab has an Active or Starting Attempt, or any Attempt with a sandbox: its state is in the bucket.
     * The caller runs these one at a time with the other Attempt changes.
     */
    async stateBucket(script: string, action: 'create' | 'delete') {
      if (action === 'delete') {
        const open = new Set((db.prepare(`select lab_id from attempts where ${unfinished}`).all() as { lab_id: string }[]).map((r) => r.lab_id))
        // A finished Attempt's sandbox too: leaving it runs teardown, which needs the state in the bucket.
        for (const b of await boxes.list()) { const row = get(b.attemptId); if (row) open.add(row.lab_id) }
        const inUse = [...labs.values()].filter((l) => l.stateBucket && open.has(l.id)).map((l) => l.title)
        if (inUse.length) throw new Refused(`The state bucket holds the state of an Attempt of ${inUse.join(', ')}. Pass it or give it up, then open another Lab, first.`)
      }
      try {
        if (action === 'delete') setBucket(false) // first, so no Lab opens on a bucket that is going
        const log = await trackScript(script, 'state-bucket', [action], [], BUCKET_TIMEOUT)
        setBucket(action === 'create')
        return { stateBucket: action === 'create', log }
      } catch (e) {
        if (action === 'delete') setBucket(true) // it may still exist
        throw e instanceof Refused ? e : new Refused(`Could not ${action} the state bucket:\n${(e as Error).message}`)
      }
    },

    /** Start a new Attempt; the caller checks the latest one is Passed or Gave up. Its sandbox goes: only one runs at a time. */
    async startNew(lab: Lab): Promise<AttemptView> {
      const last = latest(lab.id)
      await leaveOthers()
      const replaced = last && get(last.id)!.teardown_log
      const view = await newAttempt(lab)
      return replaced ? { ...view, replacedTeardownLog: replaced } : view
    },

    /**
     * Rebuild the sandbox from scratch, after teardown in the old one. An Active Attempt goes to Starting first, so Check and autosave are refused
     * while it rebuilds and a failed setup leaves it ready for Retry. A Passed one stays Passed.
     */
    async reset(id: number, lab: Lab): Promise<AttemptView> {
      db.prepare(`update attempts set state = iif(state = 'Passed', 'Passed', 'Starting'), reset_count = reset_count + 1, reset_at = ? where id = ?`).run(now(), id)
      // shortcut: with no running sandbox there is nowhere to run teardown, so it is skipped; the Attempt's old resources stay (an Active one is kept by the sweep).
      const box = await boxes.runningId(id)
      if (box) await teardown(id, lab, box)
      return build(get(id)!, lab)
    },

    /** Reveal the next hint. The caller checks the Attempt is Active and a hint is left. */
    revealHint(id: number) {
      db.prepare('update attempts set hints_used = hints_used + 1 where id = ?').run(id)
      return view(get(id)!)
    },

    /** Ends the Attempt. The sandbox stays for comparing; a copy of the files is kept for the Solution view. */
    async giveUp(id: number, lab: Lab): Promise<AttemptView> {
      const box = await boxes.runningId(id)
      if (box) await saveCopy(id, lab, box)
      db.prepare(`update attempts set state = 'Gave up', ended_at = ? where id = ?`).run(now(), id)
      return view(get(id)!, { sandbox: !!box })
    },

    /** solution.md, check.sh, and each editor file: the Learner's last saved copy beside the Solution's (its overlay, else the starting file). */
    solution(id: number, lab: Lab): SolutionView {
      const read = (...p: string[]) => readLab(lab, ...p)
      const copy = db.prepare('select files from file_copies where attempt_id = ? order by id desc limit 1').get(id) as { files: string } | undefined
      const mine: Record<string, string> = copy ? JSON.parse(copy.files) : {}
      return {
        notes: read('solution.md') ?? '', check: read('check.sh') ?? '',
        files: lab.editorFiles.map((path) => ({ path, mine: mine[path] ?? '', solution: read('solution', path) ?? read('files', path) ?? '' })),
      }
    },

    /**
     * A linked Interview Question's file: the Learner's own from the last copy of their latest Passed Attempt of the Lab,
     * else the Solution's (its overlay, else the starting file). A Passed Attempt always has a copy: Check saves one first.
     */
    linkedFile(lab: Lab, path: string): { content: string; mine: boolean } {
      const copy = db.prepare(`select files from file_copies where attempt_id = (select max(id) from attempts where lab_id = ? and state = 'Passed') order by id desc limit 1`)
        .get(lab.id) as { files: string } | undefined
      const mine: string | undefined = copy && JSON.parse(copy.files)[path]
      return mine !== undefined ? { content: mine, mine: true } : { content: readLab(lab, 'solution', path) ?? readLab(lab, 'files', path) ?? '', mine: false }
    },

    /** Heartbeats from an open, visible Lab page; only Active time counts. */
    addActiveTime(id: number, seconds: number) {
      db.prepare(`update attempts set active_seconds = active_seconds + ? where id = ? and state = 'Active'`).run(seconds, id)
    },

    /** Rerun a failed setup on a fresh sandbox. Not a reset: nothing is counted against the Learner. */
    retry: (id: number, lab: Lab) => build(get(id)!, lab),
  }
}
