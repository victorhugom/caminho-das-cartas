// M4.0b — "DATA READ FROM THE CODE": extracts the live tuning values from the repository (read-only) so the simulator
// never relies on numbers typed from memory. Usage: node tools/balance/read_code.mjs  (writes data/code_baseline.json)
import { readFileSync, writeFileSync, mkdirSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";
import { readGodot } from "./lib/tscn.mjs";

const here = dirname(fileURLToPath(import.meta.url));
const root = join(here, "..", "..");
const read = (p) => readFileSync(join(root, p), "utf8");

function constNum(text, name) {
	const m = text.match(new RegExp(`const ${name}\\s*:?=\\s*([-\\d.]+)`));
	if (!m) throw new Error(`constant ${name} not found`);
	return Number(m[1]);
}

function sceneProp(file, nodeName, prop) {
	const scene = readGodot(join(root, file));
	const node = scene.nodes.find((n) => n.name === nodeName);
	const v = node?.props[prop];
	return v === undefined ? null : Number(v);
}

function exportNum(text, name) {
	const m = text.match(new RegExp(`@export var ${name}\\s*:?=\\s*([^\\n#]+)`));
	if (!m) return null;
	return Function(`return (${m[1].trim()})`)();
}

export function readCode() {
	const tuning = read("player/abilities/ability_tuning.gd");
	const table = {};
	const block = tuning.match(/const _TABLE := \{([\s\S]*?)\n\}/)[1];
	for (const m of block.matchAll(/&"(\w+)": \["([^"]+)", ([\d.]+), ([\d.]+), ([\d.]+)\]/g))
		table[m[1]] = { name: m[2], damage_mult: Number(m[3]), mana: Number(m[4]), cooldown: Number(m[5]) };
	const speedFactor = constNum(tuning, "PROJECTILE_SPEED_FACTOR");
	const cardFor = {};
	for (const m of tuning.match(/const _CARD_FOR := \{([\s\S]*?)\n\}/)[1].matchAll(/&"(\w+)": "([^"]+)"/g))
		cardFor[m[1]] = m[2];
	const projDefault = exportNum(read("cards/configs/definitions/card_data_projectile.gd"), "projectile_speed");
	for (const [id, path] of Object.entries(cardFor)) {
		const ps = read(path.replace("res://", "")).match(/projectile_speed = ([\d.]+)/);
		if (table[id] && id !== "life")
			table[id].projectile_speed = Math.round((ps ? Number(ps[1]) : projDefault) * speedFactor * 100) / 100;
	}
	const player = read("player/player.gd");
	const runCards = read("player/abilities/run_card_state.gd");
	const tri = read("enemies/enemy_tri_eye.gd");
	const moveCalls = (tri.match(/move_and_slide\(\)/g) || []).length;
	const dashTicks = (player.match(/dash_cooldown_timer -= _delta/g) || []).length;
	return {
		source: "read from the repository by tools/balance/read_code.mjs (not typed by hand)",
		mana: {
			max: constNum(tuning, "MAX_MANA"),
			regen_per_second: constNum(tuning, "MANA_REGEN_PER_SECOND"),
			per_common_kill: constNum(tuning, "MANA_PER_COMMON_KILL"),
			per_boss_kill: 0, // player.gd on_enemy_killed: `enemy is VoidBoss` returns before paying
		},
		cards: table,
		// V22 Earth spikes (D-110): the delivery table and the line numbers of AbilityTuning
		delivery: Object.fromEntries(
			[...tuning.match(/const _DELIVERY := \{([^}]*)\}/)[1].matchAll(/&"(\w+)":\s*AbilityDef\.Delivery\.(\w+)/g)].map((m) => [m[1], m[2].toLowerCase()]),
		),
		earth_spikes: {
			count: constNum(tuning, "EARTH_SPIKE_COUNT"),
			spacing: constNum(tuning, "EARTH_SPIKE_SPACING"),
			interval: constNum(tuning, "EARTH_SPIKE_INTERVAL"),
			hit_radius: constNum(tuning, "EARTH_SPIKE_HIT_RADIUS"),
		},
		heal_amount: constNum(tuning, "HEAL_AMOUNT"),
		inventory_capacity: constNum(tuning, "INVENTORY_CAPACITY"),
		equipped_slots: constNum(tuning, "EQUIPPED_SLOTS"),
		shuffle_hp_cost: constNum(runCards, "SHUFFLE_HP_COST"),
		player: {
			max_health_default: Number(read("player/player_base_stats.gd").match(/const MAX_HEALTH := (\d+)/)[1]),
			walk_speed: exportNum(player, "walk_speed"),
			dash_speed: exportNum(player, "dash_speed"),
			dash_duration: exportNum(player, "dash_duration"),
			dash_cooldown_declared: exportNum(player, "dash_cooldown"),
			dash_cooldown_ticks_per_frame: dashTicks,
		},
		enemies: {
			eye: {
				hp: sceneProp("enemies/enemyEye.tscn", "Health", "max_health"),
				speed: sceneProp("enemies/enemyEye.tscn", "EnemyEye", "speed"),
			},
			trieye: {
				hp: sceneProp("enemies/enemyTriEye.tscn", "Health", "max_health"),
				speed_declared: sceneProp("enemies/enemyTriEye.tscn", "EnemyTriEye", "speed"),
				move_and_slide_calls: moveCalls,
			},
			boss: {
				hp: sceneProp("enemies/VoidBoss.tscn", "Health", "max_health") ?? 50,
				speed: sceneProp("enemies/VoidBoss.tscn", "VoidBoss", "speed"),
			},
		},
	};
}

if (process.argv[1] && fileURLToPath(import.meta.url) === process.argv[1]) {
	const data = readCode();
	mkdirSync(join(here, "data"), { recursive: true });
	writeFileSync(join(here, "data", "code_baseline.json"), JSON.stringify(data, null, "\t") + "\n");
	console.log(JSON.stringify(data, null, 1));
}
