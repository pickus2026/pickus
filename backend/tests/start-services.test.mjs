import { test } from 'node:test';
import assert from 'node:assert/strict';
import { EventEmitter } from 'node:events';
import { startServices } from '../scripts/start-services.mjs';

function fixture() {
  const host = Object.assign(new EventEmitter(), { execPath: process.execPath, env: { TEST: 'yes' } });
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
