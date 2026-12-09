// Sprint 06 — report of the current economy from the REAL catalog. Usage:
//   .\tools\export-catalog.ps1                       (refresh data/catalog.json from cards/defs/*.tres)
//   node tools/balance/run_catalog.mjs [--experimental] [--out <file.md>]
// Deterministic: same catalog => byte-identical report. It describes the cards, it NEVER rebalances them.
import { readFileSync, writeFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";
import { analyze, ASSUMPTIONS } from "./lib/catalog_sim.mjs";

const here = dirname(fileURLToPath(import.meta.url));
const args = process.argv.slice(2);
const includeExperimental = args.includes("--experimental");
const outAt = args.indexOf("--out");
const outPath = outAt >= 0 ? args[outAt + 1] : join(here, "..", "..", "docs", "demo-1.0", "v22-integration", "simulation-catalog.md");
const catalog = JSON.parse(readFileSync(join(here, "data", "catalog.json"), "utf8"));
const r = analyze(catalog, { includeExperimental });
const f = (v, d = 2) => (v === null || v === undefined ? "-" : Number(v).toFixed(d));
const lines = [];
const say = (s = "") => lines.push(s);

say("# Simulação do catálogo — economia de mana V01 (gerado, não editar)");
say();
say("> Gerado por `node tools/balance/run_catalog.mjs` a partir de `tools/balance/data/catalog.json` (exportado de `cards/defs/*.tres` por `tools\\export-catalog.ps1`).");
say("> **Descreve** as cartas atuais; não rebalanceia nada. Números de CATÁLOGO vêm dos recursos, premissas de MODELO estão listadas no fim; nada aqui é medição de jogo.");
say();
const m = r.game.mana;
say(`Economia: capacidade inicial **${m.start_capacity}** (máx. **${m.max_capacity}**), regeneração **${m.regen_per_second}/s**, custos inteiros ${m.cost_min}–${m.cost_max}, começa cheia. Dano-base ${r.game.base_damage}. ${includeExperimental ? "Inclui cartas experimentais." : "Cartas experimentais fora (use `--experimental`)."}`);
say();
say("## 1. Cartas (catálogo) e indicadores na economia de referência");
say();
say("| carta | entrega | custo | recarga s | dano/cast | dano/mana | DPS sustentado | cura/mana | tempo médio entre casts s | limita | alvos em grupo de 5 | dano em grupo/cast | DPS em grupo |");
say("|---|---|---:|---:|---:|---:|---:|---:|---:|---|---:|---:|---:|");
for (const c of r.cards) {
	const x = c.at_reference;
	const hits = c.model.damage > 0 ? x.group_damage_per_cast / c.model.damage : 0;
	say(`| ${c.model.id} | ${c.model.delivery} | ${c.model.cost} | ${f(c.model.cooldown)} | ${f(c.model.damage)} | ${f(x.damage_per_mana)} | ${f(x.sustained_dps)} | ${f(x.heal_per_mana)} | ${f(x.mean_gap)} | ${x.limiter} | ${f(hits)} | ${f(x.group_damage_per_cast)} | ${f(x.group_sustained_dps)} |`);
}
say();
say("`limita`: **mana** = a regeneração segura a carta (custo ÷ taxa > recarga); **cooldown** = só a recarga; **capacity** = custo maior que a capacidade desbloqueada.");
say();
say("## 2. Dependência da capacidade desbloqueada (regeneração 0,5/s, começa cheia)");
say();
say(`| carta | ${ASSUMPTIONS.capacity_sweep.value.map((c) => `cap ${c}: casts em ${ASSUMPTIONS.burst_window.value} s`).join(" | ")} |`);
say(`|---|${ASSUMPTIONS.capacity_sweep.value.map(() => "---:").join("|")}|`);
for (const c of r.cards) say(`| ${c.model.id} | ${r.by_capacity[c.model.id].map((x) => (x.castable ? x.burst_casts : "—")).join(" | ")} |`);
say();
say("“—” = a carta não pode ser conjurada (custo > capacidade). O DPS sustentado não depende da capacidade (só da taxa); o que a capacidade compra é a **rajada de abertura** e a reserva para trocar de carta.");
say();
say("## 3. Eficiência em diferentes taxas de regeneração (capacidade 3)");
say();
say(`| carta | ${ASSUMPTIONS.regen_sweep.value.map((x) => `${x}/s: DPS (uso %)`).join(" | ")} |`);
say(`|---|${ASSUMPTIONS.regen_sweep.value.map(() => "---:").join("|")}|`);
for (const c of r.cards) say(`| ${c.model.id} | ${r.by_regen[c.model.id].map((x) => (x.castable ? `${f(x.sustained_dps)} (${f(x.utilization * 100, 0)}%)` : "—")).join(" | ")} |`);
say();
say("“uso %” = quanto do ritmo máximo permitido só pela recarga a carta consegue sustentar com aquela regeneração (100 % = a mana não limita).");
say();
say("## 4. Premissas do MODELO");
say();
for (const [k, a] of Object.entries(ASSUMPTIONS)) say(`* \`${k}\` = ${JSON.stringify(a.value)} — ${a.why}`);
say();
say("Entrega: projétil simples/múltiplo divide o dano do cast entre os projéteis; sequencial (espigões) fere cada alvo uma vez por cast; meteoro/área acertam quem está dentro do raio, com latência (conjuração + queda) antes do dano.");
writeFileSync(outPath, lines.join("\n") + "\n");
console.log(`[run_catalog] ${r.cards.length} cards -> ${outPath}`);
