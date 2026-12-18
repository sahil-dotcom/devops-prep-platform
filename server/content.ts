import { createHash } from 'node:crypto'
import { existsSync, readdirSync, readFileSync, statSync } from 'node:fs'
import { basename, join } from 'node:path'
import { parse } from 'yaml'
import { Ajv } from 'ajv'
import { AWS_TRACK } from './aws.ts'

// lab.yaml, as fixed in the Lab lifecycle ticket.
export const labSchema = {
  type: 'object',
  additionalProperties: false,
  required: ['id', 'title', 'track', 'level', 'kind', 'exampleApp', 'editorFiles', 'hints'],
  properties: {
    id: { type: 'string', pattern: '^[a-z0-9-]+$' },
    title: { type: 'string', minLength: 1 },
    track: { type: 'string', minLength: 1 },
    level: { enum: ['beginner', 'intermediate', 'senior'] },
    kind: { enum: ['lab', 'break-and-fix'] },
    exampleApp: { type: 'boolean' },
    editorFiles: { type: 'array', items: { type: 'string', minLength: 1 } },
    hints: { type: 'array', items: { type: 'string', minLength: 1 } },
    checkTimeoutSeconds: { type: 'integer', minimum: 1 },
    setupTimeoutSeconds: { type: 'integer', minimum: 1 },
    // Terraform Labs that teach S3 state: opening one needs the state bucket, and the bucket cannot be deleted while one is unfinished.
    stateBucket: { type: 'boolean' },
  },
} as const

export type Lab = {
  id: string; title: string; track: string
  level: 'beginner' | 'intermediate' | 'senior'; kind: 'lab' | 'break-and-fix'
  exampleApp: boolean; editorFiles: string[]; hints: string[]
  checkTimeoutSeconds?: number; setupTimeoutSeconds?: number; stateBucket?: boolean
  dir: string; instructions: string
}

// <track>/track.yaml: the Track's title and its Lab ids in content order (the syllabus order within each Level).
// Order lives here, not in lab.yaml, so reordering Labs does not change their content hashes.
const trackSchema = {
  type: 'object', additionalProperties: false, required: ['title', 'labs'],
  properties: { title: { type: 'string', minLength: 1 }, labs: { type: 'array', items: { type: 'string', minLength: 1 } } },
} as const
export type Track = { id: string; title: string; labs: string[] }

const validate = new Ajv({ allErrors: true }).compile(labSchema)
const validateTrack = new Ajv({ allErrors: true }).compile(trackSchema)
/** A Lab's Track's Example App folder: tracks/<track>/example-app, beside labs/. */
export const exampleAppDir = (labDir: string) => join(labDir, '..', '..', 'example-app')
/** Tracks with their own sandbox image, built from tracks/<track>/sandbox/. Chosen here by Track id: content never names an image (ADR 0002). */
export const OWN_IMAGE = new Set(['terraform', 'cicd'])

const dirs = (p: string) => existsSync(p) ? readdirSync(p, { withFileTypes: true }).filter((d) => d.isDirectory()).map((d) => d.name).sort() : []

/** Every Track folder. Without a valid track.yaml a Track is titled by its folder and its Labs go in id order. */
export function loadTracks(contentDir: string, warn: (msg: string) => void): Track[] {
  return dirs(contentDir).map((id) => {
    let raw: unknown
    try { raw = parse(readFileSync(join(contentDir, id, 'track.yaml'), 'utf8')) } catch (e) {
      warn(`Track ${id}: track.yaml unreadable (${(e as Error).message}); its Labs go in id order`)
      return { id, title: id, labs: [] }
    }
    if (validateTrack(raw)) return { id, ...(raw as Omit<Track, 'id'>) }
    warn(`Track ${id}: track.yaml invalid: ${validateTrack.errors!.map((e) => `${e.instancePath || '/'} ${e.message}`).join('; ')}; its Labs go in id order`)
    return { id, title: id, labs: [] }
  })
}

/** Every Lab folder, <contentDir>/<track>/labs/<id>/, valid or not. */
export function labDirs(contentDir: string) {
  return dirs(contentDir).flatMap((track) => dirs(join(contentDir, track, 'labs')).map((id) => ({ track, id, dir: join(contentDir, track, 'labs', id) })))
}

/** One Lab folder as a Lab, or the reason it is invalid. */
export function loadLab(dir: string, track: string, id: string): Lab | string {
  let raw: unknown
  try { raw = parse(readFileSync(join(dir, 'lab.yaml'), 'utf8')) } catch (e) { return `lab.yaml unreadable (${(e as Error).message})` }
  if (!validate(raw)) return `lab.yaml invalid: ${validate.errors!.map((e) => `${e.instancePath || '/'} ${e.message}`).join('; ')}`
  const lab = raw as Omit<Lab, 'dir' | 'instructions'>
  if (lab.id !== id || lab.track !== track) return `id and track must match the folder (${track}/${id})`
  // Terraform Labs also destroy their AWS resources: teardown.sh runs before Reset and when a finished Attempt is left.
  const missing = ['setup.sh', 'check.sh', ...(track === AWS_TRACK ? ['teardown.sh'] : [])].find((f) => !existsSync(join(dir, f)))
  if (missing) return `${missing} is missing`
  if (lab.exampleApp && !existsSync(exampleAppDir(dir))) return `exampleApp is true but the Track has no example-app folder`
  return { ...lab, dir, instructions: existsSync(join(dir, 'lab.md')) ? readFileSync(join(dir, 'lab.md'), 'utf8') : '' }
}

/** Load every valid Lab. Invalid ones are skipped and reported. */
export function loadLabs(contentDir: string, warn: (msg: string) => void) {
  const labs = new Map<string, Lab>()
  for (const { track, id, dir } of labDirs(contentDir)) {
    const lab = loadLab(dir, track, id)
    if (typeof lab === 'string') warn(`Lab hidden: ${track}/${id}: ${lab}`)
    else labs.set(id, lab)
  }
  return labs
}

/** Why a Lab is not verified, or undefined when its selftest.json passed for its current content. */
export function unverified(lab: Lab): string | undefined {
  let st: { passed?: unknown; contentHash?: unknown }
  try { st = JSON.parse(readFileSync(join(lab.dir, 'selftest.json'), 'utf8')) } catch (e) {
    return existsSync(join(lab.dir, 'selftest.json')) ? `selftest.json unreadable (${(e as Error).message})` : 'never self-tested'
  }
  if (st.passed !== true) return 'its last self-test failed'
  if (st.contentHash !== contentHash(lab.dir)) return 'its content changed since its last self-test'
}

/**
 * sha256 over every file in a Lab folder (path and bytes) except selftest.json, plus the Example App when lab.yaml has exampleApp: true,
 * plus the Track's sandbox folder when the Track has its own image, and the Terraform Track's sweep.sh,
 * so editing the app, the image or the sweep makes the Labs that use it stale.
 */
export function contentHash(dir: string) {
  const h = createHash('sha256')
  const hashDir = (root: string, prefix: string, skip?: string) => {
    const files = (readdirSync(root, { recursive: true }) as string[]).filter((f) => f !== skip && statSync(join(root, f)).isFile()).sort()
    for (const f of files) h.update(`${prefix}${f}\0${statSync(join(root, f)).size}\0`).update(readFileSync(join(root, f)))
  }
  hashDir(dir, '', 'selftest.json')
  let usesApp = false
  try { usesApp = parse(readFileSync(join(dir, 'lab.yaml'), 'utf8'))?.exampleApp === true } catch { /* an unreadable lab.yaml fails loading anyway */ }
  if (usesApp && existsSync(exampleAppDir(dir))) hashDir(exampleAppDir(dir), '../../example-app/')
  const track = basename(join(dir, '..', '..')), sandbox = join(dir, '..', '..', 'sandbox'), sweep = join(dir, '..', '..', 'sweep.sh')
  if (OWN_IMAGE.has(track) && existsSync(sandbox)) hashDir(sandbox, '../../sandbox/')
  if (track === AWS_TRACK && existsSync(sweep)) h.update('../../sweep.sh\0').update(readFileSync(sweep))
  return h.digest('hex')
}
