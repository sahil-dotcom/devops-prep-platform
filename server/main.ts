import { resolve } from 'node:path'
import { buildApp } from './app.ts'
import { stsAssumeRole } from './aws.ts'

/** The Terraform Track's AWS settings from .env (README, "Terraform Track setup"), or undefined when they are not set. */
function aws({ AWS_PROFILE: profile, TFTRACK_ACCOUNT_ID: accountId, TFTRACK_REGION: region, TFTRACK_ROLE_ARN: roleArn, TFTRACK_STATE_BUCKET: stateBucket }: NodeJS.ProcessEnv) {
  if (!profile || !accountId || !roleArn || !stateBucket) return undefined
  region ||= 'us-east-1'
  return { profile, accountId, region, stateBucket, assumeRole: stsAssumeRole({ profile, roleArn, region }) }
}

const app = buildApp({
  dbPath: process.env.DB_PATH ?? resolve('data/progress.db'),
  contentDir: process.env.CONTENT_DIR ?? resolve('tracks'),
  instance: process.env.INSTANCE ?? 'main',
  // Weaker isolation, only if Sysbox fails on this host (ADR 0001). The UI says so.
  isolation: process.env.SANDBOX_ISOLATION === 'privileged' ? 'privileged' : 'sysbox',
  webRoot: resolve('dist/web'),
  aws: aws(process.env),
})
// Inside the container this is 0.0.0.0; Compose publishes it on 127.0.0.1 only (ADR 0002).
await app.listen({ host: process.env.HOST ?? '127.0.0.1', port: Number(process.env.PORT ?? 3300) })

// As PID 1 in the container, Node ignores SIGTERM unless handled; closing removes this instance's sandboxes.
for (const signal of ['SIGTERM', 'SIGINT'] as const) process.once(signal, () => app.close().then(() => process.exit(0)))
