import { useEffect, useImperativeHandle, useRef, useState, type Ref } from 'react'
import { DiffEditor, Editor as MonacoEditor, loader } from '@monaco-editor/react'
import * as monaco from 'monaco-editor'
import EditorWorker from 'monaco-editor/esm/vs/editor/editor.worker?worker'
import { configureMonacoYaml } from 'monaco-yaml'
import YamlWorker from 'monaco-yaml/yaml.worker?worker'
import composeSchema from '../server/schemas/compose-spec.json' with { type: 'json' }
import { api } from './api.ts'

// The bundled Monaco, not the wrapper's CDN default: the app must work offline.
self.MonacoEnvironment = { getWorker: (_, label) => (label === 'yaml' ? new YamlWorker() : new EditorWorker()) }
loader.config({ monaco })
// Compose autocomplete and hovers from the vendored schema. Its findings come from /api/validate, so monaco-yaml does not validate.
// The uri only names the schema (it must look like a URL ending in a file name); it is never fetched.
configureMonacoYaml(monaco, {
  enableSchemaRequest: false, validate: false,
  schemas: [{ uri: 'https://raw.githubusercontent.com/compose-spec/compose-spec/main/schema/compose-spec.json', fileMatch: ['**/compose.yaml', '**/compose.yml', '**/docker-compose.yaml', '**/docker-compose.yml', '**/compose.*.yaml', '**/compose.*.yml'], schema: composeSchema }],
})

export type EditorHandle = { flush(): Promise<void>; refresh(): Promise<void> }
export type Result = { id: string; title: string; pass: boolean; message?: string; file?: string; line?: number; column?: number }
type Files = Record<string, string>

/**
 * Monaco tabs over the Lab's editorFiles, read from the sandbox's /lab.
 * Autosave writes a file about 1 s after typing stops. `saved` holds what /lab is known to contain,
 * so a refresh only replaces files with no unsaved local edits.
 */
export function Editor({ attemptId, files, ref, onLint }: { attemptId: number; files: string[]; ref: Ref<EditorHandle>; onLint: (path: string, results: Result[]) => void }) {
  const [tab, setTab] = useState(files[0])
  const [loaded, setLoaded] = useState(false)
  const [status, setStatus] = useState('')
  const s = useRef({ saved: new Map<string, string>(), timers: new Map<string, ReturnType<typeof setTimeout>>(), lintTimers: new Map<string, ReturnType<typeof setTimeout>>(), lintRun: new Map<string, number>(), failed: new Set<string>(), queue: Promise.resolve() }).current
  const uri = (p: string) => monaco.Uri.parse(`file:///attempt-${attemptId}/${p}`)
  const model = (p: string) => monaco.editor.getModel(uri(p))

  /** Queue a write of the file as it is now. Writes go one at a time, so they reach /lab in order. */
  const save = (p: string) => {
    clearTimeout(s.timers.get(p)); s.timers.delete(p)
    const content = model(p)?.getValue()
    s.queue = s.queue.then(async () => {
      if (content === undefined || content === s.saved.get(p)) return
      setStatus('Saving…')
      try {
        // keepalive, so a save started as the page closes still arrives.
        await api(`/api/attempts/${attemptId}/files`, { method: 'PUT', keepalive: true, headers: { 'content-type': 'application/json' }, body: JSON.stringify({ path: p, content }) })
        s.saved.set(p, content); s.failed.delete(p); setStatus('Saved')
      } catch (e) { s.failed.add(p); setStatus(`Not saved: ${(e as Error).message}`) }
    })
    return s.queue
  }

  /** Lint the file and show the findings as markers and in the results list. A slower, older answer is dropped. */
  const lint = async (p: string) => {
    const m = model(p)
    if (!m) return
    const run = (s.lintRun.get(p) ?? 0) + 1
    s.lintRun.set(p, run)
    try {
      const results = await api<Result[]>('/api/validate', { method: 'POST', headers: { 'content-type': 'application/json' }, body: JSON.stringify({ path: p, content: m.getValue() }) })
      if (m.isDisposed() || s.lintRun.get(p) !== run) return
      monaco.editor.setModelMarkers(m, 'lint', results.map((r) => {
        const line = Math.min(r.line ?? 1, m.getLineCount())
        return { severity: monaco.MarkerSeverity.Warning, message: `${r.title}: ${r.message ?? ''}`, startLineNumber: line, startColumn: r.column ?? 1, endLineNumber: line, endColumn: m.getLineMaxColumn(line) }
      }))
      onLint(p, results)
    } catch (e) { setStatus(`Could not check ${p}: ${(e as Error).message}`) }
  }

  const flush = async () => {
    for (const p of files) save(p)
    await s.queue
    if (s.failed.size) throw new Error(`could not save ${[...s.failed].join(', ')}`)
  }

  /** Pick up changes made from the terminal. */
  const refresh = async () => {
    let now: Files
    try { now = await api<Files>(`/api/attempts/${attemptId}/files`) } catch (e) { return setStatus(`Could not reload the files: ${(e as Error).message}`) }
    for (const p of files) {
      const m = model(p), text = now[p] ?? ''
      if (!m || m.getValue() !== s.saved.get(p) || m.getValue() === text) continue
      s.saved.set(p, text)
      m.pushEditOperations([], [{ range: m.getFullModelRange(), text }], () => null) // keeps undo
      s.saved.set(p, m.getValue())
    }
  }

  useImperativeHandle(ref, () => ({ flush, refresh }))

  useEffect(() => {
    let live = true
    const subs: monaco.IDisposable[] = []
    api<Files>(`/api/attempts/${attemptId}/files`).then((now) => {
      if (!live) return
      for (const p of files) {
        // No language given: Monaco picks it from the extension (Monarch highlighting; .tf and .tfvars are hcl).
        const m = monaco.editor.createModel(now[p] ?? '', undefined, uri(p))
        s.saved.set(p, m.getValue())
        lint(p)
        subs.push(m.onDidChangeContent(() => {
          clearTimeout(s.lintTimers.get(p))
          s.lintTimers.set(p, setTimeout(() => lint(p), 400))
          clearTimeout(s.timers.get(p))
          if (m.getValue() !== s.saved.get(p)) s.timers.set(p, setTimeout(() => save(p), 1000))
        }))
      }
      setLoaded(true)
    }).catch((e) => live && setStatus(`Could not load the files: ${e.message}`))
    const onFocus = () => { refresh() }
    const onHide = () => { for (const p of s.timers.keys()) save(p) }
    window.addEventListener('focus', onFocus)
    window.addEventListener('pagehide', onHide)
    return () => {
      live = false
      window.removeEventListener('focus', onFocus)
      window.removeEventListener('pagehide', onHide)
      onHide()
      s.lintTimers.forEach((t) => clearTimeout(t))
      subs.forEach((d) => d.dispose())
      files.forEach((p) => model(p)?.dispose())
    }
  }, [attemptId, files])

  return (
    <>
      <div role="tablist" className="tabs">
        {files.map((p) => <button key={p} role="tab" aria-selected={p === tab} onClick={() => setTab(p)}>{p}</button>)}
        <span className="muted" aria-live="polite">{status}</span>
      </div>
      {files.length === 0 ? <p className="muted">This Lab has no editor files: work in the terminal.</p>
        : loaded
        ? <MonacoEditor path={uri(tab).toString()} theme="vs-dark" keepCurrentModel
            options={{ minimap: { enabled: false }, automaticLayout: true, fontSize: 13 }}
            onMount={(ed) => ed.onDidFocusEditorText(() => { refresh() })} />
        : <p className="muted">Loading files…</p>}
    </>
  )
}

/** After Give up: each editor file, the Learner's last saved copy on the left and the Solution's on the right, differences marked. */
export function SolutionDiff({ attemptId, files }: { attemptId: number; files: { path: string; mine: string; solution: string }[] }) {
  const [tab, setTab] = useState(files[0]?.path)
  const f = files.find((x) => x.path === tab)
  return (
    <>
      <div role="tablist" className="tabs">
        {files.map((x) => <button key={x.path} role="tab" aria-selected={x.path === tab} onClick={() => setTab(x.path)}>{x.path}</button>)}
        <span className="muted">Your file (left) · the Solution (right)</span>
      </div>
      {/* shortcut: the models are kept, because the wrapper disposing them on unmount throws "TextModel got disposed before
          DiffEditorWidget model got reset"; a few KB per Gave up Attempt viewed, until the page reloads. */}
      {f
        ? <DiffEditor key={f.path} original={f.mine} modified={f.solution} theme="vs-dark" keepCurrentOriginalModel keepCurrentModifiedModel
            originalModelPath={`file:///mine-${attemptId}/${f.path}`} modifiedModelPath={`file:///solution-${attemptId}/${f.path}`}
            options={{ readOnly: true, originalEditable: false, useInlineViewWhenSpaceIsLimited: false, minimap: { enabled: false }, automaticLayout: true, fontSize: 13 }} />
        : <p className="muted">This Lab has no editor files.</p>}
    </>
  )
}
