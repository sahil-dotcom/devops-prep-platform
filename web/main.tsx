import { StrictMode, useCallback, useEffect, useRef, useState } from 'react'
import { createRoot } from 'react-dom/client'
import { Terminal } from './Terminal.tsx'
import { Editor, SolutionDiff, type EditorHandle, type Result } from './Editor.tsx'
import { api } from './api.ts'
import './styles.css'

type LabSummary = { id: string; title: string; track: string; level: string; kind: string }
type PathLab = { id: string; title: string; kind: string; passed: boolean; attempts: number; bestSeconds: number | null; review: 'gave-up' | 'hints' | null }
type PathQuestion = { id: string; title: string; answers: number; latestScore: number | null }
type Path = {
  id: string; title: string; nextUp: { id: string; title: string } | null; review: { id: string; title: string; reason: 'gave-up' | 'hints' | 'low-score'; score?: number }[]
  levels: { level: string; complete: boolean; labs: PathLab[]; questions: PathQuestion[]; answered: number }[]
  /** Terraform Track only: whether the state bucket exists, as the app recorded it. */
  stateBucket?: boolean
}
type Answer = { id: number; answer: string; ticks: number[]; score: number; answeredAt: string; seconds: number }
type Question = {
  id: string; track: string; level: string; title: string; prompt: string; keyPoints: string[]; modelAnswer: string
  followUps: { question: string; answer: string }[]; answers: Answer[]
  labFile?: { lab: { id: string; title: string }; path: string; content: string; mine: boolean }
}
type Lab = LabSummary & { instructions: string; editorFiles: string[]; hintCount: number; isolation: 'sysbox' | 'privileged' }
type Attempt = {
  id: number; state: 'Starting' | 'Active' | 'Passed' | 'Gave up'; isolation: string; number: number; resetCount: number; activeSeconds: number
  hints: string[]; setupFailed?: boolean; setupLog?: string; teardownLog?: string; replacedTeardownLog?: string; sandbox?: boolean
}
type Solution = { notes: string; check: string; files: { path: string; mine: string; solution: string }[] }
type CheckRun = { attempt: Attempt; results: Result[]; checkError?: string; log: string }

function Home() {
  const [tracks, setTracks] = useState<{ id: string; title: string }[]>()
  useEffect(() => { api<{ id: string; title: string }[]>('/api/tracks').then(setTracks) }, [])
  return (
    <main>
      <h1>DevOps Interview Prep</h1>
      {!tracks ? <p>Loading…</p> : tracks.length === 0 ? <p>No Tracks yet.</p> : (
        <ul>{tracks.map((t) => <li key={t.id}><a href={`/tracks/${t.id}`}>{t.title}</a></li>)}</ul>
      )}
    </main>
  )
}

const levelNames: Record<string, string> = { beginner: 'Beginner', intermediate: 'Intermediate', senior: 'Senior' }
const duration = (s: number) => s < 60 ? `${s} s` : `${Math.round(s / 60)} min`

/** The learning path: Levels in order, every Lab open, one Next up. */
function TrackPage({ id }: { id: string }) {
  const [path, setPath] = useState<Path>()
  const [error, setError] = useState<string>()
  useEffect(() => { api<Path>(`/api/tracks/${id}`).then(setPath).catch((e) => setError(e.message)) }, [id])
  if (error) return <main><p role="alert">Could not open this Track: {error}</p><a href="/">Back</a></main>
  if (!path) return <main><p>Loading…</p></main>
  const any = path.levels.some((l) => l.labs.length > 0)
  return (
    <main>
      <a href="/">All Tracks</a>
      <h1>{path.title}</h1>
      {id === 'terraform' && <p role="note">This Track needs internet and your AWS sandbox account: see "Terraform Track setup" in the README.</p>}
      {path.stateBucket !== undefined && <StateBucket exists={path.stateBucket} onChange={(b) => setPath((p) => p && { ...p, stateBucket: b })} />}
      <p>{path.nextUp ? <>Next up: <a href={`/labs/${path.nextUp.id}`}>{path.nextUp.title}</a></> : any ? 'Every Lab is passed.' : 'No Labs yet.'}</p>
      {any && (
        <section aria-labelledby="review">
          <h2 id="review">Review list</h2>
          {path.review.length === 0 ? <p className="muted">Nothing to review.</p> : (
            <ul>{path.review.map((r) => (
              <li key={`${r.reason}-${r.id}`}><a href={`/${r.reason === 'low-score' ? 'questions' : 'labs'}/${r.id}`}>{r.title}</a> <span className="muted">· {
                r.reason === 'gave-up' ? 'given up, not passed since' : r.reason === 'hints' ? 'passed only with hints' : `Interview Question, latest ${percent(r.score!)}`}</span></li>
            ))}</ul>
          )}
        </section>
      )}
      {path.levels.map((l) => (
        <section key={l.level} aria-labelledby={`level-${l.level}`}>
          <h2 id={`level-${l.level}`}>{levelNames[l.level]}{l.complete && <> <Icon name="pass" tone="ok" /> Complete</>}</h2>
          {l.labs.length === 0 ? <p className="muted">No Labs yet.</p> : (
            <ol>{l.labs.map((lab) => (
              <li key={lab.id} aria-current={path.nextUp?.id === lab.id ? 'step' : undefined}>
                <a href={`/labs/${lab.id}`}>{lab.title}</a>
                {lab.kind === 'break-and-fix' && ' (break and fix)'}
                {path.nextUp?.id === lab.id && <strong> <Icon name="back" /> Next up</strong>}
                <span className="muted"> · {lab.passed ? <><Icon name="pass" tone="ok" /> Passed</> : 'Not passed'} · {plural(lab.attempts, 'Attempt')}{lab.bestSeconds !== null && ` · best ${duration(lab.bestSeconds)}`}</span>
              </li>
            ))}</ol>
          )}
          {l.questions.length > 0 && <>
            <h3>Interview Questions: answered {l.answered} of {l.questions.length}</h3>
            <ul>{l.questions.map((q) => (
              <li key={q.id}>
                <a href={`/questions/${q.id}`}>{q.title}</a>
                <span className="muted"> · {q.latestScore === null ? 'not answered' : `latest ${percent(q.latestScore)} · ${plural(q.answers, 'answer')}`}</span>
              </li>
            ))}</ul>
          </>}
        </section>
      ))}
    </main>
  )
}

/** Create or delete the S3 state bucket, which only the Labs that teach S3 state use. The request waits until the AWS CLI is done. */
function StateBucket({ exists, onChange }: { exists: boolean; onChange: (exists: boolean) => void }) {
  const [busy, setBusy] = useState<string>()
  const [error, setError] = useState<string>()
  const act = async (method: 'POST' | 'DELETE') => {
    if (method === 'DELETE' && !confirm('Delete the state bucket and every state file version in it?')) return
    setBusy(method === 'POST' ? 'Creating the state bucket' : 'Deleting the state bucket'); setError(undefined)
    try { onChange((await api<{ stateBucket: boolean }>('/api/tracks/terraform/state-bucket', { method })).stateBucket) }
    catch (e) { setError((e as Error).message) }
    finally { setBusy(undefined) }
  }
  return (
    <section aria-labelledby="state-bucket">
      <h2 id="state-bucket">State bucket</h2>
      <p>Only the three Labs that teach S3 state use it; every other Lab keeps its state with your files. It costs only while it exists, so delete it when you are done with them.</p>
      {busy ? <p role="status"><span className="spinner" aria-hidden="true" /> {busy}…</p>
        : <button onClick={() => act(exists ? 'DELETE' : 'POST')}>{exists ? 'Delete state bucket' : 'Create state bucket'}</button>}
      {error && <pre role="alert" style={{ whiteSpace: 'pre-wrap' }}>{error}</pre>}
    </section>
  )
}

const percent = (score: number) => `${Math.round(score * 100)}%`

/** Write an answer, tick the Key points covered, then see the Model answer and Follow-ups. Nothing is stored until the ticks are in. */
function QuestionPage({ id }: { id: string }) {
  const [q, setQ] = useState<Question>()
  const [error, setError] = useState<string>()
  const [saveError, setSaveError] = useState<string>()
  const [text, setText] = useState('')
  const [stage, setStage] = useState<'writing' | 'ticking' | 'revealed'>('writing')
  const [ticks, setTicks] = useState<number[]>([])
  const [saved, setSaved] = useState<Answer>()
  const opened = useRef(Date.now())
  const load = useCallback(() => api<Question>(`/api/questions/${id}`).then(setQ).catch((e) => setError(e.message)), [id])
  useEffect(() => { load() }, [load])
  const save = async (answer: string, ticked: number[]) => {
    setSaveError(undefined)
    try {
      setSaved(await api<Answer>(`/api/questions/${id}/answers`, {
        method: 'POST', headers: { 'content-type': 'application/json' },
        body: JSON.stringify({ answer, ticks: ticked, seconds: Math.round((Date.now() - opened.current) / 1000) }),
      }))
      setStage('revealed')
      load()
    } catch (e) { setSaveError((e as Error).message) }
  }
  const again = () => { setText(''); setTicks([]); setSaved(undefined); setStage('writing'); opened.current = Date.now() }
  if (error) return <main><p role="alert">Could not open this Interview Question: {error}</p><a href="/">Back</a></main>
  if (!q) return <main><p>Loading…</p></main>
  const latest = q.answers[0]
  return (
    <main>
      <a href={`/tracks/${q.track}`}>Back to the Track</a>
      <h1>{q.title}</h1>
      <p className="muted">{levelNames[q.level]} · {latest ? `latest ${percent(latest.score)} · ${plural(q.answers.length, 'answer')}` : 'not answered yet'}</p>
      <pre style={{ whiteSpace: 'pre-wrap' }}>{q.prompt}</pre>
      {q.labFile && (
        <section aria-labelledby="lab-file">
          <h2 id="lab-file">{q.labFile.path} from <a href={`/labs/${q.labFile.lab.id}`}>{q.labFile.lab.title}</a></h2>
          {!q.labFile.mine && <p className="muted">You have not passed this Lab yet, so this is the Solution's version.</p>}
          <pre>{q.labFile.content}</pre>
        </section>
      )}

      {stage === 'writing' && <>
        <label htmlFor="answer">Your answer</label>
        <textarea id="answer" rows={12} style={{ width: '100%' }} value={text} onChange={(e) => setText(e.target.value)} />
        <div className="actions">
          <button onClick={() => setStage('ticking')} disabled={!text.trim()}>Submit</button>
          <button onClick={() => save('', [])}>Reveal without answering (records 0%)</button>
        </div>
      </>}

      {stage !== 'writing' && text.trim() && <details open={stage === 'ticking'}><summary>Your answer</summary><pre style={{ whiteSpace: 'pre-wrap' }}>{text}</pre></details>}

      {stage === 'ticking' && (
        <fieldset>
          <legend>Tick the Key points your answer covered</legend>
          {q.keyPoints.map((k, i) => (
            <div key={i}><label><input type="checkbox" checked={ticks.includes(i)}
              onChange={(e) => setTicks((t) => e.target.checked ? [...t, i] : t.filter((x) => x !== i))} /> {k}</label></div>
          ))}
          <button onClick={() => save(text, ticks)}>Done: show the Model answer</button>
        </fieldset>
      )}
      {saveError && <p role="alert">Could not save your answer: {saveError}</p>}

      {stage === 'revealed' && saved && <>
        <p role="status">Your score: <strong>{percent(saved.score)}</strong> ({saved.ticks.length} of {q.keyPoints.length} Key points)</p>
        <h2>Key points</h2>
        <ul className="plain">{q.keyPoints.map((k, i) => <li key={i}>{saved.ticks.includes(i) ? <Icon name="pass" tone="ok" label="Covered" /> : <Icon name="empty" label="Not covered" />} {k}</li>)}</ul>
        <h2>Model answer</h2>
        <pre style={{ whiteSpace: 'pre-wrap' }}>{q.modelAnswer}</pre>
        {q.followUps.length > 0 && <>
          <h2>Follow-ups</h2>
          {q.followUps.map((f, i) => <details key={i}><summary>{f.question}</summary><pre style={{ whiteSpace: 'pre-wrap' }}>{f.answer}</pre></details>)}
        </>}
        <button onClick={again}>Answer again</button>
      </>}

      {q.answers.length > 0 && (
        <details>
          <summary>Past answers ({q.answers.length})</summary>
          <ol reversed>{q.answers.map((a) => (
            <li key={a.id}>
              <p>{new Date(a.answeredAt).toLocaleString()} · {percent(a.score)} · {duration(a.seconds)}</p>
              <pre style={{ whiteSpace: 'pre-wrap' }}>{a.answer.trim() || '(revealed without answering)'}</pre>
            </li>
          ))}</ol>
        </details>
      )}
    </main>
  )
}

function LabPage({ id }: { id: string }) {
  const [lab, setLab] = useState<Lab>()
  const [attempt, setAttempt] = useState<Attempt>()
  const [error, setError] = useState<string>()
  const [checking, setChecking] = useState(false)
  const [rebuilding, setRebuilding] = useState<string>()
  const [run, setRun] = useState<CheckRun>()
  const [checkFailed, setCheckFailed] = useState<string>()
  const [solution, setSolution] = useState<Solution>()
  const [nextUp, setNextUp] = useState<{ id: string; title: string } | null>()
  const editor = useRef<EditorHandle>(null)
  const giveUpDialog = useRef<HTMLDialogElement>(null)
  const [lint, setLint] = useState<Record<string, Result[]>>({})
  const onLint = useCallback((path: string, results: Result[]) => setLint((l) => ({ ...l, [path]: results })), [])
  const lintResults = lab?.editorFiles.flatMap((f) => lint[f] ?? []) ?? []
  const post = (url: string, body?: object) => api<Attempt>(url, { method: 'POST', ...(body && { headers: { 'content-type': 'application/json' }, body: JSON.stringify(body) }) })
  // Edits reach /lab before the check runs; files changed by the check or the terminal show afterwards.
  const check = async () => {
    setChecking(true); setCheckFailed(undefined); setRun(undefined)
    try {
      await editor.current?.flush()
      const r = await api<CheckRun>(`/api/attempts/${attempt!.id}/check`, { method: 'POST' }); setRun(r); setAttempt(r.attempt)
    }
    catch (e) { setCheckFailed((e as Error).message) }
    finally { setChecking(false); editor.current?.refresh() }
  }
  // Reset, Retry setup and Start a new Attempt build a fresh sandbox; the request waits until setup is done.
  const rebuild = async (action: 'reset' | 'retry' | 'new') => {
    if (action === 'reset' && !confirm('Reset destroys this sandbox and your changes, and runs setup again. Reset?')) return
    // Save now, so no pending autosave reaches the new sandbox when the editor closes.
    await editor.current?.flush().catch(() => {})
    setRebuilding({ reset: 'Resetting', retry: 'Retrying setup', new: 'Starting a new Attempt' }[action])
    setRun(undefined); setCheckFailed(undefined); setLint({}); setSolution(undefined)
    try { setAttempt(await post(action === 'new' ? `/api/labs/${id}/attempts/new` : `/api/attempts/${attempt!.id}/${action}`)) }
    catch (e) {
      if (action === 'new') setError((e as Error).message)
      // The server left the Attempt in Starting (or Passed), so Retry setup or Reset is the way on.
      else setAttempt({ ...attempt!, state: attempt!.state === 'Passed' ? 'Passed' : 'Starting', setupFailed: true, setupLog: (e as Error).message })
    }
    finally { setRebuilding(undefined) }
  }
  const revealHint = () => post(`/api/attempts/${attempt!.id}/hints`).then(setAttempt).catch((e) => setCheckFailed(e.message))
  const giveUp = async () => {
    await editor.current?.flush().catch(() => {})
    post(`/api/attempts/${attempt!.id}/give-up`).then(setAttempt).catch((e) => setCheckFailed(e.message))
  }
  useEffect(() => {
    api<Lab>(`/api/labs/${id}`).then(setLab).catch((e) => setError(e.message))
    // Opening a Lab starts its first Attempt, or shows the latest one. The request waits until setup is done.
    api<Attempt>(`/api/labs/${id}/attempts`, { method: 'POST' }).then(setAttempt).catch((e) => setError(e.message))
  }, [id])
  const attemptId = attempt?.id, state = rebuilding ? 'Starting' : attempt?.state
  useEffect(() => { if (state === 'Gave up') api<Solution>(`/api/attempts/${attemptId}/solution`).then(setSolution).catch((e) => setCheckFailed(e.message)) }, [attemptId, state])
  const track = lab?.track
  useEffect(() => { if (state === 'Passed' && track) api<Path>(`/api/tracks/${track}`).then((p) => setNextUp(p.nextUp)) }, [state, track])
  // Active time: heartbeats while this page is visible and the Attempt Active.
  useEffect(() => {
    if (state !== 'Active') return
    const timer = setInterval(() => {
      if (document.visibilityState !== 'visible') return
      // shortcut: counts in 15 s steps, so up to 15 s per visit can go uncounted; send exact times if that matters.
      post(`/api/attempts/${attemptId}/active-time`, { seconds: 15 }).then(() => setAttempt((a) => a && { ...a, activeSeconds: a.activeSeconds + 15 })).catch(() => {})
    }, 15_000)
    return () => clearInterval(timer)
  }, [attemptId, state])
  if (error) return <main><p role="alert">Could not open this Lab: {error}</p><a href={lab ? `/tracks/${lab.track}` : '/'}>Back</a></main>
  if (!lab) return <main><p>Loading…</p></main>
  const hasBox = !rebuilding && !attempt?.setupFailed && attempt?.sandbox !== false
  const editing = hasBox && (state === 'Active' || state === 'Passed')
  const starting = !attempt || !!rebuilding || (attempt.state === 'Starting' && !attempt.setupFailed)
  const hintsLeft = lab.hintCount - (attempt?.hints.length ?? 0)
  return (
    <div className="lab">
      <header>
        <a href={`/tracks/${lab.track}`}>Back to the Track</a>
        <h1>{lab.title}</h1>
        {attempt && <p aria-live="polite">Attempt {attempt.number}: <strong>{state}</strong></p>}
        {attempt && <p className="muted">{plural(attempt.resetCount, 'reset')} · {plural(attempt.hints.length, 'hint')} · {Math.floor(attempt.activeSeconds / 60)} min</p>}
        <div className="actions">
          {starting && <p role="status"><span className="spinner" aria-hidden="true" /> {rebuilding ?? 'Starting'}: building the sandbox and running setup…</p>}
          {!starting && state === 'Starting' && <button onClick={() => rebuild('retry')}>Retry setup</button>}
          {!starting && (state === 'Active' || state === 'Passed') && <button onClick={() => rebuild('reset')} disabled={checking}>Reset</button>}
          {!starting && state === 'Active' && <button onClick={() => { giveUpDialog.current!.returnValue = ''; giveUpDialog.current!.showModal() }} disabled={checking}>Give up</button>}
          {!starting && state === 'Active' && <button onClick={check} disabled={checking}>{checking ? 'Checking… (up to a few minutes)' : 'Check'}</button>}
          {!starting && state === 'Passed' && nextUp !== undefined && (nextUp ? <a href={`/labs/${nextUp.id}`}>Next up: {nextUp.title}</a> : <a href={`/tracks/${lab.track}`}>Every Lab is passed</a>)}
          {!starting && state === 'Gave up' && <button onClick={() => rebuild('new')}>Start a new Attempt</button>}
        </div>
      </header>
      <dialog ref={giveUpDialog} aria-labelledby="give-up-title" onClose={(e) => { if (e.currentTarget.returnValue === 'yes') giveUp() }}>
        <form method="dialog">
          <h2 id="give-up-title">Give up this Attempt?</h2>
          <p>It ends this Attempt and shows the Solution beside your files. You can start a new Attempt afterwards.</p>
          <div className="actions"><button value="cancel" autoFocus>Keep trying</button><button value="yes">Give up</button></div>
        </form>
      </dialog>
      <aside className="panel ins" aria-label="Instructions">
        {lab.isolation === 'privileged' && <p role="alert">Weaker isolation: this sandbox runs privileged, not under Sysbox.</p>}
        {!attempt && <p aria-live="polite">Starting your sandbox and running setup… this takes about 10 seconds.</p>}
        <pre style={{ whiteSpace: 'pre-wrap' }}>{lab.instructions}</pre>
        {lab.hintCount > 0 && (
          <section aria-label="Hints">
            <h2>Hints</h2>
            <ol>{attempt?.hints.map((h, i) => <li key={i}>{h}</li>)}</ol>
            {state === 'Active' && hintsLeft > 0 && <button onClick={revealHint}>Reveal a hint ({hintsLeft} left)</button>}
          </section>
        )}
      </aside>
      <section className="panel ed" aria-label="Editor">
        {editing && <Editor key={attempt!.id} ref={editor} attemptId={attempt!.id} files={lab.editorFiles} onLint={onLint} />}
        {state === 'Gave up' && solution && <SolutionDiff key={attempt!.id} attemptId={attempt!.id} files={solution.files} />}
      </section>
      <section className="panel term">{hasBox && state && state !== 'Starting' && <Terminal attemptId={attempt!.id} />}</section>
      <aside className="panel res" aria-label="Results">
        {attempt?.setupFailed && !rebuilding && (
          <details open><summary>Setup failed (this does not count against you)</summary><pre>{attempt.setupLog}</pre></details>
        )}
        {attempt?.teardownLog && !rebuilding && (
          <details open><summary>Teardown failed: this Attempt's AWS resources may still exist (your result is unchanged)</summary><pre>{attempt.teardownLog}</pre></details>
        )}
        {attempt?.replacedTeardownLog && !rebuilding && (
          <details open><summary>Teardown of the previous Attempt failed: its AWS resources may still exist</summary><pre>{attempt.replacedTeardownLog}</pre></details>
        )}
        {checkFailed && <p role="alert">Something went wrong: {checkFailed}</p>}
        {run?.checkError && <p role="alert">Check error (not counted as a fail): {run.checkError}</p>}
        {state === 'Passed' && <p role="status"><Icon name="pass" tone="ok" /> Passed. Every criterion passes.</p>}
        {state === 'Gave up' && solution && <>
          <details open><summary>Solution</summary><pre style={{ whiteSpace: 'pre-wrap' }}>{solution.notes || 'This Lab has no Solution notes.'}</pre></details>
          <details><summary>The check (check.sh)</summary><pre>{solution.check}</pre></details>
        </>}
        {/* One list in the shared result shape: linter findings, then check criteria. */}
        <ul aria-label="Results">
          {lintResults.map((r, i) => <li key={`lint-${i}`}><Icon name="warn" tone="warn" label="Warning" /> {r.title}{r.message && <>: {r.message}</>}<Where r={r} /></li>)}
          {run?.results.map((r) => (
            <li key={r.id}>{r.pass ? <><Icon name="pass" tone="ok" /> Pass</> : <><Icon name="fail" tone="bad" /> Fail</>}: {r.title}{r.message && <> — {r.message}</>}<Where r={r} /></li>
          ))}
        </ul>
        {run?.log && <details><summary>Check log (stderr)</summary><pre style={{ whiteSpace: 'pre-wrap' }}>{run.log}</pre></details>}
      </aside>
    </div>
  )
}

/** Line icons (Lucide paths), 16px, 1.5 stroke, in the colour of their text unless a tone gives them meaning. */
const icons = {
  pass: <><circle cx="12" cy="12" r="10" /><path d="m9 12 2 2 4-4" /></>,
  fail: <><circle cx="12" cy="12" r="10" /><path d="m15 9-6 6" /><path d="m9 9 6 6" /></>,
  warn: <><path d="m21.73 18-8-14a2 2 0 0 0-3.48 0l-8 14A2 2 0 0 0 4 21h16a2 2 0 0 0 1.73-3" /><path d="M12 9v4" /><path d="M12 17h.01" /></>,
  empty: <rect width="18" height="18" x="3" y="3" rx="2" />,
  back: <><path d="m12 19-7-7 7-7" /><path d="M19 12H5" /></>,
}
function Icon({ name, tone, label }: { name: keyof typeof icons; tone?: 'ok' | 'bad' | 'warn'; label?: string }) {
  return <svg className={`icon${tone ? ` ${tone}` : ''}`} viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth={1.5} strokeLinecap="round" strokeLinejoin="round"
    role={label ? 'img' : undefined} aria-label={label} aria-hidden={label ? undefined : true}>{icons[name]}</svg>
}

const plural = (n: number, word: string) => `${n} ${word}${n === 1 ? '' : 's'}`

function Where({ r }: { r: Result }) {
  return r.file ? <> ({r.file}{r.line ? `:${r.line}` : ''}{r.column ? `:${r.column}` : ''})</> : null
}

function App() {
  const lab = location.pathname.match(/^\/labs\/([a-z0-9-]+)$/)
  const track = location.pathname.match(/^\/tracks\/([a-z0-9-]+)$/)
  const question = location.pathname.match(/^\/questions\/([a-z0-9-]+)$/)
  return lab ? <LabPage id={lab[1]} /> : track ? <TrackPage id={track[1]} /> : question ? <QuestionPage id={question[1]} /> : <Home />
}

createRoot(document.getElementById('root')!).render(<StrictMode><App /></StrictMode>)
