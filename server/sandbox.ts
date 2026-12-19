import { spawn } from 'node:child_process'
import { readdirSync } from 'node:fs'
import { join } from 'node:path'
import { PassThrough } from 'node:stream'
import { setTimeout as sleep } from 'node:timers/promises'
import type Docker from 'dockerode'
import { contentHash, OWN_IMAGE } from './content.ts'

export type Isolation = 'sysbox' | 'privileged'
export type RunResult = { code: number; stdout: string; stderr: string; timedOut: boolean }
type RunOptions = { stdin?: Buffer; timeoutSeconds?: number; workdir?: string; env?: string[] }

const DIND = 'docker:dind'
const MIRROR = ['--registry-mirror=http://hubmirror:5000', '--insecure-registry=hubmirror:5000']

/**
 * Per-Attempt sandboxes (ADR 0001). Create options are fixed here and never come from content (ADR 0002).
 * Everything is labelled with this app instance, so tests and the live app never clean up each other's sandboxes.
 * `network` must reach the mirror as hubmirror; tests pass an internal one to prove Labs work offline.
 */
export function sandboxes({ docker, instance, isolation, network = 'labnet' }: { docker: Docker; instance: string; isolation: Isolation; network?: string }) {
  const labels = { 'dip.sandbox': '1', 'dip.instance': instance }
  const byInstance = { label: [`dip.instance=${instance}`] }
  const find = async (attemptId: number) =>
    (await docker.listContainers({ all: true, filters: { label: [`dip.instance=${instance}`, `dip.attempt=${attemptId}`] } }))[0]

  async function run(id: string, cmd: string[], { stdin, timeoutSeconds, workdir, env }: RunOptions = {}): Promise<RunResult> {
    const exec = await docker.getContainer(id).exec({
      Cmd: timeoutSeconds ? ['timeout', String(timeoutSeconds), ...cmd] : cmd,
      AttachStdout: true, AttachStderr: true, AttachStdin: !!stdin, User: 'root', WorkingDir: workdir, Env: env,
    })
    const stream = await exec.start({ hijack: true, stdin: !!stdin })
    const out: Buffer[] = [], err: Buffer[] = []
    const o = new PassThrough().on('data', (b) => out.push(b)), e = new PassThrough().on('data', (b) => err.push(b))
    docker.modem.demuxStream(stream, o, e)
    const done = new Promise((r) => { stream.on('end', r); stream.on('close', r) })
    if (stdin) stream.end(stdin)
    await done
    const { ExitCode } = await exec.inspect()
    const code = ExitCode ?? -1
    return { code, stdout: Buffer.concat(out).toString(), stderr: Buffer.concat(err).toString(), timedOut: !!timeoutSeconds && code === 143 }
  }

  /** The Track's sandbox image, pulled or built when missing. A built image is tagged by its folder's hash, so editing it rebuilds. */
  // shortcut: old dip-sandbox-* tags are never pruned, the first build (minutes) runs inside create() with no progress shown, and a newer docker:dind
  // is not picked up until the folder changes; add a prune and a startup build if Tracks with their own image multiply.
  async function ensureImage(track: string) {
    const dir = OWN_IMAGE.has(track) ? join(import.meta.dirname, '..', 'tracks', track, 'sandbox') : undefined
    const image = dir ? `dip-sandbox-${track}:${contentHash(dir).slice(0, 12)}` : DIND
    try { await docker.getImage(image).inspect() } catch {
      const stream = dir ? await docker.buildImage({ context: dir, src: readdirSync(dir) }, { t: image }) : await docker.pull(image)
      const out = await new Promise<{ error?: string }[]>((res, rej) => docker.modem.followProgress(stream, (e, r) => (e ? rej(e) : res(r))))
      // A failed build ends the stream normally, with the error in its last message.
      const failed = out.find((o) => o.error)
      if (failed) throw new Error(`building the ${track} sandbox image failed: ${failed.error}`)
    }
    return image
  }

  return {
    run,

    /** Start a fresh sandbox for an Attempt of a Lab in `track` and wait for its Docker engine. Returns the container id. */
    async create(attemptId: number, track: string) {
      const image = await ensureImage(track)
      const name = `dip-${instance}-attempt-${attemptId}`
      const attemptLabels = { ...labels, 'dip.attempt': String(attemptId) }
      const c = await docker.createContainer({
        name, Image: image, Cmd: MIRROR, Labels: attemptLabels,
        HostConfig: {
          ...(isolation === 'sysbox' ? { Runtime: 'sysbox-runc' } : { Privileged: true }),
          // PidsLimit: a fork bomb in the sandbox (its own engine and containers included) stops at 1024, not at the host's PID table.
          Memory: 1024 ** 3, NanoCpus: 1e9, PidsLimit: 1024, NetworkMode: network,
          Mounts: [{ Type: 'volume', Source: `${name}-docker`, Target: '/var/lib/docker', VolumeOptions: { Labels: attemptLabels, NoCopy: false, DriverConfig: { Name: 'local', Options: {} } } }],
        },
      })
      await c.start()
      const deadline = Date.now() + 60_000
      while ((await run(c.id, ['docker', 'info'])).code !== 0) {
        if (Date.now() > deadline) throw new Error('the sandbox Docker engine did not start within 60 s')
        await sleep(300)
      }
      return c.id
    },

    /** Copy a host folder's contents into the sandbox. A tar stream over exec, because docker cp fails under Sysbox. */
    async putDir(id: string, src: string, dest: string) {
      // Buffered, not piped: piping a child's stdout into the exec stream delivers 0 bytes.
      // shortcut: holds the archive in memory, fine for Lab-sized folders (the Example App with wheels is ~5 MB); stream it if Labs grow past ~50 MB.
      const tar = spawn('tar', ['-C', src, '-c', '.'])
      const chunks: Buffer[] = []
      for await (const b of tar.stdout) chunks.push(b)
      const r = await run(id, ['sh', '-c', `mkdir -p '${dest}' && tar -C '${dest}' -x`], { stdin: Buffer.concat(chunks) })
      if (r.code !== 0) throw new Error(`copying ${src} into the sandbox failed: ${r.stderr}`)
    },

    async putFile(id: string, path: string, content: Buffer | string) {
      const r = await run(id, ['sh', '-c', `mkdir -p "$(dirname '${path}')" && cat > '${path}'`], { stdin: Buffer.from(content) })
      if (r.code !== 0) throw new Error(`writing ${path} into the sandbox failed: ${r.stderr}`)
    },

    /** This instance's Attempt sandboxes, running or not. */
    async list() {
      return (await docker.listContainers({ all: true, filters: { label: [`dip.instance=${instance}`, 'dip.attempt'] } }))
        .map((c) => ({ attemptId: Number(c.Labels['dip.attempt']), id: c.Id, running: c.State === 'running' }))
    },

    async runningId(attemptId: number) {
      const c = await find(attemptId)
      return c?.State === 'running' ? c.Id : undefined
    },

    /** An interactive shell in /lab with a TTY, for the browser terminal, with the Attempt's environment. */
    async terminal(id: string, env: string[] = []) {
      const exec = await docker.getContainer(id).exec({
        Cmd: ['sh', '-c', 'cd /lab 2>/dev/null; exec sh -l'], Tty: true, User: 'root',
        AttachStdin: true, AttachStdout: true, AttachStderr: true, Env: ['TERM=xterm-256color', ...env],
      })
      const stream = await exec.start({ hijack: true, stdin: true, Tty: true })
      return { stream, resize: (cols: number, rows: number) => exec.resize({ w: cols, h: rows }).catch(() => {}) }
    },

    async destroy(attemptId: number) {
      const c = await find(attemptId)
      if (c) await docker.getContainer(c.Id).remove({ force: true })
      for (const v of (await docker.listVolumes({ filters: { label: [`dip.instance=${instance}`, `dip.attempt=${attemptId}`] } })).Volumes ?? [])
        await docker.getVolume(v.Name).remove().catch(() => {})
    },

    /** Remove every sandbox and sandbox volume this instance labelled. */
    async cleanup() {
      for (const c of await docker.listContainers({ all: true, filters: byInstance }))
        await docker.getContainer(c.Id).remove({ force: true }).catch(() => {})
      for (const v of (await docker.listVolumes({ filters: byInstance })).Volumes ?? [])
        await docker.getVolume(v.Name).remove().catch(() => {})
    },
  }
}
export type Sandboxes = ReturnType<typeof sandboxes>
