// Sprint 12A — integrated balance report. Usage:
//   .\tools\export-balance.ps1 ; node tools/balance/run_12a.mjs [--out <file.md>] [--json <file.json>]
// Deterministic (no random numbers). Describes profiles side by side; it NEVER changes the game.
import { readFileSync, writeFileSync, readdirSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";
import { ASSUMPTIONS, applyProfile, enemyModel, cardTable, encounterModel, bossModel, pursuit } from "./lib/economy12a.mjs";

const here = dirname(fileURLToPath(import.meta.url));
const args = process.argv.slice(2);
const arg = (k, d) => (args.includes(k) ? args[args.indexOf(k) + 1] : d);
const outMd = arg("--out", join(here, "..", "..", "docs", "demo-1.0", "v22-integration", "balance-12a-simulation.md"));
const outJson = arg("--json", join(here, "out", "balance_12a.json"));
const data = JSON.parse(readFileSync(join(here, "data", "balance_data.json"), "utf8"));
const catalog = JSON.parse(readFileSync(join(here, "data", "catalog.json"), "utf8"));
const levels = JSON.parse(readFileSync(join(here, "data", "levels.json"), "utf8"));
const profiles = ["atual", "moderado", "desafiador"].map((n) => JSON.parse(readFileSync(join(here, "profiles", `${n}.json`), "utf8")));
const f = (v, d = 1) => (v === null || v === undefined || !Number.isFinite(v) ? "∞" : Number(v).toFixed(d));
const L = [];
const say = (s = "") => L.push(s);
const table = (head, rows) => { say(`| ${head.join(" | ")} |`); say(`|${head.map(() => "---").join("|")}|`); rows.forEach((r) => say(`| ${r.join(" | ")} |`)); say(); };

const STAGES = ["r01_despertar", "r02_primeiro_contato", "r03_descoberta", "r04_travessia", "r05_corrupcao"];
// Cards the player can hold when ENTERING each stage (CODE: layouts + dungeon pickups; see docs). `minimo` = mandatory route only
// (water at 01, one pedestal of fire|earth|life at 03); `completo` = every dungeon and optional area done before the stage.
const KITS = {
	minimo: { r01_despertar: ["water"], r02_primeiro_contato: ["water"], r03_descoberta: ["water"], r04_travessia: ["water", "fire"], r05_corrupcao: ["water", "fire"], boss: ["water", "fire"] },
	completo: { r01_despertar: ["water"], r02_primeiro_contato: ["water", "fire"], r03_descoberta: ["water", "fire", "earth"], r04_travessia: ["water", "fire", "earth", "life"], r05_corrupcao: ["water", "fire", "earth", "wind", "life"], boss: ["water", "fire", "earth", "wind", "life"] },
};
const HEALS = { r04_travessia: 1, r05_corrupcao: 2, santuario: 2 }; // CODE: encounter rewards (HEAL value) and the sanctuary (layout heal 2)

say("# Sprint 12A — simulação integrada de balanceamento (gerado, não editar)");
say();
say("> Gerado por `node tools/balance/run_12a.mjs` a partir de `tools/balance/data/balance_data.json` (Resources lidos pelo Godot: `tools\\export-balance.ps1`), `catalog.json` e `levels.json`. **Tudo aqui é MATEMÁTICA/MODELO**, não medição de jogo: as premissas estão listadas no fim e serão substituídas pela telemetria dos playtests. Descreve perfis; não altera o jogo.");
say();

const results = {};
for (const profile of profiles) {
	const world = applyProfile(data, catalog, profile);
	const regen = world.tuning.mana_regen;
	const R = { profile: profile.id, stages: {}, kits: {} };
	for (const kit of Object.keys(KITS)) {
		R.kits[kit] = { stages: {}, total_clear: 0, boss: null };
		let hpPool = world.tuning.base_health_pv;
		for (const st of [...STAGES, "boss"]) {
			const capacity = st === "boss" ? profile.mana_capacity_after.r05_corrupcao : profile.mana_capacity_after[STAGES[Math.max(0, STAGES.indexOf(st) - 1)]] ?? 3;
			const entryCap = st === "r01_despertar" ? 3 : capacity;
			const table_ = cardTable(world.cards, world.tuning, entryCap);
			const owned = ["basic", ...KITS[kit][st]];
			const castable = table_.filter((c) => owned.includes(c.id) && c.cost <= entryCap && c.model.kind !== "INSTANT");
			const hand = [castable.find((c) => c.id === "basic"), ...castable.filter((c) => c.id !== "basic").sort((a, b) => b.sustained_dps - a.sustained_dps).slice(0, 2)].filter(Boolean);
			if (st === "boss") {
				R.kits[kit].boss = {};
				for (const skill of ["atento", "mediano", "descuidado"]) R.kits[kit].boss[skill] = { ...bossModel(world.boss, hand, entryCap, regen, skill), hand: hand.map((c) => c.id) };
				R.kits[kit].hand_boss = hand.map((c) => c.id);
				continue;
			}
			const enc = world.encounters[st];
			const per = {};
			for (const skill of ["atento", "mediano", "descuidado"]) per[skill] = encounterModel(enc, world.enemies, hand, entryCap, regen, skill);
			R.kits[kit].stages[st] = { capacity: entryCap, hand: hand.map((c) => c.id), skills: per };
			R.kits[kit].total_clear += per.mediano.clear;
		}
	}
	results[profile.id] = R;
}

// ---------------------------------------------------------------- 1. cards
const cur = applyProfile(data, catalog, profiles[0]);
say("## 1. Cartas — dano, dano por mana e consumo (perfil Atual)");
say();
say(`Economia: capacidade inicial ${data.tuning.mana_start}, máx. ${data.tuning.mana_max}, regeneração ${data.tuning.mana_regen}/s, dano-base ${data.tuning.base_damage}. **CÓDIGO** = custo/dano/recarga; **MATEMÁTICA** = DPS e dano/mana.`);
say();
const ct = cardTable(cur.cards, cur.tuning, 10);
table(["carta", "custo", "recarga s", "dano/cast", "dano/mana", "DPS limitado por recarga", "DPS limitado por mana (0,5/s)", "DPS sustentado", "casts/barra cheia (cap 4)", "tempo p/ encher cap 4"], ct.map((c) => [c.id, c.cost, c.cooldown, f(c.damage * c.hits, 2), f(c.per_mana, 2), f(c.cooldown_dps, 2), f(c.mana_dps, 2), f(c.sustained_dps, 2), c.cost <= 4 ? f(Math.floor(4 / c.cost), 0) : "não conjura", f(4 / data.tuning.mana_regen, 0) + " s"]));
say(`Achado estrutural nº 1: **o ataque básico custa ${ct.find((c) => c.id === "basic").cost} unidade desde a Sprint 05** (era 0 na escala de 30 MP; D-84/D-88: "grátis e infinita"). Com regeneração de 0,5/s o DPS sustentado de QUALQUER carta fica entre 0,2 e 0,5, e o basico, que tem recarga de 0,45 s (2,2 tiros/s), usa só ${f(100 * 0.5 / (1 / 0.45), 0)}% da sua cadência. A descrição da carta ainda diz "gratuito e infinito".`);
say();
say("Usos finitos: `CardDefinition.uses` está reservado e **não é aplicado** (todas as cartas têm 0 = ilimitado); só as cartas de melhoria são de uso único. Não há esgotamento de cartas especiais hoje; o único limitador é mana + recarga.");
say();

// ---------------------------------------------------------------- 2. enemies
say("## 2. Inimigos — vida, velocidade, ameaça e tempo para eliminar");
say();
const em = Object.keys(cur.enemies).filter((k) => k !== "boss_void_shadow").map((id) => enemyModel(id, cur.enemies[id]));
const basicOnly = ct.filter((c) => c.id === "basic");
table(["variante", "vida", "vel. px/s", "vel. com Xamã", "dano/golpe", "ciclo s", "DPS se acertar", "tiros p/ matar (básico)", "TTK básico sustentado (0,5/s)", "TTK água/fogo/terra (c/ barra cheia)"], em.map((m) => {
	const k = (id) => ct.find((c) => c.id === id);
	const water = Math.ceil(m.hp / 1.5), fire = Math.ceil(m.hp / 2.5), earth = Math.ceil(m.hp / 3);
	return [m.id, m.hp, m.speed, f(m.speed * 1.2, 0), f(m.dmg_per_hit, 1), f(m.cycle, 2), f(m.dps, 2), m.hp, f(m.hp / 0.5, 1) + " s", `${water}×2=${water * 2} / ${fire}×4=${fire * 4} / ${earth}×3=${earth * 3} un.`];
}));
say("TTK sustentado = mana ÷ regeneração (sem acertos perdidos). Colunas de unidades = mana total para matar com cada carta.");
say();
say("### Perseguição: inimigos mais rápidos que o jogador (160 px/s; esquiva 320 px/s por 0,35 s, recarga 0,5 s)");
say();
table(["variante", "vel. px/s", "mais rápido que o jogador?", "vel. com Xamã", "mais rápido com Xamã?", "excesso px/s"], em.filter((m) => m.family === "melee").map((m) => { const p = pursuit(m); return [m.id, p.speed, p.faster ? "**sim**" : "não", f(p.buffed, 0), p.faster_buffed ? "**sim**" : "não", f(p.closing_buffed, 0)]; }));
say("Leitura: Acelerado (154) e Frenético (180/216 com Xamã) alcançam o jogador; o único recurso é a esquiva (112 px a cada ~0,85 s). Com o Xamã a velocidade de t2 passa a 185 px/s. A região 05 combina as três coisas (Frenético ×4, Xamã ×4, `max_alive` 12): dano praticamente inevitável sem esquiva perfeita (ver §4).");
say();

// ---------------------------------------------------------------- 3. encounters
say("## 3. Encontros — vida total, mana necessária e duração (perfil Atual, kit mínimo × completo)");
say();
const rows = [];
for (const st of STAGES) {
  for (const kit of ["minimo", "completo"]) {
    const s = results.atual.kits[kit].stages[st];
    const m = s.skills.mediano;
    rows.push([st, kit, s.capacity, s.hand.join("+"), m.n, m.hp, f(m.mana, 0), f(m.spawn, 0) + " s", f(m.mana_time, 0) + " s", `**${f(m.clear, 0)} s**`, m.bound, f(m.potential, 0), f(100 * Math.max(0, 1 - 9 / m.potential), 1) + "%"]);
  }
}
table(["encontro", "kit", "cap.", "mão", "inimigos", "vida total", "mana p/ limpar", "limite por spawn", "limite por mana", "duração estimada", "limitado por", "PV se todo ataque acertasse", "esquiva necessária com 9 PV"], rows);
say("Achado nº 2: nos encontros 04 e 05 o limite é a **regeneração de mana**, não o spawn: o jogador passa a maior parte do encontro sem poder atacar, com `max_alive` inimigos vivos perseguindo-o.");
say();

// ---------------------------------------------------------------- 4. HP economy
say("## 4. Economia de vida (PV) — Atual");
say();
say(`O jogador começa com ${data.tuning.base_health_pv} PV (3 corações); embaralhar custa ${data.tuning.shuffle_hp} PV; **recuperação disponível na rota**: r04 +1, r05 +2, Santuário +2 (+ carta Vida, custo 6, não conjurável com capacidade 4). Total de cura obrigatória: 3 PV.`);
say();
for (const kit of ["minimo", "completo"]) {
  const rr = [];
  let pool = data.tuning.base_health_pv;
  for (const st of STAGES) {
    const sk = results.atual.kits[kit].stages[st].skills.mediano;
    pool += HEALS[st] ?? 0;
    rr.push([st, f(sk.potential, 0), f(sk.potential * 0.15, 1), f(sk.potential * 0.3, 1), f(sk.potential * 0.5, 1), f(100 * Math.min(1, pool / sk.potential), 1) + "%", f(pool, 0)]);
  }
  say(`Kit **${kit}**:`);
  say();
  table(["encontro", "PV se TODO ataque acertasse", "atento (15%)", "mediano (30%)", "descuidado (50%)", "acerto máximo tolerado (PV acumulados)", "PV disponíveis acumulados"], rr);
}
say("MODELO: exposição por habilidade (premissas, §9); leia só comparativamente entre perfis. Uma coluna acima de ~9–12 PV = derrota provável naquele nível de habilidade. A telemetria real substitui estes números.");
say();

// ---------------------------------------------------------------- 5. boss
say("## 5. Boss — O Monstro Corrompido (três fases)");
say();
const b = data.boss;
say(`Vida ${b.max_health}; velocidade ${b.walk_speed}; fases em ${Math.round(b.phase2_at * 100)}% e ${Math.round(b.phase3_at * 100)}%; intervalo entre ataques ${b.attack_gap.join(" / ")} s; investida (aviso ${b.charge_windup} s, ${b.charge_distance} px a ${b.charge_speed} px/s, recuperação ${b.charge_recover} s, dano ${b.charge_damage}); golpe (aviso ${b.melee_windup} s, dano ${b.melee_damage}); leque (aviso ${b.fan_windup} s, ${b.fan_count} projéteis ×${b.fan_volleys}, dano ${b.fan_damage}); tentáculos (aviso ${b.tentacle_warning} s, a cada ${b.tentacle_every_nth.join("/")} ataques, ${Math.round(b.tentacle_aim_chance * 100)}% sob o jogador, dano ${b.tentacle_damage}).`);
say();
const bossRows = [];
for (const kit of ["minimo", "completo"]) {
  const x = results.atual.kits[kit].boss;
  bossRows.push([kit, x.mediano.hand.join("+"), f(x.mediano.mana, 0), x.mediano.card, f(x.mediano.offence, 0) + " s", f(x.mediano.attacks_total, 0), f(x.atento.damage, 1), f(x.mediano.damage, 1), f(x.descuidado.damage, 1), f(100 * Math.max(0, 1 - 9 / x.mediano.potential), 1) + "%"]);
}
table(["kit", "mão", "mana p/ matar", "carta", "tempo ofensivo", "ataques sofridos", "dano atento", "dano mediano", "dano descuidado"], bossRows);
say("Achado nº 3: a duração da luta é decidida pela OFENSIVA do jogador (mana), não pelo chefe; sem acertar mais rápido, o número de ciclos de ataque do chefe é alto e o PV de 9 não basta. A Ultimate só é destravada DEPOIS da derrota (integração da sombra), então não é recurso para esta luta.");
say();
say("Janelas de aviso (reação humana típica 0,3 s): " + [["investida", b.charge_windup], ["golpe", b.melee_windup], ["leque", b.fan_windup], ["tentáculo", b.tentacle_warning]].map(([n, w]) => `${n} ${w} s (${w >= 0.6 ? "folga" : w >= 0.4 ? "justo" : "**inevitável**"})`).join("; ") + ". O aviso do tentáculo (0,5 s) deixa 0,2 s de fuga (≈32 px) para os 45% que nascem sob o jogador: é o ponto mais próximo de um padrão inevitável.");
say();

// ---------------------------------------------------------------- 6. ultimate
say("## 6. Ultimate");
say();
say(`Carga: ${data.tuning.ultimate_kills} abates; forma: ${data.tuning.ultimate_duration} s; o chefe não conta abates; desbloqueio só após integrar a sombra; carga cheia na prova opcional (10 inimigos = menos que 12, por isso a prova enche direto). **Estimativa** (não medida): Monstro anda a 160 px/s (= Maguinho), vida própria 6 PV, soco (anim. 0,7–0,9 s) e disparo especial (3 projéteis grandes); sem invulnerabilidade durante a forma (apenas durante a animação de transformação). Frequência: 12 abates em encontros de 3–12 inimigos ⇒ ~1 ativação a cada 1–2 encontros do Mundo da Terra. Interação com mana/cartas: nenhuma (independente do baralho).`);
say();

// ---------------------------------------------------------------- 7. profile comparison
say("## 7. Perfis comparativos (Atual × Moderado × Desafiador)");
say();
for (const p of profiles) {
  say(`**${p.title}** — regen ${p.tuning.mana_regen}/s; Ultimate ${p.tuning.ultimate_kills} abates/${p.tuning.ultimate_duration} s; capacidade por estágio: ${Object.entries(p.mana_capacity_after).map(([k, v]) => `${k.slice(0, 3)}=${v}`).join(", ")}; cartas: ${JSON.stringify(p.cards)}; inimigos: ${JSON.stringify(p.enemies)}; encontros: ${JSON.stringify(p.encounters)}; chefe: ${JSON.stringify(p.boss)}.`);
  say();
}
const cmp = [];
const POOL = data.tuning.base_health_pv + 5; // 9 + 3 obrigatorios + 2 do Santuario
for (const p of profiles) {
  for (const kit of ["minimo", "completo"]) {
    const k = results[p.id].kits[kit];
    const P = STAGES.reduce((s, st) => s + k.stages[st].skills.mediano.potential, 0);
    const trav = STAGES.length * 45 + 40;
    const total = k.total_clear + trav + k.boss.mediano.offence + 40;
    const per = STAGES.map((st) => f(k.stages[st].skills.mediano.clear, 0)).join("/");
    cmp.push([p.id, kit, f(total / 60, 1) + " min", per + " s", f(P, 0), f(100 * Math.max(0, 1 - POOL / P), 1) + "%", f(100 * Math.max(0, 1 - 9 / k.boss.mediano.potential), 0) + "%", f(k.boss.mediano.offence, 0) + " s", k.hand_boss.join("+")]);
  }
}
table(["perfil", "kit", "duração estimada da run (sem dungeons)", "duração dos encontros 01/02/03/04/05", "PV se TODO ataque acertasse (01–05)", "esquiva necessária na rota (14 PV)", "esquiva necessária no chefe (9 PV)", "tempo ofensivo no chefe", "mão no chefe"], cmp);
say("Leitura: \"esquiva necessária\" = fração dos ataques inimigos que o jogador precisa evitar para sobreviver só com os PV disponíveis (sem regeneração). Habilidade humana plausível: 80–90% (telegraphs de olhos, esquiva); acima de ~95% o jogo é na prática irrealizável. É índice comparativo de MODELO, não probabilidade medida.");
say();

// ---------------------------------------------------------------- 8. mana capacity
say("## 8. Progressão de capacidade de mana — distribuições avaliadas");
say();
const dist = [
  { name: "Atual", cap: { r01: 3, r02: 4, r03: 4, r04: 4, r05: 4 }, note: "1 Expansão Arcana (r02). Vento (5) e Vida (6) nunca conjuráveis." },
  { name: "A — 1 por encontro principal", cap: { r01: 3, r02: 4, r03: 5, r04: 6, r05: 7 }, note: "5 expansões (r02..r05 + 1 inicial extra): todas as cartas usáveis a partir da r04; exige 4 melhorias novas." },
  { name: "B — Moderado (saltos em r03 e r05)", cap: { r01: 3, r02: 4, r03: 5, r04: 5, r05: 6 }, note: "3 expansões na rota; Vento usável na r03/Desafio, Vida na r05/Segredo; exige 2 melhorias novas." },
  { name: "C — Desafiador (tardio)", cap: { r01: 3, r02: 4, r03: 4, r04: 5, r05: 6 }, note: "Vento só após a r04 (Desafio), Vida só na r05; exige 2 melhorias novas." },
];
table(["distribuição", "cap. após 01", "02", "03", "04", "05", "cartas conjuráveis ao fim", "observação"], dist.map((d) => [d.name, d.cap.r01, d.cap.r02, d.cap.r03, d.cap.r04, d.cap.r05, ["basic 1", "water 2", "earth 3", "fire 4", "wind 5", "life 6"].filter((c) => Number(c.split(" ")[1]) <= d.cap.r05).map((c) => c.split(" ")[0]).join(", "), d.note]));
say("Restrições respeitadas por todas: início com 3, teto 10, regeneração contínua, custos inteiros, expansões progressivas, só gemas desbloqueadas exibidas, nada de 10 no início. **Mecanismo:** hoje só existe UMA melhoria de capacidade (`upg_arcane_1`, de uso único por perfil); distribuições com mais de +1 exigem acrescentar linhas ao `UpgradeCatalog` (`upg_arcane_2..`, mesmo mecanismo, dado novo) e usá-las em `reward`/`reward_value` dos encontros (dados). Sem isso a única alavanca de dados é o custo das cartas (Moderado reduz Vento 5→4 e Vida 6→5 como alternativa/complemento).");
say();

// ---------------------------------------------------------------- 9. assumptions
say("## 9. Premissas do modelo e o que a telemetria deve substituir");
say();
table(["premissa", "valor", "motivo"], Object.entries(ASSUMPTIONS).map(([k, v]) => [k, typeof v.value === "object" ? JSON.stringify(v.value) : v.value, v.why]));
say("Medições reais já existentes: velocidade do Porradeirinho (128 px/s medidos, `tests/test_enemy_speed.gd`); duração dos ataques/animações (cenas). Ainda sem medição: dano real recebido por encontro, tempo real por região, taxa de acerto, tempo contra o chefe — o modo `playtest -World` agora grava tudo isso (`user://telemetry`).");

writeFileSync(outMd, L.join("\n") + "\n");
writeFileSync(outJson, JSON.stringify(results, null, 1));
console.log(`wrote ${outMd} (${L.length} lines)`);
