#!/usr/bin/env node
// Scenario policy: how each visual/behaviour scenario is judged when it has (or has not) an approved baseline.
// Pure logic (no I/O except the `check`/`category` CLI) so it can be unit-tested: tools/visual/test_policy.mjs.
//
//   required            (default, NOT listed)  must have an approved baseline; no baseline => FAIL
//   expectations_only   listed + reason        judged only by its explicit "expect" list + the engine log
//   baseline_deferred   listed + reason + until  same judgement, but the missing baseline is a TRACKED PENDING item
//
// Rules that never relax: an approved baseline on disk is ALWAYS compared (a policy entry can never dispense it);
// an unmet expectation fails; a scenario with no expectation cannot be expectations_only/deferred; any engine
// error/warning not matched by the entry's own "known_log" patterns fails; an unclassified scenario without baseline fails.
//
//   node policy.mjs check                 validates tests/visual/coverage.json against the scenario/baseline folders
//   node policy.mjs category <scenario>   prints required | expectations_only | baseline_deferred
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

export const CATEGORIES = ['expectations_only', 'baseline_deferred'];
const HERE = path.dirname(fileURLToPath(import.meta.url));
const ROOT = path.resolve(HERE, '../..');

export function categoryOf(policy, scenario) {
  const e = (policy || {})[scenario];
  return e ? e.category : 'required';
}

/** Structural validation of the policy block. scenarios/baselines: arrays of names found on disk. Returns [problem]. */
export function validatePolicy(policy, scenarios, baselines, sharedKnownLog = []) {
  const bad = [];
  for (const p of sharedKnownLog) {
    try { new RegExp(p.pattern); } catch { bad.push(`scenario_policy_known_log: invalid pattern ${p.pattern}`); }
    if (!p.reason || !String(p.reason).trim()) bad.push('scenario_policy_known_log: entry without reason');
  }
  for (const [name, e] of Object.entries(policy || {})) {
    if (!scenarios.includes(name)) bad.push(`${name}: policy entry for a scenario that does not exist`);
    if (!e || !CATEGORIES.includes(e.category)) { bad.push(`${name}: category must be one of ${CATEGORIES.join(', ')}`); continue; }
    if (typeof e.reason !== 'string' || e.reason.trim().length < 20) bad.push(`${name}: a documented reason (>= 20 chars) is required`);
    if (e.category === 'baseline_deferred' && !(typeof e.until === 'string' && e.until.trim())) bad.push(`${name}: baseline_deferred needs "until" (the milestone that must create the baseline)`);
    if (e.category === 'expectations_only' && 'until' in e) bad.push(`${name}: "until" only makes sense for baseline_deferred`);
    if (baselines.includes(name)) bad.push(`${name}: has an approved baseline, so the exception is stale and must be removed (a baseline is never skipped)`);
    for (const p of e.known_log || []) {
      try { new RegExp(p.pattern); } catch { bad.push(`${name}: invalid known_log pattern ${p.pattern}`); }
      if (!p.reason || !String(p.reason).trim()) bad.push(`${name}: known_log entry without reason`);
    }
  }
  return bad;
}

/**
 * Verdict for a scenario WITHOUT a baseline.
 *   category: from categoryOf; run: {result}; expectResults: [{name, ok, detail}]; logEntries: [{level, text}] (allowlist already applied)
 * Returns {status: 'FAIL'|'PASS'|'DEFERRED', failures: [string]}  (DEFERRED = passes now, baseline still owed)
 */
export function judgeWithoutBaseline({ category, entry, run, expectResults, logEntries }) {
  if (category === 'required') return { status: 'FAIL', failures: ['no approved baseline and the scenario is not classified as expectations_only/baseline_deferred'] };
  const failures = [];
  if (!run || run.result !== 'completed') failures.push(`run result is '${run && run.result}'`);
  if (!expectResults.length) failures.push('no expectations declared: nothing would be verified');
  for (const x of expectResults) if (!x.ok) failures.push(`expectation '${x.name}' not met: ${x.detail}`);
  const known = ((entry && entry.known_log) || []).map((p) => new RegExp(p.pattern));
  for (const l of logEntries) if (!known.some((re) => re.test(l.text))) failures.push(`unexpected engine ${l.level}: ${l.text.slice(0, 140)}`);
  if (failures.length) return { status: 'FAIL', failures };
  return { status: category === 'baseline_deferred' ? 'DEFERRED' : 'PASS', failures };
}

function listDir(p, pred) { return fs.existsSync(p) ? fs.readdirSync(p, { withFileTypes: true }).filter(pred).map((d) => d.name) : []; }
export function loadCoverage() { return JSON.parse(fs.readFileSync(path.join(ROOT, 'tests/visual/coverage.json'), 'utf8')); }
export function diskState() {
  return {
    scenarios: listDir(path.join(ROOT, 'tests/visual/scenarios'), (d) => d.isFile() && d.name.endsWith('.json')).map((n) => n.slice(0, -5)),
    baselines: listDir(path.join(ROOT, 'tests/visual/baselines'), (d) => d.isDirectory() && fs.existsSync(path.join(ROOT, 'tests/visual/baselines', d.name, 'baseline.json'))),
  };
}

if (process.argv[1] && path.resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  const [cmd, arg] = process.argv.slice(2);
  const cov = loadCoverage();
  if (cmd === 'category') { console.log(categoryOf(cov.scenario_policy, arg)); process.exit(0); }
  if (cmd === 'check') {
    const { scenarios, baselines } = diskState();
    const problems = validatePolicy(cov.scenario_policy, scenarios, baselines, cov.scenario_policy_known_log);
    const n = (c) => Object.values(cov.scenario_policy || {}).filter((e) => e.category === c).length;
    for (const p of problems) console.log('FAIL  ' + p);
    console.log(`${problems.length ? 'POLICY INVALID' : 'POLICY OK'}: ${scenarios.length} scenarios, ${baselines.length} baselines, ${n('expectations_only')} expectations_only, ${n('baseline_deferred')} baseline_deferred`);
    process.exit(problems.length ? 1 : 0);
  }
  console.error('usage: policy.mjs <check|category <scenario>>'); process.exit(2);
}
