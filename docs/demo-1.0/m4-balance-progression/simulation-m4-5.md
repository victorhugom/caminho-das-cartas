# M4.5 — Simulação da nova economia de mana (gerado)

> **Arquivo gerado** por `node tools/balance/run_m4_5.mjs` (versão `m4.5-sim-1`, 300 sementes por cenário). Não editar à mão.
> **[CÓDIGO]** lido do repositório · **[ANALÍTICO]** fórmula exata · **[SIMULADO]** Monte Carlo com as premissas de `lib/sim.mjs` (acerto médio 0.75, perigo calibrado, ver `simulation-m4-0b.md` §2).
> **Nada deste arquivo é medição de jogo real.** A medição vem da telemetria do playtest (`user://telemetry`), relatada à parte. Os danos e recargas das cartas são os do M3, sem alteração.

## 1. [CÓDIGO] Economia lida do repositório

| Parâmetro | Valor | Origem |
|---|---|---|
| Mana máxima inicial | 30 MP | AbilityTuning.MAX_MANA (= PlayerBaseStats.max_mana) |
| Regeneração natural | 1 MP/s | AbilityTuning.MANA_REGEN_PER_SECOND (relógio do jogo) |
| Abate comum | +20 MP | AbilityTuning.MANA_PER_COMMON_KILL |
| Abate do chefe | +0 MP | AbilityTuning.MANA_PER_BOSS_KILL (decisão aberta) |
| Expansão Arcana | +10 MP máx. e +10 MP | UpgradeCatalog (derivado do perfil, não da base) |
| Orbe de mana | +10 MP, 1×/run, não aumenta o máximo | AbilityTuning.MANA_ORB_AMOUNT |

Não existe categoria de elite no jogo (Eye, TriEye e chefe): nenhuma recompensa de elite foi criada. O TriEye (3 PV) paga o mesmo que o Eye (3 PV); a seção 3 mostra o quanto ele custa a mais em tiros.

## 2. [ANALÍTICO] Cada carta com a economia nova (30 MP, 1/s, +20 por abate)

| Carta | Custo | Recarga (s) | Tiros da barra cheia (30 / 40 MP) | DPS só com regen | Tiros p/ Eye | MP gastos por Eye (com erros) | Saldo de MP por Eye abatido | MP gastos por TriEye |
|---|---|---|---|---|---|---|---|---|
| fire | 12 | 0,50 | 2 / 3 | 0,21 | 2 | 33,8 | -13,8 | 40,8 |
| water | 8 | 0,35 | 3 / 5 | 0,19 | 2 | 22,4 | -2,4 | 26,5 |
| wind | 15 | 0,75 | 2 / 2 | 0,13 | 2 | 41,3 | -21,3 | 46,0 |
| earth | 10 | 1,10 | 3 / 4 | 0,30 | 1 | 14,3 | 5,7 | 18,0 |

Leitura: o saldo por abate é **+20 − gasto**. Com acerto médio de 75 %, earth devolve mais mana do que gasta para abater um Eye; as demais dependem da regeneração (1 MP/s, muito lenta: a Terra sozinha leva 10 s para repor um tiro). O Básico é gratuito e continua sendo o motor do abate.

## 3. [SIMULADO] Partida inteira (rota completa, 300 sementes), economia nova × economia do M3

Mãos (Vidinha ilimitada como no código). "Lote 1" = Vitalidade (+1 coração), Expansão Arcana (+10 MP) e Agilidade (+5 % andando) já consumidas. Perigo 1,0 = jogador médio, 0,5 = cauteloso.

### Perigo 1,0

| Mão | Economia | Vitória | Áreas | PV perdidos | Mana vinda de abates | Mana desperdiçada (cheia) | Tiros pagos | Min | Morte mais comum |
|---|---|---|---|---|---|---|---|---|---|
| Fogo + Vidinha | M3 (100/8/+5) | 100 % | 10,0 | 35,5 | 20 % | 36 % | 46 % | 12,3 | — |
| Fogo + Vidinha | nova, sem upgrades | 99 % | 10,0 | 56,8 | 87 % | 39 % | 22 % | 13,8 | boss (1 %) |
| Fogo + Vidinha | nova, lote 1 | 99 % | 10,0 | 51,9 | 88 % | 33 % | 25 % | 13,5 | boss (1 %) |
| Terra + Vidinha | M3 (100/8/+5) | 100 % | 10,0 | 41,8 | 28 % | 60 % | 34 % | 12,6 | — |
| Terra + Vidinha | nova, sem upgrades | 98 % | 10,0 | 55,7 | 89 % | 54 % | 20 % | 13,7 | boss (2 %) |
| Terra + Vidinha | nova, lote 1 | 99 % | 10,0 | 51,0 | 89 % | 49 % | 23 % | 13,4 | boss (1 %) |
| Água + Vento | M3 (100/8/+5) | 2 % | 6,3 | 13,9 | 20 % | 29 % | 63 % | 7,8 | dungeon_1 (28 %) |
| Água + Vento | nova, sem upgrades | 0 % | 1,6 | 10,9 | 92 % | 79 % | 10 % | 3,0 | main_2 (46 %) |
| Água + Vento | nova, lote 1 | 0 % | 2,6 | 12,0 | 93 % | 41 % | 30 % | 3,8 | main_2 (55 %) |
| Fogo + Água | M3 (100/8/+5) | 7 % | 7,3 | 15,1 | 20 % | 29 % | 66 % | 9,0 | dungeon_3 (28 %) |
| Fogo + Água | nova, sem upgrades | 0 % | 1,7 | 10,9 | 91 % | 82 % | 10 % | 3,0 | main_2 (49 %) |
| Fogo + Água | nova, lote 1 | 0 % | 2,6 | 12,0 | 91 % | 50 % | 29 % | 3,7 | main_2 (54 %) |
| só Básico + Vidinha | M3 (100/8/+5) | 100 % | 10,0 | 92,3 | 17 % | 91 % | 0 % | 15,9 | — |
| só Básico + Vidinha | nova, sem upgrades | 100 % | 10,0 | 92,3 | 76 % | 84 % | 0 % | 15,9 | boss (0 %) |
| só Básico + Vidinha | nova, lote 1 | 100 % | 10,0 | 89,7 | 76 % | 84 % | 0 % | 15,9 | — |

### Perigo 0,5

| Mão | Economia | Vitória | Áreas | PV perdidos | Mana vinda de abates | Mana desperdiçada (cheia) | Tiros pagos | Min | Morte mais comum |
|---|---|---|---|---|---|---|---|---|---|
| Fogo + Vidinha | M3 (100/8/+5) | 100 % | 10,0 | 17,5 | 21 % | 38 % | 47 % | 12,3 | — |
| Fogo + Vidinha | nova, sem upgrades | 100 % | 10,0 | 27,6 | 87 % | 41 % | 23 % | 13,7 | — |
| Fogo + Vidinha | nova, lote 1 | 100 % | 10,0 | 24,3 | 88 % | 34 % | 26 % | 13,4 | — |
| Terra + Vidinha | M3 (100/8/+5) | 100 % | 10,0 | 20,7 | 29 % | 62 % | 34 % | 12,6 | — |
| Terra + Vidinha | nova, sem upgrades | 100 % | 10,0 | 27,5 | 89 % | 57 % | 21 % | 13,6 | — |
| Terra + Vidinha | nova, lote 1 | 100 % | 10,0 | 24,3 | 90 % | 52 % | 24 % | 13,3 | — |
| Água + Vento | M3 (100/8/+5) | 74 % | 9,6 | 13,5 | 18 % | 26 % | 59 % | 11,5 | boss (16 %) |
| Água + Vento | nova, sem upgrades | 1 % | 4,8 | 13,0 | 92 % | 50 % | 26 % | 6,9 | dungeon_4 (26 %) |
| Água + Vento | nova, lote 1 | 7 % | 6,0 | 13,8 | 91 % | 31 % | 35 % | 8,3 | dungeon_1 (23 %) |
| Fogo + Água | M3 (100/8/+5) | 89 % | 9,9 | 12,3 | 18 % | 27 % | 61 % | 11,6 | boss (10 %) |
| Fogo + Água | nova, sem upgrades | 2 % | 4,9 | 13,1 | 92 % | 54 % | 26 % | 7,0 | dungeon_4 (30 %) |
| Fogo + Água | nova, lote 1 | 8 % | 6,1 | 14,0 | 92 % | 39 % | 35 % | 8,4 | dungeon_1 (21 %) |
| só Básico + Vidinha | M3 (100/8/+5) | 100 % | 10,0 | 46,1 | 19 % | 96 % | 0 % | 15,9 | — |
| só Básico + Vidinha | nova, sem upgrades | 100 % | 10,0 | 46,1 | 75 % | 92 % | 0 % | 15,9 | — |
| só Básico + Vidinha | nova, lote 1 | 100 % | 10,0 | 44,7 | 74 % | 92 % | 0 % | 15,9 | — |

## 4. [SIMULADO] Perguntas específicas do brief

### 4.1 Sustentabilidade da Terra (e das outras) — fila de Eyes, jogador imortal, partindo da barra cheia

| Carta + Básico | Acerto | Tempo p/ 20 Eyes | Tiros pagos | MP gastos | MP vindos de abates | MP perdidos (cheia) |
|---|---|---|---|---|---|---|
| earth | 50 % | 52 s | 41 % | 318 | 291 | 135 |
| earth | 75 % | 39 s | 54 % | 240 | 232 | 199 |
| earth | 100 % | 33 s | 82 % | 202 | 201 | 230 |
| fire | 50 % | 57 s | 36 % | 406 | 359 | 53 |
| fire | 75 % | 42 s | 48 % | 340 | 316 | 103 |
| fire | 100 % | 36 s | 50 % | 260 | 254 | 176 |
| water | 50 % | 62 s | 44 % | 420 | 368 | 44 |
| water | 75 % | 48 s | 52 % | 333 | 310 | 115 |
| water | 100 % | 42 s | 56 % | 280 | 269 | 163 |
| wind | 50 % | 60 s | 28 % | 421 | 373 | 42 |
| wind | 75 % | 44 s | 41 % | 376 | 349 | 69 |
| wind | 100 % | 36 s | 49 % | 311 | 305 | 126 |

Cada Eye abatido tem 1,5 s de caminhada depois (regen ≈ 1,5 MP). "Tiros pagos" baixos = o jogador prefere o Básico gratuito porque a mana acaba; é o comportamento esperado de uma economia apertada.

### 4.2 Desperdício de mana (barra cheia) e tiros errados

| Perfil | Mão | Mana desperdiçada | Acerto efetivo (todos os tiros) | Tiros pagos |
|---|---|---|---|---|
| sem upgrades | Fogo + Vidinha | 39 % | 64 % | 22 % |
| sem upgrades | Terra + Vidinha | 54 % | 63 % | 20 % |
| sem upgrades | Água + Vento | 79 % | 63 % | 10 % |
| sem upgrades | Fogo + Água | 82 % | 63 % | 10 % |
| sem upgrades | só Básico + Vidinha | 84 % | 64 % | 0 % |
| lote 1 (40 MP) | Fogo + Vidinha | 33 % | 63 % | 25 % |
| lote 1 (40 MP) | Terra + Vidinha | 49 % | 63 % | 23 % |
| lote 1 (40 MP) | Água + Vento | 41 % | 64 % | 30 % |
| lote 1 (40 MP) | Fogo + Água | 50 % | 63 % | 29 % |
| lote 1 (40 MP) | só Básico + Vidinha | 84 % | 64 % | 0 % |

O desperdício é baixo quando a barra raramente fica cheia durante o combate. Um abate com a barra a mais de 10 MP do teto desperdiça parte dos 20 MP — por isso o HUD pulsa só o que realmente entrou.

### 4.3 Vidinha (25 MP, 8 s, 3 PV, ilimitada) com a barra de 30/40 MP

| Perigo | Perfil | PV curados por partida | Vitória | PV perdidos |
|---|---|---|---|---|
| 1,0 | sem upgrades | 52,3 | 99 % | 56,8 |
| 1,0 | lote 1 | 47,6 | 99 % | 51,9 |
| 0,5 | sem upgrades | 26,3 | 100 % | 27,6 |
| 0,5 | lote 1 | 23,0 | 100 % | 24,3 |

Uma Vidinha custa **83 %** da barra de 30 MP (62 % de 40): curar significa não atirar paga por um tempo. Isso torna a decisão entre curar e atacar real; o limite de cargas **não** foi implementado (decisão aberta).

### 4.4 Chefe (50 PV, não paga mana) — luta isolada, partindo da barra cheia

| Mão | Barra | Vitória (9 PV, perigo 1,0) | Duração | PV perdidos | Tiros pagos |
|---|---|---|---|---|---|
| Fogo + Vidinha | 30 MP | 25 % | 56 s | 8,3 | 5 % |
| Fogo + Vidinha | 40 MP | 24 % | 57 s | 8,4 | 6 % |
| Terra + Vidinha | 30 MP | 26 % | 57 s | 8,4 | 6 % |
| Terra + Vidinha | 40 MP | 31 % | 55 s | 8,2 | 7 % |
| Água + Vento | 30 MP | 22 % | 59 s | 8,5 | 7 % |
| Água + Vento | 40 MP | 22 % | 57 s | 8,5 | 8 % |
| Fogo + Água | 30 MP | 22 % | 57 s | 8,4 | 8 % |
| Fogo + Água | 40 MP | 26 % | 57 s | 8,3 | 8 % |
| só Básico + Vidinha | 30 MP | 67 % | 82 s | 5,1 | 0 % |
| só Básico + Vidinha | 40 MP | 77 % | 87 s | 4,3 | 0 % |

O chefe não devolve mana e tem fases invulneráveis: na luta contra ele a barra só se repõe a 1 MP/s, então quase todo o dano vem do Básico. Se a luta ficar longa demais, a decisão em aberto é dar mana ao chefe (hoje 0).

### 4.5 Alternância entre cartas

| Estilo | Mão | Vitória | Min | Tiros pagos | Desperdício |
|---|---|---|---|---|---|
| uma carta selecionada | Fogo + Água | 0 % | 3,0 | 10 % | 82 % |
| uma carta selecionada | Água + Vento | 0 % | 3,0 | 10 % | 79 % |
| alterna a cada tiro | Fogo + Água | 0 % | 2,9 | 9 % | 84 % |
| alterna a cada tiro | Água + Vento | 0 % | 2,9 | 9 % | 80 % |

A trava global de cadência **não** foi implementada nem avaliada aqui como mudança; esta tabela só mostra que, com 30 MP, alternar cartas pagas esgota a barra rápido (a economia já limita a troca).

### 4.6 Ciclos de mana infinita

| Carta | MP por Eye (100 % de acerto) | MP devolvidos | Saldo | Positivo? |
|---|---|---|---|---|
| fire | 24 | 20 | -4 | não |
| water | 16 | 20 | 4 | sim (com 100 % de acerto) |
| wind | 30 | 20 | -10 | não |
| earth | 10 | 20 | 10 | sim (com 100 % de acerto) |

**Achados:**
* O **Básico** é gratuito e cada abate dá +20 MP: o jogador sempre ganha mana ao abater com ele. Isso é o desenho pretendido (combate ativo = fonte principal), não um ciclo infinito, porque o combate custa vida.
* A **Terra** (10 MP, 1 tiro por Eye) tem saldo **positivo** com acerto alto: abater Eyes com ela devolve mais do que gasta. Seu limite é o acerto e a recarga de 1,1 s, não a mana.
* **Reentrada de cena:** os inimigos de uma dungeon **reaparecem** ao recarregar a cena (não há registro de inimigos derrotados no estado da run; confirmado no código: só os itens coletados são lembrados). Sair e voltar dá novos abates e, portanto, mana. O custo é o risco do combate, mas é um caminho de recuperação repetível. **Não foi alterado**; fica registrado como decisão de balanceamento aberta (opção: lembrar abates na run).
* O **orbe de mana** não é fonte infinita: 1×/run por ponto, +10 MP, recarregar a cena não o devolve.

## 5. Limitações e o que falta medir

* O acerto (0.75) e o dano recebido são **premissas**; a telemetria do playtest passa a registrar `mana_denied`, `mana_seconds_starved_s` (mana abaixo de 8 MP), `mana_seconds_full_s`, mana por fonte, abates por tipo, usos de upgrade e orbes, para substituir estas premissas.
* Não há categoria de elite; o chefe paga 0 por decisão inicial.
* O modelo não simula a mira nem o deslocamento: tiros errados entram como probabilidade de acerto.
