import crypto from 'node:crypto';
import http from 'node:http';
import { discoverAddresses, loadConfig } from './config.mjs';
import {
  EVENT_KINDS,
  createSimulatedEvent,
  normalizeHookPayload,
} from './protocol.mjs';
import { ApnsAdapter, FcmAdapter, PushDispatcher } from './push_adapters.mjs';
import { IslandStore } from './store.mjs';
import { WsConnection, computeAcceptKey } from './ws.mjs';

const MAX_BODY_BYTES = 256 * 1024;

function tokensMatch(expected, candidate) {
  if (!expected || !candidate) return false;
  const a = Buffer.from(String(expected), 'utf8');
  const b = Buffer.from(String(candidate), 'utf8');
  if (a.length !== b.length) return false;
  return crypto.timingSafeEqual(a, b);
}

function extractToken(req, url) {
  const auth = req.headers.authorization;
  if (auth && auth.toLowerCase().startsWith('bearer ')) {
    return auth.slice(7).trim();
  }
  const headerToken = req.headers['x-island-token'];
  if (typeof headerToken === 'string' && headerToken.trim()) {
    return headerToken.trim();
  }
  const queryToken = url.searchParams.get('token');
  if (queryToken && queryToken.trim()) {
    return queryToken.trim();
  }
  return '';
}

function setCorsHeaders(res) {
  res.setHeader('Access-Control-Allow-Origin', '*');
  res.setHeader('Access-Control-Allow-Methods', 'GET,POST,DELETE,OPTIONS');
  res.setHeader(
    'Access-Control-Allow-Headers',
    'Content-Type, Authorization, X-Island-Token',
  );
  res.setHeader('Access-Control-Max-Age', '86400');
}

function sendJson(res, status, data) {
  setCorsHeaders(res);
  const body = JSON.stringify(data);
  res.writeHead(status, {
    'Content-Type': 'application/json; charset=utf-8',
    'Content-Length': Buffer.byteLength(body),
  });
  res.end(body);
}

async function readJsonBody(req) {
  const chunks = [];
  let total = 0;
  for await (const chunk of req) {
    total += chunk.length;
    if (total > MAX_BODY_BYTES) {
      throw Object.assign(new Error('Request body too large'), { status: 413 });
    }
    chunks.push(chunk);
  }
  if (chunks.length === 0) return {};
  const raw = Buffer.concat(chunks).toString('utf8').trim();
  if (!raw) return {};
  try {
    return JSON.parse(raw);
  } catch {
    throw Object.assign(new Error('Invalid JSON body'), { status: 400 });
  }
}

export function createBridgeServer(options = {}) {
  const config = options.config ?? loadConfig(process.env, options);
  const store = options.store ?? new IslandStore(config.stateFile);
  const pushDispatcher =
    options.pushDispatcher ??
    new PushDispatcher([
      new ApnsAdapter(config.apns),
      new FcmAdapter(config.fcm),
    ]);
  const clients = new Set();

  function broadcast(message) {
    const encoded = JSON.stringify(message);
    for (const client of clients) {
      client.sendText(encoded);
    }
  }

  async function ingestEvent(event, options = {}) {
    const snapshot = store.applyEvent(event, options);
    broadcast({
      type: 'event',
      event,
      state: snapshot,
    });
    const pushResults = await pushDispatcher.dispatch(event, store.devices);
    return { snapshot, pushResults };
  }

  function handleWsMessage(raw, client) {
    let msg;
    try {
      msg = JSON.parse(raw);
    } catch {
      client.sendJson({ type: 'error', message: 'invalid_json' });
      return;
    }

    if (msg.type === 'ping') {
      client.sendJson({ type: 'pong', ts: Date.now() });
      return;
    }

    if (msg.type === 'dismiss') {
      const snapshot = store.dismiss(msg.eventId ?? null);
      broadcast({ type: 'state', state: snapshot });
      return;
    }

    if (msg.type === 'register_device') {
      try {
        const record = store.registerDevice(msg.device ?? msg);
        client.sendJson({ type: 'device_registered', device: record });
      } catch (err) {
        client.sendJson({
          type: 'error',
          message: err instanceof Error ? err.message : 'invalid_device',
        });
      }
      return;
    }

    if (msg.type === 'simulate') {
      const event = createSimulatedEvent(msg.preset ?? 'ask2', msg.custom ?? {});
      if (event) {
        ingestEvent(event, { prioritizeLatest: true }).catch(() => {});
      }
      return;
    }

    if (msg.type === 'get_state') {
      client.sendJson({ type: 'state', state: store.snapshot() });
    }
  }

  const server = http.createServer(async (req, res) => {
    const url = new URL(req.url ?? '/', `http://${req.headers.host ?? '127.0.0.1'}`);

    if (req.method === 'OPTIONS') {
      setCorsHeaders(res);
      res.writeHead(204);
      res.end();
      return;
    }

    if (req.method === 'GET' && url.pathname === '/api/health') {
      sendJson(res, 200, {
        ok: true,
        service: 'antigravity-island-bridge',
        wsClients: clients.size,
        pendingCount: store.activePending.size,
        pushAdapters: pushDispatcher.status(),
      });
      return;
    }

    const token = extractToken(req, url);
    if (!tokensMatch(config.token, token)) {
      sendJson(res, 401, { ok: false, error: 'unauthorized' });
      return;
    }

    try {
      if (req.method === 'GET' && url.pathname === '/api/state') {
        sendJson(res, 200, {
          ok: true,
          state: store.snapshot(),
          wsClients: clients.size,
          pushAdapters: pushDispatcher.status(),
          addresses: discoverAddresses(server.address()?.port ?? config.port),
        });
        return;
      }

      if (req.method === 'POST' && url.pathname === '/api/hook') {
        const body = await readJsonBody(req);
        const event = normalizeHookPayload(body);
        if (!event) {
          sendJson(res, 200, { ok: true, ignored: true, state: store.snapshot() });
          return;
        }
        const { snapshot, pushResults } = await ingestEvent(event);
        sendJson(res, 200, { ok: true, event, state: snapshot, pushResults });
        return;
      }

      if (req.method === 'POST' && url.pathname === '/api/simulate') {
        const body = await readJsonBody(req);
        const preset = body.preset ?? 'ask2';
        const event =
          preset === 'resolved'
            ? {
                id: body.eventId ?? `resolved:${body.conversationId ?? 'demo-conv-island'}`,
                kind: EVENT_KINDS.RESOLVED,
                source: 'simulate:resolved',
                conversationId: body.conversationId ?? 'demo-conv-island',
                toolCallId: body.toolCallId ?? '',
                project: 'antigravity-island',
                title: 'Antigravity · 问题已确认',
                headline: '已收到答复，任务继续执行',
                badgeText: '',
                ctaLabel: '知道了',
                compactLeading: '已确认 · 继续执行中',
                compactTrailing: '',
                questionCount: 0,
                questions: [],
                lastUserInput: '',
                error: '',
                terminationReason: '',
                replyHint: '',
                createdAt: new Date().toISOString(),
                updatedAt: new Date().toISOString(),
              }
            : createSimulatedEvent(preset, body.custom ?? {});
        const { snapshot, pushResults } = await ingestEvent(event, {
          prioritizeLatest: true,
        });
        sendJson(res, 200, { ok: true, event, state: snapshot, pushResults });
        return;
      }

      if (req.method === 'POST' && url.pathname === '/api/dismiss') {
        const body = await readJsonBody(req);
        const snapshot = store.dismiss(body.eventId ?? null);
        broadcast({ type: 'state', state: snapshot });
        sendJson(res, 200, { ok: true, state: snapshot });
        return;
      }

      if (req.method === 'POST' && url.pathname === '/api/devices') {
        const body = await readJsonBody(req);
        const device = store.registerDevice(body);
        sendJson(res, 200, { ok: true, device });
        return;
      }

      sendJson(res, 404, { ok: false, error: 'not_found' });
    } catch (err) {
      const status = err?.status ?? 500;
      sendJson(res, status, {
        ok: false,
        error: err instanceof Error ? err.message : 'internal_error',
      });
    }
  });

  server.on('upgrade', (req, socket) => {
    const url = new URL(req.url ?? '/', `http://${req.headers.host ?? '127.0.0.1'}`);
    if (url.pathname !== '/ws') {
      socket.write('HTTP/1.1 404 Not Found\r\n\r\n');
      socket.destroy();
      return;
    }

    const upgrade = String(req.headers.upgrade ?? '').toLowerCase();
    const wsKey = req.headers['sec-websocket-key'];
    if (upgrade !== 'websocket' || typeof wsKey !== 'string') {
      socket.write('HTTP/1.1 400 Bad Request\r\n\r\n');
      socket.destroy();
      return;
    }

    const token = extractToken(req, url);
    if (!tokensMatch(config.token, token)) {
      socket.write('HTTP/1.1 401 Unauthorized\r\n\r\n');
      socket.destroy();
      return;
    }

    const acceptKey = computeAcceptKey(wsKey);
    socket.write(
      [
        'HTTP/1.1 101 Switching Protocols',
        'Upgrade: websocket',
        'Connection: Upgrade',
        `Sec-WebSocket-Accept: ${acceptKey}`,
        '\r\n',
      ].join('\r\n'),
    );

    const conn = new WsConnection(socket, {
      onText: handleWsMessage,
      onClose: (closedConn) => {
        clients.delete(closedConn);
      },
    });
    clients.add(conn);
    conn.sendJson({
      type: 'welcome',
      state: store.snapshot(),
      pushAdapters: pushDispatcher.status(),
    });
  });

  // Periodic keepalive ping prevents mobile NAT/Tailscale idle disconnects.
  const keepalive = setInterval(() => {
    for (const client of clients) {
      client.ping();
    }
  }, 25000);
  keepalive.unref?.();

  server.on('close', () => {
    clearInterval(keepalive);
    for (const client of clients) {
      client.close(1001, 'server_closing');
    }
    clients.clear();
  });

  // Ensure CLI SIGINT/SIGTERM shuts down cleanly even with HTTP keep-alive sockets.
  const shutdownAll = () => {
    clearInterval(keepalive);
    for (const client of clients) {
      client.close(1001, 'server_closing');
    }
    clients.clear();
    server.closeAllConnections?.();
  };

  return { server, store, config, clients, pushDispatcher, shutdownAll };
}
