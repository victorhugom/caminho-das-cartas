// Regression tests for the validation infrastructure itself (scenario policy). Run: node --test tools/visual/
import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { spawnSync } from 'node:child_process';
import { fileURLToPath } from 'node:url';
import { categoryOf, validatePolicy, judgeWithoutBaseline, loadCoverage, diskState } from './policy.mjs';

const HERE = path.dirname(fileURLToPath(import.meta.url));
const ok = [{ name: 'e1', ok: true, detail: '' }];
const run = { result: 'completed' };
const eo = { category: 'expectations_only', reason: 'a documented reason that is long enough' };
const df = { category: 'baseline_deferred', reason: 'a documented reason that is long enough', until: 'M2' };

test('unclassified scenarios are baseline-required and fail without a baseline', () => {
  assert.equal(categoryOf({}, 'x'), 'required');
  const v = judgeWithoutBaseline({ category: 'required', entry: undefined, run, expectResults: ok, logEntries: [] });
  assert.equal(v.status, 'FAIL');
});
test('expectations_only passes only with met expectations and a clean log', () => {
  assert.equal(judgeWithoutBaseline({ category: 'expectations_only', entry: eo, run, expectResults: ok, logEntries: [] }).status, 'PASS');
});
test('an unmet expectation fails, even when classified', () => {
  const v = judgeWithoutBaseline({ category: 'expectations_only', entry: eo, run, expectResults: [{ name: 'e', ok: false, detail: 'x' }], logEntries: [] });
  assert.equal(v.status, 'FAIL'); assert.match(v.failures[0], /not met/);
});
test('an unexpected engine error or warning fails', () => {
  for (const level of ['error', 'warning']) {
    const v = judgeWithoutBaseline({ category: 'expectations_only', entry: eo, run, expectResults: ok, logEntries: [{ level, text: 'boom' }] });
    assert.equal(v.status, 'FAIL');
  }
});
test('known_log patterns of the entry exempt only their own lines', () => {
  const entry = { ...eo, known_log: [{ pattern: 'Navigation map', reason: 'known' }] };
  assert.equal(judgeWithoutBaseline({ category: 'expectations_only', entry, run, expectResults: ok, logEntries: [{ level: 'error', text: 'Navigation map x' }] }).status, 'PASS');
  assert.equal(judgeWithoutBaseline({ category: 'expectations_only', entry, run, expectResults: ok, logEntries: [{ level: 'error', text: 'other' }] }).status, 'FAIL');
});
test('a scenario with no expectations cannot be judged without a baseline', () => {
  assert.equal(judgeWithoutBaseline({ category: 'expectations_only', entry: eo, run, expectResults: [], logEntries: [] }).status, 'FAIL');
});
test('an incomplete run fails', () => {
  assert.equal(judgeWithoutBaseline({ category: 'expectations_only', entry: eo, run: { result: 'crashed' }, expectResults: ok, logEntries: [] }).status, 'FAIL');
});
test('baseline_deferred passes as DEFERRED (pending), never as a plain PASS', () => {
  assert.equal(judgeWithoutBaseline({ category: 'baseline_deferred', entry: df, run, expectResults: ok, logEntries: [] }).status, 'DEFERRED');
  assert.equal(judgeWithoutBaseline({ category: 'baseline_deferred', entry: df, run, expectResults: [{ name: 'e', ok: false, detail: 'x' }], logEntries: [] }).status, 'FAIL');
});
test('validatePolicy rejects missing reason, missing until, stale entries and unknown scenarios', () => {
  const sc = ['a', 'b', 'c', 'd'], bl = ['d'];
  assert.equal(validatePolicy({ a: eo, b: df }, sc, bl).length, 0);
  assert.ok(validatePolicy({ a: { category: 'expectations_only', reason: 'short' } }, sc, bl).length);
  assert.ok(validatePolicy({ a: { category: 'baseline_deferred', reason: eo.reason } }, sc, bl).some((p) => /until/.test(p)));
  assert.ok(validatePolicy({ d: eo }, sc, bl).some((p) => /stale/.test(p)), 'an existing baseline can never be dispensed');
  assert.ok(validatePolicy({ zz: eo }, sc, bl).some((p) => /does not exist/.test(p)));
  assert.ok(validatePolicy({ a: { category: 'nope', reason: eo.reason } }, sc, bl).length);
});
test('the committed coverage.json policy is valid against the scenarios and baselines on disk', () => {
  const { scenarios, baselines } = diskState();
  assert.deepEqual(validatePolicy(loadCoverage().scenario_policy, scenarios, baselines), []);
});
test('every scenario is either baselined or explicitly classified (nothing slips through)', () => {
  const { scenarios, baselines } = diskState(); const pol = loadCoverage().scenario_policy || {};
  const loose = scenarios.filter((s) => !baselines.includes(s) && !pol[s]);
  assert.deepEqual(loose, [], 'scenarios without baseline and without a documented exception');
});
test('the three lobby baselines owed by M2 exist and are no longer deferred', () => {
  const pol = loadCoverage().scenario_policy;
  for (const s of ['combat_crosshair', 'combat_shot_in_deck_area', 'combat_click_over_prompt']) {
    assert.equal(pol[s], undefined, `${s} must not stay in the policy`);
    assert.ok(fs.existsSync(path.join(HERE, '..', '..', 'tests', 'visual', 'baselines', s, 'baseline.json')), `${s}: approved baseline missing`);
  }
});
test('CLI: policy.mjs check exits 0 on the repository state', () => {
  const r = spawnSync(process.execPath, [path.join(HERE, 'policy.mjs'), 'check'], { encoding: 'utf8' });
  assert.equal(r.status, 0, r.stdout);
});
test('compare.mjs nobaseline: end-to-end verdicts on a synthetic run', () => {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'pol-'));
  const write = (rep) => fs.writeFileSync(path.join(dir, 'report.json'), JSON.stringify(rep));
  const exec = (sc) => spawnSync(process.execPath, [path.join(HERE, 'compare.mjs'), 'nobaseline', dir, sc], { encoding: 'utf8' });
  const good = { result: 'completed', scenario: 's', errors: [], probe_trail: [{ frame: 1, v: 'true' }], expect: [{ name: 'v', probe: 'v', eventually: 'true' }] };
  write(good);
  assert.equal(exec('health_save_max_low').status, 0, 'classified + met => pass');
  assert.equal(exec('definitely_unclassified').status, 1, 'unclassified => fail');
  write({ ...good, expect: [{ name: 'v', probe: 'v', never: 'true' }] });
  assert.equal(exec('health_save_max_low').status, 1, 'unmet expectation => fail');
  write({ ...good, errors: [{ type: 'error', text: 'SCRIPT ERROR: unexpected', frame: 3 }] });
  assert.equal(exec('health_save_max_low').status, 1, 'unexpected log error => fail');
  write({ ...good, errors: [{ type: 'warning', text: "The Project Setting 'emulate_mouse_from_touch' should be set to False", frame: 1 }] });
  assert.equal(exec('health_save_max_low').status, 0, 'the shared known warning is tolerated');
  write({ ...good, errors: [{ type: 'warning', text: 'A brand new warning', frame: 1 }] });
  assert.equal(exec('health_save_max_low').status, 1, 'any other warning fails');
  fs.rmSync(dir, { recursive: true, force: true });
});
