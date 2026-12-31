#!/usr/bin/env node
import { discoverAddresses, loadConfig } from './config.mjs';
import { createBridgeServer } from './server.mjs';

const args = process.argv.slice(2);
const command = args[0] ?? 'start';

async function runStart() {
  const config = loadConfig();
  const { server, shutdownAll } = createBridgeServer({ config });
  server.listen(config.port, config.host, () => {
    const actualPort = server.address().port;
    const addresses = discoverAddresses(actualPort);
    console.log('\nAntigravity Island Bridge 已启动\n');
    console.log(`监听地址: ${config.host}:${actualPort}`);
    console.log(`数据目录: ${config.dataDir}`);
    console.log(`鉴权 Token: ${config.token}`);
    console.log('\n可用连接地址 (手机端填入 WebSocket URL):');
    for (const addr of addresses) {
      const label =
        addr.kind === 'tailscale'
          ? '[Tailscale]'
          : addr.kind === 'lan'
            ? '[局域网]'
            : '[本机]';
      console.log(`  ${label.padEnd(11)} ${addr.wsUrl}`);
    }
    console.log(
      '\n提示: 使用 `npm run simulate -- ask2` 可立即推送一条「共2题」测试通知。\n',
    );
  });

  const shutdown = () => {
    shutdownAll();
    server.close(() => process.exit(0));
    setTimeout(() => process.exit(0), 2000).unref?.();
  };
  process.on('SIGINT', shutdown);
  process.on('SIGTERM', shutdown);
}

function runPair() {
  const config = loadConfig();
  const addresses = discoverAddresses(config.port);
  console.log('\n=== Antigravity Island 配对信息 ===');
  console.log(`Token: ${config.token}`);
  for (const addr of addresses) {
    console.log(
      `- [${addr.kind}] ${addr.wsUrl}?token=${encodeURIComponent(config.token)}`,
    );
  }
  console.log('');
}

async function runStatus() {
  const config = loadConfig();
  try {
    const res = await fetch(`http://127.0.0.1:${config.port}/api/state`, {
      headers: { Authorization: `Bearer ${config.token}` },
    });
    if (!res.ok) {
      console.error(`Bridge 返回 HTTP ${res.status}`);
      process.exit(1);
    }
    const data = await res.json();
    console.log(JSON.stringify(data, null, 2));
  } catch (err) {
    console.error(`无法连接 Bridge (127.0.0.1:${config.port}): ${err.message}`);
    process.exit(1);
  }
}

async function runSimulate() {
  const config = loadConfig();
  const preset = args[1] ?? 'ask2';
  const res = await fetch(`http://127.0.0.1:${config.port}/api/simulate`, {
    method: 'POST',
    headers: {
      'Content-Type': 'application/json',
      Authorization: `Bearer ${config.token}`,
    },
    body: JSON.stringify({ preset }),
  });
  const data = await res.json();
  if (!res.ok) {
    console.error('模拟推送失败:', data);
    process.exit(1);
  }
  console.log(`已推送模拟事件 [${preset}]: ${data.event?.headline ?? data.event?.title}`);
}

switch (command) {
  case 'start':
    await runStart();
    break;
  case 'pair':
    runPair();
    break;
  case 'status':
    await runStatus();
    break;
  case 'simulate':
    await runSimulate();
    break;
  default:
    console.log('用法: node ./src/cli.mjs <start|pair|status|simulate [ask2|ask1|done|error|canceled|resolved]>');
    process.exit(1);
}
