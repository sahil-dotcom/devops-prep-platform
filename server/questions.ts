import { existsSync, readdirSync, readFileSync } from 'node:fs'
import { join } from 'node:path'
import { parse } from 'yaml'
import { Ajv } from 'ajv'
import type { Db } from './db.ts'
import type { Lab } from './content.ts'

// Frontmatter of tracks/<track>/interview/<id>.md, as fixed in the Interview Question rubric ticket.
const frontmatterSchema = {
  type: 'object', additionalProperties: false, required: ['id', 'track', 'level', 'title'],
  properties: {
    id: { type: 'string', pattern: '^[a-z0-9-]+$' }, track: { type: 'string', minLength: 1 },
    level: { enum: ['beginner', 'intermediate', 'senior'] }, title: { type: 'string', minLength: 1 },
    fromLab: { type: 'string', minLength: 1 }, file: { type: 'string', minLength: 1 },
  },
  dependencies: { file: ['fromLab'] },
} as const
const validate = new Ajv({ allErrors: true }).compile(frontmatterSchema)

export type Question = {
  id: string; track: string; level: 'beginner' | 'intermediate' | 'senior'; title: string; fromLab?: string; file?: string
  prompt: string; keyPoints: string[]; modelAnswer: string; followUps: { question: string; answer: string }[]
}

/** One Interview Question file as a Question, or the reason it fails the structural check. `labs` is every loaded Lab, hidden or not. */
export function parseQuestion(text: string, track: string, id: string, labs: Map<string, Lab>): Question | string {
  const m = text.match(/^---\r?\n([\s\S]*?)\r?\n---\r?\n([\s\S]*)$/)
  if (!m) return 'no frontmatter between --- lines'
  let fm: unknown
  try { fm = parse(m[1]) } catch (e) { return `frontmatter unreadable (${(e as Error).message})` }
  if (!validate(fm)) return `frontmatter invalid: ${validate.errors!.map((e) => `${e.instancePath || '/'} ${e.message}`).join('; ')}`
  const meta = fm as Omit<Question, 'prompt' | 'keyPoints' | 'modelAnswer' | 'followUps'>
  if (meta.id !== id || meta.track !== track) return `id and track must match the file (${track}/interview/${id}.md)`
  if (meta.fromLab) {
    const lab = labs.get(meta.fromLab)
    if (!lab || lab.track !== track) return `fromLab ${meta.fromLab} is not a Lab in this Track`
    // The file is shown from the Learner's passed Attempt, else from the Solution, so the Lab must have it in one of these.
    if (meta.file && !['solution', 'files'].some((d) => existsSync(join(lab.dir, d, meta.file!)))) return `${meta.fromLab} has no file ${meta.file}`
  }

  const [prompt, ...rest] = m[2].split(/^## /m)
  const section = (name: string) => {
    const s = rest.find((s) => s.split('\n')[0].trim().toLowerCase() === name)
    return s === undefined ? undefined : s.slice(s.indexOf('\n') + 1).trim()
  }
  // shortcut: one Key point per bullet line; a bullet wrapped over several lines keeps only its first line. Allow continuations if authors need them.
  const keyPoints = (section('key points') ?? '').split('\n').filter((l) => /^\s*[-*] /.test(l)).map((l) => l.replace(/^\s*[-*] /, '').trim()).filter(Boolean)
  const modelAnswer = section('model answer') ?? ''
  const followUps = (section('follow-ups') ?? '').split(/^### /m).slice(1)
    .map((f) => ({ question: f.split('\n')[0].trim(), answer: f.slice(f.indexOf('\n') + 1).trim() }))
  if (!prompt.trim()) return 'the prompt is empty'
  if (keyPoints.length === 0) return 'no Key points'
  if (!modelAnswer) return 'the Model answer is empty'
  if (followUps.some((f) => !f.question || !f.answer)) return 'a Follow-up has no question or no short answer'
  return { ...meta, prompt: prompt.trim(), keyPoints, modelAnswer, followUps }
}

/** Every Interview Question under <contentDir>/<track>/interview/ that passes the structural check, in id order. Failing ones are reported. */
export function loadQuestions(contentDir: string, labs: Map<string, Lab>, warn: (msg: string) => void) {
  const questions = new Map<string, Question>()
  const tracks = existsSync(contentDir) ? readdirSync(contentDir, { withFileTypes: true }).filter((d) => d.isDirectory()).map((d) => d.name).sort() : []
  for (const track of tracks) {
    const dir = join(contentDir, track, 'interview')
    if (!existsSync(dir)) continue
    for (const id of readdirSync(dir).filter((f) => f.endsWith('.md')).map((f) => f.slice(0, -3)).sort()) {
      const q = parseQuestion(readFileSync(join(dir, `${id}.md`), 'utf8'), track, id, labs)
      if (typeof q === 'string') warn(`Interview Question hidden: ${track}/${id}: ${q}`)
      else if (questions.has(id)) warn(`Interview Question hidden: ${track}/${id}: the id is already used in Track ${questions.get(id)!.track}`)
      else questions.set(id, q)
    }
  }
  return questions
}

/** One stored Interview answer: raw facts only. Score is Key points ticked ÷ total; revealing without answering is a blank answer at 0. */
export type Answer = { id: number; questionId: string; answer: string; ticks: number[]; score: number; answeredAt: string; seconds: number }
type Row = { id: number; question_id: string; answer: string; ticks: string; score: number; answered_at: string; seconds: number }
const fromRow = (r: Row): Answer => ({ id: r.id, questionId: r.question_id, answer: r.answer, ticks: JSON.parse(r.ticks), score: r.score, answeredAt: r.answered_at, seconds: r.seconds })

export function answers(db: Db) {
  return {
    /** Store an answer. `ticks` are indexes into the Key points; the caller has checked them. */
    add(q: Question, answer: string, ticks: number[], seconds: number): Answer {
      const score = answer.trim() ? ticks.length / q.keyPoints.length : 0
      const { lastInsertRowid } = db.prepare('insert into interview_answers (question_id, answer, ticks, score, answered_at, seconds) values (?, ?, ?, ?, ?, ?)')
        .run(q.id, answer, JSON.stringify([...ticks].sort((a, b) => a - b)), score, new Date().toISOString(), seconds)
      return fromRow(db.prepare('select * from interview_answers where id = ?').get(Number(lastInsertRowid)) as Row)
    },

    /** A question's answers, newest first. */
    list: (questionId: string) => (db.prepare('select * from interview_answers where question_id = ? order by id desc').all(questionId) as Row[]).map(fromRow),

    /** Per question: its answer count and latest score. */
    stats: () => new Map((db.prepare(`select question_id, count(*) as answers,
        (select score from interview_answers b where b.question_id = a.question_id order by b.id desc limit 1) as latest
      from interview_answers a group by question_id`).all() as { question_id: string; answers: number; latest: number }[])
      .map((r) => [r.question_id, { answers: r.answers, latestScore: r.latest }])),
  }
}
