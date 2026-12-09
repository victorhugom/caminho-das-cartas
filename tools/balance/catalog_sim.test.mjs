// Sprint 06 — tests of the catalog simulator. Run: node --test tools/balance/catalog_sim.test.mjs
import { test } from "node:test";
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";
import { analyze, cardModel, castTimes, indicators, targetsHit } from "./lib/catalog_sim.mjs";

const here = dirname(fileURLToPath(import.meta.url));
const catalog = JSON.parse(readFileSync(join(here, "data", "catalog.json"), "utf8"));
const by = (id) => cardModel(catalog.cards.find((c) => c.id === id), catalog.game.base_damage);
const eco = { capacity: 3, regen: 0.5 };

test("at the reference economy (capacity 3) the 4-, 5- and 6-unit cards cannot be cast yet", () => {
	const blocked = catalog.cards.filter((c) => !c.experimental && c.mana > 3).map((c) => c.id);
	assert.deepEqual(blocked, ["fire", "wind", "life"]);
	for (const id of blocked) assert.equal(indicators(by(id), eco).castable, false);
});

test("the catalog is the real six originals with whole costs and the approved economy", () => {
	const originals = catalog.cards.filter((c) => !c.experimental).map((c) => c.id);
	assert.deepEqual(originals, ["basic", "fire", "water", "wind", "earth", "life"]);
	for (const c of catalog.cards) assert.ok(Number.isInteger(c.mana) && c.mana >= 1 && c.mana <= 10, c.id);
	assert.deepEqual([catalog.game.mana.start_capacity, catalog.game.mana.max_capacity, catalog.game.mana.regen_per_second], [3, 10, 0.5]);
});

test("a full pool allows capacity/cost casts at once, then the regeneration sets the pace", () => {
	const water = by("water"); // cost 2, cooldown 0.35
	const times = castTimes(water, { ...eco, horizon: 20 });
	assert.equal(times[0], 0); // starts full: 3 units
	// 1 unit left after the first; the 0.35 s cooldown only regenerates 0.175, so the second waits for the balance: t = 2 s
	assert.ok(Math.abs(times[1] - 2) < 1e-9);
	// from then on one cast every cost/regen = 4 s
	const gaps = times.slice(2).map((t, i) => t - times[i + 1]);
	for (const g of gaps) assert.ok(Math.abs(g - 4) < 1e-6, `gap ${g}`);
});

test("sustained damage = damage * min(1/cooldown, regen/cost) and the limiter is named", () => {
	for (const id of ["basic", "water", "fire", "wind", "earth"]) {
		const m = by(id);
		const x = indicators(m, { capacity: 10, regen: eco.regen, horizon: 600 }); // capacity 10: every card is castable
		const expected = m.damage * Math.min(1 / m.cooldown, eco.regen / m.cost);
		assert.ok(Math.abs(x.sustained_dps - expected) < 1e-9, `${id}: ${x.sustained_dps} vs ${expected}`);
		// the event simulation agrees with the formula over a long horizon
		const measured = castTimes(m, { capacity: 10, regen: eco.regen, horizon: 600 }).length / 600;
		assert.ok(Math.abs(measured - expected / m.damage) / (expected / m.damage) < 0.05, `${id} measured ${measured}`);
		assert.equal(x.limiter, eco.regen / m.cost < 1 / m.cooldown ? "mana" : "cooldown");
	}
});

test("capacity never changes the sustained rate, only the opening burst; a card above the capacity is not castable", () => {
	const fire = by("fire"); // cost 4
	assert.equal(indicators(fire, { capacity: 3, regen: 0.5 }).castable, false);
	assert.equal(indicators(fire, { capacity: 3, regen: 0.5 }).casts, 0);
	const a = indicators(fire, { capacity: 4, regen: 0.5, horizon: 600 });
	const b = indicators(fire, { capacity: 10, regen: 0.5, horizon: 600 });
	assert.ok(Math.abs(a.sustained_dps - b.sustained_dps) < 0.02);
	assert.ok(b.burst_casts > a.burst_casts);
});

test("regeneration scales the mana-limited cards and never the cooldown-limited ones", () => {
	const earth = by("earth");
	const slow = indicators(earth, { capacity: 3, regen: 0.25, horizon: 600 }).sustained_dps;
	const fast = indicators(earth, { capacity: 3, regen: 2, horizon: 600 }).sustained_dps;
	assert.ok(fast > slow * 2);
	const flood = indicators(earth, { capacity: 10, regen: 4, horizon: 600 }).sustained_dps;
	assert.ok(Math.abs(flood - earth.damage / earth.cooldown) < 0.05); // regen 4/s: only the cooldown limits it
});

test("group potential: line, area and single deliveries; instant cards deal no damage", () => {
	assert.equal(targetsHit(by("water"), 5), 1);
	assert.ok(targetsHit(by("earth"), 5) > 1); // the spikes line
	assert.ok(targetsHit(by("fire"), 5) > 1); // the 32 px meteor burst
	assert.equal(targetsHit(by("life"), 5), 0);
	assert.equal(by("life").heal, 3);
	assert.ok(by("fire").latency > 0.5); // conjure + fall
	assert.ok(Math.abs(by("earth").duration - 0.32) < 1e-9); // (5-1) * 0.08
});

test("uses cap the casts and the analysis is deterministic", () => {
	const limited = { ...by("water"), uses: 2 };
	assert.equal(castTimes(limited, { capacity: 10, regen: 2, horizon: 600 }).length, 2);
	assert.deepEqual(JSON.stringify(analyze(catalog)), JSON.stringify(analyze(catalog)));
});
