// M4.0b — tests of the balance tooling. Run: node --test tools/balance/sim.test.mjs
import { test } from "node:test";
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";
import { rng, card, shotsToKill, analyticCard, makePlayer, fight, rest, waves, ASSUMPTIONS } from "./lib/sim.mjs";
import { simulateRun, newProfile, statsFromUpgrades, upgradeIds } from "./lib/run.mjs";
import { readCode } from "./read_code.mjs";
import { extractAll } from "./extract_levels.mjs";
import * as H from "./data/m4_hypotheses.mjs";

const here = dirname(fileURLToPath(import.meta.url));
const code = readCode();
const levels = extractAll().levels;
const m4 = H.m4Cards(code);
const cards = { ...m4, earth: m4.earth_15 };

test("committed data files match the repository (re-run the extractors when this fails)", () => {
	const saved = JSON.parse(readFileSync(join(here, "data", "code_baseline.json"), "utf8"));
	assert.deepEqual(saved, JSON.parse(JSON.stringify(code)));
	const savedLevels = JSON.parse(readFileSync(join(here, "data", "levels.json"), "utf8"));
	assert.deepEqual(savedLevels.levels.map((l) => l.counts), levels.map((l) => l.counts));
});

test("V22 Fogo V04: the code has the meteor (0.90 s) but the historical cards keep the M4.5 Fire (0.50 s)", () => {
	assert.equal(code.delivery.fire, "meteor");
	assert.equal(code.cards.fire.cooldown, 0.9);
	const hist = H.cardsFromCode(code);
	assert.equal(hist.fire.cd, H.M45_FIRE_COOLDOWN);
	assert.equal(hist.fire.cd, 0.5);
	assert.equal(hist.earth.cd, code.cards.earth.cooldown); // every other card still comes straight from the code
});

test("code reading reproduces the audited M3 values", () => {
	assert.deepEqual(code.mana, { max: 30, regen_per_second: 1, per_common_kill: 20, per_boss_kill: 0 }); // M4.5 economy
	assert.equal(code.player.dash_cooldown_ticks_per_frame, 1); // the dash cooldown is decremented once per frame
	assert.equal(code.cards.earth.damage_mult, 3);
	assert.equal(code.enemies.trieye.move_and_slide_calls, 2);
	const counts = Object.fromEntries(levels.map((l) => [l.id, l.counts.eye + l.counts.trieye]));
	assert.deepEqual(counts, { dungeon_2: 6, dungeon_4: 15, dungeon_1: 19, dungeon_3: 28, main: 106 });
});

test("fractional damage carries like Health.apply_damage", () => {
	assert.equal(shotsToKill(2.5, 3), 2);
	assert.equal(shotsToKill(1.5, 3), 2);
	assert.equal(shotsToKill(0.5, 3), 6);
	assert.equal(shotsToKill(0.25, 3), 12);
	assert.equal(shotsToKill(3, 3), 1);
	const a = analyticCard(card("x", { dmg: 2, cd: 0.9 }), { hp: 3 });
	assert.equal(a.overkill, 1);
	assert.equal(a.ttk, 0.9);
});

test("same seed, same result; different seed may differ", () => {
	const ctx = { cards, econ: H.ECON_HYPOTHESIS, healModel: H.HEAL_MODELS["B (3/25/8, 3 usos/run)"], levels, opts: { keyHeal: "full", hubFirst: false } };
	const a = simulateRun(newProfile(), ctx, rng(42));
	const b = simulateRun(newProfile(), ctx, rng(42));
	assert.deepEqual(a.log, b.log);
	assert.deepEqual(a.cleared, b.cleared);
});

test("mana stays in [0, max] and generated mana is conserved (received + wasted)", () => {
	const p = makePlayer({ econ: H.ECON_HYPOTHESIS, stats: { hp: 999 }, hand: [m4.basic, m4.fire, m4.water] });
	const r = rng(3);
	let minMana = Infinity;
	let maxMana = -Infinity;
	for (const w of waves([{ eye: 6, trieye: 6 }, { eye: 2, trieye: 9 }])) {
		fight(p, w, r);
		rest(p, 5);
		minMana = Math.min(minMana, p.mana);
		maxMana = Math.max(maxMana, p.mana);
	}
	assert.ok(minMana >= -1e-9 && maxMana <= p.manaMax + 1e-9);
	const received = p.log.manaKills + p.log.manaRegen;
	assert.ok(Math.abs(p.manaMax + received - p.log.manaSpent - p.mana) < 1e-6, "start + received - spent = now");
});

test("permanent upgrades are idempotent and capped", () => {
	const all = new Set(upgradeIds());
	const s1 = statsFromUpgrades(all);
	const s2 = statsFromUpgrades(new Set([...all, ...all]));
	assert.deepEqual(s1, s2);
	for (const u of H.UPGRADES) assert.ok(s1[u.stat] <= u.cap, `${u.family} over its cap`);
	assert.deepEqual(statsFromUpgrades(new Set()), { hp: 3, maxMana: 30, regen: 1, speedPct: 0, precisionPct: 0, cdPct: 0 });
});

test("a consumed upgrade is never granted again, and death keeps what was obtained", () => {
	const profile = newProfile();
	const ctx = { cards, econ: H.ECON_HYPOTHESIS, healModel: H.HEAL_MODELS["C (2/0/8, 1 carga +1/chave, máx 3)"], levels, opts: { keyHeal: "full", hubFirst: false } };
	const seen = new Map();
	for (let i = 0; i < 8; i++) {
		const res = simulateRun(profile, ctx, rng(100 + i));
		for (const id of res.gained.upgrades) {
			assert.ok(!seen.has(id), `${id} granted twice`);
			seen.set(id, i);
		}
		for (const id of seen.keys()) assert.ok(profile.upgrades.has(id), "profile lost an upgrade");
	}
});

test("Vidinha models respect their limits", () => {
	for (const name of ["B (3/25/8, 3 usos/run)", "C (2/0/8, 1 carga +1/chave, máx 3)"]) {
		const model = H.HEAL_MODELS[name];
		const ctx = { cards, econ: H.ECON_HYPOTHESIS, healModel: model, levels, opts: { hand: [m4.basic, m4.fire, m4.life], keyHeal: "full", hubFirst: false } };
		for (let s = 0; s < 20; s++) {
			const res = simulateRun(newProfile(), ctx, rng(s));
			const uses = res.player.healUses;
			if (model.model === "B") assert.ok(uses <= model.uses);
			else assert.ok(uses <= model.charges + 5 * model.perKey);
			assert.ok(res.player.healCharges <= (model.maxCharges ?? Infinity));
		}
	}
});

test("global cadence lock removes the free-shot switching gain", () => {
	const fireAll = (lock) => {
		const p = makePlayer({ econ: H.ECON_HYPOTHESIS, stats: { hp: 999 }, hand: [m4.basic, m4.rajada, m4.pesado], accuracy: 1 });
		const saved = ASSUMPTIONS.accuracy.value;
		const res = fight(p, { boss: 1 }, rng(5), { weave: true, globalShotLock: lock, maxTime: 400 });
		ASSUMPTIONS.accuracy.value = saved;
		return res.time;
	};
	assert.ok(fireAll(true) > fireAll(false), "with the lock the boss takes longer to fall");
});

// ---- V22 Earth spikes (Sprint 01-C)
const spikesCard = H.earthSpikesCard(code);
const quietEcon = { maxMana: 100, regen: 0, killMana: 0, eliteMana: 0, bossMana: 0 };

test("the spike card is built from the code numbers (damage, mana, cooldown, line)", () => {
	assert.equal(code.delivery.earth, "ground_spikes");
	assert.equal(spikesCard.behavior, "spikes");
	assert.deepEqual([spikesCard.dmg, spikesCard.mana, spikesCard.cd], [code.cards.earth.damage_mult, code.cards.earth.mana, code.cards.earth.cooldown]);
	assert.deepEqual(spikesCard.spikes, { count: code.earth_spikes.count, spacing: code.earth_spikes.spacing, interval: code.earth_spikes.interval });
});

test("a spike cast hurts each enemy at most once, never before the first spike, and still costs mana on a miss", () => {
	ASSUMPTIONS.accuracy.value = 1;
	const saved = [ASSUMPTIONS.spikes_reach_chance.value, ASSUMPTIONS.spikes_wall_cut_chance.value, ASSUMPTIONS.spikes_extra_chance.value];
	ASSUMPTIONS.spikes_reach_chance.value = 1;
	ASSUMPTIONS.spikes_wall_cut_chance.value = 0;
	ASSUMPTIONS.spikes_extra_chance.value = 1; // every other engaged enemy is on the line
	try {
		const p = makePlayer({ econ: quietEcon, stats: { hp: 999 }, hand: [spikesCard], accuracy: 1 });
		const res = fight(p, { eye: 3 }, rng(7), { weave: false, maxTime: 30 });
		// 3 HP enemies, damage 3: one cast kills each enemy once; 3 enemies die with ONE paid cast, not three
		assert.equal(p.log.kills, 3);
		assert.equal(p.log.shots, 1);
		assert.equal(p.log.manaSpent, spikesCard.mana);
		assert.ok(res.time >= spikesCard.spikes.interval - 1e-9 && res.time <= spikesCard.spikes.interval * spikesCard.spikes.count + 0.1, `time ${res.time}`);
		// reach 0: the cast always misses but the mana is still paid
		ASSUMPTIONS.spikes_reach_chance.value = 0;
		const q = makePlayer({ econ: quietEcon, stats: { hp: 999 }, hand: [spikesCard], accuracy: 1 });
		fight(q, { eye: 1 }, rng(7), { weave: false, maxTime: 5 });
		assert.equal(q.log.kills, 0);
		assert.ok(q.log.manaSpent >= spikesCard.mana);
	} finally {
		[ASSUMPTIONS.spikes_reach_chance.value, ASSUMPTIONS.spikes_wall_cut_chance.value, ASSUMPTIONS.spikes_extra_chance.value] = saved;
		ASSUMPTIONS.accuracy.value = 0.75;
	}
});

test("the spike assumptions do not touch any flying card (historical reports stay valid)", () => {
	const run = () => {
		const p = makePlayer({ econ: H.ECON_HYPOTHESIS, stats: { hp: 999 }, hand: [m4.basic, m4.fire, m4.water, m4.wind] });
		const res = fight(p, { eye: 3, trieye: 1 }, rng(11), { weave: true, maxTime: 120 });
		return JSON.stringify([res.time, p.log]);
	};
	const before = run();
	const saved = ASSUMPTIONS.spikes_reach_chance.value;
	ASSUMPTIONS.spikes_reach_chance.value = 0.01;
	ASSUMPTIONS.spikes_extra_chance.value = 0.99;
	try {
		assert.equal(run(), before);
	} finally {
		ASSUMPTIONS.spikes_reach_chance.value = saved;
		ASSUMPTIONS.spikes_extra_chance.value = 0.3;
	}
});

test("the spike model is deterministic for a seed", () => {
	const run = () => {
		const p = makePlayer({ econ: H.ECON_HYPOTHESIS, stats: { hp: 999 }, hand: [spikesCard, m4.basic] });
		return JSON.stringify([fight(p, { eye: 2, trieye: 2 }, rng(21), { weave: true }).time, p.log]);
	};
	assert.equal(run(), run());
});
