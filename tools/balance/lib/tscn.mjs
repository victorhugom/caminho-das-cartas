// Minimal READ-ONLY reader of Godot 4 text scenes (.tscn) and resources (.tres) for the balance tooling (M4.0b).
// It never writes scene files (project rule: scenes/resources are edited only through the Godot MCP tools).
import { readFileSync } from "node:fs";

/** Parses a .tscn/.tres text into { extResources: Map<id, {path,type}>, nodes: [{name,type,parent,instance,props}], resource: props } */
export function parseGodotText(text) {
	const extResources = new Map();
	const nodes = [];
	let resource = null;
	let current = null;
	for (const rawLine of text.split(/\r?\n/)) {
		const line = rawLine.trimEnd();
		const header = line.match(/^\[(\w+)(.*)\]$/);
		if (header) {
			const kind = header[1];
			const attrs = parseAttrs(header[2]);
			current = null;
			if (kind === "ext_resource") {
				extResources.set(attrs.id, { path: attrs.path, type: attrs.type });
			} else if (kind === "node") {
				current = {
					name: attrs.name,
					type: attrs.type ?? null,
					parent: attrs.parent ?? null,
					instance: attrs.instance ? extId(attrs.instance) : null,
					props: {},
				};
				nodes.push(current);
			} else if (kind === "resource") {
				resource = {};
				current = { props: resource };
			}
			continue;
		}
		if (!current) continue;
		const prop = line.match(/^([\w/]+) = (.*)$/);
		if (prop) current.props[prop[1]] = prop[2];
	}
	return { extResources, nodes, resource };
}

function parseAttrs(s) {
	const out = {};
	for (const m of s.matchAll(/(\w+)=("([^"]*)"|[^\s\]]+)/g)) out[m[1]] = m[3] ?? m[2];
	return out;
}

function extId(value) {
	const m = String(value).match(/ExtResource\("([^"]+)"\)/);
	return m ? m[1] : null;
}

export function parseVector2(value) {
	const m = value && String(value).match(/Vector2\(\s*([-\d.e]+),\s*([-\d.e]+)\s*\)/);
	return m ? { x: Number(m[1]), y: Number(m[2]) } : null;
}

export function readGodot(path) {
	return parseGodotText(readFileSync(path, "utf8"));
}

/** Node path as Godot prints it relative to the scene root ("." for the root). */
export function nodePath(node) {
	if (node.parent === null) return ".";
	return node.parent === "." ? node.name : `${node.parent}/${node.name}`;
}

/** Global (scene-root space) position of every node: sum of the positions along the parent chain.
 *  Rotation/scale of parents are NOT applied; nodes under a scaled/rotated parent are reported in `warnings`. */
export function globalPositions(scene) {
	const byPath = new Map();
	for (const n of scene.nodes) byPath.set(nodePath(n), n);
	const warnings = [];
	const cache = new Map();
	const pos = (path) => {
		if (cache.has(path)) return cache.get(path);
		const n = byPath.get(path);
		if (!n) return { x: 0, y: 0 };
		const own = parseVector2(n.props.position) ?? { x: 0, y: 0 };
		if (n.props.scale || n.props.rotation) warnings.push(`${path}: scale/rotation ignored`);
		const parent = n.parent === null ? null : n.parent === "." ? "." : n.parent;
		const base = parent === null || parent === "." ? { x: 0, y: 0 } : pos(parent);
		const result = { x: base.x + own.x, y: base.y + own.y };
		cache.set(path, result);
		return result;
	};
	const out = new Map();
	for (const n of scene.nodes) out.set(nodePath(n), pos(nodePath(n)));
	return { positions: out, warnings };
}
