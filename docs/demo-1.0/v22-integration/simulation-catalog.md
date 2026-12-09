# Simulação do catálogo — economia de mana V01 (gerado, não editar)

> Gerado por `node tools/balance/run_catalog.mjs` a partir de `tools/balance/data/catalog.json` (exportado de `cards/defs/*.tres` por `tools\export-catalog.ps1`).
> **Descreve** as cartas atuais; não rebalanceia nada. Números de CATÁLOGO vêm dos recursos, premissas de MODELO estão listadas no fim; nada aqui é medição de jogo.

Economia: capacidade inicial **3** (máx. **10**), regeneração **0.5/s**, custos inteiros 1–10, começa cheia. Dano-base 1. Cartas experimentais fora (use `--experimental`).

## 1. Cartas (catálogo) e indicadores na economia de referência

| carta | entrega | custo | recarga s | dano/cast | dano/mana | DPS sustentado | cura/mana | tempo médio entre casts s | limita | alvos em grupo de 5 | dano em grupo/cast | DPS em grupo |
|---|---|---:|---:|---:|---:|---:|---:|---:|---|---:|---:|---:|
| basic | projectile | 1 | 0.45 | 1.00 | 1.00 | 0.50 | 0.00 | 1.88 | mana | 1.00 | 1.00 | 0.50 |
| fire | meteor | 4 | 0.90 | 2.50 | 0.63 | 0.00 | 0.00 | - | capacity | 3.56 | 8.90 | 0.00 |
| water | projectile | 2 | 0.35 | 1.50 | 0.75 | 0.38 | 0.00 | 3.87 | mana | 1.00 | 1.50 | 0.38 |
| wind | projectile | 5 | 0.75 | 2.00 | 0.40 | 0.00 | 0.00 | - | capacity | 1.00 | 2.00 | 0.00 |
| earth | sequential | 3 | 1.10 | 3.00 | 1.00 | 0.50 | 0.00 | 6.00 | mana | 2.20 | 6.60 | 1.10 |
| life | instant | 6 | 8.00 | 0.00 | 0.00 | 0.00 | 0.50 | - | capacity | 0.00 | 0.00 | 0.00 |

`limita`: **mana** = a regeneração segura a carta (custo ÷ taxa > recarga); **cooldown** = só a recarga; **capacity** = custo maior que a capacidade desbloqueada.

## 2. Dependência da capacidade desbloqueada (regeneração 0,5/s, começa cheia)

| carta | cap 3: casts em 10 s | cap 4: casts em 10 s | cap 5: casts em 10 s | cap 6: casts em 10 s | cap 7: casts em 10 s | cap 8: casts em 10 s | cap 9: casts em 10 s | cap 10: casts em 10 s |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| basic | 8 | 9 | 10 | 11 | 11 | 12 | 13 | 14 |
| fire | — | 2 | 2 | 2 | 3 | 3 | 3 | 3 |
| water | 4 | 4 | 5 | 5 | 6 | 6 | 7 | 7 |
| wind | — | — | 2 | 2 | 2 | 2 | 2 | 3 |
| earth | 2 | 3 | 3 | 3 | 4 | 4 | 4 | 4 |
| life | — | — | — | 1 | 2 | 2 | 2 | 2 |

“—” = a carta não pode ser conjurada (custo > capacidade). O DPS sustentado não depende da capacidade (só da taxa); o que a capacidade compra é a **rajada de abertura** e a reserva para trocar de carta.

## 3. Eficiência em diferentes taxas de regeneração (capacidade 3)

| carta | 0.25/s: DPS (uso %) | 0.5/s: DPS (uso %) | 1/s: DPS (uso %) | 2/s: DPS (uso %) |
|---|---:|---:|---:|---:|
| basic | 0.25 (11%) | 0.50 (22%) | 1.00 (45%) | 2.00 (90%) |
| fire | — | — | — | — |
| water | 0.19 (4%) | 0.38 (9%) | 0.75 (18%) | 1.50 (35%) |
| wind | — | — | — | — |
| earth | 0.25 (9%) | 0.50 (18%) | 1.00 (37%) | 2.00 (73%) |
| life | — | — | — | — |

“uso %” = quanto do ritmo máximo permitido só pela recarga a carta consegue sustentar com aquela regeneração (100 % = a mana não limita).

## 4. Premissas do MODELO

* `horizon` = 60 — seconds simulated per card (one minute of continuous use)
* `burst_window` = 10 — seconds of the 'opening burst' indicator (balance starts full)
* `group_size` = 5 — enemies in a group for the group-potential indicator (a typical Eye cluster)
* `cluster_radius` = 40 — px: the group is spread over a circle of this radius around the aimed enemy
* `line_extra_chance` = 0.3 — chance each other group member stands on a piercing shot / spike line (same value as the M4 simulator)
* `regen_sweep` = [0.25,0.5,1,2] — regeneration rates (units/s) compared; 0.5 is the approved reference
* `capacity_sweep` = [3,4,5,6,7,8,9,10] — unlocked capacities compared (start 3, maximum 10)

Entrega: projétil simples/múltiplo divide o dano do cast entre os projéteis; sequencial (espigões) fere cada alvo uma vez por cast; meteoro/área acertam quem está dentro do raio, com latência (conjuração + queda) antes do dano.
