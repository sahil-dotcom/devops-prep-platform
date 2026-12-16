import { cpSync, mkdtempSync, rmSync, writeFileSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { join } from 'node:path'
import { randomUUID } from 'node:crypto'
import type { TestContext } from 'node:test'
import { buildApp, type AppOptions } from './app.ts'
import { contentHash, labDirs } from './content.ts'

export const fixturesDir = join(import.meta.dirname, 'fixtures', 'tracks')

/** Write a passing selftest.json for the current content of every Lab under contentDir, as if self-test had passed. */
export function markVerified(contentDir: string) {
  for (const { dir } of labDirs(contentDir))
    writeFileSync(join(dir, 'selftest.json'), JSON.stringify({ passed: true, ranAt: new Date().toISOString(), contentHash: contentHash(dir), warnings: [] }))
}

/**
 * A Fastify app in-process with its own SQLite file and sandbox instance label; everything is removed when the test ends.
 * Its content is a copy of the fixtures (or the given contentDir, which must be a copy), every Lab marked verified,
 * so the deliberately broken fixtures stay usable for Attempt tests.
 */
export async function testApp(t: TestContext, opts: Partial<AppOptions> = {}) {
  const dir = mkdtempSync(join(tmpdir(), 'dip-test-'))
  const dbPath = join(dir, 'progress.db')
  const instance = opts.instance ?? `test-${randomUUID().slice(0, 8)}`
  const contentDir = opts.contentDir ?? join(dir, 'tracks')
  if (!opts.contentDir) cpSync(fixturesDir, contentDir, { recursive: true })
  markVerified(contentDir)
  const app = buildApp({ dbPath, instance, ...opts, contentDir })
  t.after(async () => { await app.close(); rmSync(dir, { recursive: true, force: true }) })
  await app.ready()
  return { app, dbPath, dir, instance, contentDir }
}
