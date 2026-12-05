#!/usr/bin/env node
// Visual/behaviour regression comparator (no npm dependencies; uses ffmpeg from PATH for SSIM/PSNR/diff maps).
//
//   node compare.mjs compare     <runDir> <baselineDir> [--out <dir>] [--ssim 0.995] [--strict-hash]
//   node compare.mjs determinism <runDir1> <runDir2> [<runDir3> ...]
//   node compare.mjs approve     <runDir> <baselineDir>          (explicit: records the run as the new baseline)
//   node compare.mjs nobaseline  <runDir> <scenario>             (scenario without baseline: policy.mjs verdict)
//   node compare.mjs scan        <runDir>                        (prints engine errors/warnings found in the logs)
//
// Verdict of `compare`: PASS only if (a) the run completed, (b) every snapshot is identical (hash) or has
// SSIM >= threshold, (c) the sampled game STATE (probe digest) equals the baseline, (d) no new engine
// errors/warnings versus the baseline + allowlist. Exit code 0 = PASS, 1 = FAIL, 2 = usage/IO error.
import fs from 'node:fs';
import path from 'node:path';
import { spawnSync } from 'node:child_process';
import { fileURLToPath } from 'node:url';
import { categoryOf, judgeWithoutBaseline } from './policy.mjs';

const HERE = path.dirname(fileURLToPath(import.meta.url));
const ALLOWLIST_FILE = path.resolve(HERE, '../../tests/visual/log_allowlist.json');

const readJson = (p) => JSON.parse(fs.readFileSync(p, 'utf8'));
const sha = (b) => import('node:crypto').then((c) => c.createHash('sha256').update(b).digest('hex'));
const die = (m) => { console.error(m); process.exit(2); };

// ---------------------------------------------------------------------------------------------
// log scanning
// ---------------------------------------------------------------------------------------------
function loadAllowlist() {
  if (!fs.existsSync(ALLOWLIST_FILE)) return [];
  // Fail LOUD on a broken allowlist: silently ignoring it would hide or invent regressions.
  try { return readJson(ALLOWLIST_FILE).ignore.map((e) => ({ re: new RegExp(e.pattern), reason: e.reason })); }
  catch (e) { die(`invalid allowlist ${ALLOWLIST_FILE}: ${e.message}`); }
}
const normalize = (s) => s.replace(/\d+(\.\d+)?/g, 'N').replace(/0x[0-9a-f]+/gi, '0xN').replace(/\s+/g, ' ').trim().slice(0, 220);

/** Returns [{level:'error'|'warning', key, text}] found in godot.stdout/stderr logs and the driver's report. */
export function scanRun(runDir) {
  const allow = loadAllowlist();
  const found = new Map();
  const add = (level, text, where) => {
    const key = `${level}|${normalize(text)}${where ? '|' + where : ''}`;
    if (allow.some((a) => a.re.test(text))) return;
    if (!found.has(key)) found.set(key, { level, key, text: text.slice(0, 260), count: 0 });
    found.get(key).count++;
  };
  for (const f of ['godot.stderr.log', 'godot.stdout.log']) {
    const p = path.join(runDir, f);
    if (!fs.existsSync(p)) continue;
    const lines = fs.readFileSync(p, 'utf8').split(/\r?\n/);
    for (let i = 0; i < lines.length; i++) {
      const l = lines[i];
      let level = null;
      if (/^(SCRIPT ERROR|USER SCRIPT ERROR|ERROR|USER ERROR|SHADER ERROR):/.test(l) || /Parse Error|Compile Error/.test(l)) level = 'error';
      else if (/^(WARNING|USER WARNING|SCRIPT WARNING):/.test(l)) level = 'warning';
      else if (/^The Project Setting /.test(l)) level = 'warning';
      if (!level) continue;
      let where = '';
      const at = /^\s+at: (.+?)(?::\d+)?(?: \(.*)?$/.exec(lines[i + 1] || '');
      if (at) where = path.basename(at[1].replace(/\\/g, '/'));
      add(level, l, where);
    }
  }
  const rp = path.join(runDir, 'report.json');
  if (fs.existsSync(rp)) {
    const r = readJson(rp);
    for (const e of r.errors || []) add(e.type === 'warning' ? 'warning' : 'error', `${e.text} @ ${e.where}`, '');
  }
  return [...found.values()];
}

// ---------------------------------------------------------------------------------------------
// ffmpeg helpers
// ---------------------------------------------------------------------------------------------
function ffmpeg(args) {
  const r = spawnSync('ffmpeg', ['-hide_banner', '-nostats', ...args], { encoding: 'utf8', maxBuffer: 1 << 26 });
  if (r.error) die('ffmpeg not found on PATH (needed for SSIM/PSNR/diff maps)');
  return (r.stderr || '') + (r.stdout || '');
}
function ssimPsnr(a, b) {
  const out = ffmpeg(['-i', a, '-i', b, '-lavfi', 'ssim;[0:v][1:v]psnr', '-f', 'null', '-']);
  const ssim = /SSIM[^\n]*All:([0-9.]+)/.exec(out);
  const psnr = /average:([0-9.]+|inf)/.exec(out);
  return { ssim: ssim ? parseFloat(ssim[1]) : NaN, psnr: psnr ? (psnr[1] === 'inf' ? Infinity : parseFloat(psnr[1])) : NaN };
}
function diffMap(a, b, outPng) {
  fs.mkdirSync(path.dirname(outPng), { recursive: true });
  ffmpeg(['-y', '-i', a, '-i', b, '-filter_complex',
    "[0:v][1:v]blend=all_mode=difference,lutrgb=r='clip(val*8,0,255)':g='clip(val*8,0,255)':b='clip(val*8,0,255)'",
    '-frames:v', '1', outPng]);
  return fs.existsSync(outPng);
}

// ---------------------------------------------------------------------------------------------
// commands
// ---------------------------------------------------------------------------------------------
const [cmd, ...rest] = process.argv.slice(2);
const flag = (name, def) => { const i = rest.indexOf(`--${name}`); return i >= 0 ? rest[i + 1] : def; };
const has = (name) => rest.includes(`--${name}`);
const positional = rest.filter((x, i) => !x.startsWith('--') && !(i > 0 && rest[i - 1].startsWith('--') && !['strict-hash'].includes(rest[i - 1].slice(2))));

// ---------------------------------------------------------------------------------------------
// behavioural expectations declared in the scenario ("expect": [...]) - these are REGRESSION TESTS that
// need no baseline, so they can fail BEFORE a fix exists and pass after it.
//   {"name":"...","probe":"player_attacking","never":"true"}                  value must never occur
//   {"name":"...","probe":"joy_pressed","always":"true","from":12,"to":60}   value in every sample of the range
//   {"name":"...","probe":"player_attacking","eventually":"true","from":30}  value occurs at least once
//   {"name":"...","probe":"player_hp","final":"5"}                           last sample equals value
// "from"/"to" are absolute frames; values are compared as text with quotes/& stripped.
// ---------------------------------------------------------------------------------------------
const bare = (v) => String(v).replace(/^&?"|"$/g, '');
export function evaluateExpect(report) {
  const out = [];
  const trail = report.probe_trail || [];
  for (const e of report.expect || []) {
    const rows = trail.filter((p) => p.frame >= (e.from ?? 0) && p.frame <= (e.to ?? 1e9));
    const vals = rows.map((p) => bare(p[e.probe]));
    let ok, detail;
    if ('never' in e) { const hit = rows.find((p) => bare(p[e.probe]) === String(e.never)); ok = !hit; detail = hit ? `${e.probe}=${e.never} at frame ${hit.frame}` : `${e.probe} never ${e.never} in ${rows.length} samples`; }
    else if ('always' in e) { const bad = rows.find((p) => bare(p[e.probe]) !== String(e.always)); ok = rows.length > 0 && !bad; detail = bad ? `${e.probe}=${bare(bad[e.probe])} (expected ${e.always}) at frame ${bad.frame}` : `${e.probe} always ${e.always}`; }
    else if ('eventually' in e) { const hit = rows.find((p) => bare(p[e.probe]) === String(e.eventually)); ok = !!hit; detail = hit ? `${e.probe}=${e.eventually} first at frame ${hit.frame}` : `${e.probe} never reached ${e.eventually}`; }
    else if ('no_errors' in e) { const errs = (report.errors || []).filter((x) => x.type !== 'warning'); ok = errs.length === 0; detail = ok ? 'no engine errors during the run' : `${errs.length} engine error(s), first at frame ${errs[0].frame}: ${errs[0].text.replace(/s+/g, ' ').slice(0, 90)}`; }
    else if ('final' in e) { const last = vals[vals.length - 1]; ok = last === String(e.final); detail = `${e.probe} final=${last} (expected ${e.final})`; }
    else { ok = false; detail = 'unknown expectation type'; }
    out.push({ name: e.name || e.probe, ok, detail });
  }
  return out;
}

if (cmd === 'assert') {
  const [run] = positional; if (!run) die('usage: assert <runDir>');
  const res = evaluateExpect(readJson(path.join(run, 'report.json')));
  for (const x of res) console.log(`${x.ok ? 'PASS' : 'FAIL'}  ${x.name}  - ${x.detail}`);
  console.log(res.length ? (res.every((x) => x.ok) ? 'ALL EXPECTATIONS MET' : 'EXPECTATIONS FAILED') : 'no expectations declared');
  process.exit(res.every((x) => x.ok) ? 0 : 1);
}

const policyEntry = (cov, name) => { const e = (cov.scenario_policy || {})[name]; return e && { ...e, known_log: [...(cov.scenario_policy_known_log || []), ...(e.known_log || [])] }; };
if (cmd === 'nobaseline') {
  // Verdict for a scenario that has NO approved baseline (see policy.mjs): expectations + engine log + category.
  const [run, scenario] = positional; if (!run || !scenario) die('usage: nobaseline <runDir> <scenario>');
  const cov = readJson(path.resolve(HERE, '../../tests/visual/coverage.json'));
  const category = categoryOf(cov.scenario_policy, scenario);
  const r = readJson(path.join(run, 'report.json'));
  const v = judgeWithoutBaseline({ category, entry: policyEntry(cov, scenario), run: r, expectResults: evaluateExpect(r), logEntries: scanRun(run) });
  console.log(`${v.status}  ${scenario}  category=${category}`);
  for (const f of v.failures) console.log('  - ' + f);
  process.exit(v.status === 'FAIL' ? 1 : 0);
}

if (cmd === 'scan') {
  const [run] = positional; if (!run) die('usage: scan <runDir>');
  const entries = scanRun(run);
  for (const e of entries) console.log(`${e.level.toUpperCase().padEnd(7)} x${e.count}  ${e.text}`);
  console.log(`${entries.filter((e) => e.level === 'error').length} error kinds, ${entries.filter((e) => e.level === 'warning').length} warning kinds`);
  process.exit(entries.some((e) => e.level === 'error') ? 1 : 0);
}

if (cmd === 'determinism') {
  if (positional.length < 2) die('usage: determinism <runDir1> <runDir2> [...]');
  const runs = positional.map((d) => ({ dir: d, r: readJson(path.join(d, 'report.json')) }));
  const base = runs[0].r;
  let allSame = true;
  console.log(`scenario: ${base.scenario}  frames: ${base.frames}  gpu: ${base.gpu}  runs: ${runs.length}`);
  console.log(`run#0 trail=${base.trail_digest.slice(0, 16)} state=${base.probe_digest.slice(0, 16)} snapshots=${base.snapshots.length}`);
  runs.slice(1).forEach((x, i) => {
    const r = x.r;
    const trail = r.trail_digest === base.trail_digest;
    const state = r.probe_digest === base.probe_digest;
    const snaps = base.snapshots.length === r.snapshots.length && base.snapshots.every((s, k) => s.sha256 === r.snapshots[k].sha256);
    // With an event anchor the trails are aligned at the anchor frame (frames before it are timing-variable).
    const aBase = base.frame_hash_trail.slice(base.digest_from_frame || 0), aRun = r.frame_hash_trail.slice(r.digest_from_frame || 0);
    const firstDiff = trail ? -1 : aBase.findIndex((h, k) => h !== aRun[k]);
    if (base.image_determinism === false) {
      // Declared (and justified) in the scenario: pixels are judged by SSIM, game state must still be exact.
      const min = base.ssim_min ?? 0.97;
      const ss = base.snapshots.map((s, k) => ({ n: s.name, v: ssimPsnr(path.join(runs[0].dir, s.file), path.join(x.dir, r.snapshots[k].file)).ssim }));
      const okImg = ss.every((s) => s.v >= min);
      allSame &&= state && okImg;
      console.log(`run#${i + 1} state:${state ? 'IDENTICAL' : 'DIFFERENT'}  snapshot SSIM vs run#0: ${ss.map((s) => s.n + '=' + s.v.toFixed(4)).join(' ')} (need >= ${min}: ${okImg ? 'ok' : 'FAIL'})  [pixel-exact trail NOT expected: ${base.image_determinism_reason.slice(0, 60)}...]`);
      return;
    }
    allSame &&= trail && state && snaps;
    console.log(`run#${i + 1} frame-trail:${trail ? 'IDENTICAL' : 'DIFFERENT (first diff at frame ' + firstDiff + ')'}  state:${state ? 'IDENTICAL' : 'DIFFERENT'}  snapshot-hashes:${snaps ? 'IDENTICAL' : 'DIFFERENT'}`);
  });
  const baseAligned = base.frame_hash_trail.slice(base.digest_from_frame || 0);
  const hashesDistinct = new Set(baseAligned).size;
  console.log(`distinct frame hashes in the compared part of run#0: ${hashesDistinct}/${baseAligned.length} (content actually changes over time: ${hashesDistinct > 1 ? 'yes' : 'NO - static scene'})`);
  if (base.anchor_scene) console.log(`anchor: ${base.anchor_scene} reached at frames ${runs.map((x) => x.r.anchor_frame).join(', ')} (timing-variable by design; compared from the anchor on)`);
  console.log(allSame ? 'DETERMINISTIC' : 'NON-DETERMINISTIC');
  process.exit(allSame ? 0 : 1);
}

if (cmd === 'approve') {
  const [run, baseDir] = positional; if (!run || !baseDir) die('usage: approve <runDir> <baselineDir>');
  const r = readJson(path.join(run, 'report.json'));
  fs.mkdirSync(path.join(baseDir, 'snapshots'), { recursive: true });
  for (const s of r.snapshots) fs.copyFileSync(path.join(run, s.file), path.join(baseDir, s.file));
  const log = scanRun(run).map((e) => ({ level: e.level, key: e.key }));
  const baseline = {
    scenario: r.scenario, approved_at: new Date().toISOString(), godot: r.godot, gpu: r.gpu, renderer: r.renderer,
    viewport_size: r.viewport_size, fps: r.fps, frames: r.frames, seed: r.seed,
    trail_digest: r.trail_digest, probe_digest: r.probe_digest,
    image_determinism: r.image_determinism !== false, image_determinism_reason: r.image_determinism_reason || "", ssim_min: r.ssim_min,
    snapshots: r.snapshots.map((s) => ({ name: s.name, frame: s.frame, sha256: s.sha256, state: s.state })),
    log_baseline: log,
  };
  fs.writeFileSync(path.join(baseDir, 'baseline.json'), JSON.stringify(baseline, null, 2));
  console.log(`approved ${r.scenario}: ${r.snapshots.length} snapshots, ${log.length} known log entries -> ${baseDir}`);
  process.exit(0);
}

if (cmd === 'compare') {
  const [run, baseDir] = positional; if (!run || !baseDir) die('usage: compare <runDir> <baselineDir> [--out dir]');
  const outDir = flag('out', path.join(run, 'compare'));
  const r = readJson(path.join(run, 'report.json'));
  const b = readJson(path.join(baseDir, 'baseline.json'));
  // Scenarios whose pixels cannot be exact (declared + justified in the scenario file) are judged by
  // SSIM with the scenario's own threshold and are never held to --strict-hash.
  const imgDet = b.image_determinism !== false;
  const ssimMin = imgDet ? parseFloat(flag('ssim', '0.995')) : (b.ssim_min ?? 0.97);
  // Same GPU/driver/Godot/renderer as the baseline => pixels are reproducible (proved by the determinism runs), so
  // the comparison is STRICT by default (a 135-pixel HUD change passed SSIM 0.9996 and was only caught by strict
  // mode). Another environment can only be judged by SSIM + exact game state. --lenient forces the SSIM mode.
  const sameEnvEarly = r.gpu === b.gpu && r.godot === b.godot && r.renderer === b.renderer;
  const strict = imgDet && !has('lenient') && (has('strict-hash') || sameEnvEarly);
  fs.mkdirSync(path.join(outDir, 'img'), { recursive: true });
  const failures = [];
  const notes = [];
  if (!imgDet) notes.push(`image_determinism=false: ${b.image_determinism_reason || '(no reason given)'} -> SSIM >= ${ssimMin} per snapshot, game state compared exactly`);
  if (r.result !== 'completed') failures.push(`run result is '${r.result}'`);
  const sameEnv = r.gpu === b.gpu && r.godot === b.godot && r.renderer === b.renderer;
  if (!sameEnv) notes.push(`environment differs from baseline (baseline ${b.gpu}/${b.godot}/${b.renderer}; run ${r.gpu}/${r.godot}/${r.renderer}): exact hashes are not comparable, SSIM is used`);

  const rows = [];
  for (const bs of b.snapshots) {
    const rs = r.snapshots.find((s) => s.name === bs.name);
    if (!rs) { failures.push(`snapshot '${bs.name}' missing in run`); rows.push({ name: bs.name, status: 'MISSING' }); continue; }
    const a = path.join(baseDir, 'snapshots', `${bs.name}.png`), c = path.join(run, rs.file);
    const row = { name: bs.name, frame: rs.frame, hashEqual: rs.sha256 === bs.sha256 };
    fs.copyFileSync(a, path.join(outDir, 'img', `${bs.name}.baseline.png`));
    fs.copyFileSync(c, path.join(outDir, 'img', `${bs.name}.run.png`));
    if (row.hashEqual) { Object.assign(row, { ssim: 1, psnr: Infinity, status: 'IDENTICAL' }); }
    else {
      Object.assign(row, ssimPsnr(a, c));
      row.diff = diffMap(a, c, path.join(outDir, 'img', `${bs.name}.diff.png`)) ? `img/${bs.name}.diff.png` : null;
      const ok = !strict && row.ssim >= ssimMin;
      row.status = ok ? 'SIMILAR' : 'CHANGED';
      if (!ok) failures.push(`snapshot '${bs.name}': SSIM ${row.ssim.toFixed(4)} < ${ssimMin}${strict ? ' (strict-hash)' : ''}`);
    }
    // state captured with the snapshot (portable across GPUs)
    row.stateEqual = JSON.stringify(bs.state) === JSON.stringify(rs.state);
    if (!row.stateEqual) failures.push(`snapshot '${bs.name}': game state differs from baseline`);
    row.stateRun = rs.state; row.stateBase = bs.state;
    rows.push(row);
  }
  const stateEqual = r.probe_digest === b.probe_digest;
  if (!stateEqual) failures.push('sampled game-state trail (probe digest) differs from baseline');
  const trailEqual = r.trail_digest === b.trail_digest;
  if (imgDet && sameEnv && !trailEqual) notes.push('per-frame render hash trail differs from baseline (same environment)');
  if (strict && !trailEqual) failures.push('frame hash trail differs (strict)');

  const known = new Set((b.log_baseline || []).map((e) => e.key));
  const logs = scanRun(run);
  const newLogs = logs.filter((e) => !known.has(e.key));
  const newErrors = newLogs.filter((e) => e.level === 'error');
  const newWarnings = newLogs.filter((e) => e.level === 'warning');
  for (const e of newErrors) failures.push(`NEW engine error: ${e.text}`);
  if (newWarnings.length) notes.push(`${newWarnings.length} new warning kind(s)`);

  const expectations = evaluateExpect(r);
  for (const x of expectations.filter((y) => !y.ok)) failures.push(`EXPECTATION failed: ${x.name} - ${x.detail}`);
  if (expectations.length) notes.push(`${expectations.filter((y) => y.ok).length}/${expectations.length} scenario expectations met`);
  const verdict = failures.length === 0 ? 'PASS' : 'FAIL';
  const result = { scenario: r.scenario, verdict, failures, notes, sameEnv, stateEqual, trailEqual, snapshots: rows, newErrors, newWarnings, knownLogEntries: known.size };
  fs.writeFileSync(path.join(outDir, 'compare.json'), JSON.stringify(result, null, 2));

  const esc = (s) => String(s).replace(/[&<>]/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;' }[c]));
  const html = `<!doctype html><meta charset=utf-8><title>Regression report - ${esc(r.scenario)}</title>
<style>body{font:14px system-ui;margin:24px;background:#16161d;color:#e8e8f0}table{border-collapse:collapse}td,th{border:1px solid #444;padding:4px 8px;vertical-align:top}
.PASS,.IDENTICAL,.SIMILAR{color:#6fdc8c}.FAIL,.CHANGED,.MISSING{color:#ff6b6b}img{max-width:420px;image-rendering:pixelated;border:1px solid #555}code{background:#222;padding:1px 4px}</style>
<h1>${esc(r.scenario)} <span class=${verdict}>${verdict}</span></h1>
<p>${esc(r.godot)} · ${esc(r.gpu)} · ${esc(r.renderer)} · ${r.viewport_size.join('x')} · ${r.frames} frames @ ${r.fps} fps · seed ${r.seed}</p>
${failures.length ? '<h3>Failures</h3><ul>' + failures.map((f) => `<li class=FAIL>${esc(f)}</li>`).join('') + '</ul>' : ''}
${notes.length ? '<h3>Notes</h3><ul>' + notes.map((f) => `<li>${esc(f)}</li>`).join('') + '</ul>' : ''}
<p>Game-state trail: <b class=${stateEqual ? 'PASS' : 'FAIL'}>${stateEqual ? 'identical' : 'DIFFERENT'}</b> · frame-hash trail: ${trailEqual ? 'identical' : 'different'} · engine log: ${newErrors.length} new errors, ${newWarnings.length} new warnings (${known.size} known entries)</p>
<table><tr><th>snapshot</th><th>frame</th><th>status</th><th>SSIM</th><th>PSNR</th><th>state</th><th>baseline</th><th>run</th><th>difference x8</th></tr>
${rows.map((x) => `<tr><td>${esc(x.name)}</td><td>${x.frame ?? ''}</td><td class=${x.status}>${x.status}</td><td>${x.ssim?.toFixed?.(5) ?? ''}</td><td>${x.psnr === Infinity ? '∞' : x.psnr?.toFixed?.(2) ?? ''}</td>
<td class=${x.stateEqual ? 'PASS' : 'FAIL'}>${x.stateEqual ? 'same' : 'DIFF'}<br><code>${esc(JSON.stringify(x.stateRun ?? {}))}</code></td>
<td><img src="img/${esc(x.name)}.baseline.png"></td><td><img src="img/${esc(x.name)}.run.png"></td><td>${x.diff ? `<img src="${esc(x.diff)}">` : '—'}</td></tr>`).join('')}</table>
${newLogs.length ? '<h3>New log entries</h3><ul>' + newLogs.map((e) => `<li class=${e.level === 'error' ? 'FAIL' : ''}>${e.level} ×${e.count}: <code>${esc(e.text)}</code></li>`).join('') + '</ul>' : ''}`;
  fs.writeFileSync(path.join(outDir, 'report.html'), html);

  console.log(`${verdict}  ${r.scenario}  snapshots=${rows.map((x) => x.name + ':' + x.status).join(',')}  state=${stateEqual ? 'same' : 'DIFF'}  newErrors=${newErrors.length}  report=${path.join(outDir, 'report.html')}`);
  for (const f of failures) console.log('  - ' + f);
  process.exit(verdict === 'PASS' ? 0 : 1);
}
die('usage: compare.mjs <compare|determinism|approve|nobaseline|scan> ...');
