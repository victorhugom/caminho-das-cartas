// M4.0b — HYPOTHESES under test (experimental values of the M4 brief, 2026-12-06). Nothing here is a production value.
// The live game values are in code_baseline.json (read from the code); this file only states what is being compared.
import { card } from "../lib/sim.mjs";

export const BALANCE_VERSION = "m4.0b-sim-1";

/** Fire as the M3..M4.5 code had it: a flying projectile with 0.50 s of cooldown. V22 Fogo V04 (D-112, Sprint 02) turned it
 *  into a meteor with 0.90 s; the historical reports (M3/M4/M4.5, Earth spikes) describe the card of their date, so the
 *  cooldown is frozen here and they stay reproducible. The meteor is NOT modelled yet: it waits for the global balance. */
export const M45_FIRE_COOLDOWN = 0.5;

/** M3 cards as the code had them up to M4.5 (built from code_baseline.json, see cardsFromCode; Fire frozen, see above). */
export function cardsFromCode(code) {
	const c = code.cards;
	const shot = (id) =>
		card(id, { dmg: c[id].damage_mult, mana: c[id].mana, cd: id === "fire" ? M45_FIRE_COOLDOWN : c[id].cooldown, speed: c[id].projectile_speed });
	return {
		basic: shot("basic"),
		fire: shot("fire"),
		water: shot("water"),
		wind: shot("wind"),
		earth: shot("earth"),
		life: card("life", { kind: "heal", mana: c.life.mana, cd: c.life.cooldown, heal: code.heal_amount }),
	};
}

/** V22 Earth (D-110): the same card numbers as the code (damage, mana, cooldown) delivered as a line of ground spikes. The
 *  "projectile speed" is the speed of the line front (spacing / interval), used only for the moving-target penalty. The
 *  historical cardsFromCode() keeps Earth as the flying projectile on purpose (M3/M4/M4.5 reports stay reproducible). */
export function earthSpikesCard(code) {
	const c = code.cards.earth;
	const sp = code.earth_spikes;
	return card("earth", {
		dmg: c.damage_mult,
		mana: c.mana,
		cd: c.cooldown,
		speed: sp.spacing / sp.interval,
		behavior: "spikes",
		spikes: { count: sp.count, spacing: sp.spacing, interval: sp.interval },
	});
}

/** M4 hypothesis cards. Free shots per the brief (§8); elemental identities per the brief (§8); variants marked. */
export function m4Cards(code) {
	const base = code.cards.basic.projectile_speed; // 207 = 180 x 1.15
	return {
		basic: card("basic", { dmg: 1, cd: 0.45, speed: base }),
		// Rajada = the original Tiro Duplo (2 projectiles per volley, card_config_basic_shoot_double): 0.5 is the
		// TOTAL of the volley (2 x 0.25), so the brief's "0.5 damage" is counted per cast, not per projectile.
		rajada: card("rajada", { dmg: 0.5, projectiles: 2, cd: 0.22, speed: base * 1.25 }),
		rajada_1p: card("rajada_1p", { dmg: 0.5, projectiles: 1, cd: 0.22, speed: base * 1.25 }),
		pesado: card("pesado", { dmg: 2, cd: 0.9, speed: 150 * 1.15 }),
		pesado_3: card("pesado_3", { dmg: 3, cd: 1.35, speed: 150 * 1.15 }),
		fire: card("fire", { dmg: 2.5, mana: 12, cd: 0.5, speed: base, burn: { dps: 0.5, duration: 2 } }),
		fire_plain: card("fire_plain", { dmg: 2.5, mana: 12, cd: 0.5, speed: base }),
		water: card("water", { dmg: 1.5, mana: 8, cd: 0.35, speed: 230, slow: { factor: 0.6, duration: 1.5 } }),
		wind: card("wind", { dmg: 2, mana: 15, cd: 0.75, speed: 345, behavior: "pierce" }),
		wind_lite: card("wind_lite", { dmg: 1.5, mana: 12, cd: 0.7, speed: 345, behavior: "pierce" }),
		earth_10: card("earth_10", { dmg: 3, mana: 10, cd: 1.1, speed: 172.5 }),
		earth_15: card("earth_15", { dmg: 3, mana: 15, cd: 1.1, speed: 172.5 }),
		earth_20: card("earth_20", { dmg: 3, mana: 20, cd: 1.1, speed: 172.5 }),
		// targeted area card (not a shot in game; the simulator treats the confirmed cast like an area shot)
		explosion: card("explosion", { dmg: 3, mana: 25, cd: 6, lock: 0.4, speed: 9999, behavior: "area", area: true }),
		life: card("life", { kind: "heal", mana: 25, cd: 8, heal: 3 }),
	};
}

/** The economy of the brief (§7) and the grid to compare around it. */
export const ECON_HYPOTHESIS = { maxMana: 30, regen: 1, killMana: 20, eliteMana: 35, bossMana: 0 };
export const ECON_GRID = {
	maxMana: [20, 30, 40],
	regen: [0.5, 1, 1.5, 2],
	killMana: [10, 15, 20, 25],
};

/** Vidinha models of the brief (§14). Amount/cost/cooldown variants keep the M3 reference 3 HP / 25 MP / 8 s. */
export const HEAL_MODELS = {
	"A ref (3/25/8 ilimitada)": { model: "A", amount: 3, mana: 25, cd: 8 },
	"A leve (1/15/8 ilimitada)": { model: "A", amount: 1, mana: 15, cd: 8 },
	"B (3/25/8, 3 usos/run)": { model: "B", amount: 3, mana: 25, cd: 8, uses: 3 },
	"B leve (1/15/8, 5 usos/run)": { model: "B", amount: 1, mana: 15, cd: 8, uses: 5 },
	"C (2/0/8, 1 carga +1/chave, máx 3)": { model: "C", amount: 2, mana: 0, cd: 8, charges: 1, perKey: 1, maxCharges: 3 },
	"C mana (1/10/8, 1 carga +1/chave, máx 3)": { model: "C", amount: 1, mana: 10, cd: 8, charges: 1, perKey: 1, maxCharges: 3 },
};

/** Permanent upgrade catalog (§10). Each LEVEL is its own unique card id: consumed once, never granted again. */
export const UPGRADES = [
	{ family: "vitalidade", stat: "hp", per: 1, levels: 4, base: 3, cap: 7, stacking: "aditivo (+1 coração)" },
	{ family: "expansao", stat: "maxMana", per: 10, levels: 5, base: 30, cap: 80, stacking: "aditivo (+10 MP = +1 esfera)" },
	{ family: "agilidade", stat: "speedPct", per: 5, levels: 2, base: 0, cap: 10, stacking: "aditivo sobre a base (+5% da base)" },
	{ family: "concentracao", stat: "regen", per: 0.5, levels: 2, base: 1, cap: 2, stacking: "aditivo, teto 2 MP/s" },
	{ family: "precisao", stat: "precisionPct", per: 10, levels: 2, base: 0, cap: 20, stacking: "aditivo sobre a base" },
	{ family: "dominio", stat: "cdPct", per: 5, levels: 2, base: 0, cap: 10, stacking: "aditivo sobre a base (nunca multiplicativo)" },
];

/** Where each unique upgrade card lives (proposal §16). `clear` = granted when the area is cleared (key taken). */
export const UPGRADE_PLACEMENT = {
	dungeon_2: ["vitalidade_1", "expansao_1"],
	dungeon_4: ["expansao_2", "agilidade_1"],
	dungeon_1: ["vitalidade_2", "concentracao_1"],
	dungeon_3: ["expansao_3", "precisao_1", "dominio_1"],
	main: ["vitalidade_3", "expansao_4", "agilidade_2"],
	boss: ["vitalidade_4", "concentracao_2", "expansao_5", "precisao_2", "dominio_2"],
};

/** Card pickups per area for the run simulation (proposal §16; first pickup of a card also unlocks it forever). */
export const CARD_PLACEMENT = {
	dungeon_2: ["life", "pesado"],
	dungeon_4: ["rajada", "water", "life"],
	dungeon_1: ["fire"],
	dungeon_3: ["earth", "life"],
	main: ["wind", "fire", "water", "earth", "explosion", "life"],
};

/** What one heart is worth (open decision O-1). The current HUD draws 1 heart per 3 HP (gui/healthBar/health_bar.gd),
 *  so "3 hearts" today = 9 HP. The brief's working hypothesis is "3 HP". Vitalidade adds one heart in both. */
export const HEART_MODES = { "1 coração = 1 PV": 1, "1 coração = 3 PV (HUD atual)": 3 };

/** Route assumption (audit §5: natural order by enemy mass). The real playtest route is NOT known. */
export const ROUTE = ["dungeon_2", "dungeon_4", "dungeon_1", "dungeon_3", "main"];

/** Simulated player profiles (§15). Skill is the SAME in all three: only the meta-progression differs. */
export const PROFILES = {
	iniciante: {
		stats: { hp: 3, speedPct: 0, precisionPct: 0, cdPct: 0 },
		econ: { maxMana: 30, regen: 1 },
		collection: ["basic"],
		upgrades: [],
	},
	intermediario: {
		stats: { hp: 5, speedPct: 5, precisionPct: 0, cdPct: 5 },
		econ: { maxMana: 50, regen: 1.5 },
		collection: ["basic", "rajada", "fire", "water", "life", "earth"],
		upgrades: ["vitalidade_1", "vitalidade_2", "expansao_1", "expansao_2", "concentracao_1", "agilidade_1", "dominio_1"],
	},
	avancado: {
		stats: { hp: 7, speedPct: 10, precisionPct: 20, cdPct: 10 },
		econ: { maxMana: 80, regen: 2 },
		collection: ["basic", "rajada", "pesado", "fire", "water", "wind", "earth", "explosion", "life"],
		upgrades: "all",
	},
};
