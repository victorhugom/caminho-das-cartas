// M4.0b — balance simulator core. Pure functions + a seeded PRNG: the same inputs and seed give the same output.
//
// THREE KINDS OF NUMBER live in this tool and are never mixed in the report:
//   * CODE   — values read from the repository (data/code_baseline.json, data/levels.json);
//   * MODEL  — assumptions of the simulator about things the code does not fix (accuracy, dodge, engagement...),
//              all of them in ASSUMPTIONS below, each with a reason, so a playtest can replace them;
//   * OUTPUT — analytic formulas (exact for the model) or Monte Carlo results (seeded). None of them is a
//              measurement of real gameplay.

export function rng(seed) {
	let a = seed >>> 0;
	return () => {
		a = (a + 0x6d2b79f5) >>> 0;
		let t = a;
		t = Math.imul(t ^ (t >>> 15), t | 1);
		t ^= t + Math.imul(t ^ (t >>> 7), t | 61);
		return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
	};
}

/** MODEL assumptions. Changing one of these changes absolute results; comparisons between configurations are the
 *  intended use. Each entry: value + why. */
export const ASSUMPTIONS = {
	dt: { value: 0.05, why: "time step of the Monte Carlo (s)" },
	accuracy: { value: 0.75, why: "median player: 3 of 4 aimed shots hit a slow target (no playtest data yet)" },
	moving_target_penalty: {
		value: 0.35,
		why: "hit chance x (1 - k * target_speed / projectile_speed): slower projectiles miss moving targets more",
	},
	eye_fire_period: { value: 0.9, why: "Eye attack animation 0.6 s + 0.3 s wait (audit §4)" },
	eye_hit_chance: {
		value: 0.1,
		why: "share of Eye projectiles that reach a moving, dashing player (calibrated: mildest value tried, see report §0)",
	},
	eyes_with_line_of_sight: { value: 3, why: "at most 3 Eyes shoot at the same time (walls, distance)" },
	trieye_engage_distance: { value: [110, 250], why: "uniform px when the fight starts (tracking distance 250)" },
	trieye_effective_speed: { value: 128, why: "64 declared x 2 move_and_slide() calls (code); not yet measured" },
	trieye_attack_period: { value: 1.0, why: "TriEye attack animation 1.0 s (audit §4)" },
	trieye_hit_chance: {
		value: 0.15,
		why: "melee swings that land on a player who keeps moving and dashing (calibrated, report §0)",
	},
	max_simultaneous: { value: 4, why: "chained clusters are fought in waves of at most 4 enemies (calibrated, report §0)" },
	pierce_extra_chance: { value: 0.3, why: "each other alive enemy is on the line of a piercing shot with this chance" },
	area_extra_chance: { value: 0.35, why: "each other alive enemy is inside a 32 px burst with this chance" },
	// --- V22 Earth spikes (D-110, Sprint 01-C). Used ONLY by cards with behavior "spikes"; every other card ignores them.
	spikes_reach_chance: {
		value: 0.8,
		why: "chance the aimed enemy stands within the 160 px line when the card is cast (the old projectile had no such limit); no playtest data yet, see the sensitivity table in the report",
	},
	spikes_wall_cut_chance: {
		value: 0.1,
		why: "chance a wall/furniture between caster and target cuts the line before it (the line stops at the first wall); levels are open, so low",
	},
	spikes_extra_chance: {
		value: 0.3,
		why: "each other engaged enemy is on the 160 px line or inside the final 32 px burst with this chance (pierce_extra_chance of a flying shot, kept equal: a shorter line is offset by the burst)",
	},
	boss: {
		value: { hp: 50, cycle: [["spin", 0.3, 1.9], ["super", 0.2, 3.0], ["melee", 0.5, 1.4]], contact: 2, hit_chance_per_s: 0.08 },
		why: "VoidBoss: spin/super are invulnerable (code), melee window 1.4 s (assumed); contact damage 2 (scene); 0.08 contacts/s (calibrated)",
	},
	rest_between_encounters: { value: 6, why: "seconds of walking between two fights (regen accrues, no combat)" },
	switch_delay: { value: 0.15, why: "time a human needs to press another card key while holding fire" },
	hazard_scale: {
		value: 1,
		why: "multiplies every enemy hit chance: 1 = calibrated median player, 0.5 = cautious/skilled player (report §0)",
	},
	agility_dodge: { value: 0.6, why: "each +1% movement speed lowers enemy hit chances by 0.6% (relative)" },
};
export const A = (k) => ASSUMPTIONS[k].value;

/** A card as the simulator sees it. dmg = TOTAL damage of one cast (split across `projectiles`). */
export function card(id, o) {
	return {
		id,
		kind: o.kind ?? "shot",
		dmg: o.dmg ?? 0,
		projectiles: o.projectiles ?? 1,
		mana: o.mana ?? 0,
		cd: o.cd ?? 0.5,
		speed: o.speed ?? 207,
		behavior: o.behavior ?? "conventional",
		burn: o.burn ?? null, // {dps, duration}: damage over time, refreshed (never stacked)
		slow: o.slow ?? null, // {factor, duration}: enemy speed and attack rate x factor
		heal: o.heal ?? 0,
		area: o.area ?? false,
		// V22 ground spikes: {count, spacing (px), interval (s)}. The damage of the cast lands on each enemy AT MOST ONCE,
		// `interval * k` seconds after the cast, where k is the spike that reaches it (1..count)
		spikes: o.spikes ?? null,
		// global cadence lock this cast imposes on the OTHER shots (proposal): a shot locks for its cadence; a targeted
		// skill only for its cast time
		lock: o.lock ?? o.cd ?? 0.5,
	};
}

// ---------------------------------------------------------------- analytic (exact under the stated formulas)

/** Shots to empty `hp` with the fractional carry of Health.apply_damage (damage accumulates across hits). */
export function shotsToKill(dmg, hp) {
	return Math.ceil(hp / dmg - 1e-9);
}

export function analyticCard(c, { hp = 3, regen = 8, killMana = 5, maxMana = 100, cdMult = 1 } = {}) {
	const cd = c.cd * cdMult;
	const shots = shotsToKill(c.dmg, hp);
	const dpsTheory = c.dmg / cd;
	const sustained = c.mana > 0 ? c.dmg * Math.min(1 / cd, regen / c.mana) : dpsTheory;
	const manaPerKill = shots * c.mana;
	return {
		id: c.id,
		dmg: c.dmg,
		mana: c.mana,
		cd,
		dps_theory: dpsTheory,
		dps_sustained_regen_only: sustained,
		shots_to_kill: shots,
		ttk: (shots - 1) * cd,
		overkill: shots * c.dmg - hp,
		mana_per_kill: manaPerKill,
		dmg_per_mana: c.mana > 0 ? c.dmg / c.mana : Infinity,
		burst_full_bar: c.mana > 0 ? c.dmg * Math.floor(maxMana / c.mana + 1e-9) : Infinity,
		// accuracy at which kills alone refund the shots (ignoring regen): above it the card is self-sustaining
		breakeven_accuracy: c.mana > 0 ? Math.min(manaPerKill / killMana, Infinity) : 0,
	};
}

export function hitChance(c, targetSpeed, accuracy, precisionMult = 1) {
	const v = c.speed * precisionMult;
	return Math.max(0.05, accuracy * (1 - A("moving_target_penalty") * Math.min(1, targetSpeed / v)));
}

// ---------------------------------------------------------------- player model

/** econ: {maxMana, regen, killMana, eliteMana, bossMana}; stats: {hp, speedPct, precisionPct, cdPct}; hand: cards */
export function makePlayer({ econ, stats, hand, heal = null, accuracy = A("accuracy") }) {
	return {
		hpMax: stats.hp,
		hp: stats.hp,
		manaMax: econ.maxMana,
		mana: econ.maxMana,
		regen: econ.regen,
		econ,
		stats,
		hand,
		heal, // {model: 'A'|'B'|'C', amount, mana, cd, uses|charges}
		healUses: 0,
		healCharges: heal?.charges ?? 0,
		cds: {},
		selected: hand.find((c) => c.kind === "shot")?.id,
		switchLock: 0,
		accuracy,
		log: { paidShots: 0, manaKills: 0, manaRegen: 0, manaWasted: 0, manaSpent: 0, shots: 0, hits: 0, healed: 0, hpLost: 0, kills: 0 },
	};
}

function addMana(p, amount, source) {
	if (amount <= 0) return;
	const room = Math.max(0, p.manaMax - p.mana);
	const used = Math.min(room, amount);
	p.mana += used;
	p.log.manaWasted += amount - used;
	if (source === "kill") p.log.manaKills += used;
	else p.log.manaRegen += used;
}

function dodgeMult(p) {
	return A("hazard_scale") * Math.max(0.2, 1 - (A("agility_dodge") * (p.stats.speedPct ?? 0)) / 100);
}

function ready(p, c) {
	return (p.cds[c.id] ?? 0) <= 1e-9 && p.mana + 1e-9 >= c.mana;
}

function tryHeal(p, t) {
	const h = p.heal;
	if (!h || p.hp >= p.hpMax) return;
	const card = p.hand.find((c) => c.kind === "heal");
	if (!card) return;
	const missing = p.hpMax - p.hp;
	// policy: heal when a full heal would not be wasted, or when at 1 HP
	if (missing < Math.min(h.amount, p.hpMax - 1) && p.hp > 1) return;
	if ((p.cds.heal ?? 0) > 1e-9 || p.mana + 1e-9 < h.mana) return;
	if (h.model === "B" && p.healUses >= h.uses) return;
	if (h.model === "C" && p.healCharges <= 0) return;
	p.mana -= h.mana;
	p.log.manaSpent += h.mana;
	p.cds.heal = h.cd;
	p.healUses++;
	if (h.model === "C") p.healCharges--;
	const amount = Math.min(h.amount, missing);
	p.hp += amount;
	p.log.healed += amount;
	void t;
}

/** Chooses the shot to fire now. Policy "best": the affordable ready shot with the highest damage per cast that does
 *  not overkill a nearly dead target; keeps `reserveMana` for the heal. weave=false: the player keeps one selected
 *  shot and only switches when it cannot fire (paying switch_delay). */
function chooseShot(p, target, { weave = true, reserveMana = 0 }) {
	const shots = p.hand.filter((c) => c.kind === "shot");
	let best = null;
	let bestScore = -Infinity;
	for (const c of shots) {
		if (!ready(p, c)) continue;
		if (c.mana > 0 && p.mana - c.mana < reserveMana) continue;
		const useful = Math.min(c.dmg, target.hp - target.carry + 1e-9);
		const score = useful * 10 - c.mana * 0.05 + (c.id === p.selected ? 0.01 : 0);
		if (score > bestScore) {
			bestScore = score;
			best = c;
		}
	}
	if (!best) return null;
	if (best.id !== p.selected) {
		if (!weave) {
			const sel = shots.find((c) => c.id === p.selected);
			if (sel && ready(p, sel)) best = sel;
		}
		if (best.id !== p.selected) {
			p.selected = best.id;
			p.switchLock = A("switch_delay");
			return null;
		}
	}
	return best;
}

function damageEnemy(p, e, amount) {
	if (e.dead || e.invulnerable) return;
	e.carry += amount;
	const whole = Math.floor(e.carry + 1e-6);
	e.carry -= whole;
	e.hp -= whole;
	if (e.hp <= 0 && !e.dead) {
		e.dead = true;
		p.log.kills++;
		const reward = e.type === "boss" ? p.econ.bossMana ?? 0 : e.type === "elite" ? p.econ.eliteMana : p.econ.killMana;
		addMana(p, reward, "kill");
	}
}

function makeEnemy(type, r) {
	if (type === "boss") return { type, hp: A("boss").hp, carry: 0, dead: false, speed: 80, invulnerable: false, phase: null, phaseT: 0 };
	const [d0, d1] = A("trieye_engage_distance");
	return {
		type,
		hp: type === "elite" ? 6 : 3,
		carry: 0,
		dead: false,
		speed: type === "trieye" ? A("trieye_effective_speed") : 32,
		reach: type === "trieye" ? (d0 + r() * (d1 - d0)) / A("trieye_effective_speed") : 0,
		atk: r() * (type === "trieye" ? A("trieye_attack_period") : A("eye_fire_period")),
		burn: 0,
		burnDps: 0,
		slow: 0,
		slowFactor: 1,
	};
}

/**
 * One fight. `group` = {eye, trieye, elite, boss}. Returns per-fight log deltas and whether the player died.
 * The player always targets the most threatening enemy (a TriEye in melee, then the lowest HP).
 */
export function fight(p, group, r, opts = {}) {
	const dt = A("dt");
	const enemies = [];
	for (let i = 0; i < (group.eye ?? 0); i++) enemies.push(makeEnemy("eye", r));
	for (let i = 0; i < (group.trieye ?? 0); i++) enemies.push(makeEnemy("trieye", r));
	for (let i = 0; i < (group.elite ?? 0); i++) enemies.push(makeEnemy("elite", r));
	if (group.boss) enemies.push(makeEnemy("boss", r));
	const reserve = opts.reserveForHeal && p.heal ? p.heal.mana : 0;
	const pending = [];
	let t = 0;
	const dodge = dodgeMult(p);
	const maxT = opts.maxTime ?? 240;
	while (t < maxT) {
		const alive = enemies.filter((e) => !e.dead);
		if (alive.length === 0) break;
		// ---- clocks
		for (const k of Object.keys(p.cds)) p.cds[k] = Math.max(0, p.cds[k] - dt);
		p.switchLock = Math.max(0, p.switchLock - dt);
		addMana(p, p.regen * dt, "regen");
		tryHeal(p, t);
		// ---- boss phases
		for (const e of alive)
			if (e.type === "boss") {
				e.phaseT -= dt;
				if (e.phaseT <= 0) {
					let x = r();
					for (const [name, prob, dur] of A("boss").cycle) {
						if ((x -= prob) <= 0 || name === "melee") {
							e.phase = name;
							e.phaseT = dur;
							break;
						}
					}
				}
				e.invulnerable = e.phase === "spin" || e.phase === "super";
			}
		// ---- spike hits whose time has come (V22 Earth: the line rises one spike every `interval` s)
		for (let i = pending.length - 1; i >= 0; i--)
			if (pending[i].at <= t + 1e-9) {
				damageEnemy(p, pending[i].victim, pending[i].amount);
				pending.splice(i, 1);
			}
		// ---- burn ticks
		for (const e of alive)
			if (e.burn > 0) {
				e.burn -= dt;
				damageEnemy(p, e, e.burnDps * dt);
			}
		// ---- player shoots
		const engaged = alive.filter((e) => e.type !== "trieye" || t >= e.reach * 0.6);
		if (engaged.length && p.switchLock <= 0) {
			const target =
				engaged.find((e) => e.type === "trieye" && t >= e.reach) ??
				engaged.slice().sort((a, b) => a.hp - b.hp || (a.type === "eye" ? -1 : 1))[0];
			const c = chooseShot(p, target, { weave: opts.weave ?? true, reserveMana: reserve });
			if (c) {
				p.cds[c.id] = c.cd * (1 - (p.stats.cdPct ?? 0) / 100);
				if (opts.globalShotLock)
					for (const o of p.hand) if (o.kind === "shot" && o !== c) p.cds[o.id] = Math.max(p.cds[o.id] ?? 0, c.lock * (1 - (p.stats.cdPct ?? 0) / 100));
				p.mana -= c.mana;
				p.log.manaSpent += c.mana;
				p.log.shots++;
				if (c.mana > 0) p.log.paidShots++;
				const tSpeed = target.type === "trieye" ? target.speed * target.slowFactor : target.speed;
				const ph = hitChance(c, tSpeed, p.accuracy, 1 + (p.stats.precisionPct ?? 0) / 100);
				const per = c.dmg / c.projectiles;
				if (c.behavior === "spikes") castSpikes(c, target, engaged, ph, r, pending, t, p);
				// flying shots only: a spike cast is resolved by castSpikes (the loop below would roll hits again)
				for (let k = 0; k < (c.behavior === "spikes" ? 0 : c.projectiles); k++) {
					if (r() >= ph) continue;
					p.log.hits++;
					const victims = [target];
					if (c.behavior === "pierce" || c.behavior === "area") {
						const chance = c.behavior === "pierce" ? A("pierce_extra_chance") : A("area_extra_chance");
						for (const o of engaged) if (o !== target && !o.dead && r() < chance) victims.push(o);
					}
					for (const v of victims) {
						damageEnemy(p, v, per);
						if (c.burn && !v.dead) {
							v.burn = c.burn.duration;
							v.burnDps = c.burn.dps;
						}
						if (c.slow && !v.dead) {
							v.slow = c.slow.duration;
							v.slowFactor = c.slow.factor;
						}
					}
				}
			}
		}
		// ---- enemies act
		let eyesShooting = 0;
		for (const e of enemies) {
			if (e.dead) continue;
			if (e.slow > 0) {
				e.slow -= dt;
				if (e.slow <= 0) e.slowFactor = 1;
			}
			const rate = e.slowFactor;
			if (e.type === "eye" || e.type === "elite") {
				if (eyesShooting >= A("eyes_with_line_of_sight")) continue;
				eyesShooting++;
				e.atk -= dt * rate;
				if (e.atk <= 0) {
					e.atk += A("eye_fire_period");
					if (r() < A("eye_hit_chance") * dodge) hurt(p, 1);
				}
			} else if (e.type === "trieye") {
				if (t < e.reach / rate) continue;
				e.atk -= dt * rate;
				if (e.atk <= 0) {
					e.atk += A("trieye_attack_period");
					if (r() < A("trieye_hit_chance") * dodge) hurt(p, 1);
				}
			} else if (e.type === "boss") {
				if (r() < A("boss").hit_chance_per_s * dt * dodge) hurt(p, opts.bossContact ?? A("boss").contact);
			}
		}
		if (p.hp <= 0) return { died: true, time: t };
		t += dt;
	}
	return { died: false, time: t, timeout: t >= maxT };
}

/** V22 Earth spikes: one roll for the aimed target (accuracy, with the line front's speed as "projectile speed"), then
 *  the line must reach it (within 160 px, not cut by a wall); other engaged enemies may be on the line/burst. Each victim
 *  is hurt once, after `interval * k` seconds. The mana was already paid by the caller (a miss still costs it). */
function castSpikes(c, target, engaged, ph, r, pending, t, p) {
	if (r() >= ph) return;
	if (r() >= A("spikes_reach_chance") * (1 - A("spikes_wall_cut_chance"))) return;
	p.log.hits++;
	const victims = [target];
	for (const o of engaged) if (o !== target && !o.dead && r() < A("spikes_extra_chance")) victims.push(o);
	for (const v of victims) {
		const k = 1 + Math.floor(r() * c.spikes.count);
		pending.push({ at: t + k * c.spikes.interval, victim: v, amount: c.dmg });
	}
}

function hurt(p, amount) {
	const real = Math.min(p.hp, amount);
	p.hp -= real;
	p.log.hpLost += real;
}

/** Walking between fights: regen (and the heal policy) run, nobody attacks. */
export function rest(p, seconds) {
	const dt = A("dt");
	for (let t = 0; t < seconds; t += dt) {
		for (const k of Object.keys(p.cds)) p.cds[k] = Math.max(0, p.cds[k] - dt);
		addMana(p, p.regen * dt, "regen");
		tryHeal(p, t);
	}
}

/** Splits real clusters into waves of at most `max_simultaneous` enemies, keeping the Eye/TriEye proportion. */
export function waves(groups) {
	const max = A("max_simultaneous");
	const out = [];
	for (const g of groups) {
		let eye = g.eye;
		let tri = g.trieye;
		while (eye + tri > 0) {
			const n = Math.min(max, eye + tri);
			const e = Math.round((n * eye) / (eye + tri));
			const w = { eye: e, trieye: n - e };
			eye -= w.eye;
			tri -= w.trieye;
			out.push(w);
		}
	}
	return out;
}

export function summarize(values) {
	const s = values.slice().sort((a, b) => a - b);
	const mean = s.reduce((a, b) => a + b, 0) / Math.max(1, s.length);
	const q = (f) => s[Math.min(s.length - 1, Math.floor(f * s.length))];
	return { mean, p10: q(0.1), p50: q(0.5), p90: q(0.9) };
}
