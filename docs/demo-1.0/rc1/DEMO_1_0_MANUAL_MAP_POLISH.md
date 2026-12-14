# Polimento manual dos mapas (para o Mateos)

## Como o mapa é montado (importante)
As 9 cenas `levels/world/region_*.tscn` são **só uma raiz `Region` (Node2D) com `region_id`**. Terreno, paredes, pontes, entradas, pedestais, chaves, encontro, gatilho e navegação são **construídos em runtime** por `world/region.gd` a partir de:
* layout ASCII `world/layouts/<id>.txt` (**fonte da verdade**; não reexecute `tools/world/make_layouts.py`, sobrescreve edições manuais);
* `WorldMap` (rota/pontes), `EncounterDefinition` (`encounters/defs/*.tres`), perfil ambiental (`environment/profiles/*`, tabela `environment_registry.gd`);
* decoração de borda/dungeon em `world/dungeon_decor.gd`, `environment/corruption_decor.gd`.
Consequência: **hoje não há TileMap/props editáveis no editor para as regiões do Vazio** — o que se vê vem de código+dados. Polir "à mão" no Godot exige antes decidir se as regiões passam a ter camadas/containers editáveis (mudança de arquitetura: **não feita nesta rodada**, fora do escopo "sem refatoração").

## Cenas e pontos
| Região | Cena | Layout | Perfil ambiental |
|---|---|---|---|
| 01 O Despertar | `levels/world/region_01_despertar.tscn` | `01_despertar.txt` | `01_ilha` |
| 02 Primeiro Contato | `region_02_primeiro_contato.tscn` | `02_primeiro_contato.txt` | `02_primeiro_contato` |
| 03 Descoberta | `region_03_descoberta.tscn` | `03_descoberta.txt` | `03_descoberta` |
| 04 Travessia | `region_04_travessia.tscn` | `04_travessia.txt` | `04_travessia` |
| 05 Corrupção | `region_05_corrupcao.tscn` | `05_corrupcao.txt` | `05_corrupcao` |
| 06 Encontro (chefe) | `region_06_encontro.tscn` | `06_encontro.txt` | `06_encontro` |
| Desafio / Santuário / Segredo | `region_d_desafio / s_santuario / x_segredo.tscn` | `d_desafio / s_santuario / x_segredo.txt` | `s_santuario`… |
| Dungeons 1–4 | `levels/dungeons/dungeon_1..4.tscn` (cenas reais, editáveis no editor) | — | identidade em `world/dungeon_identity.gd` |
| Lobby / mapa antigo | `levels/lobby.tscn`, `levels/main.tscn` (cenas reais editáveis) | — | — |

* **Pontos de spawn**: letras `s` no layout (≥3 células do `J`); início do jogador `J`; gatilho `t`; pedestais `R`; chefe/purificação `B`/`U`; entradas de dungeon: diretiva `entrance`.
* **Nós criados em runtime que o jogo procura por nome** (não renomear em código/dados): `Enemies`, `CanvasModulate`, `CombatTrigger`, `Encounter`, `GoldKey_*`, `NavigationBaked`, `DemoEnd` (raiz).
* **Camadas**: `Region.ground` e `Region.walls` (`TileMapLayer` criados por `_new_layer`).
* **Luz/névoa**: perfis em `environment/profiles/` + `EnvironmentController` (névoa/luz/corrupção/partículas; atalhos F1–F11 em `playtest.ps1 -Environment`).
* **Nós críticos nas cenas reais (dungeons/lobby)**: portas (`Door`), chaves, `Level` raiz, jogador/câmera; manter os `item_id` únicos (há duplicados conhecidos em `dungeon_2.tscn`/`main.tscn`).

## Ajustes que dependem de arte manual (exemplos exatos)
1. Bordas das ilhas (`rim_*`): densidade/estilo por região vêm do perfil (`rim_density`, `rim_style`, `rim_props`) — ajustar os `.tres` de `environment/profiles/` com `tools\edit-environment.ps1` (não editar o texto).
2. Composição das fachadas das dungeons (colisão **manual**, nunca do alfa): conferir visualmente cada entrada nas regiões 02–05.
3. Interiores das dungeons 1–4: editar direto as cenas `dungeon_N.tscn` no editor via MCP/editor; a decoração procedural (`DungeonDecor`) só complementa.
4. Cenas `levels/lobby.tscn`: **restaurar `camera_zoom = 2.5`** se a remoção na working tree não foi intencional.
5. Referência de plano visual: `docs/demo-1.0/v22-integration/mapa-vazio-v03-montagem.md` e `-polimento-ambiental.md`.

Regra: composição artística não deve depender de código novo; ajustes por layout `.txt` + perfis + cenas de dungeon. NOT RUN: nenhuma inspeção humana de mapa foi feita nesta rodada.
