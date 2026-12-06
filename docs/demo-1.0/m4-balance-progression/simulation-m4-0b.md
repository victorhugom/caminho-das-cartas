# M4.0b — Resultados do simulador de balanceamento (gerado)

> **Arquivo gerado** por `node tools/balance/run_m4_0b.mjs` (balance_version `m4.0b-sim-1`, 300 sementes por cenário). Não editar à mão.
> Rótulos: **[CÓDIGO]** lido do repositório · **[ANALÍTICO]** fórmula exata sobre os dados · **[SIMULADO]** Monte Carlo com as premissas da §2 · **nenhum** número aqui é medição de gameplay real.

## 1. [CÓDIGO] Valores atuais lidos do repositório

| Carta (M3) | Dano | Mana | Cooldown (s) | Veloc. projétil (px/s) |
|---|---|---|---|---|
| basic | 1,0 | 0 | 0,45 | 207 |
| fire | 2,5 | 12 | 0,50 | 207 |
| water | 1,5 | 8 | 0,35 | 230 |
| wind | 2,0 | 15 | 0,75 | 345 |
| earth | 3,0 | 10 | 1,10 | 173 |
| life | 0,0 | 25 | 8,00 | — |

Mana: máx. 100, regeneração 8/s, abate comum +5, chefe +0 · Vidinha cura 3 · capacidade 12 · mão 3 · shuffle −1 PV · vida padrão 9.
Jogador: 160 px/s, dash 320 px/s por 0.35 s, recarga declarada 1 s **decrementada 2× por quadro** (≈ 0,50 s efetivos; o dash dá invulnerabilidade: `can_take_damage()`).
Inimigos: Eye 3 PV / 32 px/s · TriEye 3 PV / 64 px/s declarados com **2 chamadas de `move_and_slide()`** · chefe 50 PV / 80 px/s.

### Conteúdo das cenas

| Área | Eye | TriEye | Grupos (ligação 250 px) | Ondas de ≤ 6 | Cartas (id → habilidade) | Chave |
|---|---|---|---|---|---|---|
| dungeon_2 | 6 | 0 | 2, 2, 2 | 3 | `DUENGON_02_CARD_01` → life<br>`DUENGON_02_CARD_01` → earth | `DUENGON_02_GOLD_KEY` |
| dungeon_4 | 5 | 10 | 15 | 4 | `DUENGON_04_CARD_01` → **sem mapeamento** (card_config_basic_shoot_double.tres)<br>`DUENGON_04_CARD_02` → life<br>`DUENGON_04_CARD_03` → water | `DUENGON_04_GOLD_KEY` |
| dungeon_1 | 5 | 14 | 9, 3, 4, 2 + 1 isolados | 7 | `DUENGON_01_CARD_01` → fire | `DUENGON_01_GOLD_KEY` |
| dungeon_3 | 14 | 14 | 27 + 1 isolados | 8 | `DUENGON_03_CARD_01` → life<br>`DUENGON_03_CARD_02` → earth | `DUENGON_03_GOLD_KEY` |
| main | 41 | 65 | 2, 3, 4, 3, 11, 7, 2, 2, 2, 3, 3, 9, 2, 3, 2, 4, 9 + 35 isolados | 59 | `transformsausicha1` → **sem mapeamento** (card_config_transform_sausage.tres)<br>`mainhealth1` → wind<br>`mainhealth2` → earth<br>`maindoubleshoot2` → fire<br>`maindoubleshoot2` → water<br>`mainairshot1` → wind<br>`mainhealth3` → life<br>`mainhealth4` → life<br>`mainhealth5` → life | **item_id vazio** |

**`item_id` duplicados:** dungeon_2: `DUENGON_02_CARD_01` ×2 · main: `maindoubleshoot2` ×2.

## 2. Premissas do modelo (não vêm do código; substituir por medições de playtest)

| Premissa | Valor | Por quê |
|---|---|---|
| dt | `0.05` | time step of the Monte Carlo (s) |
| accuracy | `0.75` | median player: 3 of 4 aimed shots hit a slow target (no playtest data yet) |
| moving_target_penalty | `0.35` | hit chance x (1 - k * target_speed / projectile_speed): slower projectiles miss moving targets more |
| eye_fire_period | `0.9` | Eye attack animation 0.6 s + 0.3 s wait (audit §4) |
| eye_hit_chance | `0.1` | share of Eye projectiles that reach a moving, dashing player (calibrated: mildest value tried, see report §0) |
| eyes_with_line_of_sight | `3` | at most 3 Eyes shoot at the same time (walls, distance) |
| trieye_engage_distance | `[110,250]` | uniform px when the fight starts (tracking distance 250) |
| trieye_effective_speed | `128` | 64 declared x 2 move_and_slide() calls (code); not yet measured |
| trieye_attack_period | `1` | TriEye attack animation 1.0 s (audit §4) |
| trieye_hit_chance | `0.15` | melee swings that land on a player who keeps moving and dashing (calibrated, report §0) |
| max_simultaneous | `4` | chained clusters are fought in waves of at most 4 enemies (calibrated, report §0) |
| pierce_extra_chance | `0.3` | each other alive enemy is on the line of a piercing shot with this chance |
| area_extra_chance | `0.35` | each other alive enemy is inside a 32 px burst with this chance |
| boss | `{"hp":50,"cycle":[["spin",0.3,1.9],["super",0.2,3],["melee",0.5,1.4]],"contact":2,"hit_chance_per_s":0.08}` | VoidBoss: spin/super are invulnerable (code), melee window 1.4 s (assumed); contact damage 2 (scene); 0.08 contacts/s (calibrated) |
| rest_between_encounters | `6` | seconds of walking between two fights (regen accrues, no combat) |
| switch_delay | `0.15` | time a human needs to press another card key while holding fire |
| hazard_scale | `1` | multiplies every enemy hit chance: 1 = calibrated median player, 0.5 = cautious/skilled player (report §0) |
| agility_dodge | `0.6` | each +1% movement speed lowers enemy hit chances by 0.6% (relative) |

## 3. [ANALÍTICO] Cartas: M3 (código) × hipóteses M4

### 3.1 M3 com a economia atual (100 MP, 8/s, +5 por abate) — reproduz a auditoria §7

| Carta | DPS teórico | DPS sust. (só regen) | Tiros p/ 3 PV | Dano excedente | Mana p/ abate | Dano da barra cheia |
|---|---|---|---|---|---|---|
| basic | 2,22 | 2,22 | 3 | 0,0 | 0 | ∞ |
| fire | 5,00 | 1,67 | 2 | 2,0 | 24 | 20,0 |
| water | 4,29 | 1,50 | 2 | 0,0 | 16 | 18,0 |
| wind | 2,67 | 1,07 | 2 | 1,0 | 30 | 12,0 |
| earth | 2,73 | 2,40 | 1 | 0,0 | 10 | 30,0 |

### 3.2 Hipóteses M4 com a economia da hipótese (30 MP, 1 MP/s, +20 por abate)

| Carta | Dano/cast | Mana | CD | DPS teórico | DPS sust. só regen | Tiros 3 PV / 6 PV / 50 PV | Excedente 3 PV | TTK 3 PV (s) | Mana p/ abate | Precisão de equilíbrio¹ | Dano da barra cheia (30) |
|---|---|---|---|---|---|---|---|---|---|---|---|
| basic | 1,00 | 0 | 0,45 | 2,22 | 2,22 | 3 / 6 / 50 | 0,0 | 0,90 | 0 | — | ∞ |
| rajada | 0,50 (2×0,25) | 0 | 0,22 | 2,27 | 2,27 | 6 / 12 / 100 | 0,0 | 1,10 | 0 | — | ∞ |
| rajada_1p | 0,50 | 0 | 0,22 | 2,27 | 2,27 | 6 / 12 / 100 | 0,0 | 1,10 | 0 | — | ∞ |
| pesado | 2,00 | 0 | 0,90 | 2,22 | 2,22 | 2 / 3 / 25 | 1,0 | 0,90 | 0 | — | ∞ |
| pesado_3 | 3,00 | 0 | 1,35 | 2,22 | 2,22 | 1 / 2 / 17 | 0,0 | 0,00 | 0 | — | ∞ |
| fire | 2,50 | 12 | 0,50 | 5,00 | 0,21 | 2 / 3 / 20 | 2,0 | 0,50 | 24 | 120 % | 5,0 |
| fire_plain | 2,50 | 12 | 0,50 | 5,00 | 0,21 | 2 / 3 / 20 | 2,0 | 0,50 | 24 | 120 % | 5,0 |
| water | 1,50 | 8 | 0,35 | 4,29 | 0,19 | 2 / 4 / 34 | 0,0 | 0,35 | 16 | 80 % | 4,5 |
| wind | 2,00 | 15 | 0,75 | 2,67 | 0,13 | 2 / 3 / 25 | 1,0 | 0,75 | 30 | 150 % | 4,0 |
| wind_lite | 1,50 | 12 | 0,70 | 2,14 | 0,13 | 2 / 4 / 34 | 0,0 | 0,70 | 24 | 120 % | 3,0 |
| earth_10 | 3,00 | 10 | 1,10 | 2,73 | 0,30 | 1 / 2 / 17 | 0,0 | 0,00 | 10 | 50 % | 9,0 |
| earth_15 | 3,00 | 15 | 1,10 | 2,73 | 0,20 | 1 / 2 / 17 | 0,0 | 0,00 | 15 | 75 % | 6,0 |
| earth_20 | 3,00 | 20 | 1,10 | 2,73 | 0,15 | 1 / 2 / 17 | 0,0 | 0,00 | 20 | 100 % | 3,0 |
| explosion | 3,00 | 25 | 6,00 | 0,50 | 0,12 | 1 / 2 / 17 | 0,0 | 0,00 | 25 | 125 % | 3,0 |

¹ Precisão mínima para que **só os abates** paguem a mana dos tiros (mana por abate ÷ 20). Abaixo de 100 % a carta se paga pelos abates; acima de 100 % ela **nunca** se paga sem a regeneração. Fogo com queimadura e Água com lentidão têm efeitos extras não contados aqui.

### 3.3 [ANALÍTICO] DPS esperado com acerto (precisão 75 %, penalidade de alvo em movimento 0.35)

| Carta | Acerto Eye (32) | Acerto TriEye (128) | Acerto chefe (80) | DPS esp. Eye | DPS esp. TriEye | DPS esp. chefe (sem invuln.) |
|---|---|---|---|---|---|---|
| basic | 71 % | 59 % | 65 % | 1,58 | 1,31 | 1,44 |
| rajada | 72 % | 62 % | 67 % | 1,63 | 1,41 | 1,52 |
| rajada_1p | 72 % | 62 % | 67 % | 1,63 | 1,41 | 1,52 |
| pesado | 70 % | 56 % | 63 % | 1,56 | 1,23 | 1,40 |
| pesado_3 | 70 % | 56 % | 63 % | 1,56 | 1,23 | 1,40 |
| fire | 71 % | 59 % | 65 % | 3,55 | 2,94 | 3,24 |
| fire_plain | 71 % | 59 % | 65 % | 3,55 | 2,94 | 3,24 |
| water | 71 % | 60 % | 66 % | 3,06 | 2,59 | 2,82 |
| wind | 73 % | 65 % | 69 % | 1,94 | 1,74 | 1,84 |
| wind_lite | 73 % | 65 % | 69 % | 1,55 | 1,40 | 1,48 |
| earth_10 | 70 % | 56 % | 63 % | 1,91 | 1,51 | 1,71 |
| earth_15 | 70 % | 56 % | 63 % | 1,91 | 1,51 | 1,71 |
| earth_20 | 70 % | 56 % | 63 % | 1,91 | 1,51 | 1,71 |
| explosion | 75 % | 75 % | 75 % | 0,37 | 0,37 | 0,37 |

## 4. [SIMULADO] Troca de cartas durante cooldowns independentes (alvo parado, precisão 100 %, 60 s)

"Uma carta" = só a primeira carta da mão. "Troca oportunista" = atira com a carta selecionada; se ela estiver em recarga, troca (0.15 s de reação) para outra pronta. "Trava global" = a mesma troca, mas todo disparo bloqueia os outros disparos pela cadência da carta usada (proposta).

| Mão | Uma carta (DPS) | Troca oportunista (DPS) | Troca com trava global (DPS) |
|---|---|---|---|
| Básico | 2,23 | 2,23 | 2,23 |
| Rajada (Tiro Duplo, 2 projéteis) | 2,01 | 2,01 | 2,01 |
| Pesado | 2,23 | 2,23 | 2,23 |
| Básico + Rajada + Pesado (todos grátis) | 2,23 | 4,42 | 2,23 |
| Básico + Pesado | 2,23 | 3,82 | 2,23 |
| Fogo + Água + Básico (30 MP, 1/s) | 0,29 | 2,43 | 2,27 |

## 5. Calibração e níveis de perigo

Única âncora real: o playtest aprovado (D-93) **completou a jornada** com a configuração do M3 (9 PV, 100 MP, 8 MP/s, Vidinha ilimitada). As chances de acerto dos inimigos (§2) foram fixadas nos **menores** valores testados que mantêm essa configuração vencedora; como ela vence em praticamente qualquer ajuste (regeneração alta + cura ilimitada), **a âncora é fraca**. Por isso todo resultado de partida aparece em dois níveis: **perigo 1,0 (jogador médio)** e **perigo 0,5 (jogador cauteloso)**. A medição do dano real recebido por área (telemetria de playtest) é o primeiro item do lote 1.

| Perigo | Vitória M3 (simulada) | PV perdidos na jornada | PV curados | Duração (min, simulada) |
|---|---|---|---|---|
| 1,0 (médio) | 100 % | 35,3 | 34,3 | 12,3 |
| 0,5 (cauteloso) | 100 % | 17,7 | 16,5 | 12,3 |

## 6. [SIMULADO] Economia de mana: capacidade × regeneração × abate

Cenário: mão **Básico + Fogo + Água** (sem Vidinha, para isolar a mana), 5 PV, perigo 0,5, ondas reais das dungeons 2 → 4 → 1 (300 sementes). **Mana dos abates** = parte da mana recebida que veio de abates · **desperdício** = mana gerada com a barra cheia ÷ mana gerada · **tiros pagos** = fração dos disparos que usaram Fogo/Água · **parado** = segundos para encher a barra do zero só com regeneração.

| Máx. | Regen/s | Abate | Mana dos abates | Desperdício | Tiros pagos | Morte (d2→d4→d1) | Parado: 0 → cheia (s) | Fogos por abate² |
|---|---|---|---|---|---|---|---|---|
| 20 | 0,5 | 10 | 85 % | 0 % | 28 % | 67 % | 40 | 0,83 |
| 20 | 0,5 | 15 | 93 % | 11 % | 38 % | 53 % | 40 | 1,25 |
| 20 | 0,5 | 20 | 97 % | 21 % | 45 % | 42 % | 40 | 1,67 |
| 20 | 0,5 | 25 | 97 % | 36 % | 45 % | 42 % | 40 | 2,08 |
| 20 | 1,0 | 10 | 77 % | 3 % | 33 % | 63 % | 20 | 0,83 |
| 20 | 1,0 | 15 | 89 % | 15 % | 39 % | 55 % | 20 | 1,25 |
| 20 | 1,0 | 20 | 95 % | 27 % | 45 % | 42 % | 20 | 1,67 |
| 20 | 1,0 | 25 | 95 % | 40 % | 45 % | 42 % | 20 | 2,08 |
| 20 | 1,5 | 10 | 73 % | 9 % | 36 % | 61 % | 13 | 0,83 |
| 20 | 1,5 | 15 | 86 % | 21 % | 41 % | 49 % | 13 | 1,25 |
| 20 | 1,5 | 20 | 92 % | 31 % | 45 % | 42 % | 13 | 1,67 |
| 20 | 1,5 | 25 | 92 % | 43 % | 45 % | 42 % | 13 | 2,08 |
| 20 | 2,0 | 10 | 70 % | 16 % | 37 % | 62 % | 10 | 0,83 |
| 20 | 2,0 | 15 | 84 % | 25 % | 42 % | 46 % | 10 | 1,25 |
| 20 | 2,0 | 20 | 90 % | 35 % | 45 % | 41 % | 10 | 1,67 |
| 20 | 2,0 | 25 | 90 % | 45 % | 45 % | 41 % | 10 | 2,08 |
| 30 | 0,5 | 10 | 85 % | 0 % | 29 % | 69 % | 60 | 0,83 |
| 30 | 0,5 | 15 | 91 % | 2 % | 43 % | 46 % | 60 | 1,25 |
| 30 | 0,5 | 20 | 95 % | 13 % | 52 % | 35 % | 60 | 1,67 |
| 30 | 0,5 | 25 | 96 % | 25 % | 56 % | 26 % | 60 | 2,08 |
| 30 | 1,0 | 10 | 74 % | 0 % | 35 % | 57 % | 30 | 0,83 |
| 30 | 1,0 | 15 | 84 % | 4 % | 47 % | 35 % | 30 | 1,25 |
| 30 | 1,0 | 20 | 91 % | 17 % | 54 % | 28 % | 30 | 1,67 |
| 30 | 1,0 | 25 | 95 % | 29 % | 57 % | 24 % | 30 | 2,08 |
| 30 | 1,5 | 10 | 67 % | 0 % | 39 % | 51 % | 20 | 0,83 |
| 30 | 1,5 | 15 | 79 % | 8 % | 50 % | 36 % | 20 | 1,25 |
| 30 | 1,5 | 20 | 89 % | 21 % | 54 % | 28 % | 20 | 1,67 |
| 30 | 1,5 | 25 | 93 % | 32 % | 57 % | 25 % | 20 | 2,08 |
| 30 | 2,0 | 10 | 61 % | 2 % | 43 % | 43 % | 15 | 0,83 |
| 30 | 2,0 | 15 | 76 % | 12 % | 52 % | 28 % | 15 | 1,25 |
| 30 | 2,0 | 20 | 87 % | 24 % | 56 % | 23 % | 15 | 1,67 |
| 30 | 2,0 | 25 | 92 % | 35 % | 57 % | 23 % | 15 | 2,08 |
| 40 | 0,5 | 10 | 85 % | 0 % | 30 % | 67 % | 80 | 0,83 |
| 40 | 0,5 | 15 | 90 % | 1 % | 45 % | 50 % | 80 | 1,25 |
| 40 | 0,5 | 20 | 94 % | 7 % | 57 % | 22 % | 80 | 1,67 |
| 40 | 0,5 | 25 | 96 % | 20 % | 62 % | 21 % | 80 | 2,08 |
| 40 | 1,0 | 10 | 75 % | 0 % | 36 % | 57 % | 40 | 0,83 |
| 40 | 1,0 | 15 | 83 % | 1 % | 50 % | 39 % | 40 | 1,25 |
| 40 | 1,0 | 20 | 90 % | 11 % | 59 % | 24 % | 40 | 1,67 |
| 40 | 1,0 | 25 | 93 % | 24 % | 62 % | 19 % | 40 | 2,08 |
| 40 | 1,5 | 10 | 67 % | 0 % | 40 % | 49 % | 27 | 0,83 |
| 40 | 1,5 | 15 | 77 % | 3 % | 54 % | 30 % | 27 | 1,25 |
| 40 | 1,5 | 20 | 86 % | 15 % | 61 % | 19 % | 27 | 1,67 |
| 40 | 1,5 | 25 | 91 % | 27 % | 63 % | 17 % | 27 | 2,08 |
| 40 | 2,0 | 10 | 60 % | 0 % | 45 % | 42 % | 20 | 0,83 |
| 40 | 2,0 | 15 | 73 % | 6 % | 56 % | 29 % | 20 | 1,25 |
| 40 | 2,0 | 20 | 84 % | 18 % | 62 % | 18 % | 20 | 1,67 |
| 40 | 2,0 | 25 | 89 % | 30 % | 64 % | 14 % | 20 | 2,08 |

² Quantos disparos de Fogo (12 MP) um abate comum paga. Fogo mata um inimigo de 3 PV em 2 acertos (24 MP).

### 6.1 [ANALÍTICO] Conflito Vidinha × capacidade (Vidinha = 25 MP)

| Mana máx. | Sobra acima da reserva da Vidinha | Fogos possíveis mantendo a Vidinha pronta | Esferas (10 MP cada) |
|---|---|---|---|
| 20 | 0 | 0 | 2 |
| 30 | 5 | 0 | 3 |
| 40 | 15 | 1 | 4 |
| 50 | 25 | 2 | 5 |
| 60 | 35 | 2 | 6 |
| 80 | 55 | 4 | 8 |

## 7. [SIMULADO] Perfis × alavancas de primeira run (300 sementes por célula; perfil fixo, não cresce)

Economia da hipótese, Terra a 15 MP, Vidinha B (3 PV / 25 MP / 8 s, 3 usos por run). Os perfis têm **a mesma habilidade**; só muda a metaprogressão (§15 do pedido). Cada célula: vitória · áreas vencidas (de 10 trechos: 5 do hub + 4 dungeons + chefe).

| Coração | Alavanca | Perigo | Iniciante (3♥, 30 MP) | Intermediário (5♥, 50 MP) | Avançado (7♥, 80 MP) |
|---|---|---|---|---|---|
| 1 coração = 1 PV | hipótese pura | 1,0 | 0 % · 0,1 | 0 % · 4,7 | 0 % · 6,9 |
| 1 coração = 1 PV | hipótese pura | 0,5 | 2 % · 2,1 | 17 % · 8,1 | 51 % · 9,4 |
| 1 coração = 1 PV | chave restaura a vida | 1,0 | 0 % · 0,1 | 0 % · 5,7 | 15 % · 8,3 |
| 1 coração = 1 PV | chave restaura a vida | 0,5 | 10 % · 2,5 | 54 % · 9,2 | 85 % · 9,8 |
| 1 coração = 1 PV | chave restaura + dungeon 2 antes do hub | 1,0 | 0 % · 3,5 | 0 % · 5,3 | 15 % · 8,4 |
| 1 coração = 1 PV | chave restaura + dungeon 2 antes do hub | 0,5 | 30 % · 8,0 | 48 % · 9,1 | 83 % · 9,8 |
| 1 coração = 1 PV | chave restaura + dungeon 2 antes + hub 70 % | 1,0 | 0 % · 4,1 | 1 % · 6,3 | 24 % · 8,8 |
| 1 coração = 1 PV | chave restaura + dungeon 2 antes + hub 70 % | 0,5 | 42 % · 8,6 | 57 % · 9,4 | 90 % · 9,9 |
| 1 coração = 1 PV | chave restaura 1 coração + dungeon 2 antes | 1,0 | 0 % · 3,2 | 0 % · 5,0 | 3 % · 7,7 |
| 1 coração = 1 PV | chave restaura 1 coração + dungeon 2 antes | 0,5 | 16 % · 7,5 | 35 % · 8,7 | 74 % · 9,7 |
| 1 coração = 3 PV (HUD atual) | hipótese pura | 1,0 | 0 % · 3,8 | 4 % · 7,4 | 42 % · 9,4 |
| 1 coração = 3 PV (HUD atual) | hipótese pura | 0,5 | 62 % · 9,2 | 88 % · 9,9 | 99 % · 10,0 |
| 1 coração = 3 PV (HUD atual) | chave restaura a vida | 1,0 | 46 % · 6,7 | 78 % · 9,7 | 97 % · 10,0 |
| 1 coração = 3 PV (HUD atual) | chave restaura a vida | 0,5 | 96 % · 9,8 | 100 % · 10,0 | 100 % · 10,0 |
| 1 coração = 3 PV (HUD atual) | chave restaura + dungeon 2 antes do hub | 1,0 | 66 % · 9,1 | 80 % · 9,7 | 96 % · 10,0 |
| 1 coração = 3 PV (HUD atual) | chave restaura + dungeon 2 antes do hub | 0,5 | 100 % · 10,0 | 100 % · 10,0 | 100 % · 10,0 |
| 1 coração = 3 PV (HUD atual) | chave restaura + dungeon 2 antes + hub 70 % | 1,0 | 71 % · 9,4 | 82 % · 9,8 | 98 % · 10,0 |
| 1 coração = 3 PV (HUD atual) | chave restaura + dungeon 2 antes + hub 70 % | 0,5 | 99 % · 10,0 | 100 % · 10,0 | 100 % · 10,0 |
| 1 coração = 3 PV (HUD atual) | chave restaura 1 coração + dungeon 2 antes | 1,0 | 19 % · 7,7 | 35 % · 8,8 | 88 % · 9,9 |
| 1 coração = 3 PV (HUD atual) | chave restaura 1 coração + dungeon 2 antes | 0,5 | 99 % · 10,0 | 100 % · 10,0 | 100 % · 10,0 |

## 8. [SIMULADO] Curva entre runs: 200 jogadores novos × 12 runs

Cada jogador começa só com o Básico. Upgrades e cartas são gravados **no momento em que são obtidos** (a morte posterior não os desfaz). Distribuição da proposta (`data/m4_hypotheses.mjs`). **Pacote** = alavanca de primeira run + modelo de Vidinha + quantos upgrades permanentes cada ponto de recompensa entrega por run.

| Pacote | Alavanca | Vidinha | Upgrades por ponto por run |
|---|---|---|---|
| P0 | hipótese pura | B (3/25/8, 3 usos/run) | todos |
| P1 | chave restaura + dungeon 2 antes do hub | B (3/25/8, 3 usos/run) | todos |
| P2 | chave restaura + dungeon 2 antes do hub | B (3/25/8, 3 usos/run) | 1 |
| P3 | chave restaura + dungeon 2 antes do hub | C (2/0/8, 1 carga +1/chave, máx 3) | 1 |
| P4 | chave restaura + dungeon 2 antes do hub | A ref (3/25/8 ilimitada) | 1 |
| P5 | chave restaura + dungeon 2 antes + hub 70 % | C (2/0/8, 1 carga +1/chave, máx 3) | 1 |
| P6 | chave restaura 1 coração + dungeon 2 antes | B (3/25/8, 3 usos/run) | 1 |

| Coração | Pacote | Perigo | Vitória run 1 | Run 3 | Run 6 | Run 12 | 1ª vitória p10 / mediana / p90 | Sem vitória em 12 | Run em que tem os 17 upgrades (mediana) |
|---|---|---|---|---|---|---|---|---|---|
| 1 coração = 1 PV | P0 | 1,0 | 0 % | 0 % | 0 % | 0 % | 13 / 13 / 13 | 100 % | 13 |
| 1 coração = 1 PV | P0 | 0,5 | 1 % | 10 % | 36 % | 43 % | 3 / 6 / 13 | 14 % | 6 |
| 1 coração = 1 PV | P1 | 1,0 | 0 % | 1 % | 0 % | 2 % | 13 / 13 / 13 | 94 % | 13 |
| 1 coração = 1 PV | P1 | 0,5 | 22 % | 77 % | 80 % | 86 % | 1 / 2 / 4 | 0 % | 2 |
| 1 coração = 1 PV | P2 | 1,0 | 0 % | 0 % | 0 % | 0 % | 13 / 13 / 13 | 99 % | 13 |
| 1 coração = 1 PV | P2 | 0,5 | 16 % | 61 % | 81 % | 86 % | 1 / 3 / 4 | 0 % | 8 |
| 1 coração = 1 PV | P3 | 1,0 | 0 % | 1 % | 0 % | 2 % | 13 / 13 / 13 | 95 % | 13 |
| 1 coração = 1 PV | P3 | 0,5 | 35 % | 79 % | 90 % | 91 % | 1 / 2 / 4 | 0 % | 6 |
| 1 coração = 1 PV | P4 | 1,0 | 27 % | 71 % | 90 % | 90 % | 1 / 2 / 4 | 0 % | 7 |
| 1 coração = 1 PV | P4 | 0,5 | 86 % | 98 % | 100 % | 100 % | 1 / 1 / 2 | 0 % | 5 |
| 1 coração = 1 PV | P5 | 1,0 | 1 % | 2 % | 9 % | 22 % | 5 / 13 / 13 | 55 % | 13 |
| 1 coração = 1 PV | P5 | 0,5 | 54 % | 87 % | 96 % | 97 % | 1 / 1 / 3 | 0 % | 6 |
| 1 coração = 1 PV | P6 | 1,0 | 0 % | 0 % | 0 % | 0 % | 13 / 13 / 13 | 100 % | 13 |
| 1 coração = 1 PV | P6 | 0,5 | 5 % | 41 % | 60 % | 77 % | 2 / 3 / 6 | 0 % | 10 |
| 1 coração = 3 PV (HUD atual) | P0 | 1,0 | 0 % | 5 % | 13 % | 27 % | 5 / 11 / 13 | 42 % | 11 |
| 1 coração = 3 PV (HUD atual) | P0 | 0,5 | 61 % | 100 % | 98 % | 100 % | 1 / 1 / 2 | 0 % | 1 |
| 1 coração = 3 PV (HUD atual) | P1 | 1,0 | 60 % | 94 % | 96 % | 96 % | 1 / 1 / 2 | 0 % | 1 |
| 1 coração = 3 PV (HUD atual) | P1 | 0,5 | 98 % | 100 % | 100 % | 100 % | 1 / 1 / 1 | 0 % | 1 |
| 1 coração = 3 PV (HUD atual) | P2 | 1,0 | 37 % | 91 % | 93 % | 96 % | 1 / 2 / 3 | 0 % | 6 |
| 1 coração = 3 PV (HUD atual) | P2 | 0,5 | 99 % | 100 % | 100 % | 100 % | 1 / 1 / 1 | 0 % | 5 |
| 1 coração = 3 PV (HUD atual) | P3 | 1,0 | 64 % | 96 % | 98 % | 99 % | 1 / 1 / 3 | 0 % | 5 |
| 1 coração = 3 PV (HUD atual) | P3 | 0,5 | 100 % | 100 % | 100 % | 100 % | 1 / 1 / 1 | 0 % | 5 |
| 1 coração = 3 PV (HUD atual) | P4 | 1,0 | 98 % | 100 % | 100 % | 100 % | 1 / 1 / 1 | 0 % | 5 |
| 1 coração = 3 PV (HUD atual) | P4 | 0,5 | 100 % | 100 % | 100 % | 100 % | 1 / 1 / 1 | 0 % | 5 |
| 1 coração = 3 PV (HUD atual) | P5 | 1,0 | 77 % | 97 % | 99 % | 99 % | 1 / 1 / 2 | 0 % | 5 |
| 1 coração = 3 PV (HUD atual) | P5 | 0,5 | 100 % | 100 % | 100 % | 100 % | 1 / 1 / 1 | 0 % | 5 |
| 1 coração = 3 PV (HUD atual) | P6 | 1,0 | 2 % | 44 % | 75 % | 82 % | 2 / 3 / 6 | 0 % | 9 |
| 1 coração = 3 PV (HUD atual) | P6 | 0,5 | 93 % | 100 % | 100 % | 100 % | 1 / 1 / 1 | 0 % | 5 |

### 8.1 Detalhe do pacote recomendado (P3, perigo 0,5, 1 coração = 1 PV)

| Run | Vitória | PV no início | MP máx. no início | Upgrades consumidos (fim) | Cartas na coleção (fim) |
|---|---|---|---|---|---|
| 1 | 35 % | 3,0 | 30 | 3,6 | 6,3 |
| 2 | 63 % | 5,4 | 42 | 8,7 | 8,2 |
| 3 | 79 % | 6,4 | 62 | 12,0 | 8,6 |
| 4 | 87 % | 6,7 | 70 | 13,9 | 8,8 |
| 5 | 94 % | 6,9 | 75 | 15,2 | 8,9 |
| 6 | 90 % | 7,0 | 78 | 16,1 | 9,0 |
| 7 | 95 % | 7,0 | 79 | 16,6 | 9,0 |
| 8 | 95 % | 7,0 | 80 | 16,9 | 9,0 |
| 9 | 94 % | 7,0 | 80 | 17,0 | 9,0 |
| 10 | 93 % | 7,0 | 80 | 17,0 | 9,0 |
| 11 | 93 % | 7,0 | 80 | 17,0 | 9,0 |
| 12 | 91 % | 7,0 | 80 | 17,0 | 9,0 |

## 9. [SIMULADO + ANALÍTICO] Vidinha: modelos A, B e C

Iniciante fixo (3 PV, 30 MP, mão Básico + Fogo + Vidinha desde o início), alavanca `chave restaura + dungeon 2 antes do hub`, 300 sementes por perigo.

| Modelo | Perigo 1,0: vitória · áreas · curado | Perigo 0,5: vitória · áreas · curado | Cura parado (exploit) | Shuffles pagos possíveis por run³ |
|---|---|---|---|---|
| A ref (3/25/8 ilimitada) | 39 % · 8,2 · 32,9 PV | 92 % · 9,8 · 17,6 PV | 7,2 PV/min, ilimitado | ilimitados |
| A leve (1/15/8 ilimitada) | 16 % · 7,3 · 25,3 PV | 78 % · 9,7 · 18,7 PV | 4,0 PV/min, ilimitado | ilimitados |
| B (3/25/8, 3 usos/run) | 0 % · 2,9 · 8,2 PV | 23 % · 7,7 · 8,7 PV | 0 depois de esgotar | ≤ 11 |
| B leve (1/15/8, 5 usos/run) | 0 % · 2,9 · 4,9 PV | 15 % · 6,9 · 5,0 PV | 0 depois de esgotar | ≤ 7 |
| C (2/0/8, 1 carga +1/chave, máx 3) | 2 % · 4,0 · 5,5 PV | 57 % · 8,8 · 10,2 PV | 0 depois de esgotar | ≤ 14 |
| C mana (1/10/8, 1 carga +1/chave, máx 3) | 0 % · 2,5 · 2,1 PV | 26 % · 6,3 · 4,0 PV | 0 depois de esgotar | ≤ 8 |

³ Cada shuffle custa 1 PV e é recusado com 1 PV: o teto é (PV curáveis na run) + (PV máx. − 1).

## 10. [SIMULADO] Estratégias dominantes: todas as mãos de 3 cartas com ≥ 1 disparo gratuito

Perfil intermediário imortal (mede tempo para vencer e PV que perderia; pontuação = tempo + 6 × PV), 80 sementes, 46 mãos, perigo 1,0, economia da hipótese, **com a trava global de cadência proposta** (sem ela, mãos com vários tiros gratuitos ganham pela troca, §4).

| Cenário | 1º | 2º | 3º | Última |
|---|---|---|---|---|
| 4 Eyes | rajada + water + explosion (3,4 s, −0,7 PV) | basic + water + explosion (3,5 s, −0,7 PV) | rajada + fire + explosion (3,9 s, −0,8 PV) | pesado + water + wind (9,6 s) |
| 4 TriEyes | basic + water + explosion (5,1 s, −0,7 PV) | rajada + water + explosion (5,1 s, −0,7 PV) | basic + rajada + water (5,5 s, −0,8 PV) | rajada + pesado + wind (13,4 s) |
| 2 + 2 misto | rajada + fire + explosion (4,3 s, −0,5 PV) | rajada + water + explosion (4,2 s, −0,6 PV) | basic + water + explosion (4,5 s, −0,7 PV) | rajada + pesado + wind (11,1 s) |
| Chefe | basic + rajada + fire (83,3 s, −11,9 PV) | basic + fire + wind (83,3 s, −11,9 PV) | basic + fire + explosion (84,3 s, −12,3 PV) | rajada + water + earth_15 (101,4 s) |

Presença no top 10 de cada cenário (máx. 40): fire 24 · explosion 22 · rajada 20 · basic 18 · pesado 14 · water 14 · wind 7 · earth_15 1. Uma carta presente em quase todas as melhores mãos de **todos** os cenários seria dominante.

## 11. [SIMULADO] Sensibilidades (iniciante fixo, alavanca `chave restaura + dungeon 2 antes do hub`, Vidinha B, perigo 0,5, 300 sementes)

| Variante | Vitória | Áreas (de 10) | Onde mais morre |
|---|---|---|---|
| Referência | 30 % | 8,0 | boss (32 %) |
| Precisão 60 % | 3 % | 5,1 | dungeon_1 (34 %) |
| Precisão 90 % | 68 % | 9,4 | boss (26 %) |
| Contato do chefe 1 (hoje 2) | 56 % | 8,3 | dungeon_3 (22 %) |
| TriEye a 64 px/s (remover a 2ª chamada sem compensar) | 72 % | 9,3 | boss (21 %) |
| Tiro gratuito preferido: Rajada | 29 % | 7,9 | boss (34 %) |
| Tiro gratuito preferido: Pesado (2 / 0,90 s) | 25 % | 8,0 | boss (36 %) |
| Tiro gratuito preferido: Pesado (3 / 1,35 s) | 40 % | 8,5 | boss (39 %) |
| Upgrade de vida NÃO enche o coração novo | 17 % | 7,4 | dungeon_3 (31 %) |
| Upgrade de mana NÃO enche a esfera nova | 31 % | 8,0 | boss (31 %) |

### 11.1 Terra: custo de mana × cenário (mão Terra + Básico, perfil iniciante 30 MP / 1 MP/s, perigo 1,0, imortal, 300 sementes)

| Terra | Cenário | Tempo p/ vencer (s) | Tiros de Terra | Mana dos abates |
|---|---|---|---|---|
| earth_10 | 4 Eyes | 4,1 | 34 % | 97 % |
| earth_10 | 4 TriEyes | 6,0 | 34 % | 95 % |
| earth_10 | Chefe | 81,1 | 6 % | 0 % |
| earth_15 | 4 Eyes | 4,1 | 33 % | 97 % |
| earth_15 | 4 TriEyes | 6,1 | 31 % | 95 % |
| earth_15 | Chefe | 83,1 | 4 % | 0 % |
| earth_20 | 4 Eyes | 4,2 | 30 % | 98 % |
| earth_20 | 4 TriEyes | 6,4 | 24 % | 95 % |
| earth_20 | Chefe | 86,6 | 3 % | 0 % |
