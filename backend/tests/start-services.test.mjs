import { test } from 'node:test';
import assert from 'node:assert/strict';
import { EventEmitter } from 'node:events';
import { startServices } from '../scripts/start-services.mjs';

function fixture(env = { TEST: 'yes' }) {
  const host = Object.assign(new EventEmitter(), { execPath: process.execPath, env });
  const children = [];
  const calls = [];
  startServices({ host, spawnProcess: (...args) => {
    calls.push(args);
    const child = Object.assign(new EventEmitter(), { killed: [], kill(signal) { this.killed.push(signal); } });
    children.push(child);
    return child;
  } });
  return { host, children, calls };
}
test('starts API and worker with shared environment; worker failure stops API and fails service', () => {
  const { host, children, calls } = fixture();
  assert.equal(calls.length, 2);
  assert.match(calls[0][1][0], /dist[/\\]index.js$/);
  assert.match(calls[1][1][0], /dist[/\\]delivery[/\\]worker.js$/);
  assert.equal(calls[1][2].env, host.env);
  children[1].emit('exit', 1, null);
  assert.deepEqual(children[0].killed, ['SIGTERM']);
  children[0].emit('exit', 0, null);
  assert.equal(host.exitCode, 1);
});

test('starts notification worker when Firebase is enabled and stops all services if it fails', () => {
  const { host, children, calls } = fixture({ FIREBASE_ENABLED: 'true' });
  assert.equal(calls.length, 3);
  assert.match(calls[2][1][0], /dist[/\\]notifications[/\\]worker.js$/);
  children[2].emit('exit', 1, null);
  assert.deepEqual(children.slice(0, 2).map(child => child.killed), [['SIGTERM'], ['SIGTERM']]);
  for (const child of children.slice(0, 2)) child.emit('exit', 0, null);
  assert.equal(host.exitCode, 1);
});
test('Railway shutdown stops both children and waits for them', () => {
  const { host, children } = fixture();
  host.emit('SIGTERM');
  assert.deepEqual(children.map(child => child.killed), [['SIGTERM'], ['SIGTERM']]);
  children[0].emit('exit', 0, null);
  assert.equal(host.exitCode, undefined);
  children[1].emit('exit', 0, null);
  assert.equal(host.exitCode, 0);
  assert.equal(host.listenerCount('SIGTERM'), 0);
});
test('spawn failure stops the other process', () => {
  const { host, children } = fixture();
  children[0].emit('error', new Error('spawn failed'));
  assert.deepEqual(children[1].killed, ['SIGTERM']);
  children[1].emit('exit', 0, null);
  assert.equal(host.exitCode, 1);
});
