// PROTOTYPE, throwaway. One Lab sandbox behind xterm.js over a WebSocket.
// Run: MODE=sysbox|privileged npm start  -> http://localhost:3999
import http from 'node:http';
import { readFileSync } from 'node:fs';
import { execFile } from 'node:child_process';
import { promisify } from 'node:util';
import Docker from 'dockerode';
import { WebSocketServer } from 'ws';

const sh = promisify(execFile);
const docker = new Docker();
const MODE = process.env.MODE || 'sysbox';
const LAB = 'proto-lab';
const dir = new URL('.', import.meta.url).pathname;
const log = (...a) => console.log(new Date().toISOString().slice(11, 19), ...a);

async function startLab() {
  const t = Date.now();
  const iso = MODE === 'sysbox' ? ['--runtime=sysbox-runc'] : ['--privileged'];
  await sh('docker', ['run', '-d', '--name', LAB, ...iso, '--network', 'labnet', '--memory', '1g', '--cpus', '1',
    '-v', `${LAB}-docker:/var/lib/docker`, 'docker:dind',
    '--registry-mirror=http://hubmirror:5000', '--insecure-registry=hubmirror:5000']);
  for (;;) { try { await sh('docker', ['exec', LAB, 'docker', 'info']); break; } catch { await new Promise(r => setTimeout(r, 200)); } }
  // docker cp / putArchive fail under Sysbox, so stream a tar through exec
  await sh('sh', ['-c', `tar -C '${dir}lab' -c . | docker exec -i ${LAB} sh -c 'mkdir -p /opt/lab && tar -C /opt/lab -x'`]);
  const { stdout } = await sh('docker', ['exec', LAB, 'sh', '/opt/lab/setup.sh']);
  log(`lab ready in ${((Date.now() - t) / 1000).toFixed(1)}s (${MODE})`, stdout.trim());
}
async function ensureLab() {
  try { if ((await docker.getContainer(LAB).inspect()).State.Running) return; } catch {}
  await resetLab();
}
async function resetLab() {
  await sh('docker', ['rm', '-f', LAB]).catch(() => {});
  await sh('docker', ['volume', 'rm', `${LAB}-docker`]).catch(() => {});
  await startLab();
}

const server = http.createServer(async (req, res) => {
  try {
    if (req.url === '/') return res.end(readFileSync(`${dir}index.html`));
    if (req.url === '/reset' && req.method === 'POST') {
      const t = Date.now(); await resetLab();
      return res.end(JSON.stringify({ resetSeconds: (Date.now() - t) / 1000 }));
    }
    if (req.url === '/check' && req.method === 'POST') {
      const t = Date.now();
      const r = await sh('docker', ['exec', LAB, 'sh', '/opt/lab/check.sh']).catch(e => e);
      const results = String(r.stdout || '').trim().split('\n').filter(Boolean).map(l => JSON.parse(l));
      return res.end(JSON.stringify({ seconds: (Date.now() - t) / 1000, results }));
    }
    if (req.url === '/state') {
      const s = await docker.getContainer(LAB).stats({ stream: false });
      return res.end(JSON.stringify({ mode: MODE, memMiB: Math.round(s.memory_stats.usage / 2 ** 20) }));
    }
    res.statusCode = 404; res.end();
  } catch (e) { res.statusCode = 500; res.end(JSON.stringify({ error: String(e) })); }
});

// Control frames start with \x01 and carry JSON ({"cols","rows"}); everything else is keystrokes.
new WebSocketServer({ server }).on('connection', async ws => {
  await ensureLab();
  const exec = await docker.getContainer(LAB).exec({
    Cmd: ['sh', '-c', 'cd /lab 2>/dev/null; exec sh -l'], Tty: true,
    AttachStdin: true, AttachStdout: true, AttachStderr: true, Env: ['TERM=xterm-256color'],
  });
  const stream = await exec.start({ hijack: true, stdin: true, Tty: true });
  stream.on('data', d => ws.send(d));
  stream.on('end', () => ws.close());
  ws.on('message', (m, isBinary) => {
    const s = m.toString();
    if (!isBinary && s[0] === '\x01') { const { cols, rows } = JSON.parse(s.slice(1)); exec.resize({ w: cols, h: rows }).catch(() => {}); }
    else stream.write(m);
  });
  ws.on('close', () => { stream.end(); log('ws closed; sandbox left running'); });
});

server.listen(3999, () => log(`http://localhost:3999 (MODE=${MODE})`));
