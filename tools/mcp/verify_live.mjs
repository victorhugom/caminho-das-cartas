// Verifies authentication against the LIVE editor (port 6505). Prints PASS/FAIL, never any secret.
// Usage: node verify_live.mjs <server-dir> [bad-token-file]
import { pathToFileURL } from 'node:url'; import path from 'node:path'; import fs from 'node:fs';
const dir = path.resolve(process.argv[2]); const badFile = process.argv[3];
const imp = (p) => import(pathToFileURL(path.join(dir, p)).href);
const WebSocket = (await imp('node_modules/ws/wrapper.mjs')).default; const { GodotClient } = await imp('dist/godot-client.js');
const PORT = Number(process.env.GODOT_MCP_PORT || 6505);
console.error = () => {}; let fails = 0;
const ok = (n, c, d = '') => { if (!c) fails++; console.log(`${c ? 'PASS' : 'FAIL'}  ${n}${d ? '  - ' + d : ''}`); };
{ const c = new GodotClient('127.0.0.1', PORT, 4000); let r = null; try { await c.connect(); r = await c.sendRequest('connection.status'); } catch (e) { r = { err: e.message }; }
  ok('legitimate server authenticates and runs a command', r && r.status === 'connected', r && r.project_name ? 'project=' + r.project_name : (r && r.err)); c.disconnect(); }
{ const frames = []; let closed = null; const ws = new WebSocket(`ws://127.0.0.1:${PORT}`, { headers: { Origin: 'http://evil.example' } });
  ws.on('message', (d) => frames.push(JSON.parse(d.toString()))); ws.on('close', (code) => { closed = code; });
  await new Promise((r) => ws.on('open', r)); await new Promise((r) => setTimeout(r, 300));
  ws.send(JSON.stringify({ id: 'x', method: 'connection.status' })); await new Promise((r) => setTimeout(r, 1500));
  ok('unauthenticated command (Origin: evil) gets no result and is disconnected', !frames.some((f) => 'result' in f) && closed === 4401, 'close=' + closed); }
if (badFile && fs.existsSync(badFile)) { process.env.GODOT_MCP_TOKEN_FILE = badFile; const c = new GodotClient('127.0.0.1', PORT, 4000); let m = 'connected(!)';
  try { await c.connect(); } catch (e) { m = e.message; } ok('wrong token is rejected', /rejected|closed/i.test(m), m); }
console.log(fails ? `${fails} FAILED` : 'ALL PASSED'); process.exit(fails);
