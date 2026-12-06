// M4.0b — reads the REAL content of the levels (read-only) and writes tools/balance/data/levels.json:
// enemies (type, global position, instance overrides), encounter groups (single-linkage clusters), card pickups
// (config + item_id + mapping status), keys and locked interactables. Usage: node tools/balance/extract_levels.mjs
import { writeFileSync, mkdirSync, readFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";
import { readGodot, globalPositions, nodePath } from "./lib/tscn.mjs";

const here = dirname(fileURLToPath(import.meta.url));
const root = join(here, "..", "..");
const res = (p) => join(root, p.replace("res://", ""));

export const LEVELS = [
	{ id: "dungeon_2", file: "levels/dungeons/dungeon_2.tscn" },
	{ id: "dungeon_4", file: "levels/dungeons/dungeon_4.tscn" },
	{ id: "dungeon_1", file: "levels/dungeons/dungeon_1.tscn" },
	{ id: "dungeon_3", file: "levels/dungeons/dungeon_3.tscn" },
	{ id: "main", file: "levels/main.tscn" },
];
const ENEMY_SCENES = {
	"res://enemies/enemyEye.tscn": "eye",
	"res://enemies/enemyTriEye.tscn": "trieye",
	"res://enemies/VoidBoss.tscn": "boss",
};
/** Cluster distance (px): the default tracking distance of Eye/TriEye (audit §4). An assumption of the tool. */
export const GROUP_LINK_PX = 250;

function legacyMap() {
	const text = readFileSync(join(root, "player/abilities/ability_tuning.gd"), "utf8");
	const block = text.match(/const LEGACY_CARD_TO_ABILITY := \{([\s\S]*?)\n\}/);
	const map = {};
	for (const m of block[1].matchAll(/"([^"]+)":\s*&"(\w+)"/g)) map[m[1]] = m[2];
	return map;
}

function cluster(points, link) {
	const parent = points.map((_, i) => i);
	const find = (i) => (parent[i] === i ? i : (parent[i] = find(parent[i])));
	for (let i = 0; i < points.length; i++)
		for (let j = i + 1; j < points.length; j++) {
			const dx = points[i].x - points[j].x;
			const dy = points[i].y - points[j].y;
			if (dx * dx + dy * dy <= link * link) parent[find(i)] = find(j);
		}
	const groups = new Map();
	points.forEach((p, i) => {
		const r = find(i);
		if (!groups.has(r)) groups.set(r, []);
		groups.get(r).push(p);
	});
	return [...groups.values()];
}

export function extractLevel(level, legacy) {
	const scene = readGodot(join(root, level.file));
	const { positions, warnings } = globalPositions(scene);
	const enemies = [];
	const pickups = [];
	const keys = [];
	const locks = [];
	for (const n of scene.nodes) {
		const ext = n.instance ? scene.extResources.get(n.instance) : null;
		const path = nodePath(n);
		const p = positions.get(path);
		if (ext && ENEMY_SCENES[ext.path]) {
			const overrides = { ...n.props };
			delete overrides.position;
			enemies.push({ type: ENEMY_SCENES[ext.path], node: path, x: p.x, y: p.y, overrides });
		} else if (ext && ext.path.endsWith("pickableCard.tscn")) {
			const cfgRes = scene.extResources.get((n.props.card_config ?? "").match(/"([^"]+)"/)?.[1]);
			const cfg = cfgRes?.path ?? null;
			pickups.push({
				node: path,
				item_id: (n.props.item_id ?? "").replaceAll('"', ""),
				card_config: cfg,
				ability: cfg ? legacy[cfg] ?? null : null,
				x: p.x,
				y: p.y,
			});
		} else if (ext && ext.path.endsWith("pickableGoldKey.tscn")) {
			keys.push({ node: path, item_id: (n.props.item_id ?? "").replaceAll('"', ""), x: p.x, y: p.y });
		}
		if (n.props.required_item_type !== undefined) locks.push({ node: path, required_item_type: n.props.required_item_type });
	}
	// entry point of the scene: PlayerSpawn (hub) or DungeonStart (dungeons). Groups are ordered by distance from it
	// (the simulator meets the closest groups first; the real route inside a scene is NOT known).
	const startNode = scene.nodes.find((n) => n.name === "PlayerSpawn") ?? scene.nodes.find((n) => n.name === "DungeonStart");
	const start = startNode ? positions.get(nodePath(startNode)) : { x: 0, y: 0 };
	const commons = enemies.filter((e) => e.type !== "boss");
	const groups = cluster(commons, GROUP_LINK_PX).map((g) => {
		const cx = g.reduce((a, e) => a + e.x, 0) / g.length;
		const cy = g.reduce((a, e) => a + e.y, 0) / g.length;
		return {
			size: g.length,
			eye: g.filter((e) => e.type === "eye").length,
			trieye: g.filter((e) => e.type === "trieye").length,
			distance_from_start: Math.round(Math.hypot(cx - start.x, cy - start.y)),
		};
	});
	groups.sort((a, b) => a.distance_from_start - b.distance_from_start);
	return {
		id: level.id,
		file: level.file,
		start: startNode ? { node: nodePath(startNode), ...start } : null,
		counts: {
			eye: enemies.filter((e) => e.type === "eye").length,
			trieye: enemies.filter((e) => e.type === "trieye").length,
			boss: enemies.filter((e) => e.type === "boss").length,
		},
		groups,
		pickups,
		keys,
		locks,
		enemies,
		warnings,
	};
}

export function extractAll() {
	const legacy = legacyMap();
	return {
		source: "read from the .tscn text of the repository (read-only)",
		group_link_px: GROUP_LINK_PX,
		legacy_card_to_ability: legacy,
		levels: LEVELS.map((l) => extractLevel(l, legacy)),
	};
}

if (process.argv[1] && fileURLToPath(import.meta.url) === process.argv[1]) {
	const data = extractAll();
	mkdirSync(join(here, "data"), { recursive: true });
	writeFileSync(join(here, "data", "levels.json"), JSON.stringify(data, null, "\t") + "\n");
	for (const l of data.levels) {
		const unm = l.pickups.filter((p) => !p.ability).map((p) => p.card_config?.split("/").pop());
		console.log(
			`${l.id}: eye ${l.counts.eye}, trieye ${l.counts.trieye}, boss ${l.counts.boss}; groups ${l.groups
				.map((g) => g.size)
				.join(",")}; pickups ${l.pickups.length} (unmapped: ${unm.join(", ") || "-"}); keys ${l.keys.length}; locks ${l.locks.length}`,
		);
		if (l.warnings.length) console.log("  warnings:", l.warnings.length);
	}
}
