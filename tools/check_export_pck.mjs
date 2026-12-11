#!/usr/bin/env node
// Parses the file directory of a Godot .pck (format v4, Godot 4.4+, unencrypted) and fails if development-only
// files would ship in a distributed build.
//   node check_export_pck.mjs <file.pck> [--show <n>] [--list]
// Exit 0 = clean, 1 = development files present, 2 = error / unsupported format.
import fs from 'node:fs';
import path from 'node:path';

// Source paths that must never ship (PCK v4 stores them without the res:// prefix).
const FORBIDDEN_PREFIXES = ['addons/gdUnit4/', 'addons/godot_mcp/', 'tests/', 'tools/', 'docs/', '.claude/', '_probe/', 'export_presets.cfg', '.env'];
const FORBIDDEN_FILES = ['CLAUDE.md', '.gdlintrc', 'gdlintrc', 'auth_token', 'local.config.ps1', '.env'];
// Imported/converted resources live under .godot/ with the original name embedded: catch those by name.
const FORBIDDEN_NAMES = [/gdunit/i, /godot_mcp/i, /mcp_auth/i, /scenario_driver/i];

const [pck, ...rest] = process.argv.slice(2);
if (!pck || !fs.existsSync(pck)) { console.error('usage: check_export_pck.mjs <file.pck> [--show n] [--list]'); process.exit(2); }
const show = parseInt(rest[rest.indexOf('--show') + 1] || '3', 10);

const fd = fs.openSync(pck, 'r');
const head = Buffer.alloc(64);
fs.readSync(fd, head, 0, 64, 0);
if (head.toString('latin1', 0, 4) !== 'GDPC') { console.error('not a Godot PCK (missing GDPC magic; encrypted or wrong file)'); process.exit(2); }
const version = head.readUInt32LE(4);
if (version !== 4) { console.error(`unsupported PCK format version ${version} (parser supports 4 = Godot 4.4+)`); process.exit(2); }
const godot = `${head.readUInt32LE(8)}.${head.readUInt32LE(12)}.${head.readUInt32LE(16)}`;
const dirOffset = Number(head.readBigUInt64LE(32));
const size = fs.statSync(pck).size;
const dir = Buffer.alloc(size - dirOffset);
fs.readSync(fd, dir, 0, dir.length, dirOffset);
const count = dir.readUInt32LE(0);
let o = 4;
const files = [];
for (let i = 0; i < count; i++) {
  const len = dir.readUInt32LE(o); o += 4;
  const p = dir.toString('utf8', o, o + len).replace(/\0+$/, ''); o += len;
  o += 8 + 8 + 16 + 4; // offset, size, md5, flags
  files.push(p);
}
if (o !== dir.length) { console.error(`directory parse mismatch (${o} != ${dir.length}); unexpected format`); process.exit(2); }

if (rest.includes('--list')) files.forEach((f) => console.log(f));
const base = (p) => p.split('/').pop();
const leaks = new Map();
const flag = (rule, p) => { if (!leaks.has(rule)) leaks.set(rule, []); leaks.get(rule).push(p); };
for (const p of files) {
  for (const pre of FORBIDDEN_PREFIXES) if (p.startsWith(pre)) flag(pre, p);
  for (const f of FORBIDDEN_FILES) if (p === f) flag(f, p);
  if (p.startsWith('.godot/')) for (const re of FORBIDDEN_NAMES) if (re.test(base(p))) flag(`.godot/ resource named ${re}`, p);
}
// Non-resource runtime data is NOT exported by 'all_resources' unless include_filter lists it: it must be in the pack.
const projectRoot = path.resolve(import.meta.dirname, '..');
const REQUIRED_DIRS = ['world/layouts'];
let missing = 0;
for (const d of REQUIRED_DIRS) {
  const dir = path.join(projectRoot, d);
  if (!fs.existsSync(dir)) continue;
  for (const f of fs.readdirSync(dir)) {
    if (f.endsWith('.uid') || f.endsWith('.import')) continue;
    if (!files.includes(`${d}/${f}`)) { missing++; console.log(`MISSING ${d}/${f}  (runtime data absent from the package: add it to include_filter)`); }
  }
}
console.log(`pck: ${(size / 1048576).toFixed(1)} MB, format v${version}, Godot ${godot}, ${files.length} files`);
const rules = [...FORBIDDEN_PREFIXES, ...FORBIDDEN_FILES, ...FORBIDDEN_NAMES.map((re) => `.godot/ resource named ${re}`)];
let total = 0;
for (const r of rules) {
  const hits = leaks.get(r) || [];
  total += hits.length;
  console.log(`${hits.length ? 'LEAK' : 'ok  '}  ${r.padEnd(40)} ${hits.length}${hits.length ? '   e.g. ' + hits.slice(0, show).join(' | ') : ''}`);
}
if (missing) { console.log(`FAIL: ${missing} runtime data file(s) missing from the package`); process.exit(1); }
console.log(total ? `FAIL: ${total} development file(s) would ship in the build` : 'PASS: no development-only file in the package');
process.exit(total ? 1 : 0);
