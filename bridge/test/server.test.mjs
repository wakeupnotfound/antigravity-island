import assert from 'node:assert/strict';
import crypto from 'node:crypto';
import fs from 'node:fs';
import net from 'node:net';
import os from 'node:os';
import path from 'node:path';
import test from 'node:test';
import { execFile } from 'node:child_process';
import { promisify } from 'node:util';
import { createBridgeServer } from '../src/server.mjs';
import { IslandStore } from '../src/store.mjs';
import { encodeWsFrame } from '../src/ws.mjs';

const execFileAsync = promisify(execFile);

function createTempDir() {
  return fs.mkdtempSync(path.join(os.tmpdir(), 'ag-island-test-'));
}

function encodeClientTextFrame(text) {
  const payload = Buffer.from(text, 'utf8');
  const mask = crypto.randomBytes(4);
  const masked = Buffer.alloc(payload.length);
  for (let i = 0; i < payload.length; i += 1) {
    masked[i] = payload[i] ^ mask[i & 3];
  }
  const header = Buffer.alloc(2);
  header[0] = 0x81;
  if (payload.length < 126) {
    header[1] = 0x80 | payload.length;
    return Buffer.concat([header, mask, masked]);
  }
  const ext = Buffer.alloc(2);
  ext.writeUInt16BE(payload.length, 0);
  header[1] = 0x80 | 126;
  return Buffer.concat([header, ext, mask, masked]);
}

class WsTestClient {
  constructor(port, token) {
    this.socket = net.createConnection(port, '127.0.0.1');
    this.buffer = Buffer.alloc(0);
    this.upgraded = false;
    this.queue = [];
    this.waiters = [];

    this.socket.on('data', (chunk) => this.onData(chunk));
    this.socket.on('error', (err) => this.rejectAll(err));
    this.socket.on('close', () => this.rejectAll(new Error('WebSocket closed')));

    const key = crypto.randomBytes(16).toString('base64');
    this.socket.write(
      [
        `GET /ws?token=${token} HTTP/1.1`,
        `Host: 127.0.0.1:${port}`,
        'Upgrade: websocket',
        'Connection: Upgrade',
        `Sec-WebSocket-Key: ${key}`,
        'Sec-WebSocket-Version: 13',
        '\r\n',
      ].join('\r\n'),
    );
  }

  rejectAll(err) {
    while (this.waiters.length > 0) {
      this.waiters.shift().reject(err);
    }
  }

  onData(chunk) {
    this.buffer = Buffer.concat([this.buffer, chunk]);
    if (!this.upgraded) {
      const headerEnd = this.buffer.indexOf('\r\n\r\n');
      if (headerEnd === -1) return;
      const headers = this.buffer.subarray(0, headerEnd).toString('utf8');
      assert.ok(headers.startsWith('HTTP/1.1 101'), `Expected 101, got: ${headers}`);
      this.buffer = this.buffer.subarray(headerEnd + 4);
      this.upgraded = true;
    }

    while (this.buffer.length >= 2) {
      let len = this.buffer[1] & 0x7f;
      let offset = 2;
      if (len === 126) {
        if (this.buffer.length < 4) return;
        len = this.buffer.readUInt16BE(2);
        offset = 4;
      } else if (len === 127) {
        if (this.buffer.length < 10) return;
        len = Number(this.buffer.readBigUInt64BE(2));
        offset = 10;
      }
      if (this.buffer.length < offset + len) return;
      const payload = this.buffer.subarray(offset, offset + len).toString('utf8');
      this.buffer = this.buffer.subarray(offset + len);
      const parsed = JSON.parse(payload);
      if (this.waiters.length > 0) {
        this.waiters.shift().resolve(parsed);
      } else {
        this.queue.push(parsed);
      }
    }
  }

  nextJson(timeoutMs = 3000) {
    if (this.queue.length > 0) {
      return Promise.resolve(this.queue.shift());
    }
    return new Promise((resolve, reject) => {
      const timer = setTimeout(() => {
        reject(new Error(`Timed out waiting for WS JSON frame after ${timeoutMs}ms`));
      }, timeoutMs);
      this.waiters.push({
        resolve: (value) => {
          clearTimeout(timer);
          resolve(value);
        },
        reject: (err) => {
          clearTimeout(timer);
          reject(err);
        },
      });
    });
  }

  sendJson(value) {
    this.socket.write(encodeClientTextFrame(JSON.stringify(value)));
  }

  close() {
    this.socket.destroy();
  }
}

test('bridge enforces auth, broadcasts hook events over WebSocket, and resolves pending cards', async () => {
  const tmpDir = createTempDir();
  const stateFile = path.join(tmpDir, 'state.json');
  const token = 'test-secret-token';
  const { server, shutdownAll } = createBridgeServer({
    host: '127.0.0.1',
    port: 0,
    token,
    dataDir: tmpDir,
    store: new IslandStore(stateFile),
  });

  await new Promise((resolve) => server.listen(0, '127.0.0.1', resolve));
  const port = server.address().port;
  let wsClient = null;

  try {
    // Public health check works without token
    const health = await fetch(`http://127.0.0.1:${port}/api/health`).then((r) => r.json());
    assert.equal(health.ok, true);

    // State requires auth
    const unauth = await fetch(`http://127.0.0.1:${port}/api/state`);
    assert.equal(unauth.status, 401);

    // Connect WebSocket client
    wsClient = new WsTestClient(port, token);
    const welcome = await wsClient.nextJson();
    assert.equal(welcome.type, 'welcome');
    assert.equal(welcome.state.totalPendingQuestions, 0);

    // Post PreToolUse ask_question hook event
    const eventPromise = wsClient.nextJson();
    const preRes = await fetch(`http://127.0.0.1:${port}/api/hook`, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        Authorization: `Bearer ${token}`,
      },
      body: JSON.stringify({
        hookEventName: 'PreToolUse',
        conversationId: 'c1',
        cwd: '/Users/demo/island',
        toolCall: {
          id: 't1',
          name: 'ask_question',
          args: {
            questions: [
              { question: '选哪个颜色？', options: ['橙色', '蓝色'] },
              { question: '开启震动？', options: ['开', '关'] },
            ],
          },
        },
      }),
    });
    assert.equal(preRes.status, 200);
    const pushed = await eventPromise;
    assert.equal(pushed.type, 'event');
    assert.equal(pushed.state.totalPendingQuestions, 2);
    assert.equal(pushed.event.badgeText, '共2题');

    // Resolve via PostToolUse
    const resolvePromise = wsClient.nextJson();
    await fetch(`http://127.0.0.1:${port}/api/hook`, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        Authorization: `Bearer ${token}`,
      },
      body: JSON.stringify({
        hookEventName: 'PostToolUse',
        conversationId: 'c1',
        toolCall: { id: 't1', name: 'ask_question' },
      }),
    });
    const resolved = await resolvePromise;
    assert.equal(resolved.state.totalPendingQuestions, 0);
    assert.equal(resolved.state.activeEvent, null);

    // Ping/pong test over WS client frame
    const pongPromise = wsClient.nextJson();
    wsClient.sendJson({ type: 'ping' });
    const pong = await pongPromise;
    assert.equal(pong.type, 'pong');

    // Register push device over HTTP
    const devRes = await fetch(`http://127.0.0.1:${port}/api/devices`, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        Authorization: `Bearer ${token}`,
      },
      body: JSON.stringify({
        id: 'iphone-1',
        platform: 'ios',
        liveActivityToken: 'deadbeef',
      }),
    }).then((r) => r.json());
    assert.equal(devRes.ok, true);
    assert.equal(devRes.device.platform, 'ios');

    assert.equal(encodeWsFrame(0x1, Buffer.from('hi')).length, 4);
  } finally {
    wsClient?.close();
    shutdownAll();
    await new Promise((resolve) => server.close(resolve));
    fs.rmSync(tmpDir, { recursive: true, force: true });
  }
});

test('hook_handler emits valid protojson and fails open when bridge is unreachable', async () => {
  const handlerPath = path.resolve(
    path.dirname(new URL(import.meta.url).pathname),
    '../src/hook_handler.mjs',
  );
  const tmpDir = createTempDir();
  try {
    const child = execFileAsync('node', [handlerPath], {
      env: {
        ...process.env,
        AG_ISLAND_PORT: '1',
        AG_ISLAND_DATA_DIR: tmpDir,
      },
    });
    child.child.stdin.end(
      JSON.stringify({
        hookEventName: 'PreToolUse',
        conversationId: 'c1',
        toolCall: { id: 't1', name: 'ask_question', args: { questions: [] } },
      }),
    );
    const { stdout } = await child;
    assert.deepEqual(JSON.parse(stdout), { decision: 'allow' });
  } finally {
    fs.rmSync(tmpDir, { recursive: true, force: true });
  }
});
