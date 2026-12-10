# Sprint 12A — simulação integrada de balanceamento (gerado, não editar)

> Gerado por `node tools/balance/run_12a.mjs` a partir de `tools/balance/data/balance_data.json` (Resources lidos pelo Godot: `tools\export-balance.ps1`), `catalog.json` e `levels.json`. **Tudo aqui é MATEMÁTICA/MODELO**, não medição de jogo: as premissas estão listadas no fim e serão substituídas pela telemetria dos playtests. Descreve perfis; não altera o jogo.

## 1. Cartas — dano, dano por mana e consumo (perfil Atual)

Economia: capacidade inicial 3, máx. 10, regeneração 0.5/s, dano-base 1. **CÓDIGO** = custo/dano/recarga; **MATEMÁTICA** = DPS e dano/mana.

| carta | custo | recarga s | dano/cast | dano/mana | DPS limitado por recarga | DPS limitado por mana (0,5/s) | DPS sustentado | casts/barra cheia (cap 4) | tempo p/ encher cap 4 |
|---|---|---|---|---|---|---|---|---|---|
| basic | 1 | 0.45 | 1.00 | 1.00 | 2.22 | 0.50 | 0.50 | 4 | 8 s |
| fire | 4 | 0.9 | 5.00 | 1.25 | 5.56 | 0.63 | 0.63 | 1 | 8 s |
| water | 2 | 0.35 | 1.50 | 0.75 | 4.29 | 0.38 | 0.38 | 2 | 8 s |
| wind | 5 | 0.75 | 2.00 | 0.40 | 2.67 | 0.20 | 0.20 | não conjura | 8 s |
| earth | 3 | 1.1 | 6.00 | 2.00 | 5.45 | 1.00 | 1.00 | 1 | 8 s |
| life | 6 | 8 | 0.00 | 0.00 | 0.00 | 0.00 | 0.00 | não conjura | 8 s |

Achado estrutural nº 1: **o ataque básico custa 1 unidade desde a Sprint 05** (era 0 na escala de 30 MP; D-84/D-88: "grátis e infinita"). Com regeneração de 0,5/s o DPS sustentado de QUALQUER carta fica entre 0,2 e 0,5, e o basico, que tem recarga de 0,45 s (2,2 tiros/s), usa só 23% da sua cadência. A descrição da carta ainda diz "gratuito e infinito".

Usos finitos: `CardDefinition.uses` está reservado e **não é aplicado** (todas as cartas têm 0 = ilimitado); só as cartas de melhoria são de uso único. Não há esgotamento de cartas especiais hoje; o único limitador é mana + recarga.

## 2. Inimigos — vida, velocidade, ameaça e tempo para eliminar

| variante | vida | vel. px/s | vel. com Xamã | dano/golpe | ciclo s | DPS se acertar | tiros p/ matar (básico) | TTK básico sustentado (0,5/s) | TTK água/fogo/terra (c/ barra cheia) |
|---|---|---|---|---|---|---|---|---|---|
| eye_t1 | 3 | 32 | 38 | 1.0 | 0.90 | 1.11 | 3 | 6.0 s | 2×2=4 / 2×4=8 / 1×3=3 un. |
| eye_t2 | 5 | 32 | 38 | 1.3 | 1.60 | 0.81 | 5 | 10.0 s | 4×2=8 / 2×4=8 / 2×3=6 un. |
| eye_t3 | 9 | 32 | 38 | 3.0 | 2.64 | 1.14 | 9 | 18.0 s | 6×2=12 / 4×4=16 / 3×3=9 un. |
| melee_t1 | 3 | 128 | 154 | 1.0 | 1.00 | 1.00 | 3 | 6.0 s | 2×2=4 / 2×4=8 / 1×3=3 un. |
| melee_t2 | 6 | 154 | 185 | 1.3 | 1.00 | 1.30 | 6 | 12.0 s | 4×2=8 / 3×4=12 / 2×3=6 un. |
| melee_t3 | 9 | 180 | 216 | 1.6 | 1.00 | 1.60 | 9 | 18.0 s | 6×2=12 / 4×4=16 / 3×3=9 un. |
| xama_t1 | 7 | 24 | 29 | 0.0 | 0.00 | 0.00 | 7 | 14.0 s | 5×2=10 / 3×4=12 / 3×3=9 un. |

TTK sustentado = mana ÷ regeneração (sem acertos perdidos). Colunas de unidades = mana total para matar com cada carta.

### Perseguição: inimigos mais rápidos que o jogador (160 px/s; esquiva 320 px/s por 0,35 s, recarga 0,5 s)

| variante | vel. px/s | mais rápido que o jogador? | vel. com Xamã | mais rápido com Xamã? | excesso px/s |
|---|---|---|---|---|---|
| melee_t1 | 128 | não | 154 | não | 0 |
| melee_t2 | 154 | não | 185 | **sim** | 25 |
| melee_t3 | 180 | **sim** | 216 | **sim** | 56 |

Leitura: Acelerado (154) e Frenético (180/216 com Xamã) alcançam o jogador; o único recurso é a esquiva (112 px a cada ~0,85 s). Com o Xamã a velocidade de t2 passa a 185 px/s. A região 05 combina as três coisas (Frenético ×4, Xamã ×4, `max_alive` 12): dano praticamente inevitável sem esquiva perfeita (ver §4).

## 3. Encontros — vida total, mana necessária e duração (perfil Atual, kit mínimo × completo)

| encontro | kit | cap. | mão | inimigos | vida total | mana p/ limpar | limite por spawn | limite por mana | duração estimada | limitado por | PV se todo ataque acertasse | esquiva necessária com 9 PV |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| r01_despertar | minimo | 3 | basic+water | 3 | 9 | 12 | 14 s | 13 s | **23 s** | mana/recarga | 15 | 39.1% |
| r01_despertar | completo | 3 | basic+water | 3 | 9 | 12 | 14 s | 13 s | **23 s** | mana/recarga | 15 | 39.1% |
| r02_primeiro_contato | minimo | 3 | basic+water | 8 | 24 | 32 | 37 s | 44 s | **61 s** | mana/recarga | 135 | 93.3% |
| r02_primeiro_contato | completo | 3 | basic+water | 8 | 24 | 32 | 37 s | 44 s | **61 s** | mana/recarga | 135 | 93.3% |
| r03_descoberta | minimo | 4 | basic+water | 15 | 50 | 67 | 89 s | 95 s | **129 s** | mana/recarga | 525 | 98.3% |
| r03_descoberta | completo | 4 | basic+earth+fire | 15 | 50 | 57 | 75 s | 85 s | **109 s** | mana/recarga | 435 | 97.9% |
| r04_travessia | minimo | 4 | basic+fire+water | 25 | 109 | 145 | 198 s | 217 s | **286 s** | mana/recarga | 1875 | 99.5% |
| r04_travessia | completo | 4 | basic+earth+fire | 25 | 109 | 129 | 179 s | 201 s | **253 s** | mana/recarga | 1652 | 99.5% |
| r05_corrupcao | minimo | 4 | basic+fire+water | 40 | 226 | 301 | 443 s | 459 s | **598 s** | mana/recarga | 6245 | 99.9% |
| r05_corrupcao | completo | 4 | basic+earth+fire | 40 | 226 | 264 | 390 s | 420 s | **523 s** | mana/recarga | 5469 | 99.8% |

Achado nº 2: nos encontros 04 e 05 o limite é a **regeneração de mana**, não o spawn: o jogador passa a maior parte do encontro sem poder atacar, com `max_alive` inimigos vivos perseguindo-o.

## 4. Economia de vida (PV) — Atual

O jogador começa com 9 PV (3 corações); embaralhar custa 1 PV; **recuperação disponível na rota**: r04 +1, r05 +2, Santuário +2 (+ carta Vida, custo 6, não conjurável com capacidade 4). Total de cura obrigatória: 3 PV.

Kit **minimo**:

| encontro | PV se TODO ataque acertasse | atento (15%) | mediano (30%) | descuidado (50%) | acerto máximo tolerado (PV acumulados) | PV disponíveis acumulados |
|---|---|---|---|---|---|---|
| r01_despertar | 15 | 2.2 | 4.4 | 7.4 | 60.9% | 9 |
| r02_primeiro_contato | 135 | 20.3 | 40.6 | 67.6 | 6.7% | 9 |
| r03_descoberta | 525 | 78.8 | 157.6 | 262.6 | 1.7% | 9 |
| r04_travessia | 1875 | 281.2 | 562.4 | 937.4 | 0.5% | 10 |
| r05_corrupcao | 6245 | 936.8 | 1873.6 | 3122.6 | 0.2% | 12 |

Kit **completo**:

| encontro | PV se TODO ataque acertasse | atento (15%) | mediano (30%) | descuidado (50%) | acerto máximo tolerado (PV acumulados) | PV disponíveis acumulados |
|---|---|---|---|---|---|---|
| r01_despertar | 15 | 2.2 | 4.4 | 7.4 | 60.9% | 9 |
| r02_primeiro_contato | 135 | 20.3 | 40.6 | 67.6 | 6.7% | 9 |
| r03_descoberta | 435 | 65.2 | 130.4 | 217.3 | 2.1% | 9 |
| r04_travessia | 1652 | 247.8 | 495.6 | 826.0 | 0.6% | 10 |
| r05_corrupcao | 5469 | 820.4 | 1640.7 | 2734.5 | 0.2% | 12 |

MODELO: exposição por habilidade (premissas, §9); leia só comparativamente entre perfis. Uma coluna acima de ~9–12 PV = derrota provável naquele nível de habilidade. A telemetria real substitui estes números.

## 5. Boss — O Monstro Corrompido (três fases)

Vida 60; velocidade 64; fases em 70% e 35%; intervalo entre ataques 1.9 / 1.5 / 1 s; investida (aviso 1 s, 280 px a 340 px/s, recuperação 0.7 s, dano 2); golpe (aviso 0.55 s, dano 2); leque (aviso 0.9 s, 5 projéteis ×2, dano 1); tentáculos (aviso 0.5 s, a cada 3/2/1 ataques, 45% sob o jogador, dano 2).

| kit | mão | mana p/ matar | carta | tempo ofensivo | ataques sofridos | dano atento | dano mediano | dano descuidado |
|---|---|---|---|---|---|---|---|---|
| minimo | basic+fire+water | 80 | basic | 152 s | 47 | 58.7 | 97.9 | 146.9 | 95.4% |
| completo | basic+earth+fire | 67 | earth | 125 s | 38 | 48.4 | 80.7 | 121.1 | 94.4% |

Achado nº 3: a duração da luta é decidida pela OFENSIVA do jogador (mana), não pelo chefe; sem acertar mais rápido, o número de ciclos de ataque do chefe é alto e o PV de 9 não basta. A Ultimate só é destravada DEPOIS da derrota (integração da sombra), então não é recurso para esta luta.

Janelas de aviso (reação humana típica 0,3 s): investida 1 s (folga); golpe 0.55 s (justo); leque 0.9 s (folga); tentáculo 0.5 s (justo). O aviso do tentáculo (0,5 s) deixa 0,2 s de fuga (≈32 px) para os 45% que nascem sob o jogador: é o ponto mais próximo de um padrão inevitável.

## 6. Ultimate

Carga: 12 abates; forma: 14 s; o chefe não conta abates; desbloqueio só após integrar a sombra; carga cheia na prova opcional (10 inimigos = menos que 12, por isso a prova enche direto). **Estimativa** (não medida): Monstro anda a 160 px/s (= Maguinho), vida própria 6 PV, soco (anim. 0,7–0,9 s) e disparo especial (3 projéteis grandes); sem invulnerabilidade durante a forma (apenas durante a animação de transformação). Frequência: 12 abates em encontros de 3–12 inimigos ⇒ ~1 ativação a cada 1–2 encontros do Mundo da Terra. Interação com mana/cartas: nenhuma (independente do baralho).

## 7. Perfis comparativos (Atual × Moderado × Desafiador)

**Atual (referencia, nada muda)** — regen 0.5/s; Ultimate 12 abates/14 s; capacidade por estágio: r01=3, r02=4, r03=4, r04=4, r05=4; cartas: {}; inimigos: {}; encontros: {}; chefe: {}.

**Moderado (corrige as falhas estruturais, preserva o carater)** — regen 0.5/s; Ultimate 10 abates/14 s; capacidade por estágio: r01=3, r02=4, r03=5, r04=5, r05=6; cartas: {"basic":{"mana_cost":0},"wind":{"mana_cost":4},"life":{"mana_cost":5}}; inimigos: {"melee_t3":{"speed_scale":1.1},"melee_t2":{"speed_scale":1.1}}; encontros: {"r05_corrupcao":{"max_alive":10}}; chefe: {"max_health":48,"melee_windup":0.6,"tentacle_warning":0.65,"fan_count":5}.

**Desafiador (a economia atual de mana ate o fim, so corrigida onde trava)** — regen 0.5/s; Ultimate 12 abates/14 s; capacidade por estágio: r01=3, r02=4, r03=4, r04=5, r05=6; cartas: {"basic":{"mana_cost":1},"wind":{"mana_cost":5},"life":{"mana_cost":6}}; inimigos: {}; encontros: {}; chefe: {}.

| perfil | kit | duração estimada da run (sem dungeons) | duração dos encontros 01/02/03/04/05 | PV se TODO ataque acertasse (01–05) | esquiva necessária na rota (14 PV) | esquiva necessária no chefe (9 PV) | tempo ofensivo no chefe | mão no chefe |
|---|---|---|---|---|---|---|---|---|
| atual | minimo | 25.9 min | 23/61/129/286/598 s | 8795 | 99.8% | 95% | 152 s | basic+fire+water |
| atual | completo | 23.3 min | 23/61/109/253/523 s | 7706 | 99.8% | 94% | 125 s | basic+earth+fire |
| moderado | minimo | 10.1 min | 11/20/34/69/139 s | 1501 | 99.1% | 76% | 29 s | basic+fire+water |
| moderado | completo | 10.1 min | 11/20/34/69/139 s | 1501 | 99.1% | 76% | 29 s | basic+earth+fire |
| desafiador | minimo | 25.8 min | 23/61/129/286/596 s | 8770 | 99.8% | 95% | 148 s | basic+fire+water |
| desafiador | completo | 23.2 min | 23/61/109/253/521 s | 7680 | 99.8% | 94% | 121 s | basic+earth+fire |

Leitura: "esquiva necessária" = fração dos ataques inimigos que o jogador precisa evitar para sobreviver só com os PV disponíveis (sem regeneração). Habilidade humana plausível: 80–90% (telegraphs de olhos, esquiva); acima de ~95% o jogo é na prática irrealizável. É índice comparativo de MODELO, não probabilidade medida.

## 8. Progressão de capacidade de mana — distribuições avaliadas

| distribuição | cap. após 01 | 02 | 03 | 04 | 05 | cartas conjuráveis ao fim | observação |
|---|---|---|---|---|---|---|---|
| Atual | 3 | 4 | 4 | 4 | 4 | basic, water, earth, fire | 1 Expansão Arcana (r02). Vento (5) e Vida (6) nunca conjuráveis. |
| A — 1 por encontro principal | 3 | 4 | 5 | 6 | 7 | basic, water, earth, fire, wind, life | 5 expansões (r02..r05 + 1 inicial extra): todas as cartas usáveis a partir da r04; exige 4 melhorias novas. |
| B — Moderado (saltos em r03 e r05) | 3 | 4 | 5 | 5 | 6 | basic, water, earth, fire, wind, life | 3 expansões na rota; Vento usável na r03/Desafio, Vida na r05/Segredo; exige 2 melhorias novas. |
| C — Desafiador (tardio) | 3 | 4 | 4 | 5 | 6 | basic, water, earth, fire, wind, life | Vento só após a r04 (Desafio), Vida só na r05; exige 2 melhorias novas. |

Restrições respeitadas por todas: início com 3, teto 10, regeneração contínua, custos inteiros, expansões progressivas, só gemas desbloqueadas exibidas, nada de 10 no início. **Mecanismo:** hoje só existe UMA melhoria de capacidade (`upg_arcane_1`, de uso único por perfil); distribuições com mais de +1 exigem acrescentar linhas ao `UpgradeCatalog` (`upg_arcane_2..`, mesmo mecanismo, dado novo) e usá-las em `reward`/`reward_value` dos encontros (dados). Sem isso a única alavanca de dados é o custo das cartas (Moderado reduz Vento 5→4 e Vida 6→5 como alternativa/complemento).

## 9. Premissas do modelo e o que a telemetria deve substituir

| premissa | valor | motivo |
|---|---|---|
| accuracy | 0.75 | share of casts that hit a single moving target (projectiles); area/line cards use the group model |
| group | 2 | average enemies one area/line cast hits in a fight (conservative; catalog_sim uses 5 for the potential) |
| reaction | 0.3 | s: typical human reaction to a telegraph; used to judge avoidable attacks |
| player_speed | 160 | px/s (CODE: player.tscn walk_speed 32*5); dash 320 px/s for 0.35 s, 0.5 s cooldown (CODE) |
| melee_legacy_factor | 2 | CODE: enemyTriEye moves at 2 x speed (LEGACY_SPEED_FACTOR; measured 128 px/s for speed 64) |
| eye_attack_anim | 0.6 | s, CODE: enemyEye attack_* animation length |
| melee_attack_cycle | 1 | s, CODE: enemyTriEye attack_* animation length (one hit window per swing) |
| exposure | {"atento":0.15,"mediano":0.3,"descuidado":0.5} | fraction of enemy attack cycles that connect for three player skill levels (MODEL, no measurement yet) |
| traversal | 45 | s of walking per main region outside combat (MODEL) |
| boss_dodge | {"atento":0.7,"mediano":0.5,"descuidado":0.25} | share of boss attacks avoided per skill level (MODEL) |

Medições reais já existentes: velocidade do Porradeirinho (128 px/s medidos, `tests/test_enemy_speed.gd`); duração dos ataques/animações (cenas). Ainda sem medição: dano real recebido por encontro, tempo real por região, taxa de acerto, tempo contra o chefe — o modo `playtest -World` agora grava tudo isso (`user://telemetry`).
