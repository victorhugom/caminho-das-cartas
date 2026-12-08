# V22 Sprint 01 — Consolidação técnica da Terra V04 (D-110)

Data: 2026-12-08 · Branch: `demo/v22-earth-spikes` (sem push, sem merge) · Parâmetros da Terra: **inalterados** (5 espigões, 32 px, 0,08 s, alcance 160 px, dano 3, 10 MP, 1,10 s, 10 usos, raio de acerto provisório 14 px, área final 32 px, 1 aplicação por inimigo por lançamento).

## A. Regressões: `drag_real_mouse` quadros 21–23

**Causa conclusiva: alteração intencional.** Nesses quadros o cenário pressiona o mouse sobre a carta 4 do leque (Terra) e a dica (tooltip) dela aparece; o texto da Terra mudou de "Tiro de terra: projétil lento e pesado…" para "Espigões de terra em linha na direção da mira…".

Prova: o cenário foi rodado nos dois estados (worktree temporário em `c06e455` = M4.5 e a branch atual) com instantâneos nos quadros 20–24 (cenário temporário, removido):

| Quadro | Diferença de pixels M4.5 × Terra |
|---|---|
| 20, 24 | nenhuma |
| 21, 22, 23 | só a caixa (558,141)–(721,186): o texto da dica |

`probe_digest` igual nos 165 quadros (estado idêntico). Imagem: `img/drag_f22_m45_vs_earth.png` (em cima M4.5, embaixo Terra).

Classificação dos 10 cenários que reprovam no G6:

| Tipo | Cenários | Evidência |
|---|---|---|
| Preexistente (baselines anteriores ao M4.5 aguardando aprovação) | os 7 snapshots de `drag_real_mouse` (SSIM 0,985–0,992 contra o baseline antigo) e os demais cenários do M4.5 | mesmos resultados no gate do M4.5 |
| Alteração intencional da Terra | `card_select_fire` f126–134 (lançamento de Terra), `deck_fan_screen` f60–89 e `drag_real_mouse` f21–23 (texto da dica) | estado idêntico ao M4.5; só pixels esperados |
| Regressão nova | **nenhuma encontrada** | estado de jogo idêntico em todos os cenários reprovados |

Nenhum baseline foi atualizado.

## B. Os 9 testes detectam a ausência ou o comportamento errado

Ambiente: worktrees temporários fora do repositório (`<TOOLS>\wt-m45` em `c06e455` e `<TOOLS>\wt-mut` em `15e233f`), testbeds próprios; a branch de trabalho não foi tocada. Script: `<TOOLS>\omdc-v22\scripts\mutation_earth.py`; resultados brutos em `<TOOLS>\omdc-v22\evidence\mutation_earth.json`.

**Ausência total** (`c06e455` + o arquivo de testes de então): os casos **nem carregam** — `Could not find type "EarthSpikes"`, `Cannot find member "Delivery" in base "AbilityDef"`, `EARTH_SPIKE_COUNT` inexistente (log em `evidence\absence_m45.log`).

**Mutações** (uma troca de texto por vez, suíte da Terra rodada em seguida):

| # | Mutação | Resultado | Casos que falharam |
|---|---|---|---|
| M01 | Earth stays a projectile (delivery table empty) | MORTA | `test_earth_is_ground_spikes_and_keeps_its_card_numbers` |
| M02 | another card (water) also becomes spikes | MORTA | `test_the_other_shot_cards_still_fire_projectiles` |
| M03 | 4 spikes instead of 5 | MORTA | `test_an_open_line_has_five_spikes_32_px_apart_along_the_aim`, `test_spikes_rise_one_after_another`, `test_the_last_spike_bursts_over_the_area_but_middle_spikes_do_not` |
| M04 | spacing 48 px instead of 32 | MORTA | `test_the_first_wall_stops_the_line`, `test_the_last_spike_bursts_over_the_area_but_middle_spikes_do_not` |
| M05 | line ignores the wall (no cut) | MORTA | `test_the_first_wall_stops_the_line` |
| M06 | wall ray does not test bodies | MORTA | `test_the_first_wall_stops_the_line` |
| M07 | same enemy hurt more than once per cast | MORTA | `test_an_enemy_on_the_line_takes_the_card_damage_once` |
| M08 | burst on every spike | MORTA | `test_the_last_spike_bursts_over_the_area_but_middle_spikes_do_not` |
| M09 | no final burst | MORTA | `test_the_last_spike_bursts_over_the_area_but_middle_spikes_do_not` |
| M10 | cast node never frees itself | MORTA | `test_the_cast_frees_itself_after_its_animation` |
| M11 | invulnerable hurt boxes are hit | MORTA | `test_an_enemy_that_cannot_be_hurt_is_ignored` |
| M12 | double damage | MORTA | `test_an_enemy_on_the_line_takes_the_card_damage_once`, `test_the_last_spike_bursts_over_the_area_but_middle_spikes_do_not` |
| M13 | aim direction ignored (always right) | MORTA | `test_an_open_line_has_five_spikes_32_px_apart_along_the_aim` |
| M14 | all spikes at once (no interval) | MORTA (após reforço) (1ª rodada: sobreviveu; o teste do intervalo só olhava o 1º espigão e nenhum teste fixava o raio) | `test_spikes_rise_one_after_another` |
| M15 | no damage at all (spikes are decoration) | MORTA | `test_an_enemy_on_the_line_takes_the_card_damage_once` |
| M16 | hit radius 0 px (line never touches) | MORTA (após reforço) (1ª rodada: sobreviveu; o teste do intervalo só olhava o 1º espigão e nenhum teste fixava o raio) | `test_spikes_rise_one_after_another`, `test_the_hit_radius_of_a_spike_is_14_px` |
| M17 | Player ignores delivery (always projectile) | MORTA pelo cenário | `ability_earth_spikes`: 4 expectativas falham (`spikes`, `stopped`, `spike_hits`) |

17 mutações aplicadas, **17 mortas**: 15 pela suíte unitária (a 1ª rodada deixou sobreviver M14 e M16; os testes foram reforçados — 10 casos agora; o do intervalo usa `Engine.time_scale = 0.2` para não depender da velocidade da máquina (uma 1ª versão baseada em tempo real falhou sob carga e foi descartada) — e as duas mutações foram repetidas e morreram) e M17 pelo cenário.

Limite honesto: os testes unitários **não** cobrem o roteamento do `Player._cast` (M17); quem o cobre é o cenário `ability_earth_spikes` (rodado com a mutação M17 em `wt-mut`: o Eye morre pelo projétil, mas `spikes` nunca chega a 1/5 e `spike_hits` nunca chega a 1). Os 9 testes originais viraram 10 (`test_the_hit_radius_of_a_spike_is_14_px` novo; o do intervalo foi reforçado).

## C. Simulador de balanceamento

- `lib/sim.mjs`: comportamento de carta `spikes` (alcance como probabilidade, corte por parede como probabilidade, alvos extras, dano uma vez por inimigo, atraso `0,08 s × k`, mana paga mesmo ao errar). Premissas novas só são lidas por cartas `spikes`.
- `read_code.mjs` lê `_DELIVERY` e `EARTH_SPIKE_*`; `earthSpikesCard()` em `data/m4_hypotheses.mjs`; `cardsFromCode()` continua com a Terra-projétil (histórico).
- **Relatórios históricos preservados:** `run_m4_5.mjs` regerado e `git diff` vazio (byte a byte idêntico); `simulation-m4-0b.md` não foi tocado.
- Novo relatório: `earth-spikes-balance.md` (determinístico: duas gerações idênticas por `cmp`). Testes do simulador: 13/13 (4 novos).
- Leitura: com as premissas atuais (alvo dentro dos 160 px em 80 % dos usos, parede 10 %), a Terra de espigões **mata filas de Eyes mais devagar** (~50 s contra ~39 s para 20 Eyes), e é **ligeiramente melhor em grupos** (3,8 s contra 4,0 s para 4 Eyes). A premissa de alcance domina o resultado; só o playtest a responde (tabela de sensibilidade §5 do relatório).

## D. Validação visual

Cenários novos (todos determinísticos em 3 execuções, 0 erros do motor, expectativas atendidas; **baselines não criados**):

| Cenário | Prova | Resultado |
|---|---|---|
| `ability_earth_directions` | 8 direções (0°, 45°, …, 315°), um dummy Eye a 110 px em cada direção | cada Eye na linha morre e só ele; nenhum antes do próprio lançamento; 8 lançamentos, 8 salvas, nós liberados |
| `ability_earth_wall` | (1) parede a 100 px com Eye atrás; (2) parede além do alcance; (3) Eye antes da parede; (4) parede no pivô | (1) 2 espigões, Eye atrás intacto; (2) 5 espigões, Eye morre; (3) 4 espigões, Eye morre; (4) lançamento bloqueado como qualquer tiro (sem mana, sem recarga, Eye intacto) |
| `ability_earth_arena` | a arena de playtest | 14 dummies; 1 lançamento mata exatamente o grupo alinhado (4 renascimentos) |

Pranchas: `img/board_8dir_t10.png` e `img/board_8dir_t16.png` (8 direções, 10 e 16 quadros após o lançamento), `img/board_walls.png` (4 casos × 2 instantes).

Verificações:

- **Alinhamento e direção:** nas 8 direções os espigões ficam exatamente sobre a linha da mira, em passos de 32 px. Os sprites **não giram** (são espigões no chão, sempre verticais): em diagonais e na vertical a leitura é boa.
- **Escala/pivô:** 32×32 nativos, filtro nearest, pivô (16,25); crescimento pequeno → médio → grande → grande com explosão no último; sem blur.
- **Sincronização do dano:** o Eye morre quando o espigão que o alcança sobe (espigão 2 a 4, conforme a distância; o hurt box do Eye fica 15 px acima dos pés); nunca antes. Os impactos brancos aparecem sobre o Eye atingido.
- **Paredes:** ver tabela; o corte da linha e o bloqueio no pivô se comportam como o tiro comum.
- **Profundidade:** os espigões são desenhados na cena (sem y-sort): quando a linha sai para cima o primeiro espigão fica **atrás** do jogador e da carta, e é parcialmente coberto por eles.
- **Achado visual (decisão para o diretor):** a base dos espigões fica na altura da carta orbital (~28 px acima dos pés do jogador), então eles parecem "flutuar" um pouco em relação ao chão onde o jogador pisa. Descer a linha até os pés mudaria a geometria de acerto (os hurt boxes dos Eyes ficam a 15 px dos pés) e o alcance efetivo; **não foi alterado** por não ser decisão puramente técnica.

## E. Ambiente de playtest

Debug apenas (`OS.is_debug_build()`), nenhum `.tscn` tocado, segue o padrão do `UpgradePlaytest`: `player/abilities/earth_playtest.gd` + `Player.debug_earth_arena()` + `playtest.ps1 -Earth`.

Estações em torno do jogador (rótulos no chão): **1 alvo** (esquerda), **grupo alinhado** (4 alvos ao norte), **grupo disperso** (5 alvos a leste/nordeste), **alcance máximo** (régua de 32 px a leste, marca de 160 px mais clara, alvos a 150 e 215 px), **paredes** (2 paredes brancas, cada uma com um alvo atrás que **não** deve morrer) e **3 Eyes vivos** a noroeste/oeste para combate em movimento. Os dummies não perseguem nem atiram e voltam 2 s depois de morrer; com `-Earth` a mão do jogador é Básico, Terra e Fogo (teclas 1, 2 e 3), para comparar a Terra com o tiro livre e com um projétil.

Iniciar: `.\tools\playtest.ps1 -Fresh -Earth` (slot "playtest" novo; o perfil real não é tocado). Teclas 1–3 escolhem a carta, botão esquerdo/Espaço dispara. Sem `-Earth` o jogo se comporta como antes.

Comparação final (gate com `-BaseRef c06e455`, última rodada completa da suíte × a do M4.5 `suite-20261206-223528`): nos **10 cenários que reprovam, o estado do jogo é idêntico (`probe_digest`)**; 7 deles são **idênticos também em pixels** (reprovam só contra o baseline antigo, como no M4.5); os 3 com diferença de pixels são os esperados: `card_select_fire` (9 quadros), `deck_fan_screen` (30 quadros, texto da dica) e `drag_real_mouse` (3 quadros: f21–23).

## Estado dos gates (`gate.ps1 -BaseRef c06e455`, log `<TOOLS>\gate-v22-sprint01.txt`)

| Gate | Estado | Observação |
|---|---|---|
| G1 escopo | FAIL (artefato do comando) | só listou os PNG/`.import` de `assets/props/projectile/earth_v04/`, que a minha lista de caminhos desta rodada não cobria; no gate anterior da Terra (que os cobria) deu PASS |
| G2 estático | PASS | `check.ps1` OK |
| G3 gdUnit | PASS | 419/419 (10 da Terra + 4 da arena); 9 execuções completas seguidas sem falha após o ajuste do teste de intervalo (1 falha única e não reproduzida numa rodada logo após copiar arquivos) |
| G3 infra | FAIL | `test_policy.mjs` #11: cenários sem baseline e sem exceção documentada (os 4 do M4.5 + os 4 da Terra); **não** foi criada exceção em `scenario_policy` para não mascarar o gate |
| G3 recolor | PASS | |
| G4 parse | PASS | |
| G5 comportamento | FAIL | só por baselines (10 diferenças + 8 sem baseline); estado idêntico ao M4.5 |
| G6 visual | FAIL | idem: 10 comparações reprovadas, 8 cenários sem baseline; aprovação humana pendente |
| G7 exportação | PASS | pck 48,4 MB, sem arquivos de desenvolvimento |
| G8 limitações | PASS | |
