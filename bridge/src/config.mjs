import crypto from 'node:crypto';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';

export const DEFAULT_PORT = 19527;

/**
 * Resolve persisted data directory for token and event snapshots.
 */
export function resolveDataDir(env = process.env) {
  if (env.AG_ISLAND_DATA_DIR && env.AG_ISLAND_DATA_DIR.trim() !== '') {
    return path.resolve(env.AG_ISLAND_DATA_DIR.trim());
  }
  return path.join(os.homedir(), '.antigravity-island');
}

/**
 * Load or generate a stable auth token stored with 0600 permissions.
 */
export function resolveToken(dataDir, env = process.env) {
  const fromEnv = env.AG_ISLAND_TOKEN?.trim();
  if (fromEnv) return fromEnv;

  fs.mkdirSync(dataDir, { recursive: true });
  const tokenPath = path.join(dataDir, 'token');
  if (fs.existsSync(tokenPath)) {
    const existing = fs.readFileSync(tokenPath, 'utf8').trim();
    if (existing) return existing;
  }

  const generated = crypto.randomBytes(24).toString('base64url');
  fs.writeFileSync(tokenPath, `${generated}\n`, { mode: 0o600 });
  return generated;
}

export function loadConfig(env = process.env, overrides = {}) {
  const dataDir = overrides.dataDir ?? resolveDataDir(env);
  const host = overrides.host ?? env.AG_ISLAND_HOST?.trim() ?? '0.0.0.0';
  const rawPort = overrides.port ?? env.AG_ISLAND_PORT ?? DEFAULT_PORT;
  const port = Number.parseInt(String(rawPort), 10);
  if (Number.isNaN(port) || port < 0 || port > 65535) {
    throw new Error(`Invalid AG_ISLAND_PORT: ${rawPort}`);
  }
  const token = overrides.token ?? resolveToken(dataDir, env);

  return {
    host,
    port,
    token,
    dataDir,
    stateFile: path.join(dataDir, 'state.json'),
    apns: {
      enabled: env.APNS_ENABLED === 'true',
      teamId: env.APNS_TEAM_ID ?? '',
      keyId: env.APNS_KEY_ID ?? '',
      bundleId: env.APNS_BUNDLE_ID ?? 'com.juheng.antigravityIsland',
      privateKeyPath: env.APNS_PRIVATE_KEY_PATH ?? '',
      sandbox: env.APNS_SANDBOX !== 'false',
    },
    fcm: {
      enabled: env.FCM_ENABLED === 'true',
      projectId: env.FCM_PROJECT_ID ?? '',
      serviceAccountPath: env.FCM_SERVICE_ACCOUNT_PATH ?? '',
    },
  };
}

/**
 * Discover LAN and Tailscale IPv4 addresses so pairing prints copyable URLs.
 */
export function discoverAddresses(port) {
  const interfaces = os.networkInterfaces();
  const candidates = [];

  for (const [name, addrs] of Object.entries(interfaces)) {
    if (!addrs) continue;
    for (const addr of addrs) {
      if (addr.family !== 'IPv4' || addr.internal) continue;
      const isTailscale =
        name.toLowerCase().includes('utun') && isTailscaleCgnat(addr.address);
      const kind = isTailscale ? 'tailscale' : 'lan';
      candidates.push({
        interface: name,
        address: addr.address,
        kind,
        wsUrl: `ws://${addr.address}:${port}/ws`,
        httpUrl: `http://${addr.address}:${port}`,
      });
    }
  }

  candidates.sort((a, b) => {
    if (a.kind === b.kind) return a.interface.localeCompare(b.interface);
    return a.kind === 'tailscale' ? -1 : 1;
  });

  return [
    {
      interface: 'loopback',
      address: '127.0.0.1',
      kind: 'local',
      wsUrl: `ws://127.0.0.1:${port}/ws`,
      httpUrl: `http://127.0.0.1:${port}`,
    },
    ...candidates,
  ];
}

function isTailscaleCgnat(ip) {
  const parts = ip.split('.').map(Number);
  if (parts.length !== 4 || parts.some(Number.isNaN)) return false;
  return parts[0] === 100 && parts[1] >= 64 && parts[1] <= 127;
}
