# V22 — Terra V04 no simulador de balanceamento (gerado)

> **Arquivo gerado** por `node tools/balance/run_earth_spikes.mjs` (versão `v22-earth-spikes-sim-1`, 300 sementes por cenário). Não editar à mão.
> Os relatórios históricos (`simulation-m4-0b.md`, `simulation-m4-5.md`) **não foram alterados**: lá a Terra continua sendo projétil, porque era a regra do jogo naquela data. `cardsFromCode()` mantém esse modelo; a Terra de espigões entra por `earthSpikesCard()`.
> **[CÓDIGO]** lido do repositório · **[ANALÍTICO]** fórmula exata do modelo · **[SIMULADO]** Monte Carlo com as premissas de `lib/sim.mjs`. **Nada aqui é medição de jogo real.**

## 1. [CÓDIGO] O que o jogo tem hoje

| Parâmetro | Valor | Origem |
|---|---|---|
| Dano / custo / recarga | 3 / 10 MP / 1.1 s | AbilityTuning._TABLE (inalterados pela V22) |
| Entrega da Terra | ground_spikes | AbilityTuning._DELIVERY |
| Espigões · espaçamento · intervalo | 5 · 32 px · 0.08 s | AbilityTuning.EARTH_SPIKE_* |
| Alcance nominal da linha | 160 px (a partir da carta orbital) | contagem × espaçamento |
| Tempo para a linha completa | 0,32 s (último espigão) + animação | intervalo × (contagem − 1) |
| Raio de acerto / área final | 14 px / 32 px | EARTH_SPIKE_HIT_RADIUS (provisório) / AbilityDef.area_radius |
| Velocidade do projétil antigo | 172.5 px/s | card_config_earth_shoot.tres × PROJECTILE_SPEED_FACTOR |

## 2. [ANALÍTICO] Um lançamento contra um alvo

Chance de acertar o alvo mirado = `acerto × (1 − 0,35 × velocidade do alvo / velocidade da frente)`; para espigões a frente avança 400 px/s e ainda se multiplica por **alcance** (80 %) e por **sem parede no caminho** (90 %). O projétil antigo não tem limite de alcance neste modelo.

| Alvo | Acerto projétil | Acerto espigões | Tempo até o dano (projétil, 80–160 px) | Tempo até o dano (espigões) |
|---|---|---|---|---|
| Eye (32 px/s) | 70,1 % | 52,5 % | 0,46–0,93 s | 0,08–0,40 s |
| TriEye (128 px/s) | 55,5 % | 48,0 % | 0,46–0,93 s | 0,08–0,40 s |

Leitura: o espigão é **mais rápido** para causar o dano (0,08–0,40 s contra 0,46–0,93 s de voo) e a frente rápida penaliza menos os alvos em movimento, mas só vale dentro de 160 px e é cortado por parede; o saldo depende da premissa de alcance (§5).

## 3. [SIMULADO] Fila de 20 Eyes (jogador imortal, barra cheia, Terra + Básico)

| Acerto | Terra | Tempo p/ 20 Eyes | Tiros pagos | MP gastos | MP vindos de abates |
|---|---|---|---|---|---|
| 50 % | projétil (até o M4.5) | 52 s | 41 % | 318 | 291 |
| 50 % | espigões (V22) | 63 s | 32 % | 346 | 308 |
| 75 % | projétil (até o M4.5) | 39 s | 54 % | 240 | 232 |
| 75 % | espigões (V22) | 50 s | 36 % | 264 | 247 |
| 100 % | projétil (até o M4.5) | 33 s | 82 % | 202 | 201 |
| 100 % | espigões (V22) | 44 s | 38 % | 209 | 199 |

## 4. [SIMULADO] Grupos (jogador imortal, mão Terra + Básico, acerto 0.75) — múltiplos alvos

| Grupo | Terra | Tempo p/ vencer | Tiros | Tiros pagos (Terra) |
|---|---|---|---|---|
| 4 Eyes | projétil (até o M4.5) | 4,0 s | 11,4 | 3,9 |
| 4 Eyes | espigões (V22) | 4,0 s | 11,1 | 3,7 |
| 2 Eyes + 2 TriEyes | projétil (até o M4.5) | 4,6 s | 12,8 | 4,3 |
| 2 Eyes + 2 TriEyes | espigões (V22) | 4,7 s | 12,9 | 4,3 |
| 4 TriEyes | projétil (até o M4.5) | 6,1 s | 14,8 | 5,0 |
| 4 TriEyes | espigões (V22) | 5,7 s | 13,8 | 4,6 |

## 5. [SIMULADO] Sensibilidade à premissa de alcance (fila de 20 Eyes, acerto 0.75)

A única premissa nova que muda o resultado de forma relevante é **com que frequência o alvo está a menos de 160 px** quando a carta é usada. Só o playtest responde; a tabela mostra o intervalo.

| Terra | Alvo dentro dos 160 px | Tempo p/ 20 Eyes | Tiros pagos |
|---|---|---|---|
| (referência) projétil | — | 39 s | — |
| espigões | 100 % | 47 s | 39 % |
| espigões | 80 % | 50 s | 36 % |
| espigões | 60 % | 54 s | 34 % |
| espigões | 40 % | 57 s | 32 % |
| espigões | 20 % | 61 s | 30 % |

## 6. [SIMULADO] Partida inteira (mão Terra + Básico + Vidinha, economia real, sem upgrades)

| Perigo | Terra | Vitória | Áreas vencidas (de 10) | PV perdidos |
|---|---|---|---|---|
| 1,0 | projétil (até o M4.5) | 98 % | 10,0 | 55,7 |
| 1,0 | espigões (V22) | 97 % | 10,0 | 63,3 |
| 0,5 | projétil (até o M4.5) | 100 % | 10,0 | 27,5 |
| 0,5 | espigões (V22) | 100 % | 10,0 | 30,9 |

## 7. Premissas e limites

* Premissas novas (só para cartas "spikes"; as demais cartas **não** as leem e seus resultados não mudam — o relatório do M4.5 foi regerado e saiu idêntico): alcance 0.8, parede 0.1, alvos extras 0.3. Cada uma com o motivo em `lib/sim.mjs`.
* **Alcance:** o modelo não tem distâncias; "alvo dentro de 160 px" é uma probabilidade, não geometria. **Parede:** idem (probabilidade de parede entre conjurador e alvo).
* **Intervalo:** o dano de cada alvo chega 0,08 s × k depois do uso (k = 1..5, uniforme), uma vez por alvo por lançamento; a mana é paga no uso, acertando ou não.
* **Múltiplos alvos:** cada outro inimigo engajado entra na linha/explosão com chance 0.3 (igual à do tiro perfurante, por equivalência assumida) e leva o dano **uma vez**.
* O raio de acerto de 14 px é provisório e não aparece no modelo (já está absorvido no "acerto"). Mudá-lo no jogo não muda este relatório.
* Não modela a mira, o deslocamento do jogador nem a profundidade; não substitui o playtest.
