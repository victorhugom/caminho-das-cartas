// M4.0b — whole-run and between-runs (meta-progression) simulation on top of lib/sim.mjs.
// MODEL simplifications (also listed in the report): the hand is chosen at the start and only gains cards in empty
// slots or by priority when a key is taken (stands for the tarot draw); card/upgrade pickups of an area are granted
// when the area is cleared; the hub (`main`) enemies are fought in 5 chunks interleaved with the dungeons.
import { fight, makePlayer, rest, waves, A } from "./sim.mjs";
import { UPGRADES, UPGRADE_PLACEMENT, CARD_PLACEMENT, ROUTE } from "../data/m4_hypotheses.mjs";

export function upgradeIds() {
	const ids = [];
	for (const u of UPGRADES) for (let i = 1; i <= u.levels; i++) ids.push(`${u.family}_${i}`);
	return ids;
}

/** Permanent profile → effective stats. Idempotent by construction: a Set of consumed ids, so a level counts once. */
export function statsFromUpgrades(upgrades, heartHp = 1) {
	const s = { hp: 3, maxMana: 30, regen: 1, speedPct: 0, precisionPct: 0, cdPct: 0 };
	for (const u of UPGRADES) {
		let n = 0;
		for (let i = 1; i <= u.levels; i++) if (upgrades.has(`${u.family}_${i}`)) n++;
		s[u.stat] = Math.min(u.cap, (s[u.stat] ?? u.base) + n * u.per);
	}
	s.hp *= heartHp; // hearts -> HP
	return s;
}

export function newProfile(kind = "iniciante", preset, startCards = ["basic"]) {
	const p = { collection: new Set(startCards), upgrades: new Set() };
	if (preset) {
		for (const c of preset.collection) p.collection.add(c);
		const ups = preset.upgrades === "all" ? upgradeIds() : preset.upgrades;
		for (const u of ups) p.upgrades.add(u);
	}
	void kind;
	return p;
}

const PAID_PRIORITY = ["fire", "earth", "water", "wind", "explosion"];
const FREE = ["basic", "rajada", "pesado"];

/** Hand at the start of a run: one free shot (preferred one if unlocked), the best paid shot, then the heal. */
export function chooseHand(collection, cards, { preferFree = "basic", heal = true } = {}) {
	const hand = [];
	const free = collection.has(preferFree) ? preferFree : FREE.find((f) => collection.has(f));
	hand.push(cards[free]);
	const paid = PAID_PRIORITY.filter((c) => collection.has(c));
	if (paid[0]) hand.push(cards[paid[0]]);
	if (heal && collection.has("life")) hand.push(cards.life);
	else if (paid[1]) hand.push(cards[paid[1]]);
	return hand.slice(0, 3);
}

/** Hub waves (already ordered by distance from PlayerSpawn) cut into n contiguous chunks: the hub is explored outward,
 *  one chunk before each dungeon and the last one before the boss (route ASSUMPTION). */
function mainChunks(mainWaves, n) {
	const out = Array.from({ length: n }, () => []);
	const size = Math.ceil(mainWaves.length / n);
	mainWaves.forEach((w, i) => out[Math.min(n - 1, Math.floor(i / size))].push(w));
	return out;
}

/**
 * One run. profile is MUTATED with what is obtained (as the real profile would be saved at the moment of obtaining).
 * Returns {victory, cleared:[areas], diedIn, log, gained:{cards,upgrades}}.
 */
export function simulateRun(profile, ctx, r) {
	const { cards, econ, healModel, levels, opts = {} } = ctx;
	const heartHp = opts.heartHp ?? 1;
	const st = { ...statsFromUpgrades(profile.upgrades, heartHp), ...(opts.baseStats ?? {}) };
	const hand = opts.hand ? opts.hand.slice() : chooseHand(profile.collection, cards, { preferFree: opts.preferFree });
	const p = makePlayer({
		econ: { ...econ, maxMana: st.maxMana, regen: st.regen },
		stats: { hp: st.hp, speedPct: st.speedPct, precisionPct: st.precisionPct, cdPct: st.cdPct },
		hand,
		heal: healModel ? { ...healModel } : null,
		accuracy: opts.accuracy ?? A("accuracy"),
	});
	const byId = Object.fromEntries(levels.map((l) => [l.id, l]));
	const chunks = mainChunks(waves(byId.main.groups), 5);
	const segments = [];
	ROUTE.filter((a) => a !== "main").forEach((area, i) => {
		segments.push({ area: `main_${i + 1}`, waves: chunks[i], reward: null });
		segments.push({ area, waves: waves(byId[area].groups), reward: area });
	});
	segments.push({ area: "main_5", waves: chunks[4], reward: "main" });
	segments.push({ area: "boss", waves: [{ boss: 1 }], reward: "boss" });
	if (opts.hubFirst === false) segments.splice(0, 1, { area: "main_1", waves: [], reward: null }), segments[2].waves.unshift(...chunks[0]);
	if (opts.hubFactor !== undefined)
		for (const seg of segments) if (seg.area.startsWith("main_")) seg.waves = seg.waves.slice(0, Math.round(seg.waves.length * opts.hubFactor));
	const gained = { cards: [], upgrades: [] };
	const cleared = [];
	let time = 0;
	for (const seg of segments) {
		for (const w of seg.waves) {
			const res = fight(p, w, r, { weave: opts.weave ?? false, reserveForHeal: true, bossContact: opts.bossContact });
			time += res.time;
			if (res.died) return { victory: false, cleared, diedIn: seg.area, log: p.log, gained, time, hp: 0, player: p };
			rest(p, A("rest_between_encounters"));
			time += A("rest_between_encounters");
		}
		cleared.push(seg.area);
		if (!seg.reward) continue;
		// LEVER (proposal): taking the key of an area restores health (keyHeal = HP, or "full")
		if (opts.keyHeal) {
			const amount = opts.keyHeal === "full" ? p.hpMax : opts.keyHeal === "heart" ? heartHp : opts.keyHeal;
			p.hp = Math.min(p.hpMax, p.hp + amount);
		}
		// key taken: heal charge (model C)
		if (p.heal?.model === "C" && seg.reward !== "boss") p.healCharges = Math.min(p.heal.maxCharges, p.healCharges + p.heal.perKey);
		for (const id of CARD_PLACEMENT[seg.reward] ?? []) {
			if (!profile.collection.has(id)) {
				profile.collection.add(id); // permanent unlock, saved at the moment it is obtained
				gained.cards.push(id);
			}
			if (p.hand.length < 3 && !p.hand.some((c) => c.id === id) && cards[id]) p.hand.push(cards[id]);
		}
		let granted = 0;
		for (const id of UPGRADE_PLACEMENT[seg.reward] ?? []) {
			if (profile.upgrades.has(id)) continue; // already consumed: the spot gives the alternative reward instead
			if (granted >= (opts.upgradeQuota ?? Infinity)) break; // the next one waits for a later run
			granted++;
			profile.upgrades.add(id);
			gained.upgrades.push(id);
			const fam = id.replace(/_\d+$/, "");
			if (fam === "vitalidade") {
				p.hpMax += heartHp;
				if (opts.upgradeFillsHeart !== false) p.hp += heartHp;
			}
			if (fam === "expansao") {
				p.manaMax += 10;
				if (opts.upgradeFillsMana !== false) p.mana += 10;
			}
		}
		// the draw at the key: re-pick the hand from what the run now holds (stands for the ritual's free draw)
		if (!opts.hand) {
			const best = chooseHand(profile.collection, cards, { preferFree: opts.preferFree });
			if (best.length >= p.hand.length) p.hand = best;
		}
	}
	return { victory: true, cleared, diedIn: null, log: p.log, gained, time, hp: p.hp, player: p };
}

/** A sequence of runs by one new player: the profile only grows by what each run obtains. */
export function simulateCareer(ctx, seed, maxRuns, makeRng) {
	const profile = newProfile();
	const runs = [];
	const r = makeRng(seed);
	for (let i = 0; i < maxRuns; i++) {
		const before = statsFromUpgrades(profile.upgrades, ctx.opts?.heartHp ?? 1);
		const res = simulateRun(profile, ctx, r);
		runs.push({
			index: i + 1,
			victory: res.victory,
			cleared: res.cleared.length,
			diedIn: res.diedIn,
			hp: before.hp,
			maxMana: before.maxMana,
			collection: profile.collection.size,
			upgrades: profile.upgrades.size,
			gainedUpgrades: res.gained.upgrades.length,
			manaKills: res.log.manaKills,
			manaRegen: res.log.manaRegen,
			manaWasted: res.log.manaWasted,
		});
	}
	return { runs, profile };
}
