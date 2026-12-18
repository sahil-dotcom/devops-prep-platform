import { test } from 'node:test'
import assert from 'node:assert/strict'
import { fixturesDir, testApp } from './test-helpers.ts'
import { loadLabs } from './content.ts'
import { loadQuestions } from './questions.ts'
import { DatabaseSync } from 'node:sqlite'
import { cpSync, mkdtempSync, rmSync, writeFileSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { join } from 'node:path'

test('the loader parses a question and hides malformed ones, naming each with its reason', () => {
  const warnings: string[] = []
  const questions = loadQuestions(fixturesDir, loadLabs(fixturesDir, () => {}), (m) => warnings.push(m))
  assert.deepEqual([...questions.keys()], ['fixture-iq', 'fixture-iq-standalone'])
  assert.deepEqual(questions.get('fixture-iq'), {
    id: 'fixture-iq', track: 'docker', level: 'beginner', title: 'Fixture: linked question', fromLab: 'fixture-basic', file: 'hello.txt',
    prompt: 'Explain what your hello.txt says.',
    keyPoints: ['It greets.', 'It is plain text.', 'It lives in /lab.', 'It is an editor file.'],
    modelAnswer: 'It says hello, as plain text, in /lab.',
    followUps: [{ question: 'Why plain text?', answer: 'Because the check reads it.' }, { question: 'Where does it come from?', answer: "The Lab's starting files." }],
  })
  const reason = (id: string) => warnings.find((w) => w.startsWith(`Interview Question hidden: docker/${id}: `))
  assert.match(reason('fixture-iq-no-key-points')!, /no Key points$/)
  assert.match(reason('fixture-iq-empty-model')!, /the Model answer is empty$/)
  assert.match(reason('fixture-iq-bad-level')!, /\/level must be equal to one of the allowed values/)
  assert.match(reason('fixture-iq-wrong-track')!, /id and track must match the file/)
  assert.match(reason('fixture-iq-missing-lab')!, /fromLab no-such-lab is not a Lab in this Track$/)
  assert.match(reason('fixture-iq-missing-file')!, /fixture-basic has no file nope\.txt$/)
  assert.match(reason('fixture-iq-file-without-lab')!, /must have property fromLab when property file is present/)
  assert.equal(warnings.length, 7)
})

test('answering: score is ticked ÷ total, a reveal is 0%, history is kept newest first, and Levels count answered questions', async (t) => {
  const { app } = await testApp(t)
  const post = (id: string, payload: object) => app.inject({ method: 'POST', url: `/api/questions/${id}/answers`, payload })
  const levels = async () => (await app.inject('/api/tracks/docker')).json().levels as { level: string; answered: number; questions: { id: string; answers: number; latestScore: number | null }[] }[]

  const q = (await app.inject('/api/questions/fixture-iq')).json()
  assert.deepEqual([q.keyPoints.length, q.followUps.length, q.answers], [4, 2, []])
  assert.equal((await app.inject('/api/questions/fixture-iq-no-key-points')).statusCode, 404, 'a malformed question is hidden')
  assert.deepEqual((await levels()).map((l) => [l.level, l.answered, l.questions.map((q) => q.id)]),
    [['beginner', 0, ['fixture-iq']], ['intermediate', 0, ['fixture-iq-standalone']], ['senior', 0, []]])

  const first = (await post('fixture-iq', { answer: 'It greets, in plain text, in /lab.', ticks: [3, 0, 2], seconds: 95 })).json()
  assert.deepEqual([first.score, first.ticks, first.seconds], [0.75, [0, 2, 3], 95])
  const reveal = (await post('fixture-iq', { answer: '  ', ticks: [], seconds: 4 })).json()
  assert.deepEqual([reveal.score, reveal.answer], [0, '  '], 'revealing without answering records 0%')

  assert.equal((await post('fixture-iq', { answer: 'x', ticks: [4], seconds: 1 })).statusCode, 400, 'there is no fifth Key point')
  assert.equal((await post('fixture-iq', { answer: '', ticks: [0], seconds: 1 })).statusCode, 400, 'ticks need an answer')
  assert.equal((await post('fixture-iq', { answer: 'x', ticks: [1, 1], seconds: 1 })).statusCode, 400, 'a Key point is ticked once')
  assert.equal((await post('fixture-iq-no-key-points', { answer: 'x', ticks: [], seconds: 1 })).statusCode, 404)

  assert.deepEqual((await app.inject('/api/questions/fixture-iq')).json().answers.map((a: { id: number }) => a.id), [reveal.id, first.id], 'newest first')
  const beginner = (await levels())[0]
  assert.deepEqual([beginner.answered, beginner.questions[0].answers, beginner.questions[0].latestScore], [1, 2, 0], 'latest score is the latest answer\'s')
  await post('fixture-iq-standalone', { answer: 'One.', ticks: [0], seconds: 30 })
  assert.deepEqual((await levels()).map((l) => [l.answered, l.questions.length]), [[1, 1], [1, 1], [0, 0]], 'answered X of Y per Level')
})

test('a linked question shows the file from the latest passed Attempt, else the Solution\'s with mine: false', async (t) => {
  const { app, dbPath } = await testApp(t)
  const db = new DatabaseSync(dbPath)
  t.after(() => db.close())
  const attempt = (state: string, hello: string) => {
    const { lastInsertRowid } = db.prepare(`insert into attempts (lab_id, state, started_at) values ('fixture-basic', ?, '2026-12-13T00:00:00Z')`).run(state)
    db.prepare(`insert into file_copies (attempt_id, taken_at, files) values (?, '2026-12-13T00:00:00Z', ?)`).run(lastInsertRowid, JSON.stringify({ 'hello.txt': hello }))
  }
  const labFile = async (id = 'fixture-iq') => (await app.inject(`/api/questions/${id}`)).json().labFile

  attempt('Gave up', 'given up')
  assert.deepEqual(await labFile(), { lab: { id: 'fixture-basic', title: 'Fixture: basic' }, path: 'hello.txt', content: 'hello, solved\n', mine: false }, 'not passed yet: the Solution')
  attempt('Passed', 'first pass')
  attempt('Passed', 'second pass')
  attempt('Active', 'in progress')
  assert.deepEqual(await labFile(), { lab: { id: 'fixture-basic', title: 'Fixture: basic' }, path: 'hello.txt', content: 'second pass', mine: true }, 'the latest passed Attempt')
  assert.equal(await labFile('fixture-iq-standalone'), undefined, 'no fromLab: no file')
})

test('the Review list holds questions whose latest answer is under 60%, after the Labs; 60% or more clears them', async (t) => {
  // A copy of the fixtures plus a question with five Key points, so 3 of 5 lands exactly on 60%.
  const contentDir = mkdtempSync(join(tmpdir(), 'dip-content-'))
  t.after(() => rmSync(contentDir, { recursive: true, force: true }))
  cpSync(fixturesDir, contentDir, { recursive: true })
  writeFileSync(join(contentDir, 'docker', 'interview', 'fixture-iq-five.md'),
    '---\nid: fixture-iq-five\ntrack: docker\nlevel: senior\ntitle: Five\n---\nName five.\n\n## Key points\n- 1\n- 2\n- 3\n- 4\n- 5\n\n## Model answer\n1 to 5.\n')
  const { app } = await testApp(t, { contentDir })
  const post = (id: string, ticks: number[]) => app.inject({ method: 'POST', url: `/api/questions/${id}/answers`, payload: { answer: ticks.length ? 'x' : '', ticks, seconds: 1 } })
  const review = async () => ((await app.inject('/api/tracks/docker')).json().review as { id: string; reason: string; score?: number }[]).map((r) => `${r.id}:${r.reason}:${r.score ?? ''}`)

  assert.deepEqual(await review(), [], 'unanswered questions are not weak spots')
  await post('fixture-iq', [0, 1])
  await post('fixture-iq-standalone', [])
  assert.deepEqual(await review(), ['fixture-iq:low-score:0.5', 'fixture-iq-standalone:low-score:0'], '50% and a reveal are under 60%, by Level')
  await post('fixture-iq', [0, 1, 2])
  assert.deepEqual(await review(), ['fixture-iq-standalone:low-score:0'], '75% clears it')
  await post('fixture-iq', [0])
  assert.deepEqual(await review(), ['fixture-iq:low-score:0.25', 'fixture-iq-standalone:low-score:0'], 'only the latest answer counts')
  await post('fixture-iq-standalone', [0, 1])
  await post('fixture-iq-five', [0, 1])
  assert.deepEqual(await review(), ['fixture-iq:low-score:0.25', 'fixture-iq-five:low-score:0.4'])
  await post('fixture-iq-five', [0, 1, 2])
  assert.deepEqual(await review(), ['fixture-iq:low-score:0.25'], 'exactly 60% clears it')
})

test("the Docker Track's 39 Interview Questions pass the structural check, six linked", () => {
  const tracks = join(import.meta.dirname, '..', 'tracks')
  const warnings: string[] = []
  const questions = [...loadQuestions(tracks, loadLabs(tracks, () => {}), (m) => warnings.push(m)).values()].filter((q) => q.track === 'docker')
  assert.deepEqual(warnings, [])
  assert.deepEqual(Object.fromEntries(['beginner', 'intermediate', 'senior'].map((l) => [l, questions.filter((q) => q.level === l).length])), { beginner: 11, intermediate: 14, senior: 14 })
  assert.equal(questions.filter((q) => q.fromLab).length, 6)
  assert.ok(questions.every((q) => q.followUps.length > 0))
})

test("the Terraform Track's 31 Interview Questions pass the structural check, 17 linked to a Lab file", () => {
  const tracks = join(import.meta.dirname, '..', 'tracks')
  const warnings: string[] = []
  const questions = [...loadQuestions(tracks, loadLabs(tracks, () => {}), (m) => warnings.push(m)).values()].filter((q) => q.track === 'terraform')
  assert.deepEqual(warnings, [])
  assert.deepEqual(Object.fromEntries(['beginner', 'intermediate', 'senior'].map((l) => [l, questions.filter((q) => q.level === l).length])), { beginner: 8, intermediate: 12, senior: 11 })
  // The spec's syllabus table; the loader has already checked each file exists in the Lab.
  assert.deepEqual(Object.fromEntries(questions.filter((q) => q.fromLab).map((q) => [q.id, q.fromLab])), {
    'tf-console-drift': 'tf-drift', 'tf-count-vs-for-each': 'tf-count-to-for-each', 'tf-import-clickops': 'tf-import-bucket',
    'tf-lifecycle': 'tf-lifecycle-protect', 'tf-lock-after-crash': 'tf-stale-lock', 'tf-lock-file': 'tf-provider-pinning',
    'tf-migrate-backend': 'tf-remote-backend', 'tf-prod-db-destroyed': 'tf-lifecycle-protect', 'tf-refactor-count': 'tf-count-to-for-each',
    'tf-removed-block': 'tf-removed-handoff', 'tf-rename-into-module': 'tf-count-to-for-each', 'tf-s3-backend': 'tf-remote-backend',
    'tf-secrets-in-state': 'tf-secret-leak', 'tf-sensitive-variable': 'tf-secret-leak', 'tf-testing-modules': 'tf-write-a-test',
    'tf-validate-vs-plan': 'tf-fix-validate', 'tf-version-constraints': 'tf-provider-pinning',
  })
  assert.ok(questions.every((q) => !q.fromLab || q.file), 'every linked question names its Lab file')
  assert.ok(questions.every((q) => q.followUps.length > 0))
})

test("the CI/CD Track's 30 Interview Questions pass the structural check, 14 linked", () => {
  const tracks = join(import.meta.dirname, '..', 'tracks')
  const warnings: string[] = []
  const labs = loadLabs(tracks, () => {})
  const questions = [...loadQuestions(tracks, labs, (m) => warnings.push(m)).values()].filter((q) => q.track === 'cicd')
  assert.deepEqual(warnings, [])
  assert.deepEqual(Object.fromEntries(['beginner', 'intermediate', 'senior'].map((l) => [l, questions.filter((q) => q.level === l).length])), { beginner: 8, intermediate: 11, senior: 11 })
  assert.ok(questions.every((q) => q.id.startsWith('cicd-') && !labs.has(q.id) && q.followUps.length > 0))
  assert.deepEqual(questions.filter((q) => q.fromLab).map((q) => `${q.level} ${q.fromLab} ${q.file}`).sort(), [
    'beginner cicd-first-workflow .github/workflows/ci.yml',
    'beginner cicd-fix-triggers .github/workflows/ci.yml',
    'beginner cicd-least-privilege .github/workflows/ci.yml',
    'beginner cicd-matrix .github/workflows/ci.yml',
    'intermediate cicd-composite-action .github/actions/setup-app/action.yml',
    'intermediate cicd-oidc-deploy .github/workflows/deploy.yml',
    'intermediate cicd-reusable-secrets .github/workflows/publish.yml',
    'intermediate cicd-speed-up-ci .github/workflows/ci.yml',
    'intermediate cicd-speed-up-ci .github/workflows/ci.yml',
    'senior cicd-oidc-deploy trust-policy.json',
    'senior cicd-pin-actions .github/workflows/ci.yml',
    'senior cicd-reusable-inputs .github/workflows/ci.yml',
    'senior cicd-reusable-inputs .github/workflows/python-ci.yml',
    'senior cicd-safe-pr-target .github/workflows/pr-comment.yml',
  ])
})
