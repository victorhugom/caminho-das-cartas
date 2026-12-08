// V22 Sprint 01-C — Earth as ground spikes (D-110) in the balance simulator.
// Compares the card the code had until M4.5 (Earth = flying projectile, historical reports unchanged) with the V22 card
// (Earth = line of 5 spikes, 32 px apart, 0.08 s apart, stopped by walls, damage once per enemy). Same damage / mana /
// cooldown (read from the repository). Writes docs/demo-1.0/v22-integration/earth-spikes-balance.md.
// Usage: node tools/balance/run_earth_spikes.mjs [--seeds N] [--quick]   (quick prints instead of writing)
// Labels: [CÓDIGO] read from the repo · [ANALÍTICO] exact formula of the model · [SIMULADO] Monte Carlo, seeded.
// NOTHING here is a measurement of real play; the spike assumptions (reach/wall/extra) are placeholders for the playtest.
import { writeFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";
import { readCode } from "./read_code.mjs";
import { extractAll } from "./extract_levels.mjs";
import { rng, ASSUMPTIONS, A, hitChance, makePlayer, fight, rest, summarize } from "./lib/sim.mjs";
import { simulateRun, newProfile } from "./lib/run.mjs";
import * as H from "./data/m4_hypotheses.mjs";

const here = dirname(fileURLToPath(import.meta.url));
const root = join(here, "..", "..");
const args = process.argv.slice(2);
const quick = args.includes("--quick");
const SEEDS = Number(args[args.indexOf("--seeds") + 1]) || (quick ? 40 : 300);
export const VERSION = "v22-earth-spikes-sim-1";

const f = (x, d = 2) => (Number.isFinite(x) ? x.toFixed(d).replace(".", ",") : "—");
const pct = (x, d = 0) => (Number.isFinite(x) ? (100 * x).toFixed(d).replace(".", ",") + " %" : "—");
const table = (head, rows) =>
	[`| ${head.join(" | ")} |`, `|${head.map(() => "---").join("|")}|`, ...rows.map((r) => `| ${r.join(" | ")} |`)].join("\n");
const withAssumption = (key, value, fn) => {
	const old = ASSUMPTIONS[key].value;
	ASSUMPTIONS[key].value = value;
	try {
		return fn();
	} finally {
		ASSUMPTIONS[key].value = old;
	}
};

export function runAll() {
	const code = readCode();
	const levels = extractAll().levels;
	const proj = H.cardsFromCode(code); // M3..M4.5 cards: Earth = flying projectile (historical model)
	const spk = { ...proj, earth: H.earthSpikesCard(code) }; // V22: Earth = ground spikes
	const real = { maxMana: code.mana.max, regen: code.mana.regen_per_second, killMana: code.mana.per_common_kill, eliteMana: 0, bossMana: code.mana.per_boss_kill };
	const sp = code.earth_spikes;
	const reach = sp.count * sp.spacing;
	const MODELS = [
		["projétil (até o M4.5)", proj],
		["espigões (V22)", spk],
	];
	const md = [];
	md.push(`# V22 — Terra V04 no simulador de balanceamento (gerado)`);
	md.push(
		`> **Arquivo gerado** por \`node tools/balance/run_earth_spikes.mjs\` (versão \`${VERSION}\`, ${SEEDS} sementes por cenário). Não editar à mão.\n` +
			`> Os relatórios históricos (\`simulation-m4-0b.md\`, \`simulation-m4-5.md\`) **não foram alterados**: lá a Terra continua sendo projétil, porque era a regra do jogo naquela data. \`cardsFromCode()\` mantém esse modelo; a Terra de espigões entra por \`earthSpikesCard()\`.\n` +
			`> **[CÓDIGO]** lido do repositório · **[ANALÍTICO]** fórmula exata do modelo · **[SIMULADO]** Monte Carlo com as premissas de \`lib/sim.mjs\`. **Nada aqui é medição de jogo real.**`,
	);
	// ------------------------------------------------------------ 1
	md.push(`## 1. [CÓDIGO] O que o jogo tem hoje`);
	md.push(
		table(
			["Parâmetro", "Valor", "Origem"],
			[
				["Dano / custo / recarga", `${code.cards.earth.damage_mult} / ${code.cards.earth.mana} MP / ${code.cards.earth.cooldown} s`, "AbilityTuning._TABLE (inalterados pela V22)"],
				["Entrega da Terra", code.delivery.earth ?? "projectile", "AbilityTuning._DELIVERY"],
				["Espigões · espaçamento · intervalo", `${sp.count} · ${sp.spacing} px · ${sp.interval} s`, "AbilityTuning.EARTH_SPIKE_*"],
				["Alcance nominal da linha", `${reach} px (a partir da carta orbital)`, "contagem × espaçamento"],
				["Tempo para a linha completa", `${f(sp.interval * (sp.count - 1), 2)} s (último espigão) + animação`, "intervalo × (contagem − 1)"],
				["Raio de acerto / área final", `${sp.hit_radius} px / 32 px`, "EARTH_SPIKE_HIT_RADIUS (provisório) / AbilityDef.area_radius"],
				["Velocidade do projétil antigo", `${code.cards.earth.projectile_speed} px/s`, "card_config_earth_shoot.tres × PROJECTILE_SPEED_FACTOR"],
			],
		),
	);
	// ------------------------------------------------------------ 2
	md.push(`## 2. [ANALÍTICO] Um lançamento contra um alvo`);
	md.push(
		`Chance de acertar o alvo mirado = \`acerto × (1 − 0,35 × velocidade do alvo / velocidade da frente)\`; para espigões a frente avança ${sp.spacing / sp.interval} px/s e ainda se multiplica por **alcance** (${pct(A("spikes_reach_chance"))}) e por **sem parede no caminho** (${pct(1 - A("spikes_wall_cut_chance"))}). O projétil antigo não tem limite de alcance neste modelo.`,
	);
	const rowsA = [];
	for (const [name, speed] of [["Eye (32 px/s)", 32], ["TriEye (128 px/s)", 128]]) {
		const pp = hitChance(proj.earth, speed, A("accuracy"));
		const ps = hitChance(spk.earth, speed, A("accuracy")) * A("spikes_reach_chance") * (1 - A("spikes_wall_cut_chance"));
		rowsA.push([name, pct(pp, 1), pct(ps, 1), `${f(80 / code.cards.earth.projectile_speed, 2)}–${f(reach / code.cards.earth.projectile_speed, 2)} s`, `${f(sp.interval, 2)}–${f(sp.interval * sp.count, 2)} s`]);
	}
	md.push(table(["Alvo", "Acerto projétil", "Acerto espigões", "Tempo até o dano (projétil, 80–160 px)", "Tempo até o dano (espigões)"], rowsA));
	md.push(
		`Leitura: o espigão é **mais rápido** para causar o dano (0,08–0,40 s contra 0,46–0,93 s de voo) e a frente rápida penaliza menos os alvos em movimento, mas só vale dentro de ${reach} px e é cortado por parede; o saldo depende da premissa de alcance (§5).`,
	);
	// ------------------------------------------------------------ 3
	md.push(`## 3. [SIMULADO] Fila de 20 Eyes (jogador imortal, barra cheia, Terra + Básico)`);
	const stream = [];
	for (const acc of [0.5, 0.75, 1.0])
		for (const [mname, cards] of MODELS) {
			const outs = [];
			for (let s = 0; s < SEEDS; s++) {
				const r = rng(41000 + s);
				const p = makePlayer({ econ: real, stats: { hp: 999 }, hand: [cards.earth, cards.basic], accuracy: acc });
				let t = 0;
				for (let i = 0; i < 20; i++) {
					t += fight(p, { eye: 1 }, r, { weave: false }).time;
					rest(p, 1.5);
					t += 1.5;
				}
				outs.push({ t, paid: p.log.paidShots / Math.max(1, p.log.shots), spent: p.log.manaSpent, kills: p.log.manaKills });
			}
			const m = (k) => summarize(outs.map((o) => o[k])).mean;
			stream.push([pct(acc), mname, f(m("t"), 0) + " s", pct(m("paid")), f(m("spent"), 0), f(m("kills"), 0)]);
		}
	md.push(table(["Acerto", "Terra", "Tempo p/ 20 Eyes", "Tiros pagos", "MP gastos", "MP vindos de abates"], stream));
	// ------------------------------------------------------------ 4
	md.push(`## 4. [SIMULADO] Grupos (jogador imortal, mão Terra + Básico, acerto ${A("accuracy")}) — múltiplos alvos`);
	const groups = [["4 Eyes", { eye: 4 }], ["2 Eyes + 2 TriEyes", { eye: 2, trieye: 2 }], ["4 TriEyes", { trieye: 4 }]];
	const rowsG = [];
	for (const [gname, g] of groups)
		for (const [mname, cards] of MODELS) {
			const outs = [];
			for (let s = 0; s < SEEDS; s++) {
				const r = rng(52000 + s);
				const p = makePlayer({ econ: real, stats: { hp: 999 }, hand: [cards.earth, cards.basic] });
				const res = fight(p, g, r, { weave: true });
				outs.push({ t: res.time, shots: p.log.shots, paid: p.log.paidShots });
			}
			const m = (k) => summarize(outs.map((o) => o[k])).mean;
			rowsG.push([gname, mname, f(m("t"), 1) + " s", f(m("shots"), 1), f(m("paid"), 1)]);
		}
	md.push(table(["Grupo", "Terra", "Tempo p/ vencer", "Tiros", "Tiros pagos (Terra)"], rowsG));
	// ------------------------------------------------------------ 5
	md.push(`## 5. [SIMULADO] Sensibilidade à premissa de alcance (fila de 20 Eyes, acerto ${A("accuracy")})`);
	md.push(`A única premissa nova que muda o resultado de forma relevante é **com que frequência o alvo está a menos de ${reach} px** quando a carta é usada. Só o playtest responde; a tabela mostra o intervalo.`);
	const rowsS = [];
	const baseProj = (() => {
		const outs = [];
		for (let s = 0; s < SEEDS; s++) {
			const r = rng(41000 + s);
			const p = makePlayer({ econ: real, stats: { hp: 999 }, hand: [proj.earth, proj.basic] });
			let t = 0;
			for (let i = 0; i < 20; i++) {
				t += fight(p, { eye: 1 }, r, { weave: false }).time;
				rest(p, 1.5);
				t += 1.5;
			}
			outs.push(t);
		}
		return summarize(outs).mean;
	})();
	rowsS.push(["(referência) projétil", "—", f(baseProj, 0) + " s", "—"]);
	for (const rc of [1.0, 0.8, 0.6, 0.4, 0.2])
		withAssumption("spikes_reach_chance", rc, () => {
			const outs = [];
			for (let s = 0; s < SEEDS; s++) {
				const r = rng(41000 + s);
				const p = makePlayer({ econ: real, stats: { hp: 999 }, hand: [spk.earth, spk.basic] });
				let t = 0;
				for (let i = 0; i < 20; i++) {
					t += fight(p, { eye: 1 }, r, { weave: false }).time;
					rest(p, 1.5);
					t += 1.5;
				}
				outs.push({ t, paid: p.log.paidShots / Math.max(1, p.log.shots) });
			}
			const t = summarize(outs.map((o) => o.t)).mean;
			rowsS.push(["espigões", pct(rc), f(t, 0) + " s", pct(summarize(outs.map((o) => o.paid)).mean)]);
		});
	md.push(table(["Terra", "Alvo dentro dos 160 px", "Tempo p/ 20 Eyes", "Tiros pagos"], rowsS));
	// ------------------------------------------------------------ 6
	md.push(`## 6. [SIMULADO] Partida inteira (mão Terra + Básico + Vidinha, economia real, sem upgrades)`);
	const rowsR = [];
	for (const hz of [1, 0.5])
		for (const [mname, cards] of MODELS) {
			ASSUMPTIONS.hazard_scale.value = hz;
			let v = 0;
			let areas = 0;
			let hp = 0;
			for (let s = 0; s < SEEDS; s++) {
				const profile = newProfile("x", { collection: ["basic", "fire", "water", "wind", "earth", "life"], upgrades: [] });
				const ctx = { cards, econ: real, healModel: H.HEAL_MODELS["A ref (3/25/8 ilimitada)"], levels, opts: { hand: ["basic", "earth", "life"].map((id) => cards[id]), heartHp: 3 } };
				const res = simulateRun(profile, ctx, rng(30000 + s));
				v += res.victory ? 1 : 0;
				areas += res.cleared.length;
				hp += res.log.hpLost;
			}
			ASSUMPTIONS.hazard_scale.value = 1;
			rowsR.push([f(hz, 1), mname, pct(v / SEEDS), f(areas / SEEDS, 1), f(hp / SEEDS, 1)]);
		}
	md.push(table(["Perigo", "Terra", "Vitória", "Áreas vencidas (de 10)", "PV perdidos"], rowsR));
	// ------------------------------------------------------------ 7
	md.push(`## 7. Premissas e limites`);
	md.push(
		[
			`* Premissas novas (só para cartas "spikes"; as demais cartas **não** as leem e seus resultados não mudam — o relatório do M4.5 foi regerado e saiu idêntico): alcance ${A("spikes_reach_chance")}, parede ${A("spikes_wall_cut_chance")}, alvos extras ${A("spikes_extra_chance")}. Cada uma com o motivo em \`lib/sim.mjs\`.`,
			`* **Alcance:** o modelo não tem distâncias; "alvo dentro de ${reach} px" é uma probabilidade, não geometria. **Parede:** idem (probabilidade de parede entre conjurador e alvo).`,
			`* **Intervalo:** o dano de cada alvo chega ${f(sp.interval, 2)} s × k depois do uso (k = 1..${sp.count}, uniforme), uma vez por alvo por lançamento; a mana é paga no uso, acertando ou não.`,
			`* **Múltiplos alvos:** cada outro inimigo engajado entra na linha/explosão com chance ${A("spikes_extra_chance")} (igual à do tiro perfurante, por equivalência assumida) e leva o dano **uma vez**.`,
			`* O raio de acerto de ${sp.hit_radius} px é provisório e não aparece no modelo (já está absorvido no "acerto"). Mudá-lo no jogo não muda este relatório.`,
			`* Não modela a mira, o deslocamento do jogador nem a profundidade; não substitui o playtest.`,
		].join("\n"),
	);
	return md.join("\n\n") + "\n";
}

if (process.argv[1] && fileURLToPath(import.meta.url) === process.argv[1]) {
	const t0 = Date.now();
	const md = runAll();
	if (quick) console.log(md);
	else {
		writeFileSync(join(root, "docs", "demo-1.0", "v22-integration", "earth-spikes-balance.md"), md);
		console.log(`written (${((Date.now() - t0) / 1000).toFixed(0)} s)`);
	}
}
