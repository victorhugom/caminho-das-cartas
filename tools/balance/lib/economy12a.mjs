// Sprint 12A — integrated balance model (MATH, not measurement). Inputs: data/balance_data.json (Resources read by Godot),
// data/catalog.json (cards), data/levels.json (legacy dungeon scenes) and a profile (profiles/*.json). Every assumption is
// listed in ASSUMPTIONS; telemetry from playtests replaces them (see docs/demo-1.0/v22-integration/balance-12a.md).
import { cardModel, indicators } from "./catalog_sim.mjs";

export const ASSUMPTIONS = {
	accuracy: { value: 0.75, why: "share of casts that hit a single moving target (projectiles); area/line cards use the group model" },
	group: { value: 2, why: "average enemies one area/line cast hits in a fight (conservative; catalog_sim uses 5 for the potential)" },
	reaction: { value: 0.3, why: "s: typical human reaction to a telegraph; used to judge avoidable attacks" },
	player_speed: { value: 160, why: "px/s (CODE: player.tscn walk_speed 32*5); dash 320 px/s for 0.35 s, 0.5 s cooldown (CODE)" },
	melee_legacy_factor: { value: 2, why: "CODE: enemyTriEye moves at 2 x speed (LEGACY_SPEED_FACTOR; measured 128 px/s for speed 64)" },
	eye_attack_anim: { value: 0.6, why: "s, CODE: enemyEye attack_* animation length" },
	melee_attack_cycle: { value: 1.0, why: "s, CODE: enemyTriEye attack_* animation length (one hit window per swing)" },
	exposure: { value: { atento: 0.15, mediano: 0.3, descuidado: 0.5 }, why: "fraction of enemy attack cycles that connect for three player skill levels (MODEL, no measurement yet)" },
	traversal: { value: 45, why: "s of walking per main region outside combat (MODEL)" },
	boss_dodge: { value: { atento: 0.7, mediano: 0.5, descuidado: 0.25 }, why: "share of boss attacks avoided per skill level (MODEL)" },
};
const A = (k) => ASSUMPTIONS[k].value;

export function applyProfile(data, catalog, profile) {
	const cards = catalog.cards.map((c) => ({ ...c, ...(profile.cards?.[c.id] ? { mana: profile.cards[c.id].mana_cost ?? c.mana, cooldown: profile.cards[c.id].cooldown ?? c.cooldown, damage: profile.cards[c.id].damage ?? c.damage } : {}) }));
	const enemies = JSON.parse(JSON.stringify(data.enemies));
	for (const [id, patch] of Object.entries(profile.enemies ?? {})) Object.assign(enemies[id], patch);
	const encounters = JSON.parse(JSON.stringify(data.encounters));
	for (const [id, patch] of Object.entries(profile.encounters ?? {})) Object.assign(encounters[id], patch);
	const boss = { ...data.boss, ...(profile.boss ?? {}) };
	const tuning = { ...data.tuning, ...(profile.tuning ?? {}) };
	return { cards, enemies, encounters, boss, tuning };
}

/** Enemy numbers derived from the definition (CODE) plus the scene constants listed in ASSUMPTIONS. */
export function enemyModel(id, def) {
	const family = def.family ?? "eye";
	const buff = (b) => (b ? 1 : 1);
	if (family === "melee") {
		const speed = Math.round(64 * (def.speed_scale ?? 1)) * A("melee_legacy_factor");
		const dmg = def.damage ?? 1;
		return { id, family, hp: def.max_health, speed, dmg_per_hit: dmg, cycle: A("melee_attack_cycle"), dps: dmg / A("melee_attack_cycle"), ranged: false, buff };
	}
	if (family === "xama") {
		return { id, family, hp: def.max_health, speed: Math.round(32 * (def.speed_scale ?? 1)), dmg_per_hit: 0, cycle: 0, dps: 0, ranged: false, support: true };
	}
	const count = def.projectile_count ?? 1;
	const tele = def.telegraph_seconds ?? 0;
	const burst = count > 1 ? (count - 1) * (def.burst_interval ?? 0) : 0;
	const cycle = A("eye_attack_anim") + (def.attack_cooldown ?? 0.3) + tele + burst;
	const dmg = (def.damage ?? 1) * count;
	return { id, family, hp: def.max_health, speed: Math.round(32 * (def.speed_scale ?? 1)), dmg_per_hit: dmg, cycle, dps: dmg / cycle, ranged: true, homing: (def.homing_turn_degrees ?? 0) > 0, telegraph: tele, proj_speed: def.projectile_speed };
}

export function cardTable(cards, tuning, capacity) {
	const models = cards.filter((c) => !c.experimental).map((c) => cardModel(c, tuning.base_damage));
	return models.map((m) => {
		const ind = indicators(m, { capacity: Math.max(capacity, m.cost), regen: tuning.mana_regen });
		const hits = m.shape === "single" ? 1 : A("group");
		const perMana = m.cost > 0 ? (m.damage * hits) / m.cost : Infinity;
		const manaDps = m.cost > 0 ? tuning.mana_regen * perMana : Infinity;
		const cdDps = (m.damage * hits) / m.cooldown;
		return { id: m.id, cost: m.cost, cooldown: m.cooldown, damage: m.damage, heal: m.heal, shape: m.shape, hits, per_mana: perMana, mana_dps: manaDps, cooldown_dps: cdDps, sustained_dps: Math.min(manaDps, cdDps), castable_at: m.cost, model: m, ind };
	});
}

/** casts to kill hp with one card (damage per hit on a single target; overkill wasted). */
const castsToKill = (hp, m) => Math.ceil(hp / m.damage);

/** Cheapest way (mana, time) a hand of affordable cards kills an enemy of `hp`. Basic with cost 0 is free. */
export function killCost(hp, hand, accuracy = A("accuracy")) {
	let best = null;
	for (const c of hand) {
		if (c.model.kind === "INSTANT") continue;
		const acc = c.shape === "single" ? accuracy : Math.min(1, accuracy + 0.15);
		const casts = castsToKill(hp, c.model) / acc;
		const mana = casts * c.cost;
		const time = casts * c.cooldown;
		const cand = { id: c.id, mana, time, casts };
		if (!best || mana < best.mana - 1e-9 || (Math.abs(mana - best.mana) < 1e-9 && time < best.time)) best = cand;
	}
	return best;
}

/**
 * One encounter as a deterministic queue (MODEL): enemies spawn on the encounter schedule (spawn_interval, first_wave,
 * max_alive blocks the next spawn until an enemy dies), the player serves them FIFO with the cheapest affordable card
 * (mana balance starts FULL and regenerates; a cast needs the whole cost). Each enemy attacks from its arrival until it dies.
 * AOE/pierce collateral kills are NOT credited (conservative); misses are (accuracy).
 */
export function encounterModel(enc, enemies, hand, capacity, regen, skill) {
	const list = [];
	for (const id of enc.intro_order?.length ? enc.intro_order : Object.keys(enc.budget)) void id;
	for (const [id, count] of Object.entries(enc.budget)) for (let i = 0; i < count; i++) if (enemies[id]) list.push(id);
	// interleave by budget share so the queue is not 9 of one kind then 4 of another (spawn order is shuffled in-game)
	const kinds = Object.keys(enc.budget).filter((k) => enemies[k]);
	const order = [];
	const left = Object.fromEntries(kinds.map((k) => [k, enc.budget[k]]));
	while (order.length < list.length) for (const k of kinds) if (left[k] > 0) { order.push(k); left[k]--; }
	const n = order.length;
	const maxAlive = enc.max_alive ?? n;
	const interval = enc.spawn_interval ?? 2;
	const first = Math.min(enc.first_wave ?? 1, n);
	const t0 = enc.activation_delay ?? 1;
	const spawn = [];
	const done = [];
	const arrive = [];
	let mana = capacity;
	let free = t0; // the player is free to start the next kill
	let potential = 0;
	let hp = 0;
	let manaTotal = 0;
	let starved = 0;
	for (let j = 0; j < n; j++) {
		const m = enemyModel(order[j], enemies[order[j]]);
		let s = j < first ? t0 : Math.max(spawn[j - 1] + interval, t0);
		if (j >= maxAlive) s = Math.max(s, done[j - maxAlive]);
		spawn.push(s);
		const approach = m.family === "melee" ? 150 / m.speed + 0.3 : 2.0;
		arrive.push(s + approach);
		const k = killCost(m.hp, hand);
		const start = Math.max(free, s + 0.4);
		// mana wait: the kill needs k.mana in total; the balance at `start` covers part of it
		const have = Math.min(capacity, mana);
		const wait = Math.max(0, k.mana - have) / Math.max(regen, 1e-9);
		const dur = Math.max(k.time, wait);
		starved += Math.max(0, dur - k.time);
		mana = Math.min(capacity, Math.max(0, have + regen * dur - k.mana));
		free = start + dur;
		done.push(free);
		hp += m.hp;
		manaTotal += k.mana;
		potential += m.dps * Math.max(0, done[j] - arrive[j]);
	}
	const clear = (done[n - 1] ?? t0) + 2;
	const alive = Math.min(maxAlive, n);
	const exposure = A("exposure")[skill];
	return { potential, n, hp, mana: manaTotal, spawn: (spawn[n - 1] ?? t0) + 2, mana_time: starved, clear, alive_avg: alive, mean_dps: n ? potential / Math.max(clear, 1) : 0, damage: potential * exposure, bound: starved > 0.3 * (clear - t0) ? "mana/recarga" : "spawn" };
}

/** Boss under a profile: incoming damage per phase and offence time with the hand. */
export function bossModel(boss, hand, capacity, regen, skill) {
	const hp = boss.max_health;
	const k = killCost(hp, hand);
	const offence = Math.max(Math.max(0, k.mana - capacity) / Math.max(regen, 1e-9), k.time);
	const phases = [1, 2, 3].map((p) => {
		const gap = boss.attack_gap[p - 1];
		const nth = boss.tentacle_every_nth[p - 1];
		const charge = { name: "investida", windup: boss.charge_windup, act: boss.charge_distance / boss.charge_speed, recover: boss.charge_recover, dmg: boss.charge_damage };
		const melee = { name: "golpe", windup: boss.melee_windup, act: 0.3, recover: 0.3, dmg: boss.melee_damage };
		const fan = { name: "leque", windup: boss.fan_windup, act: (boss.fan_volleys - 1) * boss.fan_volley_gap, recover: 0.3, dmg: boss.fan_damage * boss.fan_count * 0.4 * boss.fan_volleys };
		const attacks = [charge, melee, fan];
		const cycle = attacks.reduce((s, a) => s + gap + a.windup + a.act + a.recover, 0) / attacks.length;
		const avg = attacks.reduce((s, a) => s + a.dmg, 0) / attacks.length;
		const tentacle = (1 / Math.max(nth, 1)) * 13 * boss.tentacle_aim_chance * boss.tentacle_damage * 0.2; // 13 pulses per attack; ~20% connect before dodge
		return { phase: p, gap, cycle, avg_dmg: avg + tentacle, unavoidable: attacks.filter((a) => a.windup < A("reaction")).map((a) => a.name), tentacle_margin: boss.tentacle_warning - A("reaction") };
	});
	const dodge = A("boss_dodge")[skill];
	const phaseSeconds = [0.3, 0.35, 0.35].map((share) => offence * share);
	let damage = 0;
	phases.forEach((ph, i) => (damage += (phaseSeconds[i] / ph.cycle) * ph.avg_dmg * (1 - dodge)));
	const potential = phases.reduce((s, ph, i) => s + (phaseSeconds[i] / ph.cycle) * ph.avg_dmg, 0);
	return { potential, hp, mana: k.mana, card: k.id, offence, phases, damage, attacks_total: phases.reduce((s, ph, i) => s + phaseSeconds[i] / ph.cycle, 0) };
}

/** Pursuit check: can the player outrun this chaser (with and without the Xama +20%)? */
export function pursuit(m) {
	const p = A("player_speed");
	const buffed = m.speed * 1.2;
	return { id: m.id, speed: m.speed, buffed, faster: m.speed > p, faster_buffed: buffed > p, closing_buffed: Math.max(0, buffed - p) };
}
