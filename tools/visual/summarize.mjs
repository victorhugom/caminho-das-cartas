#!/usr/bin/env node
// Human/agent-readable summary of a scenario run: when each sampled state value changed, what the engine
// logged at those frames, the snapshots and how dynamic the rendering was.
//   node summarize.mjs <runDir> [--all]      (--all prints every change, default caps at 40 lines)
import fs from 'node:fs';
import path from 'node:path';

const [run, ...rest] = process.argv.slice(2);
if (!run) { console.error('usage: summarize.mjs <runDir> [--all]'); process.exit(2); }
const r = JSON.parse(fs.readFileSync(path.join(run, 'report.json'), 'utf8'));
const all = rest.includes('--all');
const clean = (v) => String(v).replace(/^"|"$/g, '');

console.log(`${r.scenario}: ${r.frames} frames @ ${r.fps} fps, seed ${r.seed}, ${r.gpu}, final scene ${r.final_scene}`);
console.log(`rendering: ${new Set(r.frame_hash_trail).size}/${r.frame_hash_count} distinct frames; trail ${r.trail_digest.slice(0, 12)}; state ${r.probe_digest.slice(0, 12)}`);
console.log(`ops: ${r.ops.length} (${r.ops.filter((o) => !o.ok).length} failed) · engine errors: ${r.errors.length} · log messages: ${r.messages.length}`);

const trail = r.probe_trail || [];
if (trail.length) {
  const keys = Object.keys(trail[0]).filter((k) => k !== 'frame');
  console.log(`\nstate changes (${keys.join(', ')}):`);
  let prev = {}; let lines = 0;
  for (const p of trail) {
    const changed = keys.filter((k) => p[k] !== prev[k]);
    // positions change every frame while moving: only print discrete (non-position/velocity) changes plus first/last
    const discrete = changed.filter((k) => !/pos|vel/.test(k));
    if (discrete.length || p.frame === 0 || p.frame === trail.length - 1) {
      if (all || lines < 40) console.log(`  f${String(p.frame).padStart(3)}  ` + (discrete.length ? discrete : changed).map((k) => `${k}=${clean(p[k])}`).join('  '));
      lines++;
    }
    prev = p;
  }
  if (!all && lines > 40) console.log(`  ... ${lines - 40} more (use --all)`);
}
console.log('\nsnapshots:');
for (const s of r.snapshots) console.log(`  f${String(s.frame).padStart(3)}  ${s.name.padEnd(14)} sha ${s.sha256.slice(0, 12)}  ${s.file}`);
const interesting = r.messages.filter((m) => /Damage|Descreased|Increase|Health:|Projectile|Attack|died|Dying/i.test(m.text));
if (interesting.length) {
  console.log('\ngame log lines tied to frames:');
  for (const m of interesting.slice(0, all ? 400 : 12)) console.log(`  f${String(m.frame).padStart(3)}  ${m.text}`);
}
for (const e of r.errors.slice(0, 10)) console.log(`  ENGINE ${e.type.toUpperCase()} f${e.frame}: ${e.text.replace(/\s+/g, ' ').slice(0, 140)} @ ${e.where}`);
