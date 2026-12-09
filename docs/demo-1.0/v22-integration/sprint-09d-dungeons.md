# Sprint 09D — Identidades arquitetônicas das dungeons: relatório

Pacote: `OMDC_Dungeons_Implementacao_V02` (V01 de identidades + Fortaleza V02) e adendo V02. Mapa Mestre V02 como referência de posição.
Hashes conferidos: `Identidade_V01.zip` 24300c2d…, `Fortaleza_Perspectiva_V02.zip` 646ded72…, `entrada.png` V02 8d5fc7ad… (o teste `test_entrance_pngs_…` os guarda).

## 1. Estado final da Sprint 09C (retomada)

| Pendência | Estado |
|---|---|
| Controlador de encontros, regiões 01–06 + D/S/X, estado por run, recompensas únicas | já entregues (HEAD `8c5fc3d9`); **nada refeito** |
| Botão Embaralhar ("Revela outras 3") | **corrigido e coberto** (`ShuffleButton._fit`, `test_every_shuffle_button_line_fits_inside_the_button_in_both_states`, passa na suíte completa) |
| 3 falhas de `test_void_chromatic.gd` em execução conjunta | **não reproduzem mais** (ver §6) |
| Integration da 09C, baselines novos, percurso completo jogado por humano | seguem pendentes (ver §8) |
| `levels/lobby.tscn`, `enemyXama.tscn`, `xama_sprite_frames.tres`, `project.godot` modificados no disco | **não tocados** (alterações do editor/terceiros) |

## 2. Mapeamento regiões × dungeons × cenas reais

O jogo tem **quatro** cenas de dungeon (`dungeon_1..4`, portas com chave em `levels/main.tscn`: 1 chave, 2, 3 e o requisito 4) e **três** identidades.
Nada foi excluído, nem chaves/portas/conexões alterados. A tabela única é `world/dungeon_identity.gd` (`SCENES`).

| Identidade | Entrada exterior (região do Mundo do Vazio) | Interior (cena real) | Paleta |
|---|---|---|---|
| Castelinho | região **02 Primeiro Contato** (substitui o obstáculo 3×3 do layout) | `dungeon_1`, `dungeon_2` | pedra azul, luz ciano |
| Alçapão Abissal | região **04 A Travessia** (centro-norte, entre o gatilho e o cruzamento X) | `dungeon_3` | pedra violeta, velas, círculo ritual |
| Fortaleza Arruinada V02 | região **05 A Corrupção** (norte, sobre o pedestal R) | `dungeon_4` | tijolo coral, luz quente |

Decisão reversível (direção): 1 e 2 → Castelinho, 3 → Alçapão, 4 → Fortaleza, seguindo frio → quente ao longo da progressão. Basta editar `SCENES`.
A região **06** continua reservada ao Monstro (sem entrada, sem encontro, arena aberta com marcadores B/U; teste trava o contrato).

**Importante — conectividade (não alterada):** as entradas das regiões 02/04/05 são **marcos visuais e físicos**: não ligam cenas (`DungeonEntrance.dungeon_scene` vazio).
As dungeons continuam alcançáveis pelas portas com chave do `levels/main.tscn`, e a rota do mundo (`WorldMap`) usa portais pareados entre regiões, como na 09C.
O mockup do Mapa Mestre mostra **pontes** entre as ilhas, enquanto o `WorldMap` da 09C implementa portais; não reinterpretei o mockup. Decisão pendente: ligar a entrada de cada região à sua dungeon
(e a volta) e/ou trocar portais por pontes.

## 3. Assets efetivamente integrados (`assets/dungeons/<id>/`)

Reproduzível por `tools/dungeons/build_identity_assets.py` (confere os hashes; nunca roda o V01 depois da V02 sem reaplicar a V02):

1. `gerar.py` (V01) sobre os PNG **brutos** do projeto → staging (Python 3.14 + Pillow 13; script lido antes de executar).
2. Mescla **somente** DGwall (0,256–384,512) e piso (416,256–512,352) sobre `assets/world/void_c2/Tilesets.png` (atlas dessaturado aprovado). Verificado: mesmas dimensões (768×1632), alfa idêntico, **zero pixels** alterados fora dos dois retângulos (terreno orgânico, vegetação e o resto intactos; teste de byte).
3. Entrada: `entrada.png` por identidade; a da **Fortaleza = V02** (256×288 RGBA), aplicada por último, hash 8d5fc7ad… conferido.
4. Props RGBA (15 por identidade) copiados; **ainda não usados em cena** (decoração de interior fica para o refinamento do level design). Atlas de auditoria, `sala_preview`, pranchas e `Tilesets.png` bruto do pacote **não** foram importados.

Mecanismo: `VoidChromatic` (já trocava os atlas da pele cromática em memória) ganhou `identity`; só o `Tilesets.png` da cena de dungeon é trocado pelo atlas da identidade, e volta ao original ao sair.
Nenhum `.tres`/`.tscn` foi editado; o TileSet compartilhado continua único (`mainTileAsset.tres`: IDs, coordenadas, terrains, peering bits, alternativas, colisões, origem de textura, y-sort inalterados).
Os recursos não vazam: ver §6.

## 4. Entradas em câmera de jogo (zoom 2, nearest, 1:1, sem escala fracionária)

`DungeonEntrance`: sprite ancorado pela base; colisão **escrita à mão** (`DungeonIdentity`, nunca do alfa); camada 4 `wall` (bloqueia jogador, inimigos e projéteis como as paredes); y-sort na linha da base
(jogador passa atrás ao norte e na frente dos degraus ao sul). Layout: diretiva `entrance <char> <identidade>` + marcador na planta.

Reconciliação com o level design: Castelinho substitui o obstáculo 3×3 de 02 (mesma função, agora monumental); Alçapão fica ao norte do cruzamento X, fora da trilha e do gatilho de combate;
Fortaleza ocupa o topo de 05 sobre o pedestal R (os **4 obstáculos** da região, a circulação periférica e a recompensa foram preservados). Único ajuste de posição: o spawn `s` (11,2) de 05 passou para (8,2) porque cairia dentro da fachada (mesmo orçamento, mesmos 8 spawns).

Capturas reais (Godot, janela, `--fixed-fps`): `sprint-09d-dungeons/externa_*.png` (sul/norte/oeste/leste), `ilha_*.png` (caminhada contra a base + vista da ilha), `interiores.png` (as 4 dungeons).
Fortaleza V02: topo das torres, terraço e espessura das ameias visíveis na aproximação pelo norte e pelo oeste; entrada sul legível (sul/oeste/leste). Limite de câmera: a fachada tem 288 px e a vista do jogo tem ~270 px de altura, então
a Fortaleza inteira só cabe no zoom 1 (`ilha_fortaleza.png`); em zoom 2 vê-se a parte de baixo ao chegar pelo sul (os degraus e o arco), como no jogo original.

## 5. Funcionamento das entradas e saídas

* Entrada exterior: base sólida; vão sul livre (teste de física: ponto no vão não colide; ponto na base colide). Caminhada contra a base (cenário `world_entrance_*`): o jogador para em x=618 (borda 626 − raio) e não atravessa.
* **Não há viagem** pela fachada (ver §2). As portas com chave e as saídas `Exit` das quatro dungeons (retorno a `levels/main.tscn`) não foram tocadas.
* Interiores: as quatro dungeons recebem o atlas da identidade na entrada da cena e devolvem o original na saída.

## 6. Pendência técnica: TileSet/Resources compartilhados (causa classificada)

Achado e **prova** (depuração com o código antigo, `DBG`): o `TileSet` é um recurso único e a pele guardava como "original" a textura **que estivesse no source naquele momento**. Se a cena nova aplicava a pele antes de a antiga sair,
a restauração gravava a textura já trocada como original e ela **vazava** (após liberar as duas, as 3 fontes ficavam em `void_c2/*` — `same_orig=false`). Um vazamento assim contamina o baseline que `before_test` de qualquer suíte lê
("original" = textura trocada) e produz exatamente o padrão relatado: falhas só em execução conjunta, dependentes de ordem.
Correção: `VoidChromatic._pristine` (dicionário estático em memória; nunca no `.tres`) guarda a textura original **uma vez** e é ela que sempre se restaura.
Controle negativo: com o `void_chromatic.gd` antigo, o teste de sobreposição **falha**; com o novo, passa.
Ressalva honesta: as 3 falhas originais **não reproduziram** (nem com o código antigo, em nenhuma execução desta sprint, inclusive a suíte completa), então a ligação direta entre aquele sintoma e este vazamento é a explicação mais forte, não uma prova.
Bisect **não** reiniciado; baselines **não** aprovados.

## 7. Validação executada

| Etapa | Resultado |
|---|---|
| `validate.ps1 -Mode Quick` (identidade, cromático, mundo, ambiente) | PASSED 61/61, lint/format limpos, motor limpo |
| Suíte completa gdUnit (`run_tests.ps1`) | **659/659, 0 erros, 0 falhas** (63 suítes; exit 101 = aviso de órfãos já conhecido) |
| Controle negativo (código antigo) | 2 falhas + 3 erros nos testes novos, como esperado |
| Cenários reais | 3 `world_entrance_*` (0 erros de motor) e 4 `dungeon_identity_*` (só o aviso de navegação já conhecido) |
| Integration | NÃO EXECUTADA (ver §8) |

Testes novos (`tests/test_dungeon_identity.gd`, 14): hash V02, tamanhos/RGBA, atlas (alfa e pixels fora dos retângulos), 4 dungeons mapeadas, pele por identidade sem vazamento (inclui sobreposição), layouts e alcance a pé,
entrada fora de spawns/portais/recompensa/início, sprite nearest 1:1, colisão na camada `wall`, base bloqueia e vão sul livre (física real), região 06 reservada.

## 8. Limitações reais

* Entradas **não ligam** a dungeons (decisão pendente, §2). Mockup com pontes × `WorldMap` com portais: não reconciliado.
* **Integration** (`-Mode Integration`) e playtest humano do percurso 01→06 não executados; baselines novos (`world_entrance_*`, `dungeon_identity_*`, `world_region_*`) sem aprovação.
* Props das identidades importados mas não colocados nas cenas; interiores só mudaram a pele (paredes DGwall + piso), não a planta.
* Contraste dos inimigos coral sobre a Fortaleza (piso coral) e o Alçapão (rosa) **precisa de olho humano**: nas capturas os Olhinhos rosados têm leitura menor sobre o piso coral da `dungeon_4`.
* Navegação dos inimigos ignora a colisão da fachada (o TileMap só tem polígonos de piso); eles deslizam pela base. Não se observou travamento nas capturas, mas não houve cenário de perseguição ao redor da fachada.
* Os blocos escuros retangulares nas capturas de 04/05 são os obstáculos `#` (terreno DGwall) pré-existentes da 09C, não da 09D; não os analisei a fundo.
* Zoom 2 não mostra a Fortaleza inteira (§4).
* Python 3.14 + Pillow 13 (o gerador usa `get_flattened_data`, de Pillow recente).

## 9. Preparação da Sprint 10 (região 06)

Arena 24×19 sem obstáculos, marcadores `B` (chefe) e `U` (purificação), perfil `06_encontro`, sem encontro/saída trancada, sem entrada de dungeon. Nada de chefe, purificação, transformação, narrativa ou portal de Terra foi implementado.

## 10. Playtest

`.\tools\playtest.ps1 -Fresh -World` — entre pela porta do Lobby; **F2** (região 02), **F4** (04), **F5** (05) saltam direto para as entradas (debug; nunca limpam encontros). As dungeons: porta com chave de `levels/main.tscn` (fora da rota nova).
Capturas: `.\tools\visual\run_scenario.ps1 -Scenario world_entrance_fortaleza` (e `_castelinho`, `_alcapao`, `dungeon_identity_N_*`).
