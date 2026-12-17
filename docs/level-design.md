# Level design e encontros (Sprint 09C)

Rota do Mundo do Vazio: **01 O Despertar → 02 Primeiro Contato → 03 A Descoberta → 04 A Travessia → 05 A Corrupção → 06 O Encontro**.
A região 04 é o hub: **Desafio (D)** opcional, **Santuário (S)** opcional e **Segredo (X)** ligado ao Desafio. Tudo é dado
(sem geração procedural): regiões e encontros são editáveis sem tocar em código.

## Peças

| Peça | Onde | Papel |
|---|---|---|
| `WorldMap` | `world/world_map.gd` | tabela única: regiões (cena, título, perfil ambiental, encontro, tipo), portais pareados, ordem `MAIN`, `redirect()` (porta do Lobby → região 01), `travel_to()`, `problems()` |
| `Region` | `world/region.gd` + `levels/world/region_*.tscn` | uma cena = nó raiz + script + `region_id`; todo o resto nasce do dado (terreno, portais, pedestais, encontro, jogador, ambiente) |
| Layout | `world/layouts/<id>.txt` → `RegionLayout` | mapa ASCII (1 célula = 2 tiles = 64 px), pintado em runtime nas `TileMapLayer` `Ground`/`Walls` com `set_cells_terrain_connect` (bordas orgânicas, colisão/navegação do TileSet) |
| `EncounterDefinition` | `encounters/defs/<id>.tres` | dado do encontro (abaixo) |
| `EncounterPlan` | `encounters/encounter_plan.gd` | lógica pura (sem cena): orçamento, fila, limites, `is_complete` |
| `EncounterController` | `encounters/encounter_controller.gd` | estados READY → ACTIVE → CLEARED, aviso no chão, spawn válido, recompensa única, travas |
| `EncounterRewards` | `encounters/encounter_rewards.gd` | recompensas pelos mecanismos que já existiam (nunca regra de economia nova) |
| `WorldState` | `RunState.world` | estado por run (nova run = limpo): encontros, recompensas reclamadas, tempo por região, abates, visitas |
| `WorldPlaytest` | `world/world_playtest.gd` | só debug (`.\tools\playtest.ps1 -Fresh -World`) |

## Formato do layout (`world/layouts/<id>.txt`)

Cabeçalho (uma diretiva por linha) · `---` · mapa. Cabeçalho: `scale: 2`, `portal <letra> <id_do_portal>`, `card <letra> <carta>`, `heal <letra> <PV>`.
Legenda: `.` chão · `,` trilha de terra · `#` obstáculo (parede) · `s` ponto de spawn · `J` início do jogador · `t` gatilho de combate ·
`R` pedestal de recompensa · `B`/`U` marcadores do chefe/purificação (região 06; só estrutura) · `X` encruzilhada · letras do cabeçalho = portais/cartas/curas.
Espaço = vazio (ilha flutuante). Posição local = coordenada global do Mapa Mestre V02 − origem da região. Os `.txt` são a fonte da verdade
(`tools/world/make_layouts.py` os gerou uma vez a partir do mapa mestre; reexecutá-lo **sobrescreve** edições manuais).
Desvios do Mapa Mestre: pontos de spawn afastados ≥ 3 células do início `J`; escala métrica 1 célula = 2 tiles (a câmera em zoom 2 mostra ~15×8 tiles).

## `EncounterDefinition` (campos)

`id`, `title`, `budget` (variante → quantidade; **total finito**), `max_alive` (simultâneos), `max_alive_per_id`, `spawn_interval`, `first_wave`,
`intro_order` (ordem de introdução das variantes), `intro_after` (variante → gerados antes de poder entrar), `activation` (ENTER = gatilho; MANUAL),
`activation_delay`, `telegraph_seconds`, `min_spawn_distance`, `reward` (NONE/CARD/MANA_ORB/HEAL/UPGRADE) + `reward_value`, `locks_exits`, `seed_value`
(a ordem de spawn é determinística). `problems()` valida ids de inimigo/carta/melhoria antes de gravar.

Regras do controlador: estados persistidos por run; spawn só em ponto de spawn livre (consulta de parede, navegação, ≥ `min_spawn_distance`
do jogador, nunca a < 40 px dele ao materializar); aviso visual antes do inimigo; inimigos gerados recebem `tracking_distance` grande (convergem para a
arena); inimigo que sai da cena sem morrer conta como `lost` (não paga abate, não trava); Xamã sozinho recebe `rally_to` após 6 s; concluído =
orçamento esgotado **e** zero vivos **e** zero pendentes; ao concluir: para spawns, libera a recompensa **uma vez** (`world.claim`), abre as saídas.
Travas: portal principal trancado até CLEARED; portal opcional trancado só enquanto ACTIVE. Portais pareados `<região>_to_<x>` / `<região>_from_<x>`;
1 s de carência após chegar (sem viagem recursiva); chegada 56 px para dentro.

## Tabela de regiões

| Região | Cena | Perfil | Encontro | Total (máx. simult.) |
|---|---|---|---|---|
| 01 O Despertar | `levels/world/region_01_despertar.tscn` | `01_ilha` | `r01_despertar` | 3 (1) |
| 02 Primeiro Contato | `region_02_primeiro_contato.tscn` | `02_primeiro_contato` | `r02_primeiro_contato` | 8 (3) |
| 03 A Descoberta | `region_03_descoberta.tscn` | `03_descoberta` | `r03_descoberta` | 15 (5) |
| 04 A Travessia | `region_04_travessia.tscn` | `04_travessia` | `r04_travessia` | 25 (8) |
| 05 A Corrupção | `region_05_corrupcao.tscn` | `05_corrupcao` | `r05_corrupcao` | 40 (12) |
| 06 O Encontro | `region_06_encontro.tscn` | `06_encontro` | — (só estrutura; chefe/purificação = Sprint 10) | — |
| D Desafio | `region_d_desafio.tscn` | `04_travessia` | `rd_desafio` | 6 (3) |
| S Santuário | `region_s_santuario.tscn` | `04_travessia` | — (cura única) | — |
| X Segredo | `region_x_segredo.tscn` | `04_travessia` | — (carta única) | — |

Valores **provisórios** (distribuição V01: 3/8/15/25/40 = 91 + 6 opcionais). Recompensas atuais: 01 orbe de mana · 02 Expansão Arcana (`upg_arcane_1`) ·
03 orbe de mana (+ 3 cartas de escolha no pedestal: fogo/terra/vida) · 04 cura 1 PV · D carta vento · 05 cura 2 PV · S cura (pedestal) · X carta vida.

## Como editar encontros (sem código)

```powershell
.\tools\edit-encounter.ps1 -List
.\tools\edit-encounter.ps1 -Id r03_descoberta -Show
.\tools\edit-encounter.ps1 -Id r03_descoberta -Json '{"set":{"max_alive":6,"spawn_interval":2.5,"budget":{"melee_t1":9,"eye_t1":4,"melee_t2":1,"eye_t2":1}}}'
.\tools\edit-encounter.ps1 -Id r_nova -From r03_descoberta -Json '{"set":{"reward":"HEAL","reward_value":"2"}}'
.\tools\edit-encounter.ps1 -Config encontros.json        # lista de {"id","from","set"}
```
Carrega → altera → valida → grava pelo `ResourceSaver` (o `.tres` nunca é editado como texto).

## Como criar uma região nova (ou um mundo novo)

1. Desenhar `world/layouts/<id>.txt` (formato acima).
2. Registrar a região em `WorldMap.REGIONS` (cena, título, perfil, encontro, tipo) e os portais em `WorldMap.PORTALS` (pareados); `WorldMap.problems()` deve ficar vazio.
3. Criar o encontro (`edit-encounter.ps1 -Id ... -From ...`) e, se quiser visual próprio, o perfil ambiental (`docs/environment-profiles.md`; `atlas_dir` escolhe a paleta do terreno).
4. Criar a cena: `.\tools\edit-encounter.ps1 -Regions` recria as cenas `levels/world/*.tscn` a partir do `WorldMap`; ou duplicar uma existente no editor e trocar só `region_id`.
5. Cenário de captura em `tests/visual/scenarios/` (modelo: `world_region_*.json`) e regra em `tests/visual/coverage.json`.
Um mundo novo repete 1–5 com outra tabela de regiões; o controlador, o estado e as recompensas não mudam.

## Playtest integrado (debug)

`.\tools\playtest.ps1 -Fresh -World` — entre pela porta do Lobby (cai na região 01). F1–F6 saltam para a região 01–06 (**só debug**: nunca marca encontro como
limpo; conta em `debug_jumps`), Shift+F1/F2/F3 saltam para D/S/X, F7 reinicia a run, F8 enche vida/mana, F9 derrota os vivos do encontro, F10 imprime o relatório
(`user://world_playtest_report.json`: tempo por região, abates por variante, cartas usadas, mana/vida restantes, recompensas reclamadas), F11 liga/desliga o painel.
Nada disso existe em release (`OS.is_debug_build()`).

## Intensidade ambiental

Ao concluir o encontro, a região permanece limpa durante toda a run e o perfil ambiental usa o alívio de combate já existente (Sprint 08). Não há áudio nesta sprint.

## Identidades arquitetônicas das dungeons (Sprint 09D)

Três identidades (Castelinho, Alçapão Abissal, Fortaleza Arruinada V02) para **quatro** dungeons reais; a tabela única é `world/dungeon_identity.gd`
(`IDENTITIES`: arte, colisão da base, vão de acesso; `SCENES`: cena de dungeon → identidade). Assets em `assets/dungeons/<id>/` (gerados por `tools/dungeons/build_identity_assets.py`).

| Identidade | Entrada na região | Interior |
|---|---|---|
| `castelinho` | 02 Primeiro Contato (layout: `entrance C castelinho`, no lugar do obstáculo 3×3) | `dungeon_1`, `dungeon_2` |
| `alcapao` | 04 A Travessia (`entrance P alcapao`) | `dungeon_3` |
| `fortaleza` | 05 A Corrupção (`entrance K fortaleza`, 4 obstáculos preservados) | `dungeon_4` |

* Layout: diretiva de cabeçalho `entrance <char> <identidade>`; a célula marcada é o **meio da base** da fachada (chão onde ela pousa). A célula é piso, mas não entra no teste de alcance a pé.
* `DungeonEntrance` (nó criado pela `Region`): sprite 1:1 nearest, colisão manual na camada `wall`, y-sort na base. **Não liga cenas** (`dungeon_scene` vazio): é marco visual/físico; a conectividade continua a do `WorldMap` e das portas com chave de `levels/main.tscn`.
* Interior: `VoidChromatic.identity` troca só o `Tilesets.png` (paredes DGwall + piso) pelo atlas da identidade, em memória, e restaura o original **imutável** (`_pristine`) ao sair; nunca edita `.tres`/`.tscn`.
* Nova entrada/identidade: adicionar o PNG em `assets/dungeons/<id>/`, uma entrada em `IDENTITIES` (colisão/`base_y`/`door` à mão, em px do PNG), a linha em `SCENES` se houver interior, o marcador na planta; `DungeonIdentity.problems()` valida.
* Relatório, capturas e limitações: `docs/demo-1.0/v22-integration/sprint-09d-dungeons.md`.

## Sprint 09E — pontes, entradas e interiores
Regiões se ligam por **pontes físicas** (`WorldMap.BRIDGES`, diretiva de layout `bridge <char> <id>`; `RegionBridge`); portais só para dungeons (`entrance <char> <identidade> <n>` → `DungeonEntrance`, `DungeonIdentity.ACCESS`). Chave inicial: `key <char> <item>`. Ponte nova = 2 marcadores + 1 linha na tabela, sem código. Interiores: `DungeonDecor` (receitas por dungeon). Verificação ponta a ponta: `.\tools\playtest.ps1 -Fresh -World -Route`. Relatório: `docs/demo-1.0/v22-integration/sprint-09e-world-closure.md`.

## Cartas de capacidade no cenário (RC12)

Mana (`upg_arcane_*`) e vida (`upg_vitality_*`) são pedestais **fixos** declarados no cabeçalho do layout:
`upgrade <char> <upgrade_id> [mandatory] [sealed]` (o `<char>` ocupa uma célula de piso no mapa ASCII).
* `mandatory` (só mana): a ponte principal de saída da região fica trancada (com dica na tela) até a carta ser consumida.
* `sealed`: o pedestal existe, mas só libera quando o encontro da região é vencido (região D).
* Identidade persistente = `single_use_id` do catálogo (`consumed`) + spot `upgrade:<região>:<id>` (`claimed_spots`); nunca coordenadas.
* Quem já possui a aquisição não vê o pedestal (decidido antes de criar o nó). Encontros cuja recompensa é carta pré-posicionam o pedestal selado (`R` no layout); um perfil que já tem a carta termina o encontro normalmente.
Manifesto atual: `docs/demo-1.0/progression-rc12/relatorio-rc12.md`.
