import { spawn } from 'node:child_process';
import { fileURLToPath } from 'node:url';
import { resolve } from 'node:path';

// Keep both processes under Railway's lifecycle and forward their logs unchanged.
export function startServices({ spawnProcess = spawn, host = process, graceMs = 20000 } = {}) {
  const children = new Set();
  let stopping = false;
  let exitCode = 0;
  let deadline;

  const finish = () => {
    if (children.size) return;
    clearTimeout(deadline);
    host.off('SIGTERM', onTerm);
    host.off('SIGINT', onInt);
    host.exitCode = exitCode;
  };
  const stop = (code, signal = 'SIGTERM') => {
    if (stopping) return;
    stopping = true;
    exitCode = code;
    deadline = setTimeout(() => {
      for (const child of children) child.kill('SIGKILL');
    }, graceMs);
    deadline.unref();
    for (const child of children) child.kill(signal);
    finish();
  };
  const onTerm = () => stop(0);
  const onInt = () => stop(0, 'SIGINT');
  host.on('SIGTERM', onTerm);
  host.on('SIGINT', onInt);

  const services = ['index.js', 'delivery/worker.js'];
  if (host.env.FIREBASE_ENABLED === 'true') services.push('notifications/worker.js');
  for (const name of services) {
    if (stopping) break;
    try {
      const child = spawnProcess(host.execPath, [fileURLToPath(new URL(`../dist/${name}`, import.meta.url))], {
        env: host.env, stdio: 'inherit', windowsHide: true,
      });
      children.add(child);
      child.once('error', () => {
        console.error(`Could not start ${name}`);
        children.delete(child);
        stop(1);
        finish();
      });
      child.once('exit', (code, signal) => {
        children.delete(child);
        if (!stopping) {
          console.error(`${name} stopped (code=${code}, signal=${signal}); stopping service for restart.`);
          stop(code || 1);
        }
        finish();
      });
    } catch {
      console.error(`Could not start ${name}`);
      stop(1);
    }
  }
  return { stop };
}

if (process.argv[1] && resolve(process.argv[1]) === fileURLToPath(import.meta.url)) startServices();
