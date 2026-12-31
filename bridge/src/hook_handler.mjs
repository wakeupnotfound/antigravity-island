#!/usr/bin/env node
/**
 * Antigravity lifecycle hook command handler (stdin -> stdout protojson).
 *
 * Wired events in plugin/hooks.json:
 * - PreToolUse  (matcher: "ask_question") -> notify phone of pending questions, emit {"decision":"allow"}
 * - PostToolUse (matcher: "ask_question") -> resolve pending card on phone, emit {}
 * - Stop                                   -> notify completion/error/cancel, emit {"decision":"stop"}
 *
 * Always exits 0 and fails open so a stopped bridge server never blocks Antigravity.
 */
import fs from 'node:fs';
import path from 'node:path';
import { pathToFileURL } from 'node:url';
import { DEFAULT_PORT, resolveDataDir, resolveToken } from './config.mjs';

const FORWARD_TIMEOUT_MS = 1200;

export function buildHookOutput(hookEventName) {
  if (hookEventName === 'PreToolUse') return { decision: 'allow' };
  if (hookEventName === 'Stop') return { decision: 'stop' };
  return {};
}

export async function readStdin() {
  const chunks = [];
  for await (const chunk of process.stdin) {
    chunks.push(chunk);
  }
  return Buffer.concat(chunks).toString('utf8').trim();
}

export async function forwardHookPayload(payload, env = process.env) {
  const port = Number.parseInt(String(env.AG_ISLAND_PORT ?? DEFAULT_PORT), 10);
  const host = env.AG_ISLAND_BRIDGE_HOST?.trim() || '127.0.0.1';
  const dataDir = resolveDataDir(env);
  let token = env.AG_ISLAND_TOKEN?.trim() || '';
  if (!token) {
    const tokenPath = path.join(dataDir, 'token');
    if (fs.existsSync(tokenPath)) {
      token = fs.readFileSync(tokenPath, 'utf8').trim();
    } else {
      token = resolveToken(dataDir, env);
    }
  }

  const controller = new AbortController();
  const timer = setTimeout(() => controller.abort(), FORWARD_TIMEOUT_MS);
  try {
    const res = await fetch(`http://${host}:${port}/api/hook`, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        Authorization: `Bearer ${token}`,
      },
      body: JSON.stringify(payload),
      signal: controller.signal,
    });
    return { delivered: res.ok, status: res.status };
  } catch {
    return { delivered: false, status: 0 };
  } finally {
    clearTimeout(timer);
  }
}

async function main() {
  let payload = {};
  try {
    const raw = await readStdin();
    if (raw) payload = JSON.parse(raw);
  } catch {
    process.stdout.write('{}\n');
    return;
  }

  const output = buildHookOutput(payload.hookEventName);
  try {
    await forwardHookPayload(payload);
  } catch {
    // Fail open intentionally.
  }
  process.stdout.write(`${JSON.stringify(output)}\n`);
}

if (process.argv[1] && import.meta.url === pathToFileURL(path.resolve(process.argv[1])).href) {
  main();
}
