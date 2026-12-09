// Sprint 06 — balance simulator of the CURRENT economy, fed by the real catalog (data/catalog.json, exported by
// tools\export-catalog.ps1 from cards/defs/*.tres). Nothing here reads scripts or constants of the game.
//
// Model (all deterministic, event based, no random numbers):
//   * mana: capacity C units (unlocked, 3..10), balance starts FULL, regenerates continuously at R units/s, never above C;
//   * a cast needs the whole integer cost, is refused otherwise (nothing spent) and starts the card's cooldown;
//   * `uses` > 0 limits the casts; 0 = unlimited (the field is reserved in the game today).
// Three kinds of number stay separate, as in the M4 simulator: CATALOG (read from the resources), MODEL (the assumptions
// below, each with its reason) and OUTPUT (formulas / event simulation). None of them is a measurement of gameplay.

/** MODEL assumptions of this simulator. Changing one changes absolute numbers, not the comparisons. */
export const ASSUMPTIONS = {
	horizon: { value: 60, why: "seconds simulated per card (one minute of continuous use)" },
	burst_window: { value: 10, why: "seconds of the 'opening burst' indicator (balance starts full)" },
	group_size: { value: 5, why: "enemies in a group for the group-potential indicator (a typical Eye cluster)" },
	cluster_radius: { value: 40, why: "px: the group is spread over a circle of this radius around the aimed enemy" },
	line_extra_chance: {
		value: 0.3,
		why: "chance each other group member stands on a piercing shot / spike line (same value as the M4 simulator)",
	},
	regen_sweep: { value: [0.25, 0.5, 1, 2], why: "regeneration rates (units/s) compared; 0.5 is the approved reference" },
	capacity_sweep: { value: [3, 4, 5, 6, 7, 8, 9, 10], why: "unlocked capacities compared (start 3, maximum 10)" },
};

/** What a card IS for the simulator, from one entry of catalog.json. */
export function cardModel(entry, baseDamage = 1) {
	const p = entry.params ?? {};
	const delivery = entry.delivery ?? "instant";
	const heal = entry.kind === "INSTANT" ? Number(entry.effect_params?.amount ?? 0) : 0;
	const model = {
		id: entry.id,
		name: entry.name,
		kind: entry.kind,
		delivery,
		experimental: !!entry.experimental,
		cost: entry.mana,
		cooldown: entry.cooldown,
		uses: entry.uses ?? 0,
		damage: entry.kind === "INSTANT" ? 0 : entry.damage * baseDamage, // total per cast, once per enemy hit
		heal,
		area_radius: entry.area_radius,
		latency: 0, // seconds from the click to the damage
		duration: 0, // seconds the cast takes to finish (sequences)
		pierces: false,
		shape: "single",
	};
	switch (delivery) {
		case "projectile": {
			model.volley = p.count ?? 1; // projectiles per cast; the cast damage is split across them
			model.duration = ((p.count ?? 1) - 1) * (p.interval ?? 0);
			model.pierces = p.behavior === 1;
			model.shape = model.pierces ? "line" : p.behavior === 2 ? "area" : "single";
			break;
		}
		case "sequential":
			model.duration = ((p.count ?? 1) - 1) * (p.interval ?? 0);
			model.reach = (p.count ?? 1) * (p.spacing ?? 0);
			model.shape = "line"; // spikes in a line, the last one bursts over the area
			break;
		case "meteor":
		case "area_burst":
			model.latency = (p.conjure ?? 0) + (p.fall ?? 0);
			model.shape = "area";
			break;
	}
	return model;
}

/** Expected enemies hurt by one cast on a group (MODEL: see ASSUMPTIONS). Each enemy is hurt at most once per cast. */
export function targetsHit(model, group = ASSUMPTIONS.group_size.value) {
	if (model.kind === "INSTANT") return 0;
	const others = group - 1;
	switch (model.shape) {
		case "line":
			return 1 + others * ASSUMPTIONS.line_extra_chance.value;
		case "area": {
			const r = ASSUMPTIONS.cluster_radius.value;
			return 1 + others * Math.min(1, (model.area_radius / r) ** 2);
		}
		default:
			return 1;
	}
}

/**
 * Event simulation of one card used non-stop (cast the moment cost AND cooldown allow it).
 * Returns the cast times. Exact: the next cast is max(cooldown ready, balance reaches the cost).
 */
export function castTimes(model, { capacity, regen, horizon = ASSUMPTIONS.horizon.value, start = capacity }) {
	const times = [];
	if (model.cost > capacity || (regen <= 0 && model.cost > start)) return times; // can never be afforded
	let t = 0;
	let mana = Math.min(start, capacity);
	let ready = 0;
	while (model.uses === 0 || times.length < model.uses) {
		let at = ready;
		mana = Math.min(capacity, mana + regen * (at - t));
		if (mana < model.cost) {
			if (regen <= 0) break;
			at += (model.cost - mana) / regen;
			mana = model.cost;
		}
		if (at > horizon) break;
		times.push(at);
		mana -= model.cost;
		t = at;
		ready = at + model.cooldown;
	}
	return times;
}

/** The indicators of one card under one economy. */
export function indicators(model, { capacity, regen, horizon = ASSUMPTIONS.horizon.value, group = ASSUMPTIONS.group_size.value }) {
	const times = castTimes(model, { capacity, regen, horizon });
	const casts = times.length;
	const hits = targetsHit(model, group);
	const gaps = times.slice(1).map((v, i) => v - times[i]);
	const cooldownRate = 1 / model.cooldown;
	const manaRate = regen / model.cost;
	// steady casts/s once the opening burst is gone: the slower of the cooldown and the regeneration (exact, not a
	// window count); a card with limited `uses` has no steady state, its rate is just casts over the horizon
	const steady = model.cost > capacity ? 0 : model.uses > 0 ? casts / horizon : Math.min(cooldownRate, manaRate);
	const idealRate = Math.min(cooldownRate, capacity >= model.cost ? Infinity : 0);
	const burstCasts = castTimes(model, { capacity, regen, horizon: ASSUMPTIONS.burst_window.value }).length;
	return {
		id: model.id,
		castable: model.cost <= capacity,
		casts,
		total_damage: casts * model.damage,
		damage_per_mana: model.cost > 0 ? model.damage / model.cost : 0,
		heal_per_mana: model.cost > 0 ? model.heal / model.cost : 0,
		sustained_dps: steady * model.damage,
		sustained_heal_per_s: steady * model.heal,
		mean_gap: gaps.length ? gaps.reduce((a, b) => a + b, 0) / gaps.length : null,
		limiter: model.cost > capacity ? "capacity" : manaRate < cooldownRate ? "mana" : "cooldown",
		utilization: idealRate > 0 && Number.isFinite(idealRate) ? steady / idealRate : 0, // 1 = only the cooldown limits it
		group_damage_per_cast: model.damage * hits,
		group_sustained_dps: steady * model.damage * hits,
		burst_casts: burstCasts,
		burst_damage: burstCasts * model.damage,
	};
}

/** Every indicator table of the report, from the exported catalog. */
export function analyze(catalog, { includeExperimental = false } = {}) {
	const game = catalog.game;
	const base = game.base_damage;
	const cards = catalog.cards.filter((c) => includeExperimental || !c.experimental).map((c) => cardModel(c, base));
	const ref = { capacity: game.mana.start_capacity, regen: game.mana.regen_per_second };
	const out = { game, reference: ref, cards: [], by_capacity: {}, by_regen: {} };
	for (const m of cards) {
		out.cards.push({ model: m, at_reference: indicators(m, ref), at_max_capacity: indicators(m, { capacity: game.mana.max_capacity, regen: ref.regen }) });
		out.by_capacity[m.id] = ASSUMPTIONS.capacity_sweep.value.map((capacity) => ({ capacity, ...indicators(m, { capacity, regen: ref.regen }) }));
		out.by_regen[m.id] = ASSUMPTIONS.regen_sweep.value.map((regen) => ({ regen, ...indicators(m, { capacity: ref.capacity, regen }) }));
	}
	return out;
}
