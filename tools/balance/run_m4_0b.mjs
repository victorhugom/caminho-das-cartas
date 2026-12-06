// M4.0b — runs every comparison of the balance brief and writes:
//   docs/demo-1.0/m4-balance-progression/simulation-m4-0b.md  (report, generated: do not edit by hand)
//   tools/balance/out/results.json                            (raw numbers, not versioned)
// Usage: node tools/balance/run_m4_0b.mjs [--seeds N] [--quick]
// Deterministic: fixed seeds; the same repository state gives byte-identical output.
import { writeFileSync, mkdirSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";
import { readCode } from "./read_code.mjs";
import { extractAll } from "./extract_levels.mjs";
import { rng, ASSUMPTIONS, A, analyticCard, hitChance, makePlayer, fight, rest, summarize, waves } from "./lib/sim.mjs";
import { simulateRun, simulateCareer, newProfile, statsFromUpgrades, upgradeIds } from "./lib/run.mjs";
import * as H from "./data/m4_hypotheses.mjs";

const here = dirname(fileURLToPath(import.meta.url));
const root = join(here, "..", "..");
const args = process.argv.slice(2);
const quick = args.includes("--quick");
const SEEDS = Number(args[args.indexOf("--seeds") + 1]) || (quick ? 40 : 300);

const f = (x, d = 2) => (x === Infinity ? "∞" : Number.isFinite(x) ? x.toFixed(d).replace(".", ",") : "—");
const pct = (x, d = 0) => (Number.isFinite(x) ? (100 * x).toFixed(d).replace(".", ",") + " %" : "—");
const table = (head, rows) =>
	[`| ${head.join(" | ")} |`, `|${head.map(() => "---").join("|")}|`, ...rows.map((r) => `| ${r.join(" | ")} |`)].join("\n");

export function runAll() {
	const code = readCode();
	const levels = extractAll().levels;
	const m3 = H.cardsFromCode(code);
	const m4 = H.m4Cards(code);
	const runCards = { ...m4, earth: m4.earth_15 };
	const econ = H.ECON_HYPOTHESIS;
	const out = { balance_version: H.BALANCE_VERSION, seeds: SEEDS, code, sections: {} };
	const md = [];

	// ------------------------------------------------------------------ 1. data read from the code
	md.push(`# M4.0b — Resultados do simulador de balanceamento (gerado)`);
	md.push(
		`> **Arquivo gerado** por \`node tools/balance/run_m4_0b.mjs\` (balance_version \`${H.BALANCE_VERSION}\`, ${SEEDS} sementes por cenário). Não editar à mão.\n` +
			`> Rótulos: **[CÓDIGO]** lido do repositório · **[ANALÍTICO]** fórmula exata sobre os dados · **[SIMULADO]** Monte Carlo com as premissas da §2 · **nenhum** número aqui é medição de gameplay real.`,
	);
	md.push(`## 1. [CÓDIGO] Valores atuais lidos do repositório`);
	md.push(
		table(
			["Carta (M3)", "Dano", "Mana", "Cooldown (s)", "Veloc. projétil (px/s)"],
			Object.entries(code.cards).map(([id, c]) => [id, f(c.damage_mult, 1), f(c.mana, 0), f(c.cooldown), c.projectile_speed ? f(c.projectile_speed, 0) : "—"]),
		),
	);
	md.push(
		`Mana: máx. ${code.mana.max}, regeneração ${code.mana.regen_per_second}/s, abate comum +${code.mana.per_common_kill}, chefe +0 · Vidinha cura ${code.heal_amount} · capacidade ${code.inventory_capacity} · mão ${code.equipped_slots} · shuffle −${code.shuffle_hp_cost} PV · vida padrão ${code.player.max_health_default}.\n` +
			`Jogador: ${code.player.walk_speed} px/s, dash ${code.player.dash_speed} px/s por ${code.player.dash_duration} s, recarga declarada ${code.player.dash_cooldown_declared} s **decrementada ${code.player.dash_cooldown_ticks_per_frame}× por quadro** (≈ ${f(code.player.dash_cooldown_declared / code.player.dash_cooldown_ticks_per_frame)} s efetivos; o dash dá invulnerabilidade: \`can_take_damage()\`).\n` +
			`Inimigos: Eye ${code.enemies.eye.hp} PV / ${code.enemies.eye.speed} px/s · TriEye ${code.enemies.trieye.hp} PV / ${code.enemies.trieye.speed_declared} px/s declarados com **${code.enemies.trieye.move_and_slide_calls} chamadas de \`move_and_slide()\`** · chefe ${code.enemies.boss.hp} PV / ${code.enemies.boss.speed} px/s.`,
	);
	md.push(`### Conteúdo das cenas`);
	md.push(
		table(
			["Área", "Eye", "TriEye", "Grupos (ligação 250 px)", "Ondas de ≤ 6", "Cartas (id → habilidade)", "Chave"],
			levels.map((l) => [
				l.id,
				l.counts.eye,
				l.counts.trieye,
				l.groups.filter((g) => g.size > 1).map((g) => g.size).join(", ") + (l.groups.some((g) => g.size === 1) ? ` + ${l.groups.filter((g) => g.size === 1).length} isolados` : ""),
				waves(l.groups).length,
				l.pickups.map((p) => `\`${p.item_id}\` → ${p.ability ?? "**sem mapeamento** (" + p.card_config.split("/").pop() + ")"}`).join("<br>"),
				l.keys.map((k) => (k.item_id ? `\`${k.item_id}\`` : "**item_id vazio**")).join(", "),
			]),
		),
	);
	const dupIds = [];
	for (const l of levels) {
		const seen = {};
		for (const p of [...l.pickups, ...l.keys]) seen[p.item_id] = (seen[p.item_id] ?? 0) + 1;
		for (const [id, n] of Object.entries(seen)) if (n > 1) dupIds.push(`${l.id}: \`${id}\` ×${n}`);
	}
	md.push(`**\`item_id\` duplicados:** ${dupIds.join(" · ") || "nenhum"}.`);
	out.sections.levels = levels.map((l) => ({ id: l.id, counts: l.counts, groups: l.groups, pickups: l.pickups, keys: l.keys }));

	// ------------------------------------------------------------------ 2. assumptions
	md.push(`## 2. Premissas do modelo (não vêm do código; substituir por medições de playtest)`);
	md.push(table(["Premissa", "Valor", "Por quê"], Object.entries(ASSUMPTIONS).map(([k, v]) => [k, `\`${JSON.stringify(v.value)}\``, v.why])));

	// ------------------------------------------------------------------ 3. analytic cards
	md.push(`## 3. [ANALÍTICO] Cartas: M3 (código) × hipóteses M4`);
	const anaM3 = Object.values(m3).filter((c) => c.kind === "shot").map((c) => analyticCard(c, { regen: 8, killMana: 5, maxMana: 100 }));
	md.push(`### 3.1 M3 com a economia atual (100 MP, 8/s, +5 por abate) — reproduz a auditoria §7`);
	md.push(
		table(
			["Carta", "DPS teórico", "DPS sust. (só regen)", "Tiros p/ 3 PV", "Dano excedente", "Mana p/ abate", "Dano da barra cheia"],
			anaM3.map((a) => [a.id, f(a.dps_theory), f(a.dps_sustained_regen_only), a.shots_to_kill, f(a.overkill, 1), f(a.mana_per_kill, 0), f(a.burst_full_bar, 1)]),
		),
	);
	const m4Shots = Object.values(m4).filter((c) => c.kind === "shot");
	const anaM4 = m4Shots.map((c) => ({
		...analyticCard(c, { regen: econ.regen, killMana: econ.killMana, maxMana: econ.maxMana }),
		boss: analyticCard(c, { hp: 50 }),
		elite: analyticCard(c, { hp: 6 }),
		pEye: hitChance(c, 32, A("accuracy")),
		pTri: hitChance(c, A("trieye_effective_speed"), A("accuracy")),
		pBoss: hitChance(c, 80, A("accuracy")),
		c,
	}));
	md.push(`### 3.2 Hipóteses M4 com a economia da hipótese (30 MP, 1 MP/s, +20 por abate)`);
	md.push(
		table(
			["Carta", "Dano/cast", "Mana", "CD", "DPS teórico", "DPS sust. só regen", "Tiros 3 PV / 6 PV / 50 PV", "Excedente 3 PV", "TTK 3 PV (s)", "Mana p/ abate", "Precisão de equilíbrio¹", "Dano da barra cheia (30)"],
			anaM4.map((a) => [
				a.id,
				f(a.dmg, 2) + (a.c.projectiles > 1 ? ` (${a.c.projectiles}×${f(a.dmg / a.c.projectiles, 2)})` : ""),
				f(a.mana, 0),
				f(a.cd),
				f(a.dps_theory),
				f(a.dps_sustained_regen_only),
				`${a.shots_to_kill} / ${a.elite.shots_to_kill} / ${a.boss.shots_to_kill}`,
				f(a.overkill, 1),
				f(a.ttk),
				f(a.mana_per_kill, 0),
				a.mana > 0 ? pct(a.breakeven_accuracy) : "—",
				f(a.burst_full_bar, 1),
			]),
		),
	);
	md.push(
		`¹ Precisão mínima para que **só os abates** paguem a mana dos tiros (mana por abate ÷ ${econ.killMana}). Abaixo de 100 % a carta se paga pelos abates; acima de 100 % ela **nunca** se paga sem a regeneração. Fogo com queimadura e Água com lentidão têm efeitos extras não contados aqui.`,
	);
	md.push(`### 3.3 [ANALÍTICO] DPS esperado com acerto (precisão ${pct(A("accuracy"))}, penalidade de alvo em movimento ${A("moving_target_penalty")})`);
	md.push(
		table(
			["Carta", "Acerto Eye (32)", "Acerto TriEye (128)", "Acerto chefe (80)", "DPS esp. Eye", "DPS esp. TriEye", "DPS esp. chefe (sem invuln.)"],
			anaM4.map((a) => [a.id, pct(a.pEye), pct(a.pTri), pct(a.pBoss), f(a.dps_theory * a.pEye), f(a.dps_theory * a.pTri), f(a.dps_theory * a.pBoss)]),
		),
	);
	out.sections.analytic = { m3: anaM3, m4: anaM4.map(({ c, ...rest }) => rest) };


	// ------------------------------------------------------------------ 4. switching shot cards between cooldowns
	md.push(`## 4. [SIMULADO] Troca de cartas durante cooldowns independentes (alvo parado, precisão 100 %, 60 s)`);
	md.push(
		`"Uma carta" = só a primeira carta da mão. "Troca oportunista" = atira com a carta selecionada; se ela estiver em recarga, troca (${A("switch_delay")} s de reação) para outra pronta. "Trava global" = a mesma troca, mas todo disparo bloqueia os outros disparos pela cadência da carta usada (proposta).`,
	);
	const weaveRows = [
		["Básico", [m4.basic]],
		["Rajada (Tiro Duplo, 2 projéteis)", [m4.rajada]],
		["Pesado", [m4.pesado]],
		["Básico + Rajada + Pesado (todos grátis)", [m4.basic, m4.rajada, m4.pesado]],
		["Básico + Pesado", [m4.basic, m4.pesado]],
		["Fogo + Água + Básico (30 MP, 1/s)", [m4.fire_plain, m4.water, m4.basic]],
	].map(([name, h]) => [
		name,
		f(fightDummy(h, 60, "single")),
		f(fightDummy(h, 60, "swap")),
		f(fightDummy(h, 60, "swap", true)),
	]);
	md.push(table(["Mão", "Uma carta (DPS)", "Troca oportunista (DPS)", "Troca com trava global (DPS)"], weaveRows));
	out.sections.weave = weaveRows;

	// ------------------------------------------------------------------ 0. calibration (printed here, used everywhere)
	md.push(`## 5. Calibração e níveis de perigo`);
	const m3ctx = {
		cards: { ...m3 },
		econ: { maxMana: code.mana.max, regen: code.mana.regen_per_second, killMana: code.mana.per_common_kill, eliteMana: 20, bossMana: 0 },
		healModel: { model: "A", amount: code.heal_amount, mana: code.cards.life.mana, cd: code.cards.life.cooldown },
		levels,
		opts: { hand: [m3.basic, m3.fire, m3.life], baseStats: { hp: code.player.max_health_default, maxMana: code.mana.max, regen: code.mana.regen_per_second } },
	};
	const calRows = [];
	for (const hz of HAZARDS) {
		ASSUMPTIONS.hazard_scale.value = hz;
		const r = runBatch(m3ctx, null, SEEDS);
		calRows.push([`${f(hz, 1)} (${hz === 1 ? "médio" : "cauteloso"})`, pct(r.victory), f(r.hpLost, 1), f(r.healed, 1), f(r.minutes, 1)]);
	}
	ASSUMPTIONS.hazard_scale.value = 1;
	md.push(
		`Única âncora real: o playtest aprovado (D-93) **completou a jornada** com a configuração do M3 (${code.player.max_health_default} PV, ${code.mana.max} MP, ${code.mana.regen_per_second} MP/s, Vidinha ilimitada). As chances de acerto dos inimigos (§2) foram fixadas nos **menores** valores testados que mantêm essa configuração vencedora; como ela vence em praticamente qualquer ajuste (regeneração alta + cura ilimitada), **a âncora é fraca**. Por isso todo resultado de partida aparece em dois níveis: **perigo 1,0 (jogador médio)** e **perigo 0,5 (jogador cauteloso)**. A medição do dano real recebido por área (telemetria de playtest) é o primeiro item do lote 1.`,
	);
	md.push(table(["Perigo", "Vitória M3 (simulada)", "PV perdidos na jornada", "PV curados", "Duração (min, simulada)"], calRows));
	out.sections.calibration = calRows;

	// ------------------------------------------------------------------ 6. economy grid
	md.push(`## 6. [SIMULADO] Economia de mana: capacidade × regeneração × abate`);
	md.push(
		`Cenário: mão **Básico + Fogo + Água** (sem Vidinha, para isolar a mana), 5 PV, perigo 0,5, ondas reais das dungeons 2 → 4 → 1 (${SEEDS} sementes). **Mana dos abates** = parte da mana recebida que veio de abates · **desperdício** = mana gerada com a barra cheia ÷ mana gerada · **tiros pagos** = fração dos disparos que usaram Fogo/Água · **parado** = segundos para encher a barra do zero só com regeneração.`,
	);
	const segWaves = ["dungeon_2", "dungeon_4", "dungeon_1"].flatMap((id) => waves(levels.find((l) => l.id === id).groups));
	const gridRows = [];
	ASSUMPTIONS.hazard_scale.value = 0.5;
	for (const maxMana of H.ECON_GRID.maxMana)
		for (const regen of H.ECON_GRID.regen)
			for (const killMana of H.ECON_GRID.killMana) {
				const ec = { maxMana, regen, killMana, eliteMana: 35, bossMana: 0 };
				const acc = { kills: 0, regen: 0, waste: 0, paid: 0, shots: 0, deaths: 0, dmgPaid: 0 };
				for (let s = 0; s < SEEDS; s++) {
					const r = rng(1000 + s);
					const p = makePlayer({ econ: ec, stats: { hp: 5 }, hand: [m4.basic, m4.fire_plain, m4.water] });
					for (const w of segWaves) {
						if (fight(p, w, r).died) {
							acc.deaths++;
							break;
						}
						rest(p, A("rest_between_encounters"));
					}
					acc.kills += p.log.manaKills;
					acc.regen += p.log.manaRegen;
					acc.waste += p.log.manaWasted;
					acc.paid += p.log.paidShots;
					acc.shots += p.log.shots;
				}
				gridRows.push({
					maxMana,
					regen,
					killMana,
					killShare: acc.kills / (acc.kills + acc.regen),
					waste: acc.waste / (acc.kills + acc.regen + acc.waste),
					paidShare: acc.paid / Math.max(1, acc.shots),
					deaths: acc.deaths / SEEDS,
				});
			}
	ASSUMPTIONS.hazard_scale.value = 1;
	md.push(
		table(
			["Máx.", "Regen/s", "Abate", "Mana dos abates", "Desperdício", "Tiros pagos", "Morte (d2→d4→d1)", "Parado: 0 → cheia (s)", "Fogos por abate²"],
			gridRows.map((g) => [g.maxMana, f(g.regen, 1), g.killMana, pct(g.killShare), pct(g.waste), pct(g.paidShare), pct(g.deaths), f(g.maxMana / g.regen, 0), f(g.killMana / m4.fire.mana, 2)]),
		),
	);
	md.push(`² Quantos disparos de Fogo (12 MP) um abate comum paga. Fogo mata um inimigo de 3 PV em 2 acertos (24 MP).`);
	md.push(`### 6.1 [ANALÍTICO] Conflito Vidinha × capacidade (Vidinha = 25 MP)`);
	md.push(
		table(
			["Mana máx.", "Sobra acima da reserva da Vidinha", "Fogos possíveis mantendo a Vidinha pronta", "Esferas (10 MP cada)"],
			[20, 30, 40, 50, 60, 80].map((m) => [m, Math.max(0, m - 25), Math.floor(Math.max(0, m - 25) / 12), m / 10]),
		),
	);
	out.sections.grid = gridRows;

	// ------------------------------------------------------------------ 7. levers x profiles
	md.push(`## 7. [SIMULADO] Perfis × alavancas de primeira run (${SEEDS} sementes por célula; perfil fixo, não cresce)`);
	md.push(
		`Economia da hipótese, Terra a 15 MP, Vidinha B (3 PV / 25 MP / 8 s, 3 usos por run). Os perfis têm **a mesma habilidade**; só muda a metaprogressão (§${"15"} do pedido). Cada célula: vitória · áreas vencidas (de 10 trechos: 5 do hub + 4 dungeons + chefe).`,
	);
	const profRows = [];
	const healB = H.HEAL_MODELS["B (3/25/8, 3 usos/run)"];
	for (const [hname, heartHp] of Object.entries(H.HEART_MODES))
	for (const [lname, lever] of Object.entries(LEVERS))
		for (const hz of HAZARDS) {
			ASSUMPTIONS.hazard_scale.value = hz;
			const row = [hname, lname, f(hz, 1)];
			for (const pname of Object.keys(H.PROFILES)) {
				const r = runBatch({ cards: runCards, econ, healModel: healB, levels, opts: { ...lever, heartHp } }, pname, SEEDS);
				row.push(`${pct(r.victory)} · ${f(r.areas, 1)}`);
			}
			profRows.push(row);
		}
	ASSUMPTIONS.hazard_scale.value = 1;
	md.push(table(["Coração", "Alavanca", "Perigo", "Iniciante (3♥, 30 MP)", "Intermediário (5♥, 50 MP)", "Avançado (7♥, 80 MP)"], profRows));
	out.sections.profiles = profRows;

	// ------------------------------------------------------------------ 8. careers
	const N = quick ? 40 : 200;
	md.push(`## 8. [SIMULADO] Curva entre runs: ${N} jogadores novos × 12 runs`);
	md.push(
		`Cada jogador começa só com o Básico. Upgrades e cartas são gravados **no momento em que são obtidos** (a morte posterior não os desfaz). Distribuição da proposta (\`data/m4_hypotheses.mjs\`). **Pacote** = alavanca de primeira run + modelo de Vidinha + quantos upgrades permanentes cada ponto de recompensa entrega por run.`,
	);
	md.push(
		table(
			["Pacote", "Alavanca", "Vidinha", "Upgrades por ponto por run"],
			Object.entries(PACKAGES).map(([k, v]) => [k, v.lever, v.heal, v.opts.upgradeQuota ?? "todos"]),
		),
	);
	const careerRows = [];
	const careerDetail = {};
	for (const [hname, heartHp] of Object.entries(H.HEART_MODES))
	for (const [lname, pk] of Object.entries(PACKAGES))
		for (const hz of HAZARDS) {
			ASSUMPTIONS.hazard_scale.value = hz;
			const careers = [];
			for (let s = 0; s < N; s++)
				careers.push(simulateCareer({ cards: runCards, econ, healModel: H.HEAL_MODELS[pk.heal], levels, opts: { ...pk.opts, heartHp } }, 5000 + s, 12, rng).runs);
			const vic = (i) => careers.filter((c) => c[i].victory).length / N;
			const fw = careers.map((c) => c.find((x) => x.victory)?.index ?? 13);
			const q = summarize(fw);
			const allUps = careers.map((c) => c.findIndex((x) => x.upgrades >= upgradeIds().length) + 1 || 13);
			careerRows.push([hname, lname, f(hz, 1), pct(vic(0)), pct(vic(2)), pct(vic(5)), pct(vic(11)), `${q.p10} / ${q.p50} / ${q.p90}`, pct(fw.filter((x) => x === 13).length / N), summarize(allUps).p50]);
			careerDetail[`${lname} @${hz} ${heartHp}`] = Array.from({ length: 12 }, (_, i) => ({
				run: i + 1,
				victory: vic(i),
				hp: careers.reduce((a, c) => a + c[i].hp, 0) / N,
				maxMana: careers.reduce((a, c) => a + c[i].maxMana, 0) / N,
				upgrades: careers.reduce((a, c) => a + c[i].upgrades, 0) / N,
				collection: careers.reduce((a, c) => a + c[i].collection, 0) / N,
			}));
		}
	ASSUMPTIONS.hazard_scale.value = 1;
	md.push(table(["Coração", "Pacote", "Perigo", "Vitória run 1", "Run 3", "Run 6", "Run 12", "1ª vitória p10 / mediana / p90", "Sem vitória em 12", "Run em que tem os 17 upgrades (mediana)"], careerRows));
	const recKey = `${RECOMMENDED_PACKAGE} @0.5 1`;
	md.push(`### 8.1 Detalhe do pacote recomendado (${RECOMMENDED_PACKAGE}, perigo 0,5, 1 coração = 1 PV)`);
	md.push(
		table(
			["Run", "Vitória", "PV no início", "MP máx. no início", "Upgrades consumidos (fim)", "Cartas na coleção (fim)"],
			careerDetail[recKey].map((x) => [x.run, pct(x.victory), f(x.hp, 1), f(x.maxMana, 0), f(x.upgrades, 1), f(x.collection, 1)]),
		),
	);
	out.sections.career = { rows: careerRows, detail: careerDetail };

	// ------------------------------------------------------------------ 9. Vidinha models
	md.push(`## 9. [SIMULADO + ANALÍTICO] Vidinha: modelos A, B e C`);
	md.push(`Iniciante fixo (3 PV, 30 MP, mão Básico + Fogo + Vidinha desde o início), alavanca \`${RECOMMENDED}\`, ${SEEDS} sementes por perigo.`);
	const healRows = [];
	for (const [name, model] of Object.entries(H.HEAL_MODELS)) {
		const row = [name];
		for (const hz of HAZARDS) {
			ASSUMPTIONS.hazard_scale.value = hz;
			const r = runBatch({ cards: runCards, econ, healModel: model, levels, opts: { ...LEVERS[RECOMMENDED], hand: [m4.basic, m4.fire, m4.life] } }, null, SEEDS);
			row.push(`${pct(r.victory)} · ${f(r.areas, 1)} · ${f(r.healed, 1)} PV`);
		}
		const idle = model.model === "A" ? (60 * model.amount) / Math.max(model.cd, model.mana / econ.regen) : 0;
		row.push(model.model === "A" ? `${f(idle, 1)} PV/min, ilimitado` : "0 depois de esgotar");
		row.push(model.model === "A" ? "ilimitados" : model.model === "B" ? `≤ ${model.uses * model.amount + 2}` : `≤ ${(model.charges + 5 * model.perKey) * model.amount + 2}`);
		healRows.push(row);
	}
	ASSUMPTIONS.hazard_scale.value = 1;
	md.push(table(["Modelo", "Perigo 1,0: vitória · áreas · curado", "Perigo 0,5: vitória · áreas · curado", "Cura parado (exploit)", "Shuffles pagos possíveis por run³"], healRows));
	md.push(`³ Cada shuffle custa 1 PV e é recusado com 1 PV: o teto é (PV curáveis na run) + (PV máx. − 1).`);
	out.sections.heal = healRows;

	// ------------------------------------------------------------------ 10. dominance
	md.push(`## 10. [SIMULADO] Estratégias dominantes: todas as mãos de 3 cartas com ≥ 1 disparo gratuito`);
	const pool = ["basic", "rajada", "pesado", "fire", "water", "wind", "earth_15", "explosion"];
	const scen = { "4 Eyes": { eye: 4 }, "4 TriEyes": { trieye: 4 }, "2 + 2 misto": { eye: 2, trieye: 2 }, Chefe: { boss: 1 } };
	const handsAll = [];
	for (let i = 0; i < pool.length; i++)
		for (let j = i + 1; j < pool.length; j++)
			for (let k = j + 1; k < pool.length; k++) {
				const ids = [pool[i], pool[j], pool[k]];
				if (ids.some((x) => ["basic", "rajada", "pesado"].includes(x))) handsAll.push(ids);
			}
	const domSeeds = quick ? 15 : 80;
	const stInter = statsFromUpgrades(newProfile("intermediario", H.PROFILES.intermediario).upgrades);
	const ranking = {};
	for (const [sname, group] of Object.entries(scen)) {
		const rows = handsAll.map((ids) => {
			let t = 0;
			let lost = 0;
			for (let s = 0; s < domSeeds; s++) {
				const p = makePlayer({ econ: { ...econ, maxMana: stInter.maxMana, regen: stInter.regen }, stats: { hp: 999, speedPct: stInter.speedPct, cdPct: stInter.cdPct }, hand: ids.map((x) => m4[x]) });
				const res = fight(p, group, rng(9000 + s), { maxTime: 180, weave: true, globalShotLock: true });
				t += res.time;
				lost += p.log.hpLost;
			}
			return { ids, time: t / domSeeds, lost: lost / domSeeds, score: t / domSeeds + 6 * (lost / domSeeds) };
		});
		rows.sort((a, b) => a.score - b.score);
		ranking[sname] = rows;
	}
	md.push(`Perfil intermediário imortal (mede tempo para vencer e PV que perderia; pontuação = tempo + 6 × PV), ${domSeeds} sementes, ${handsAll.length} mãos, perigo 1,0, economia da hipótese, **com a trava global de cadência proposta** (sem ela, mãos com vários tiros gratuitos ganham pela troca, §4).`);
	md.push(
		table(
			["Cenário", "1º", "2º", "3º", "Última"],
			Object.entries(ranking).map(([s, rows]) => [s, ...rows.slice(0, 3).map((r) => `${r.ids.join(" + ")} (${f(r.time, 1)} s, −${f(r.lost, 1)} PV)`), `${rows.at(-1).ids.join(" + ")} (${f(rows.at(-1).time, 1)} s)`]),
		),
	);
	const freq = Object.fromEntries(pool.map((p) => [p, 0]));
	for (const rows of Object.values(ranking)) for (const r of rows.slice(0, 10)) for (const id of r.ids) freq[id]++;
	md.push(
		`Presença no top 10 de cada cenário (máx. ${Object.keys(scen).length * 10}): ${Object.entries(freq)
			.sort((a, b) => b[1] - a[1])
			.map(([k, v]) => `${k} ${v}`)
			.join(" · ")}. Uma carta presente em quase todas as melhores mãos de **todos** os cenários seria dominante.`,
	);
	out.sections.dominance = { freq, top: Object.fromEntries(Object.entries(ranking).map(([k, v]) => [k, v.slice(0, 10)])) };

	// ------------------------------------------------------------------ 11. sensitivity
	md.push(`## 11. [SIMULADO] Sensibilidades (iniciante fixo, alavanca \`${RECOMMENDED}\`, Vidinha B, perigo 0,5, ${SEEDS} sementes)`);
	ASSUMPTIONS.hazard_scale.value = 0.5;
	const sens = [];
	const base = (o = {}, c = runCards) => runBatch({ cards: c, econ, healModel: healB, levels, opts: { ...LEVERS[RECOMMENDED], ...o } }, "iniciante", SEEDS);
	const push = (label, r) => sens.push([label, pct(r.victory), f(r.areas, 1), r.topDeath]);
	push("Referência", base());
	push("Precisão 60 %", base({ accuracy: 0.6 }));
	push("Precisão 90 %", base({ accuracy: 0.9 }));
	push("Contato do chefe 1 (hoje 2)", base({ bossContact: 1 }));
	ASSUMPTIONS.trieye_effective_speed.value = 64;
	push("TriEye a 64 px/s (remover a 2ª chamada sem compensar)", base());
	ASSUMPTIONS.trieye_effective_speed.value = 128;
	push("Tiro gratuito preferido: Rajada", base({ preferFree: "rajada" }));
	push("Tiro gratuito preferido: Pesado (2 / 0,90 s)", base({ preferFree: "pesado" }));
	push("Tiro gratuito preferido: Pesado (3 / 1,35 s)", base({ preferFree: "pesado" }, { ...runCards, pesado: m4.pesado_3 }));
	push("Upgrade de vida NÃO enche o coração novo", base({ upgradeFillsHeart: false }));
	push("Upgrade de mana NÃO enche a esfera nova", base({ upgradeFillsMana: false }));
	ASSUMPTIONS.hazard_scale.value = 1;
	md.push(table(["Variante", "Vitória", "Áreas (de 10)", "Onde mais morre"], sens));
	out.sections.sensitivity = sens;

	md.push(`### 11.1 Terra: custo de mana × cenário (mão Terra + Básico, perfil iniciante 30 MP / 1 MP/s, perigo 1,0, imortal, ${SEEDS} sementes)`);
	const earthRows = [];
	for (const e of [m4.earth_10, m4.earth_15, m4.earth_20])
		for (const [sname, group] of Object.entries({ "4 Eyes": { eye: 4 }, "4 TriEyes": { trieye: 4 }, Chefe: { boss: 1 } })) {
			let t = 0,
				paid = 0,
				shots = 0,
				kills = 0,
				regen = 0;
			for (let s = 0; s < SEEDS; s++) {
				const p = makePlayer({ econ, stats: { hp: 999 }, hand: [e, m4.basic] });
				t += fight(p, group, rng(300 + s), { maxTime: 240 }).time;
				paid += p.log.paidShots;
				shots += p.log.shots;
				kills += p.log.manaKills;
				regen += p.log.manaRegen;
			}
			earthRows.push([e.id, sname, f(t / SEEDS, 1), pct(paid / shots), pct(kills / Math.max(1e-9, kills + regen))]);
		}
	md.push(table(["Terra", "Cenário", "Tempo p/ vencer (s)", "Tiros de Terra", "Mana dos abates"], earthRows));
	out.sections.earth = earthRows;

	return { md: md.join("\n\n") + "\n", out };
}

/** Levers for a fair first run (proposal). Applied on top of the hypothesis economy. */
export const LEVERS = {
	"hipótese pura": {},
	"chave restaura a vida": { keyHeal: "full" },
	"chave restaura + dungeon 2 antes do hub": { keyHeal: "full", hubFirst: false },
	"chave restaura + dungeon 2 antes + hub 70 %": { keyHeal: "full", hubFirst: false, hubFactor: 0.7 },
	"chave restaura 1 coração + dungeon 2 antes": { keyHeal: "heart", hubFirst: false },
};
export const RECOMMENDED = "chave restaura + dungeon 2 antes do hub";
/** Career packages: first-run lever + Vidinha model + permanent upgrades granted per reward point per run. */
const pkg = (lever, heal, quota) => ({ lever, heal, opts: { ...LEVERS[lever], ...(quota ? { upgradeQuota: quota } : {}) } });
export const PACKAGES = {
	P0: pkg("hipótese pura", "B (3/25/8, 3 usos/run)"),
	P1: pkg(RECOMMENDED, "B (3/25/8, 3 usos/run)"),
	P2: pkg(RECOMMENDED, "B (3/25/8, 3 usos/run)", 1),
	P3: pkg(RECOMMENDED, "C (2/0/8, 1 carga +1/chave, máx 3)", 1),
	P4: pkg(RECOMMENDED, "A ref (3/25/8 ilimitada)", 1),
	P5: pkg("chave restaura + dungeon 2 antes + hub 70 %", "C (2/0/8, 1 carga +1/chave, máx 3)", 1),
	P6: pkg("chave restaura 1 coração + dungeon 2 antes", "B (3/25/8, 3 usos/run)", 1),
};
export const RECOMMENDED_PACKAGE = "P3";
const HAZARDS = [1, 0.5];

/** Static target, no enemy: DPS of a hand. mode "single" fires only hand[0]; "swap" fires the selected card and
 *  switches (paying switch_delay) to another ready shot while it recharges. lock = global cadence lock. */
function fightDummy(hand, seconds, mode, lock = false) {
	const dt = A("dt");
	const cds = {};
	let mana = 30;
	let selected = hand[0];
	let switchLock = 0;
	let dmg = 0;
	for (let t = 0; t < seconds; t += dt) {
		for (const k of Object.keys(cds)) cds[k] = Math.max(0, cds[k] - dt);
		switchLock = Math.max(0, switchLock - dt);
		mana = Math.min(30, mana + 1 * dt);
		if (switchLock > 0) continue;
		const ok = (c) => (cds[c.id] ?? 0) <= 1e-9 && mana + 1e-9 >= c.mana;
		let c = ok(selected) ? selected : null;
		if (!c && mode === "swap") {
			const other = hand.find((x) => x !== selected && ok(x));
			if (other) {
				selected = other;
				switchLock = A("switch_delay");
				continue;
			}
		}
		if (!c) continue;
		cds[c.id] = c.cd;
		if (lock) for (const o of hand) if (o !== c) cds[o.id] = Math.max(cds[o.id] ?? 0, c.lock);
		mana -= c.mana;
		dmg += c.dmg;
	}
	return dmg / seconds;
}

/** Many independent runs of one profile (a fresh copy of the preset every run). profileName null = basic only. */
function runBatch(ctx, profileName, seeds) {
	const acc = { v: 0, areas: 0, healed: 0, kills: 0, regen: 0, waste: 0, time: 0, hpLost: 0 };
	const deaths = {};
	for (let s = 0; s < seeds; s++) {
		const profile = profileName ? newProfile(profileName, H.PROFILES[profileName]) : newProfile();
		const res = simulateRun(profile, ctx, rng(20000 + s));
		acc.v += res.victory ? 1 : 0;
		acc.areas += res.cleared.length;
		acc.healed += res.log.healed;
		acc.hpLost += res.log.hpLost;
		acc.kills += res.log.manaKills;
		acc.regen += res.log.manaRegen;
		acc.waste += res.log.manaWasted;
		acc.time += res.time;
		if (res.diedIn) deaths[res.diedIn] = (deaths[res.diedIn] ?? 0) + 1;
	}
	const top = Object.entries(deaths).sort((a, b) => b[1] - a[1])[0];
	return {
		victory: acc.v / seeds,
		areas: acc.areas / seeds,
		healed: acc.healed / seeds,
		hpLost: acc.hpLost / seeds,
		killShare: acc.kills / Math.max(1e-9, acc.kills + acc.regen),
		waste: acc.waste / Math.max(1e-9, acc.kills + acc.regen + acc.waste),
		minutes: acc.time / seeds / 60,
		topDeath: top ? `${top[0]} (${Math.round((100 * top[1]) / seeds)} %)` : "—",
	};
}

if (process.argv[1] && fileURLToPath(import.meta.url) === process.argv[1]) {
	const t0 = Date.now();
	const { md, out } = runAll();
	const docPath = join(root, "docs/demo-1.0/m4-balance-progression/simulation-m4-0b.md");
	if (!quick) writeFileSync(docPath, md);
	mkdirSync(join(here, "out"), { recursive: true });
	writeFileSync(join(here, "out", quick ? "results.quick.json" : "results.json"), JSON.stringify(out, null, 1));
	console.log(quick ? md : `wrote ${docPath}`);
	console.log(`done in ${((Date.now() - t0) / 1000).toFixed(1)} s (${SEEDS} seeds)`);
}
