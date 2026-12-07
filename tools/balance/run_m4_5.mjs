// M4.5 — simulation of the NEW mana economy (30 MP, 1 MP/s, +20 per common kill, boss 0) with the REAL M3 cards,
// with and without the batch-1 permanent upgrades. Writes docs/demo-1.0/m4-balance-progression/simulation-m4-5.md.
// Usage: node tools/balance/run_m4_5.mjs [--seeds N] [--quick]
// Everything here is [CODE] (read from the repository), [ANALYTIC] (exact formula) or [SIMULATED] (Monte Carlo with the
// assumptions of lib/sim.mjs). NOTHING here is a measurement of real play: the real numbers come from the playtest
// telemetry (see the playtest instructions) and are reported separately.
import { writeFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";
import { readCode } from "./read_code.mjs";
import { extractAll } from "./extract_levels.mjs";
import { rng, ASSUMPTIONS, A, analyticCard, hitChance, makePlayer, fight, rest, summarize } from "./lib/sim.mjs";
import { simulateRun, newProfile } from "./lib/run.mjs";
import * as H from "./data/m4_hypotheses.mjs";

const here = dirname(fileURLToPath(import.meta.url));
const root = join(here, "..", "..");
const args = process.argv.slice(2);
const quick = args.includes("--quick");
const SEEDS = Number(args[args.indexOf("--seeds") + 1]) || (quick ? 40 : 300);
export const VERSION = "m4.5-sim-1";

const f = (x, d = 2) => (x === Infinity ? "∞" : Number.isFinite(x) ? x.toFixed(d).replace(".", ",") : "—");
const pct = (x, d = 0) => (Number.isFinite(x) ? (100 * x).toFixed(d).replace(".", ",") + " %" : "—");
const table = (head, rows) =>
	[`| ${head.join(" | ")} |`, `|${head.map(() => "---").join("|")}|`, ...rows.map((r) => `| ${r.join(" | ")} |`)].join("\n");

/** Batch 1 of permanent upgrades, in the simulator's ids (Vitalidade 1, Expansão 1, Agilidade 1). */
const BATCH1 = { collection: ["basic", "fire", "water", "wind", "earth", "life"], upgrades: ["vitalidade_1", "expansao_1", "agilidade_1"] };
const NONE = { collection: ["basic", "fire", "water", "wind", "earth", "life"], upgrades: [] };
const HEAL_REAL = H.HEAL_MODELS["A ref (3/25/8 ilimitada)"]; // the code's Vidinha: unlimited, 3 HP, 25 MP, 8 s
const HANDS = {
	"Fogo + Vidinha": ["basic", "fire", "life"],
	"Terra + Vidinha": ["basic", "earth", "life"],
	"Água + Vento": ["basic", "water", "wind"],
	"Fogo + Água": ["basic", "fire", "water"],
	"só Básico + Vidinha": ["basic", "life", "life"],
};

function batch(ctx, profileKit, seeds, hazard) {
	ASSUMPTIONS.hazard_scale.value = hazard;
	const acc = { v: 0, areas: 0, healed: 0, kills: 0, regen: 0, waste: 0, time: 0, hpLost: 0, spent: 0, shots: 0, hits: 0, paid: 0 };
	const deaths = {};
	for (let s = 0; s < seeds; s++) {
		const profile = newProfile("x", profileKit);
		const res = simulateRun(profile, ctx, rng(30000 + s));
		acc.v += res.victory ? 1 : 0;
		acc.areas += res.cleared.length;
		for (const k of ["healed", "hpLost"]) acc[k] += res.log[k];
		acc.kills += res.log.manaKills;
		acc.regen += res.log.manaRegen;
		acc.waste += res.log.manaWasted;
		acc.spent += res.log.manaSpent;
		acc.shots += res.log.shots;
		acc.hits += res.log.hits;
		acc.paid += res.log.paidShots;
		acc.time += res.time;
		if (res.diedIn) deaths[res.diedIn] = (deaths[res.diedIn] ?? 0) + 1;
	}
	ASSUMPTIONS.hazard_scale.value = 1;
	const top = Object.entries(deaths).sort((a, b) => b[1] - a[1])[0];
	const income = acc.kills + acc.regen;
	return {
		victory: acc.v / seeds,
		areas: acc.areas / seeds,
		hpLost: acc.hpLost / seeds,
		healed: acc.healed / seeds,
		killShare: acc.kills / Math.max(1e-9, income),
		waste: acc.waste / Math.max(1e-9, income + acc.waste),
		paidShare: acc.paid / Math.max(1, acc.shots),
		accuracy: acc.hits / Math.max(1, acc.shots),
		minutes: acc.time / seeds / 60,
		topDeath: top ? `${top[0]} (${Math.round((100 * top[1]) / seeds)} %)` : "—",
	};
}

export function runAll() {
	const code = readCode();
	const levels = extractAll().levels;
	const m3 = H.cardsFromCode(code); // the M3 cards exactly as the game has them (damage/cost/cooldown unchanged)
	const real = { maxMana: code.mana.max, regen: code.mana.regen_per_second, killMana: code.mana.per_common_kill, eliteMana: 0, bossMana: code.mana.per_boss_kill };
	const old = { maxMana: 100, regen: 8, killMana: 5, eliteMana: 0, bossMana: 0 }; // M3 economy, reference only
	const md = [];
	md.push(`# M4.5 — Simulação da nova economia de mana (gerado)`);
	md.push(
		`> **Arquivo gerado** por \`node tools/balance/run_m4_5.mjs\` (versão \`${VERSION}\`, ${SEEDS} sementes por cenário). Não editar à mão.\n` +
			`> **[CÓDIGO]** lido do repositório · **[ANALÍTICO]** fórmula exata · **[SIMULADO]** Monte Carlo com as premissas de \`lib/sim.mjs\` (acerto médio ${A("accuracy")}, perigo calibrado, ver \`simulation-m4-0b.md\` §2).\n` +
			`> **Nada deste arquivo é medição de jogo real.** A medição vem da telemetria do playtest (\`user://telemetry\`), relatada à parte. Os danos e recargas das cartas são os do M3, sem alteração.`,
	);
	// ------------------------------------------------------------ 1
	md.push(`## 1. [CÓDIGO] Economia lida do repositório`);
	md.push(
		table(
			["Parâmetro", "Valor", "Origem"],
			[
				["Mana máxima inicial", `${code.mana.max} MP`, "AbilityTuning.MAX_MANA (= PlayerBaseStats.max_mana)"],
				["Regeneração natural", `${code.mana.regen_per_second} MP/s`, "AbilityTuning.MANA_REGEN_PER_SECOND (relógio do jogo)"],
				["Abate comum", `+${code.mana.per_common_kill} MP`, "AbilityTuning.MANA_PER_COMMON_KILL"],
				["Abate do chefe", `+${code.mana.per_boss_kill} MP`, "AbilityTuning.MANA_PER_BOSS_KILL (decisão aberta)"],
				["Expansão Arcana", "+10 MP máx. e +10 MP", "UpgradeCatalog (derivado do perfil, não da base)"],
				["Orbe de mana", "+10 MP, 1×/run, não aumenta o máximo", "AbilityTuning.MANA_ORB_AMOUNT"],
			],
		),
	);
	md.push(
		`Não existe categoria de elite no jogo (Eye, TriEye e chefe): nenhuma recompensa de elite foi criada. O TriEye (${code.enemies.trieye.hp} PV) paga o mesmo que o Eye (${code.enemies.eye.hp} PV); a seção 3 mostra o quanto ele custa a mais em tiros.`,
	);
	// ------------------------------------------------------------ 2
	md.push(`## 2. [ANALÍTICO] Cada carta com a economia nova (${real.maxMana} MP, ${real.regen}/s, +${real.killMana} por abate)`);
	const shots = Object.values(m3).filter((c) => c.kind === "shot" && c.mana > 0);
	const rows = shots.map((c) => {
		const a = analyticCard(c, { hp: code.enemies.eye.hp, regen: real.regen, killMana: real.killMana, maxMana: real.maxMana });
		const pEye = hitChance(c, 32, A("accuracy"));
		const pTri = hitChance(c, A("trieye_effective_speed"), A("accuracy"));
		const casts = Math.floor(real.maxMana / c.mana + 1e-9);
		const casts40 = Math.floor((real.maxMana + 10) / c.mana + 1e-9);
		const costPerEye = (a.shots_to_kill * c.mana) / pEye; // expected MP spent to kill an Eye with misses
		return [
			c.id, f(c.mana, 0), f(c.cd), `${casts} / ${casts40}`, f(a.dps_sustained_regen_only), a.shots_to_kill,
			f(costPerEye, 1), f(real.killMana - costPerEye, 1), f(((a.shots_to_kill * c.mana) / pTri) , 1),
		];
	});
	md.push(
		table(
			["Carta", "Custo", "Recarga (s)", "Tiros da barra cheia (30 / 40 MP)", "DPS só com regen", "Tiros p/ Eye", "MP gastos por Eye (com erros)", "Saldo de MP por Eye abatido", "MP gastos por TriEye"],
			rows,
		),
	);
	md.push(
		`Leitura: o saldo por abate é **+20 − gasto**. Com acerto médio de ${pct(A("accuracy"))}, ${rows.filter((r) => Number(r[7].replace(",", ".")) > 0).map((r) => r[0]).join(", ") || "nenhuma carta"} devolve${rows.filter((r) => Number(r[7].replace(",", ".")) > 0).length > 1 ? "m" : ""} mais mana do que gasta para abater um Eye; as demais dependem da regeneração (1 MP/s, muito lenta: a Terra sozinha leva 10 s para repor um tiro). O Básico é gratuito e continua sendo o motor do abate.`,
	);
	// ------------------------------------------------------------ 3
	md.push(`## 3. [SIMULADO] Partida inteira (rota completa, ${SEEDS} sementes), economia nova × economia do M3`);
	md.push(
		`Mãos (Vidinha ilimitada como no código). "Lote 1" = Vitalidade (+1 coração), Expansão Arcana (+10 MP) e Agilidade (+5 % andando) já consumidas. Perigo 1,0 = jogador médio, 0,5 = cauteloso.`,
	);
	const results = {};
	for (const hz of [1, 0.5]) {
		md.push(`### Perigo ${f(hz, 1)}`);
		const rowsRun = [];
		for (const [hname, ids] of Object.entries(HANDS)) {
			const hand = ids.map((id) => m3[id]);
			for (const [econName, econ, kit] of [
				["M3 (100/8/+5)", old, NONE],
				["nova, sem upgrades", real, NONE],
				["nova, lote 1", real, BATCH1],
			]) {
				const ctx = { cards: m3, econ, healModel: HEAL_REAL, levels, opts: { hand, heartHp: 3, ...(econ === old ? { baseStats: { maxMana: 100, regen: 8 } } : {}) } };
				const r = batch(ctx, kit, SEEDS, hz);
				results[`${hz}|${hname}|${econName}`] = r;
				rowsRun.push([hname, econName, pct(r.victory), f(r.areas, 1), f(r.hpLost, 1), pct(r.killShare), pct(r.waste), pct(r.paidShare), f(r.minutes, 1), r.topDeath]);
			}
		}
		md.push(table(["Mão", "Economia", "Vitória", "Áreas", "PV perdidos", "Mana vinda de abates", "Mana desperdiçada (cheia)", "Tiros pagos", "Min", "Morte mais comum"], rowsRun));
	}
	// ------------------------------------------------------------ 4
	md.push(`## 4. [SIMULADO] Perguntas específicas do brief`);
	// 4.1 Earth sustainability on a stream of Eyes
	md.push(`### 4.1 Sustentabilidade da Terra (e das outras) — fila de Eyes, jogador imortal, partindo da barra cheia`);
	const stream = [];
	ASSUMPTIONS.hazard_scale.value = 1;
	for (const id of ["earth", "fire", "water", "wind"]) {
		for (const acc of [0.5, 0.75, 1.0]) {
			const outs = [];
			for (let s = 0; s < SEEDS; s++) {
				const r = rng(41000 + s);
				const p = makePlayer({ econ: real, stats: { hp: 999 }, hand: [m3[id], m3.basic], accuracy: acc });
				let kills = 0;
				let t = 0;
				for (let i = 0; i < 20; i++) {
					const res = fight(p, { eye: 1 }, r, { weave: false });
					t += res.time;
					kills++;
					rest(p, 1.5);
					t += 1.5;
				}
				outs.push({ wasted: p.log.manaWasted, kills: p.log.manaKills, spent: p.log.manaSpent, paid: p.log.paidShots / p.log.shots, t });
			}
			const m = (k) => summarize(outs.map((o) => o[k])).mean;
			stream.push([id, pct(acc), f(m("t"), 0) + " s", pct(m("paid")), f(m("spent"), 0), f(m("kills"), 0), f(m("wasted"), 0)]);
		}
	}
	md.push(table(["Carta + Básico", "Acerto", "Tempo p/ 20 Eyes", "Tiros pagos", "MP gastos", "MP vindos de abates", "MP perdidos (cheia)"], stream));
	md.push(`Cada Eye abatido tem 1,5 s de caminhada depois (regen ≈ 1,5 MP). "Tiros pagos" baixos = o jogador prefere o Básico gratuito porque a mana acaba; é o comportamento esperado de uma economia apertada.`);
	// 4.2 waste at full + missed shots
	md.push(`### 4.2 Desperdício de mana (barra cheia) e tiros errados`);
	const wasteRows = [];
	for (const [name, kit, econ] of [["sem upgrades", NONE, real], ["lote 1 (40 MP)", BATCH1, real]]) {
		for (const [hname, ids] of Object.entries(HANDS)) {
			const ctx = { cards: m3, econ, healModel: HEAL_REAL, levels, opts: { hand: ids.map((id) => m3[id]), heartHp: 3 } };
			const r = batch(ctx, kit, SEEDS, 1);
			wasteRows.push([name, hname, pct(r.waste), pct(r.accuracy), pct(r.paidShare)]);
		}
	}
	md.push(table(["Perfil", "Mão", "Mana desperdiçada", "Acerto efetivo (todos os tiros)", "Tiros pagos"], wasteRows));
	md.push(`O desperdício é baixo quando a barra raramente fica cheia durante o combate. Um abate com a barra a mais de 10 MP do teto desperdiça parte dos 20 MP — por isso o HUD pulsa só o que realmente entrou.`);
	// 4.3 Vidinha
	md.push(`### 4.3 Vidinha (25 MP, 8 s, 3 PV, ilimitada) com a barra de 30/40 MP`);
	const vid = [];
	for (const hz of [1, 0.5]) {
		for (const [name, kit] of [["sem upgrades", NONE], ["lote 1", BATCH1]]) {
			const ctx = { cards: m3, econ: real, healModel: HEAL_REAL, levels, opts: { hand: HANDS["Fogo + Vidinha"].map((id) => m3[id]), heartHp: 3 } };
			const r = batch(ctx, kit, SEEDS, hz);
			vid.push([f(hz, 1), name, f(r.healed, 1), pct(r.victory), f(r.hpLost, 1)]);
		}
	}
	md.push(table(["Perigo", "Perfil", "PV curados por partida", "Vitória", "PV perdidos"], vid));
	md.push(`Uma Vidinha custa **83 %** da barra de 30 MP (62 % de 40): curar significa não atirar paga por um tempo. Isso torna a decisão entre curar e atacar real; o limite de cargas **não** foi implementado (decisão aberta).`);
	// 4.4 boss
	md.push(`### 4.4 Chefe (50 PV, não paga mana) — luta isolada, partindo da barra cheia`);
	const boss = [];
	for (const [hname, ids] of Object.entries(HANDS)) {
		for (const [name, mana] of [["30 MP", 30], ["40 MP", 40]]) {
			const outs = [];
			for (let s = 0; s < SEEDS; s++) {
				const p = makePlayer({ econ: { ...real, maxMana: mana }, stats: { hp: 9 }, hand: ids.map((id) => m3[id]), heal: { ...HEAL_REAL } });
				const res = fight(p, { boss: 1 }, rng(52000 + s), { weave: false, maxTime: 240 });
				outs.push({ won: res.died || res.timeout ? 0 : 1, t: res.time, hp: 9 - p.hp, paid: p.log.paidShots / Math.max(1, p.log.shots) });
			}
			const m = (k) => summarize(outs.map((o) => o[k])).mean;
			boss.push([hname, name, pct(m("won")), f(m("t"), 0) + " s", f(m("hp"), 1), pct(m("paid"))]);
		}
	}
	md.push(table(["Mão", "Barra", "Vitória (9 PV, perigo 1,0)", "Duração", "PV perdidos", "Tiros pagos"], boss));
	md.push(`O chefe não devolve mana e tem fases invulneráveis: na luta contra ele a barra só se repõe a 1 MP/s, então quase todo o dano vem do Básico. Se a luta ficar longa demais, a decisão em aberto é dar mana ao chefe (hoje 0).`);
	// 4.5 alternation
	md.push(`### 4.5 Alternância entre cartas`);
	const alt = [];
	for (const weave of [false, true]) {
		for (const [hname, ids] of [["Fogo + Água", HANDS["Fogo + Água"]], ["Água + Vento", HANDS["Água + Vento"]]]) {
			const ctx = { cards: m3, econ: real, healModel: HEAL_REAL, levels, opts: { hand: ids.map((id) => m3[id]), heartHp: 3, weave } };
			const r = batch(ctx, NONE, SEEDS, 1);
			alt.push([weave ? "alterna a cada tiro" : "uma carta selecionada", hname, pct(r.victory), f(r.minutes, 1), pct(r.paidShare), pct(r.waste)]);
		}
	}
	md.push(table(["Estilo", "Mão", "Vitória", "Min", "Tiros pagos", "Desperdício"], alt));
	md.push(`A trava global de cadência **não** foi implementada nem avaliada aqui como mudança; esta tabela só mostra que, com 30 MP, alternar cartas pagas esgota a barra rápido (a economia já limita a troca).`);
	// 4.6 loops
	md.push(`### 4.6 Ciclos de mana infinita`);
	const loopCards = Object.values(m3).filter((c) => c.kind === "shot" && c.mana > 0);
	const loops = loopCards.map((c) => {
		const shotsKill = Math.ceil(code.enemies.eye.hp / c.dmg - 1e-9);
		return [c.id, f(shotsKill * c.mana, 0), f(real.killMana, 0), f(real.killMana - shotsKill * c.mana, 0), real.killMana - shotsKill * c.mana > 0 ? "sim (com 100 % de acerto)" : "não"];
	});
	md.push(table(["Carta", "MP por Eye (100 % de acerto)", "MP devolvidos", "Saldo", "Positivo?"], loops));
	md.push(
		`**Achados:**\n` +
			`* O **Básico** é gratuito e cada abate dá +20 MP: o jogador sempre ganha mana ao abater com ele. Isso é o desenho pretendido (combate ativo = fonte principal), não um ciclo infinito, porque o combate custa vida.\n` +
			`* A **Terra** (10 MP, 1 tiro por Eye) tem saldo **positivo** com acerto alto: abater Eyes com ela devolve mais do que gasta. Seu limite é o acerto e a recarga de 1,1 s, não a mana.\n` +
			`* **Reentrada de cena:** os inimigos de uma dungeon **reaparecem** ao recarregar a cena (não há registro de inimigos derrotados no estado da run; confirmado no código: só os itens coletados são lembrados). Sair e voltar dá novos abates e, portanto, mana. O custo é o risco do combate, mas é um caminho de recuperação repetível. **Não foi alterado**; fica registrado como decisão de balanceamento aberta (opção: lembrar abates na run).\n` +
			`* O **orbe de mana** não é fonte infinita: 1×/run por ponto, +10 MP, recarregar a cena não o devolve.`,
	);
	// ------------------------------------------------------------ 5
	md.push(`## 5. Limitações e o que falta medir`);
	md.push(
		`* O acerto (${A("accuracy")}) e o dano recebido são **premissas**; a telemetria do playtest passa a registrar \`mana_denied\`, \`mana_seconds_starved_s\` (mana abaixo de 8 MP), \`mana_seconds_full_s\`, mana por fonte, abates por tipo, usos de upgrade e orbes, para substituir estas premissas.\n` +
			`* Não há categoria de elite; o chefe paga 0 por decisão inicial.\n` +
			`* O modelo não simula a mira nem o deslocamento: tiros errados entram como probabilidade de acerto.`,
	);
	return { md: md.join("\n\n") + "\n", results };
}

if (process.argv[1] && fileURLToPath(import.meta.url) === process.argv[1]) {
	const t0 = Date.now();
	const { md } = runAll();
	if (quick) console.log(md);
	else {
		writeFileSync(join(root, "docs", "demo-1.0", "m4-balance-progression", "simulation-m4-5.md"), md);
		console.log(`written (${((Date.now() - t0) / 1000).toFixed(0)} s)`);
	}
}
