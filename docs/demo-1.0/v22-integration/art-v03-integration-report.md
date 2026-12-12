# Integração artística V03 + props V02/V03 — relatório (2026-12-12)

Branch `feature/art-v03-integration` (base `a41d754f`; HEAD ao iniciar `5aa8d8aa`). Nada foi enviado (`push`) nem mesclado.
Baselines e goldens: **nenhum alterado**.

## 1. Estado inicial e preservação
Worktree com ~380 entradas de outras frentes (áudio, menu, `project.godot`, `levels/lobby.tscn`, `.import`, `.uid`).
Todas preservadas: o commit seletivo usa só caminhos explícitos (lista em `paths_props.txt`, fora do repo).

## 2. Pacotes aplicados
| Pacote | SHA-256 conferido | Pendentes | Trocados | Reaplicação |
|---|---|---|---|---|
| Artes complementares V03 (cartas/VFX/UI) | sim | 125 arquivos importados sem sobrescrever | — | — |
| Props V02 (corrupção + pedestal) | `402a9b0d…170f` | 104 | 104 | 104 já aplicados, 0 pendentes |
| Props antigos V03 | `91898080…247a` | 70 (40 dependências OK) | 70 | 70 já aplicados, 0 pendentes |

Backups e recibos: `D:\Dev\Gamedev\_tools\omdc-v03-props\backups\props_v02_…` e `props_legados_v03_…`.
Sem conflitos; hashes e manifestos intactos. As 36 cópias regionais das árvores seguem a V03 (não restauradas).

## 3. Código e testes alterados (esta frente)
`player/abilities/anim_fx.gd` (novo), `heal_effect.gd` (aura de cura), `fire_meteor.gd` (telegrafia V03 só quando o raio é 32;
a Brasa, raio 24, mantém o anel procedural), `world/region_pedestal.gd` (V02), `player/upgrades/upgrade_catalog.gd`,
`cards/defs/{life,ember,water_lance}.tres` (via `edit-card.ps1`), `tools/balance/data/catalog.json` (regenerado por
`export-catalog.ps1`), `tests/test_art_v03.gd` (novo), `tests/test_upgrades.gd`, `tests/test_ui_components.gd`.
Mecânicas, dano, custos, raridades e flags `experimental` **inalterados**.

## 4. Testes
* `validate.ps1 -Mode Quick` (test_art_v03): check PASS, 8/8, engine PASS.
* Suíte gdUnit completa: 903 casos, 0 erros, 6 falhas — **todas causadas pela arte de cartas (etapas 1–2), nenhuma pelos props V02/V03**:
  3 × `catalog.json` desatualizado (regenerado), 2 × `test_ui_components` (descrevia a Vidinha sem face; atualizado),
  1 × `test_original_cards_migration` (golden espera `life.orbit_key` vazio; hoje `vida`).
* **Pendente de decisão:** o golden `tests/data/original_cards_golden.json` NÃO foi alterado. Enquanto não for aprovado, esse
  teste falha de propósito.
* Erro de motor `material null` em `void_chromatic.gd:186` (teste de decoração das dungeons, renderer dummy headless): não
  relacionado à arte; registrar no backlog técnico.
* `tools/m2_chromatic/test_recolor.py` (M2): NÃO EXECUTADO; usa referências do fluxo antigo e não é declarado aprovado.
* Validação completa (`-Mode Full`/gate): NÃO EXECUTADA; os cenários exigem baselines que não existem/aguardam aprovação.

## 5. Validação visual (janela real)
11 cenários rodaram sem erro de motor: regiões 01–06, `polish_card_drops`, `ability_fire_meteor`, `world_bridge_gate_01`,
`boss_fight_region_06`, `world_encounter_r01`. Resultado do suite: `NO-BASELINE` (esses cenários nunca tiveram baseline aprovado).
Capturas (45 PNGs): `D:\Dev\Gamedev\_tools\omdc-v03-props\capturas\`.
Observações: paleta coerente de azul a vinho entre as regiões; contornos limpos, sem halo; pedestais atrás do Maguinho com o
verso visível; ponte contínua; anel de telegrafia V03 no meteoro.
**Não observado:** animação de cura (sem cenário), portal legado (fora de quadro), interiores das dungeons, baús/portões/alavancas
em todos os estados, desempenho em combate intenso. Isto é inspeção por capturas, **não** aprovação artística.

## 6. Decisões pendentes da direção
1. Golden das originais (`life.orbit_key` = `vida`).
2. Ultimate: manter a composição atual (88×132); o candidato 40×60 está importado, não ligado.
3. Corrupção V02: aprovação artística provisória.
4. Pedestais/portal/tela final V03 (`assets/world/pedestais`, `portal`, `assets/ui/tela_final`) importados, não ligados.
5. Pickups animados e animação de desbloqueio da esfera de mana: importados, sem ponto de ligação encontrado.
6. Toast de upgrade ainda usa o ícone legado.

Inventário: `art-pendencias.csv` (colunas de produção/importação/integração/validação).
