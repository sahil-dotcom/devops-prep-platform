import { execFile, spawn } from 'node:child_process'
import { mkdirSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { basename, dirname, join, resolve, sep } from 'node:path'
import { Ajv2020 } from 'ajv/dist/2020.js'
import { LineCounter, parseDocument, isMap, isNode, isScalar, type Document } from 'yaml'
import type { Result } from './attempts.ts'

// Vendored from compose-spec/compose-spec main (schema/compose-spec.json), 2026-12-13. The web editor uses the same file.
const isCompose = new Ajv2020({ allErrors: true, strict: false })
  .compile(JSON.parse(readFileSync(join(import.meta.dirname, 'schemas', 'compose-spec.json'), 'utf8')))

export const isDockerfile = (path: string) => /^(.+\.)?Dockerfile(\..+)?$/i.test(basename(path)) || /\.dockerfile$/i.test(path)
export const isComposeFile = (path: string) => /^(docker-)?compose(\.[\w.-]+)?\.ya?ml$/.test(basename(path))
export const isWorkflow = (path: string) => /^\.github\/workflows\/[^/]+\.ya?ml$/.test(path)

export type EditorFile = { path: string; content: string }

/**
 * Lint one editor file by type. Other files get no results. Never touches a sandbox.
 * `files` are the Lab's other editor files as the Learner has them now; only workflow linting reads them.
 */
export async function validate(path: string, content: string, files: EditorFile[] = []): Promise<Result[]> {
  if (isDockerfile(path)) return hadolint(path, content)
  if (isComposeFile(path)) return compose(path, content)
  if (path.endsWith('.tf')) return tflint(path, content)
  if (isWorkflow(path)) return actionlint(path, content, files)
  return []
}

type Finding = { code: string; level: string; line: number; column: number; message: string }

/** hadolint as a binary from the app image, the Dockerfile on stdin (about 40 ms; a container per run would cost seconds). */
function hadolint(file: string, content: string): Promise<Result[]> {
  return new Promise((resolve, reject) => {
    const p = spawn(process.env.HADOLINT ?? 'hadolint', ['--no-fail', '-f', 'json', '-'], { timeout: 5000 })
    let out = '', err = ''
    p.stdout.on('data', (b) => (out += b))
    p.stderr.on('data', (b) => (err += b))
    p.on('error', reject)
    p.on('close', (code) => {
      let findings: Finding[]
      try { findings = JSON.parse(out) } catch { return reject(new Error(`hadolint exited with ${code}: ${err || out}`)) }
      resolve(findings.map((f) => ({ id: f.code, title: `${f.code} (${f.level})`, pass: false, message: f.message, file, line: f.line, column: f.column })))
    })
    p.stdin.end(content)
  })
}

type TflintRange = { start: { line: number; column: number } }
type TflintOutput = { issues: { rule: { name: string; severity: string }; message: string; range: TflintRange }[]; errors: { summary: string; range?: TflintRange }[] }

/**
 * tflint as a binary from the app image, bundled Terraform ruleset only (about 60 ms). It reads a directory, not stdin, so the buffer goes into a temp one.
 * shortcut: lints the buffer alone, so a Lab that splits its module across editor files gets false unused-variable and required_version findings; send the other .tf files when a Lab does that.
 */
function tflint(file: string, content: string): Promise<Result[]> {
  const dir = mkdtempSync(join(tmpdir(), 'tflint-'))
  writeFileSync(join(dir, basename(file)), content)
  return new Promise<Result[]>((resolve, reject) => {
    // --force: exit 0 with issues; modules are not in the temp directory, so do not follow them.
    const p = spawn(process.env.TFLINT ?? 'tflint', ['--format=json', '--force', '--no-color', '--call-module-type=none'], { cwd: dir, timeout: 5000 })
    let out = '', err = ''
    p.stdout.on('data', (b) => (out += b))
    p.stderr.on('data', (b) => (err += b))
    p.on('error', reject)
    p.on('close', (code) => {
      let r: TflintOutput
      try { r = JSON.parse(out) } catch { return reject(new Error(`tflint exited with ${code}: ${err || out}`)) }
      // A parse error stops the linting, so it is the one finding to show; later errors are often knock-ons of the first.
      if (r.errors.length) return resolve([{ id: 'hcl-syntax', title: 'HCL syntax', pass: false, message: r.errors[0].summary, file, line: r.errors[0].range?.start.line ?? 1, column: r.errors[0].range?.start.column ?? 1 }])
      resolve(r.issues.map((i) => ({ id: i.rule.name, title: `${i.rule.name} (${i.rule.severity})`, pass: false, message: i.message, file, line: i.range.start.line, column: i.range.start.column })))
    })
  }).finally(() => rmSync(dir, { recursive: true, force: true }))
}

type ActionlintFinding = { message: string; filepath: string; line: number; column: number; kind: string }

/**
 * actionlint as a binary from the app image, in a fresh folder with an empty .git and the other files:
 * without both it silently skips the caller checks of local reusable workflows and actions.
 */
function actionlint(file: string, content: string, files: EditorFile[]): Promise<Result[]> {
  const dir = mkdtempSync(join(tmpdir(), 'actionlint-'))
  try {
    mkdirSync(join(dir, '.git'))
    for (const f of [...files, { path: file, content }]) {
      const to = resolve(dir, f.path)
      if (!to.startsWith(dir + sep)) throw Object.assign(new Error(`${f.path} is not a path inside the Lab`), { statusCode: 400 })
      mkdirSync(dirname(to), { recursive: true })
      writeFileSync(to, f.content)
    }
  } catch (e) { rmSync(dir, { recursive: true, force: true }); return Promise.reject(e) }
  return new Promise<Result[]>((ok, fail) => {
    // The same flags as lint() in tracks/cicd/sandbox/grader/cicd.py, so the editor and the check agree.
    execFile(process.env.ACTIONLINT ?? 'actionlint', ['-shellcheck=', '-pyflakes=', '-format', '{{json .}}', file], { cwd: dir, timeout: 5000 }, (err, out, stderr) => {
      let findings: ActionlintFinding[]
      try { findings = JSON.parse(out) } catch { return fail(new Error(`actionlint failed: ${stderr || err?.message}`)) }
      ok(findings.filter((f) => f.filepath === file).map((f) => ({
        id: f.kind, title: `actionlint (${f.kind})`, pass: false, file, line: f.line, column: f.column,
        message: f.message.replaceAll(dir + sep, '').replaceAll(dir, '.'),
      })))
    })
  }).finally(() => rmSync(dir, { recursive: true, force: true }))
}

function compose(file: string, content: string): Result[] {
  const lc = new LineCounter()
  const doc = parseDocument(content, { lineCounter: lc })
  const at = (offset: number) => { const { line, col } = lc.linePos(offset); return { file, line, column: col } }
  if (doc.errors.length)
    return doc.errors.map((e) => ({ id: e.code, title: 'YAML syntax', pass: false, message: e.message.split('\n')[0].replace(/ at line \d+, column \d+:$/, ''), ...at(e.pos[0]) }))
  if (isCompose(doc.toJS())) return []

  const seen = new Set<string>()
  return isCompose.errors!.flatMap((e) => {
    const extra = (e.params.additionalProperty ?? e.params.unevaluatedProperty) as string | undefined
    const message = `${e.instancePath || '/'} ${e.message}${extra ? `: ${extra}` : ''}`
    if (seen.has(message)) return []
    seen.add(message)
    const path = e.instancePath.split('/').slice(1).map((s) => s.replace(/~1/g, '/').replace(/~0/g, '~'))
    return [{ id: 'compose-schema', title: 'Compose schema', pass: false, message, ...at(offsetOf(doc, path, extra)) }]
  })
}

/** Where a JSON-pointer path points in the YAML: the key for an unknown property, else the value; else the nearest parent that exists. */
function offsetOf(doc: Document, path: string[], key?: string): number {
  for (let n = path.length; n >= 0; n--) {
    const node = n ? doc.getIn(path.slice(0, n), true) : doc.contents
    if (!isNode(node)) continue
    const pair = key && n === path.length && isMap(node) ? node.items.find((p) => isScalar(p.key) && String(p.key.value) === key) : undefined
    return (isNode(pair?.key) ? pair.key : node).range?.[0] ?? 0
  }
  return 0
}
