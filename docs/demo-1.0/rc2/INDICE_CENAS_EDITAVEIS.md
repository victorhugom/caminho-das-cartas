# Índice — as nove cenas editáveis das regiões

Todas em `levels/world/art/`. Abra no Godot (duplo clique no FileSystem), edite, **Ctrl+S**, e teste.

| Região | Cena de arte | Cena jogável (testar) | Papel |
|---|---|---|---|
| 01 Despertar | `art_01_despertar.tscn` | `levels/world/region_01_despertar.tscn` | início, carta de água, chave inicial |
| 02 Primeiro contato | `art_02_primeiro_contato.tscn` | `region_02_primeiro_contato.tscn` | Dungeon I |
| 03 Descoberta | `art_03_descoberta.tscn` | `region_03_descoberta.tscn` | rota |
| 04 Travessia | `art_04_travessia.tscn` | `region_04_travessia.tscn` | rota |
| 05 Corrupção | `art_05_corrupcao.tscn` | `region_05_corrupcao.tscn` | portão das 5 chaves |
| 06 Encontro | `art_06_encontro.tscn` | `region_06_encontro.tscn` | chefe |
| D Desafio | `art_d_desafio.tscn` | `region_d_desafio.tscn` | opcional |
| S Santuário | `art_s_santuario.tscn` | `region_s_santuario.tscn` | opcional |
| X Segredo | `art_x_segredo.tscn` | `region_x_segredo.tscn` | opcional |

## Visualizar
Abra a cena de arte: o nó `Preview` desenha a planta real (chão, trilha, paredes e marcadores: verde chegada, vermelho spawn,
azul ponte, laranja entrada de dungeon, amarelo chave, branco pedestal). É só referência: não é salvo nem vai para o jogo.
Se mudar o layout `.txt`, marque/desmarque `refresh` no `Preview`.

## Editar
Coloque tudo sob `Props`/`Vegetation` (origem = pés), `Terrain` (tiles), `Lighting`, `SpawnPoints` (Marker2D), `Barriers`
(StaticBody2D + CollisionShape2D). `replace_procedural_decor` na raiz desliga a vegetação/ruínas geradas naquela região.

## Testar
Duas formas: (a) abrir a cena jogável da tabela e rodar com **F6**; (b) `.\tools\playtest.ps1 -Fresh -World` (F1–F6 saltam de região).
A região instancia a cena de arte como o nó `Art`, na mesma origem: o que você vê no editor é o que aparece no jogo.

## Quais barreiras o editor remove e quais dependem do layout (confirmado no código)

| Barreira | Origem | Remover pelo editor? |
|---|---|---|
| Barreiras/colisões que VOCÊ cria em `Barriers` ou em props da cena de arte | cena de arte | **Sim** — apague o nó |
| Props/vegetação gerados (árvores, pedras, ruínas decorativas) | `CorruptionDecor` (Sprite2D, **sem colisão**) | Não bloqueiam; para sumir: `replace_procedural_decor` |
| Paredes/obstáculos `#` e bordas da ilha (vazio) | layout `world/layouts/<id>.txt` | **Não** — editar o `.txt` (trocar `#` por `.`) |
| Ponte/portão físico entre regiões | `WorldMap.BRIDGES` + letra de ponte no layout | **Não** — dado de origem (`world_map.gd` e `.txt`) |
| Portão das 5 chaves (`05_06`) | `Region._apply_locks` + `BOSS_GATE_KEYS` | **Não** — regra de progressão (código) |
| Fachadas das dungeons (colisão manual) | diretiva `entrance` do layout + `DungeonEntrance` | **Não** — layout |
| Portas com chave das dungeons | `DungeonEntrance`/`DungeonIdentity.ACCESS` | **Não** — dado/código |
| Malha de navegação dos inimigos | assada dos tiles do layout | **Não** — barreiras novas do editor bloqueiam o jogador, mas a malha não as conhece |

Resumindo: pelo editor você **adiciona** barreiras e esconde decoração; **remover** uma barreira existente exige editar o layout de origem.
