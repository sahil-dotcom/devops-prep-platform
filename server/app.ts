import { existsSync } from 'node:fs'
import { join } from 'node:path'
import Fastify, { type FastifyReply } from 'fastify'
import fastifyStatic from '@fastify/static'
import fastifyWebsocket from '@fastify/websocket'
import Docker from 'dockerode'
import { openDb } from './db.ts'
import { loadLabs, loadTracks, unverified, type Track } from './content.ts'
import { sandboxes, type Isolation } from './sandbox.ts'
import { attempts as attemptsModel, type AttemptState } from './attempts.ts'
import { validate, type EditorFile } from './validate.ts'
import { answers as answersModel, loadQuestions } from './questions.ts'
import { AWS_TRACK, Refused, type AwsConfig } from './aws.ts'

export type AppOptions = {
  dbPath: string
  contentDir: string
  /** Labels this app's sandboxes; cleanup only ever touches its own instance. */
  instance: string
  isolation?: Isolation
  webRoot?: string
  /** AWS for the Terraform Track; without it Terraform Attempts are refused. */
  aws?: AwsConfig
}

export function buildApp({ dbPath, contentDir, instance, isolation = 'sysbox', webRoot, aws }: AppOptions) {
  const db = openDb(dbPath)
  // No 10 s limit on startup: onReady runs teardown.sh for a crash's sandboxes and the sweep, each in a sandbox.
  const app = Fastify({ logger: { level: process.env.LOG_LEVEL ?? 'info' }, pluginTimeout: 0 })
  const allLabs = loadLabs(contentDir, (msg) => app.log.warn(msg))
  // Only verified Labs reach the API. Startup recomputes hashes but never runs self-test.
  const labs = new Map([...allLabs].filter(([id, lab]) => {
    const why = unverified(lab)
    if (why) app.log.warn(`Lab hidden: ${lab.track}/${id}: ${why}; run npm run selftest ${id}`)
    return !why
  }))
  const tracks = loadTracks(contentDir, (msg) => app.log.warn(msg))
  for (const lab of labs.values())
    if (!tracks.find((t) => t.id === lab.track)?.labs.includes(lab.id)) app.log.warn(`Lab ${lab.track}/${lab.id} is not listed in track.yaml; it goes last in its Level`)
  // Checked against every loaded Lab: a question linked to a hidden Lab stays and still shows the Learner's file, else the Solution's.
  const questions = loadQuestions(contentDir, allLabs, (msg) => app.log.warn(msg))
  const answers = answersModel(db)
  const boxes = sandboxes({ docker: new Docker(), instance, isolation })
  // Every loaded Lab, so leaving a hidden Lab's sandbox still saves the Learner's files; its Attempts reappear once it verifies.
  const attempts = attemptsModel({ db, boxes, isolation, labs: allLabs, aws, warn: (msg) => app.log.warn(msg) })
  // Attempt changes run one at a time, guards included: otherwise two tabs, a reload during setup or StrictMode's double effect
  // both start an Attempt, or one removes the sandbox the other is setting up. One process, so a promise chain is enough.
  let queue: Promise<unknown> = Promise.resolve()
  const serial = (fn: () => unknown) => {
    const run = queue.then(fn)
    queue = run.catch(() => {})
    return run
  }

  app.register(fastifyWebsocket)
  // Localhost app that holds the Docker socket: refuse other sites (CSRF, cross-site WebSocket) and DNS-rebound Host names.
  app.addHook('onRequest', async (req, reply) => {
    const { host = '', origin } = req.headers
    if (!/^(localhost|127\.0\.0\.1|\[::1\])(:\d+)?$/.test(host) || (origin !== undefined && origin !== `http://${host}`))
      return reply.code(403).send({ error: 'cross-site request refused' })
  })
  // Save the Learner's files before sandboxes go. A failure is logged, not fatal: the app must still start and stop.
  const leaveAll = () => attempts.leaveAll().catch((e) => app.log.warn(`could not save an Attempt's files: ${e.message}`))
  // After both, so a crash's sandboxes are torn down first. Awaited: a Lab opened mid-sweep would create resources it cannot see, and destroy its sandbox.
  async function sweep() {
    if (![...allLabs.values()].some((l) => l.track === AWS_TRACK)) return
    if (!aws) return app.log.info('Startup sweep skipped: AWS is not configured')
    try {
      for (const line of (await attempts.sweep(join(contentDir, AWS_TRACK, 'sweep.sh'))).split('\n')) if (line) app.log.info(`Startup sweep: ${line}`)
    } catch (e) { app.log.warn(`Startup sweep failed; Track-tagged AWS resources may be left behind: ${(e as Error).message}`) }
  }
  app.addHook('onReady', () => serial(async () => { await leaveAll(); await boxes.cleanup(); await sweep() }))
  // A role chained from an Identity Center session lasts at most 1 h, and a running shell's environment cannot be refreshed: so a file, every 45 min.
  const refresh = setInterval(() => attempts.refreshCredentials().catch((e) => app.log.warn(`could not refresh AWS credentials: ${e.message}`)), 45 * 60_000)
  app.addHook('onClose', () => serial(async () => { clearInterval(refresh); await leaveAll(); await boxes.cleanup(); db.close() }))
  // Refusals the Learner can fix (wrong account, expired sign-in) keep the API's { error } shape.
  app.setErrorHandler((e, _req, reply) => { if (e instanceof Refused) return reply.code(409).send({ error: e.message }); throw e })

  app.get('/api/health', async () => {
    db.prepare('select 1').get()
    return { ok: true }
  })

  app.get('/api/labs', async () =>
    [...labs.values()].map(({ id, title, track, level, kind }) => ({ id, title, track, level, kind })))

  app.get<{ Params: { id: string } }>('/api/labs/:id', async (req, reply) => {
    const lab = labs.get(req.params.id)
    if (!lab) return reply.code(404).send({ error: 'no such Lab' })
    const { id, title, track, level, kind, editorFiles, instructions, hints } = lab
    return { id, title, track, level, kind, editorFiles, instructions, hintCount: hints.length, isolation }
  })

  app.post<{ Params: { id: string } }>('/api/labs/:id/attempts', async (req, reply) => serial(() => {
    const lab = labs.get(req.params.id)
    if (!lab) return reply.code(404).send({ error: 'no such Lab' })
    return attempts.open(lab)
  }))

  // A new Attempt only after the latest one is Passed or Gave up.
  app.post<{ Params: { id: string } }>('/api/labs/:id/attempts/new', async (req, reply) => serial(() => {
    const lab = labs.get(req.params.id)
    if (!lab) return reply.code(404).send({ error: 'no such Lab' })
    const last = attempts.latest(lab.id)
    if (last && last.state !== 'Passed' && last.state !== 'Gave up') return reply.code(409).send({ error: `this Lab already has an Attempt in ${last.state}` })
    return last ? attempts.startNew(lab) : attempts.open(lab)
  }))

  /**
   * The learning path: a Track's visible Labs by Level, in content order (track.yaml's list, then unlisted Labs by id),
   * each with its stats; Level completion, Next up and the Review list. All derived from the Attempts on each request, never stored.
   */
  function path(track: Track) {
    const stats = attempts.stats(), qstats = answers.stats()
    const rank = (id: string) => { const i = track.labs.indexOf(id); return i < 0 ? Infinity : i }
    const mine = [...labs.values()].filter((l) => l.track === track.id).sort((a, b) => rank(a.id) - rank(b.id) || a.id.localeCompare(b.id))
    const levels = (['beginner', 'intermediate', 'senior'] as const).map((level) => {
      const ls = mine.filter((l) => l.level === level)
        .map(({ id, title, kind }) => ({ id, title, kind, ...(stats.get(id) ?? { passed: false, attempts: 0, bestSeconds: null, review: null }) }))
      // Interview Questions in id order, with their latest score; they do not count towards completing a Level.
      const qs = [...questions.values()].filter((q) => q.track === track.id && q.level === level)
        .map(({ id, title }) => ({ id, title, ...(qstats.get(id) ?? { answers: 0, latestScore: null }) }))
      // A Level with no visible Labs is not complete: there is nothing to have passed.
      return { level, complete: ls.length > 0 && ls.every((l) => l.passed), labs: ls, questions: qs, answered: qs.filter((q) => q.answers > 0).length }
    })
    const all = levels.flatMap((l) => l.labs)
    const next = all.find((l) => !l.passed)
    return {
      // Whether the state bucket exists, as recorded: the Terraform Track page shows Create or Delete by it.
      ...(track.id === AWS_TRACK && { stateBucket: attempts.bucketExists() }),
      id: track.id, title: track.title, levels, nextUp: next ? { id: next.id, title: next.title } : null,
      // Weak spots: visible Labs in path order, then Interview Questions whose latest answer is under 60%, by Level.
      review: [
        ...all.filter((l) => l.review).map(({ id, title, review }) => ({ id, title, reason: review! })),
        ...levels.flatMap((l) => l.questions).filter((q) => q.latestScore !== null && q.latestScore < 0.6)
          .map(({ id, title, latestScore }) => ({ id, title, reason: 'low-score' as const, score: latestScore })),
      ],
    }
  }

  app.get('/api/tracks', async () => tracks.map(({ id, title }) => ({ id, title })))
  app.get<{ Params: { id: string } }>('/api/tracks/:id', async (req, reply) => {
    const track = tracks.find((t) => t.id === req.params.id)
    return track ? path(track) : reply.code(404).send({ error: 'no such Track' })
  })

  // The state bucket, for the Labs that teach S3 state. Each waits until the AWS CLI is done in its sandbox.
  // Serial: a Lab opening mid-Delete would start on a bucket that is going, and two clicks would run the script twice.
  const bucketScript = join(contentDir, AWS_TRACK, 'state-bucket.sh')
  app.post(`/api/tracks/${AWS_TRACK}/state-bucket`, async () => serial(() => attempts.stateBucket(bucketScript, 'create')))
  app.delete(`/api/tracks/${AWS_TRACK}/state-bucket`, async () => serial(() => attempts.stateBucket(bucketScript, 'delete')))

  // The whole question, rubric included: the flow (Key points after submitting, then the Model answer) is the page's job.
  // One local Learner who can read the content files anyway, so the server does not hold the rubric back.
  app.get<{ Params: { id: string } }>('/api/questions/:id', async (req, reply) => {
    const q = questions.get(req.params.id)
    if (!q) return reply.code(404).send({ error: 'no such Interview Question' })
    const lab = q.fromLab && q.file ? allLabs.get(q.fromLab)! : undefined // the loader checked the Lab and file exist
    const labFile = lab && { lab: { id: lab.id, title: lab.title }, path: q.file!, ...attempts.linkedFile(lab, q.file!) }
    return { ...q, labFile, answers: answers.list(q.id) }
  })

  // One answer after the Learner has ticked their Key points. A blank answer with no ticks is a reveal without answering: 0%.
  app.post<{ Params: { id: string }; Body: { answer: string; ticks: number[]; seconds: number } }>('/api/questions/:id/answers', {
    schema: { body: { type: 'object', additionalProperties: false, required: ['answer', 'ticks', 'seconds'], properties: {
      answer: { type: 'string' }, ticks: { type: 'array', uniqueItems: true, items: { type: 'integer', minimum: 0 } }, seconds: { type: 'integer', minimum: 0 },
    } } },
  }, async (req, reply) => {
    const q = questions.get(req.params.id)
    if (!q) return reply.code(404).send({ error: 'no such Interview Question' })
    const { answer, ticks, seconds } = req.body
    if (ticks.some((i) => i >= q.keyPoints.length)) return reply.code(400).send({ error: `this question has ${q.keyPoints.length} Key points` })
    if (!answer.trim() && ticks.length) return reply.code(400).send({ error: 'ticking Key points needs an answer' })
    return answers.add(q, answer, ticks, seconds)
  })

  app.get<{ Params: { id: string } }>('/api/attempts/:id', async (req, reply) =>
    attempts.get(Number(req.params.id)) ?? reply.code(404).send({ error: 'no such Attempt' }))

  /** The Attempt, its Lab and its running sandbox; otherwise sends 404 or 409 and returns undefined. */
  async function withSandbox(id: string, reply: FastifyReply) {
    const attempt = attempts.get(Number(id))
    if (!attempt) return void reply.code(404).send({ error: 'no such Attempt' })
    const lab = labs.get(attempt.labId)
    if (!lab) return void reply.code(404).send({ error: 'no such Lab' })
    const box = attempt.state !== 'Starting' && (await boxes.runningId(attempt.id))
    if (!box) return void reply.code(409).send({ error: 'this Attempt has no running sandbox' })
    return { attempt, lab, box }
  }

  /** The Attempt and its Lab when the Attempt is in one of `states`; otherwise sends 404 or 409 and returns undefined. */
  function inState(id: string, reply: FastifyReply, ...states: AttemptState[]) {
    const attempt = attempts.get(Number(id))
    if (!attempt) return void reply.code(404).send({ error: 'no such Attempt' })
    const lab = labs.get(attempt.labId)
    if (!lab) return void reply.code(404).send({ error: 'no such Lab' })
    if (!states.includes(attempt.state)) return void reply.code(409).send({ error: `this needs an Attempt in ${states.join(' or ')}; this one is ${attempt.state}` })
    return { attempt, lab }
  }

  // Reset and Retry setup wait until the sandbox is rebuilt and setup has run.
  app.post<{ Params: { id: string } }>('/api/attempts/:id/reset', async (req, reply) => serial(() => {
    const a = inState(req.params.id, reply, 'Active', 'Passed')
    return a ? attempts.reset(a.attempt.id, a.lab) : reply
  }))
  app.post<{ Params: { id: string } }>('/api/attempts/:id/retry', async (req, reply) => serial(() => {
    const a = inState(req.params.id, reply, 'Starting')
    return a ? attempts.retry(a.attempt.id, a.lab) : reply
  }))

  app.post<{ Params: { id: string } }>('/api/attempts/:id/hints', async (req, reply) => {
    const a = inState(req.params.id, reply, 'Active')
    if (!a) return reply
    if (a.attempt.hints.length >= a.lab.hints.length) return reply.code(409).send({ error: 'no hints left' })
    return attempts.revealHint(a.attempt.id)
  })

  app.post<{ Params: { id: string } }>('/api/attempts/:id/give-up', async (req, reply) => serial(() => {
    const a = inState(req.params.id, reply, 'Active')
    return a ? attempts.giveUp(a.attempt.id, a.lab) : reply
  }))

  app.get<{ Params: { id: string } }>('/api/attempts/:id/solution', async (req, reply) => {
    const a = inState(req.params.id, reply, 'Gave up')
    return a ? attempts.solution(a.attempt.id, a.lab) : reply
  })

  // Sent every 15 s or so while the Lab page is open and visible. Localhost and one Learner, so the client's count is trusted.
  app.post<{ Params: { id: string }; Body: { seconds: number } }>('/api/attempts/:id/active-time', {
    schema: { body: { type: 'object', additionalProperties: false, required: ['seconds'], properties: { seconds: { type: 'integer', minimum: 1, maximum: 60 } } } },
  }, async (req, reply) => {
    attempts.addActiveTime(Number(req.params.id), req.body.seconds)
    return reply.code(204).send()
  })

  app.post<{ Params: { id: string } }>('/api/attempts/:id/check', async (req, reply) => serial(async () => {
    const a = await withSandbox(req.params.id, reply)
    return a ? attempts.check(a.attempt.id, a.lab, a.box) : reply
  }))

  app.get<{ Params: { id: string } }>('/api/attempts/:id/files', async (req, reply) => {
    const a = await withSandbox(req.params.id, reply)
    return a ? attempts.readFiles(a.box, a.lab) : reply
  })

  // Only the Lab's editorFiles can be written: the path goes into a shell command in the sandbox.
  app.put<{ Params: { id: string }; Body: { path: string; content: string } }>('/api/attempts/:id/files', {
    schema: { body: { type: 'object', additionalProperties: false, required: ['path', 'content'], properties: { path: { type: 'string' }, content: { type: 'string' } } } },
  }, async (req, reply) => {
    const a = await withSandbox(req.params.id, reply)
    if (!a) return reply
    if (!a.lab.editorFiles.includes(req.body.path)) return reply.code(400).send({ error: `${req.body.path} is not an editor file of this Lab` })
    await attempts.writeFile(a.box, req.body.path, req.body.content)
    return reply.code(204).send()
  })

  // Lint as the Learner types: hadolint for Dockerfiles, the Compose schema for compose files, tflint for .tf files, actionlint for workflows
  // (with the Lab's other editor files as the Learner has them, so callers are checked against local callees). No sandbox involved.
  const editorFileSchema = { type: 'object', additionalProperties: false, required: ['path', 'content'], properties: { path: { type: 'string' }, content: { type: 'string' } } }
  app.post<{ Body: EditorFile & { files?: EditorFile[] } }>('/api/validate', {
    schema: { body: { ...editorFileSchema, properties: { ...editorFileSchema.properties, files: { type: 'array', maxItems: 50, items: editorFileSchema } } } },
  }, async (req) => validate(req.body.path, req.body.content, req.body.files))

  // Keystrokes in, output out. A text frame starting with \x01 is a control frame: {"cols","rows"} for resize.
  app.register(async (scope) => {
    scope.get<{ Params: { id: string } }>('/api/attempts/:id/terminal', { websocket: true }, async (socket, req) => {
      // Listen before any await, so frames sent while the shell starts are queued, not lost.
      const early: { m: Buffer; isBinary: boolean }[] = []
      let onFrame = (m: Buffer, isBinary: boolean) => { early.push({ m, isBinary }) }
      socket.on('message', (m: Buffer, isBinary: boolean) => onFrame(m, isBinary))
      const box = await boxes.runningId(Number(req.params.id))
      if (!box) return socket.close(4404, 'no running sandbox for this Attempt')
      const { stream, resize } = await boxes.terminal(box, attempts.terminalEnv(Number(req.params.id)))
      stream.on('data', (d: Buffer) => socket.send(d))
      stream.on('end', () => socket.close())
      socket.on('close', () => stream.end())
      onFrame = (m, isBinary) => {
        const s = m.toString()
        if (!isBinary && s.startsWith('\x01')) { const { cols, rows } = JSON.parse(s.slice(1)); resize(cols, rows) }
        else stream.write(m)
      }
      for (const f of early) onFrame(f.m, f.isBinary)
    })
  })

  if (webRoot && existsSync(webRoot)) {
    app.register(fastifyStatic, { root: webRoot })
    // Client-side routes fall back to the shell; unknown /api routes stay 404.
    app.setNotFoundHandler((req, reply) =>
      req.url.startsWith('/api/') ? reply.code(404).send({ error: 'not found' }) : reply.sendFile('index.html'))
  }
  return app
}
