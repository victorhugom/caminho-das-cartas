# O-16 — Proposta de distribuição das 3 cartas de upgrade (NADA aplicado)

**Estado:** proposta. **Nenhuma cena de produção (`levels/**.tscn`) foi alterada** — editar cena exige o MCP do Godot (hoje
desconectado) e a sua aprovação desta tabela. Posições abaixo vêm das cenas reais (leitura apenas, `levels/*.tscn` e `dungeons/*.tscn`);
são as posições **dos pontos existentes que seriam o vizinho** de cada carta, não coordenadas inventadas.

## 1. O que existe hoje (lido das cenas)
O "Mundo do Vazio" é `levels/main.tscn` (mapa grande, ~4800 × 4300 px) com **4 portas de masmorra** e o chefe **VoidBoss**.
| Cena | Inimigos | Cartas/itens existentes (item_id → posição) | Entrada → saída |
|---|---|---|---|
| `lobby.tscn` | 0 | — (cartas não funcionam no lobby) | `DoorMain` (783, 972) |
| `main.tscn` (mundo) | **41 olhos + 65 tri-olhos + chefe** | `PlayerSpawn` (431, 388); chave `maingoldkey1` (941, 434) e cura `mainhealth4` (882, 438) **junto ao início**; `mainhealth3` (2734, 428) cura; `mainairshot1` Vento (427, 4032); cluster `mainhealth1/2`, `maindoubleshoot2/3` (~1000–1370, 2345–2530); `mainhealth5` (2583, 3919); `transformsausicha1` Salsicha (4758, 2523) **ao lado do chefe** (4710, 2626) | portas `Dungeon1` (1518, 1414), `Dungeon2` (3950, 779), `Dungeon3` (4496, 2025), `Dungeon4` (4296, 3950) |
| `dungeon_1` (porta a ≈ 1 500 px do início) | 5 olhos + 14 tri-olhos | Fogo `DUENGON_01_CARD_01` (1009, 1021); chave `…_GOLD_KEY` (924, 1105) | `DungeonStart` (1264, 457) → `Exit` (1008, 1198) |
| `dungeon_2` (porta a ≈ 3 540 px, NE) | 6 olhos (interior mais calmo) | cura `…_CARD_01` (1136, 1163); Terra `…_CARD_02` (1009, 1167); chave (1074, 1232) | (1008, 490) → (1073, 1105) |
| `dungeon_3` (porta a ≈ 4 380 px, leste) | 14 olhos + 14 tri-olhos | chave (1096, 921); cura (1296, 922); Terra (1284, 915) | (1143, 459) → (1200, 1007) |
| `dungeon_4` (porta a ≈ 5 260 px, sudeste) | 5 olhos + 10 tri-olhos | Tiro Duplo (não implementado) (764, 664); cura (790, 664); Água (775, 699); chave (790, 779) | (1102, 620) → (975, 917) |
As posições de cartas das masmorras são **todas agrupadas perto de um só ponto** (30–120 px entre si): são "baús" de recompensa no fim do trecho.

Distâncias = linha reta de `PlayerSpawn` (431, 388) à porta da masmorra, em `main.tscn`.

## 2. Critérios
Cada carta é de **ponto único** (D-106): uma vez encontrada ou usada, nunca volta. Para pesar o jogo cedo/tarde: (a) **Vitalidade — sobrevivência cedo:** um jogador novo tem 3 corações; a primeira jornada deve poder dar +1 sem exigir domínio; (b) **Expansão Arcana — desenvolvimento mágico:** deve vir de uma rota que ensine a gastar mana (precisa de cartas de habilidade já na coleção), então **depois** de uma masmorra que dê Fogo/Água; (c) **Agilidade — exploração/desafio:** recompensa por ir ao canto difícil do mapa ou limpar uma sala cheia de tri-olhos (perseguem a 128 px/s; +5 % da caminhada = fuga 1,31× em vez de 1,25×).

## 3. Proposta (uma opção recomendada, uma alternativa)
| Carta | **Recomendada** (posição real mais próxima) | Por quê | Alternativa |
|---|---|---|---|
| **Vitalidade** | `dungeon_1` (a porta MAIS PRÓXIMA do início, ≈ 1 500 px), no baú existente `DUENGON_01_*` (≈ 924–1009, 1021–1105) — **uma 3ª carta ali** | primeira masmorra que um jogador novo costuma alcançar: o +1 coração chega cedo, onde a morte é mais provável | `dungeon_2` (interior mais calmo, 6 olhos e 0 tri-olhos, mas a porta fica longe, ≈ 3 540 px, com inimigos no caminho: seria meio de jornada); ou perto do `PlayerSpawn` (431, 388) junto de `mainhealth4` (882, 438): quase de graça, tira a tensão do começo |
| **Expansão Arcana** | `dungeon_2`, no baú `DUENGON_02_*` (≈ 1009–1136, 1163–1232), junto da Terra | só se chega com Fogo/Água já em mão (a `dungeon_1` dá a Fogo); a Terra do mesmo baú pede mana; identidade "magia" | o cluster de cartas do `main` (≈ 1000–1370, 2345–2530: 4 cartas, vários tri-olhos), recompensa de exploração |
| **Agilidade** | `main`, canto sudoeste (≈ 427, 4032, junto de `mainairshot1`, Vento) **ou** `dungeon_3` (14+14 inimigos), no baú `DUENGON_03_*` (≈ 1096–1296, 915–922) | maior distância do início; tri-olhos densos: o benefício se sente no lugar onde nasceu a necessidade | `dungeon_4` (10 tri-olhos) |
Sem tocar o chefe nem a Salsicha (M5): a `transformsausicha1` (4758, 2523) fica como está.

## 4. Como testar SEM mexer nas cenas de produção
`tools\playtest.ps1 -Upgrades` (apenas build de debug) põe as 3 cartas ao lado do jogador na **primeira cena com habilidades** (`UpgradePlaytest`, `item_id = PLAYTEST_<carta>`), usando o **perfil isolado** (`profiles/playtest`). É o ambiente controlado do ciclo completo. Para validar a **posição proposta** de verdade, depois da sua aprovação desta tabela: criar os 3 `PickableCard` na cena (via MCP, `single_use_id` já é um export do nó), com `item_id` estável (`DUENGON_02_UPG_VIT` etc.; o teste `tests/test_item_ids.gd` valida) e rodar `playtest.ps1 -Fresh` (sem `-Upgrades`).

## 5. Perguntas para você
1) Aprova a coluna **Recomendada** (ou escolhe a alternativa por carta)? 2) Posso inserir os `PickableCard` nas cenas pelo MCP quando ele estiver conectado (uma alteração por cena, cada uma com cenário)? 3) A Agilidade fica "experimental" até um playtest?

---

## 6. Direção aprovada e plano de aplicação (M4.5) — **PENDENTE: Godot MCP desconectado**

Você aprovou: **Vitalidade → dungeon 1, Expansão Arcana → dungeon 2, Agilidade → dungeon 3**. As cenas **não foram tocadas**: a inserção só pode ser feita pelo Godot MCP (regra 3 do CLAUDE.md) e o editor estava desconectado (`ECONNREFUSED 127.0.0.1:6505`). Tudo abaixo foi **lido** (somente leitura) dos `.tscn` por `tools/balance/extract_levels.mjs` (os ids de `levels.json` foram atualizados: estavam defasados em 3 campos).

### 6.1 Verificações feitas (leitura)
Distância de cada ponto candidato aos inimigos da cena (px; `tracking_distance` dos inimigos: 200 na dungeon 1, 250 nas demais):

| Cena | Candidato | 3 inimigos mais próximos (px) | Inimigos a ≤ 250 px | Distância do início |
|---|---|---|---|---|
| `dungeon_1` | **(1049, 1021)** ao lado do Fogo (`DUENGON_01_CARD_01` em 1009, 1021) | 89 (Eye) · 284 · 297 (TriEye) | 1 | 604 |
| `dungeon_1` | (924, 1145) ao lado da chave | 170 (Eye) · 231 · 252 | 2 | 767 |
| `dungeon_2` | **(1181, 1163)** ao lado da cura (`DUENGON_02_CARD_01`, 1136, 1163) | 95 · 190 · 258 (todos Eye) | 2 | 695 |
| `dungeon_2` | (964, 1167) ao lado da Terra (`DUENGON_02_CARD_02`, 1009, 1167) | **39** · 181 · 260 | 2 | 678 |
| `dungeon_3` | **(1329, 915)** ao lado da Terra (`DUENGON_03_CARD_02`, 1284, 915) | 84 · 100 · 100 (Eye) | **9** | 492 |
| `dungeon_3` | (1141, 921) ao lado da chave | **29** (TriEye) · 62 · 74 | 6 | 462 |

### 6.2 Recomendação por cena
* **Vitalidade, `dungeon_1` (1049, 1021)** — junto da carta de Fogo, no mesmo "baú". Só 1 inimigo a ≤ 250 px: o +1 coração chega cedo e sem exigir limpar a masmorra. **Coerente** com a primeira exploração.
* **Expansão Arcana, `dungeon_2` (1181, 1163)** — a masmorra mais calma (6 Eyes, 0 TriEyes) fica com a recompensa "mágica". O ponto da Terra (964, 1167) **não** serve: um Eye a 39 px. 95 px do Eye mais próximo é aceitável, mas **os Eyes devem ser abatidos antes**: o jogador precisa lutar para pegar a carta (recompensa de exploração, não de graça).
* **Agilidade, `dungeon_3` (1329, 915)** — a masmorra mais densa (14 Eyes + 14 TriEyes; 9 inimigos a ≤ 250 px). O ponto junto da chave tem um TriEye a 29 px: descartado. Em (1329, 915) o jogador chega **depois** de abrir caminho, o que combina com uma recompensa de movimento. **Risco:** a região é a mais perigosa do jogo; se o playtest mostrar que a carta é inalcançável para um jogador novo, a alternativa é o chefe da dungeon 3 morrer antes (não existe) ou mover para (1251, 922).

### 6.3 O que o MCP precisa fazer (uma cena por vez, nada além disto)
Para cada linha: abrir a cena, `instance_scene` de `res://inventory/pickable_items/pickableCard.tscn` sob o mesmo pai dos `PickableCard` existentes, `modify_node` com os valores abaixo, `save_scene`.

| Cena | Nome do nó | `position` | `item_id` | `single_use_id` | `card_config` |
|---|---|---|---|---|---|
| `dungeon_1.tscn` | `PickableUpgradeVitality` | `Vector2(1049, 1021)` | `DUENGON_01_UPGRADE_01` | `upg_vitality_1` | vazio |
| `dungeon_2.tscn` | `PickableUpgradeArcane` | `Vector2(1181, 1163)` | `DUENGON_02_UPGRADE_01` | `upg_arcane_1` | vazio |
| `dungeon_3.tscn` | `PickableUpgradeAgility` | `Vector2(1329, 915)` | `DUENGON_03_UPGRADE_01` | `upg_agility_1` | vazio |

Depois de cada cena: (1) `tests/test_item_ids.gd` (ids únicos e bem formados); (2) um cenário curto com o jogador ao lado do ponto: coletar → carta no baralho e no perfil; coletar de novo na mesma run → nada; **nova run com o upgrade já consumido → o ponto vira orbe de mana** (já implementado e testado com a cena do pickup); (3) `check`/`gate`. **Uma cena por vez**, com aprovação visual antes da próxima. Enquanto isso, `tools\playtest.ps1 -Fresh -Upgrades` coloca as mesmas 3 cartas (e, depois de usadas, 3 orbes) ao lado do jogador sem tocar nas cenas.
