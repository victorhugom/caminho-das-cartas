# Guia — editar regiões do Mundo do Vazio e dungeons no Godot

## Regiões (9)
Abra `levels/world/art/art_<id>.tscn` (ex.: `art_02_primeiro_contato.tscn`) no editor. Você verá a **planta real** da região
(chão, trilha, paredes) como referência em `Preview` (gerada pelo editor, **nunca salva**, travada contra seleção) com
marcadores: verde = chegada, vermelho = ponto de spawn, azul = ponte, laranja = entrada de dungeon, amarelo = chave,
branco = pedestal. Para atualizar após editar o layout `.txt`: marque/desmarque `refresh` no `Preview`.

Nós (tudo opcional e livre):
- `Terrain` (TileMapLayer, mesmo TileSet): tiles decorativos por cima do chão.
- `Vegetation`, `Props` (y-sort): arraste cenas/Sprite2D; a **origem = os pés**. Mover/girar/apagar normalmente.
- `Lighting`: Light2D à vontade. A atmosfera da região continua em `environment/profiles/*.tres`.
- `SpawnPoints`: `Marker2D` = lugares extras onde inimigos podem nascer (somam aos do layout).
- `Barriers`: `StaticBody2D` + `CollisionShape2D` (camada "wall") = barreiras extras. Mantenha curtas: a malha de navegação dos inimigos vem dos tiles.
- `PointsOfInterest`: marcadores livres para você (o jogo não os usa).
- Raiz `RegionArt` → `replace_procedural_decor`: ligado = desliga a vegetação/ruínas geradas nesta região (só a sua composição).

Salvar: Ctrl+S. A cena é instanciada pela `Region` como `Art`, na mesma origem (0,0): o que está no editor é o que aparece no jogo.
O que **não** muda aqui (continua dado/código): colisões do layout, chaves, portas, pontes, encontros, progressão.
Seguro: regenerar uma região nunca sobrescreve a cena de arte (`tools/world/make_art_scenes.gd` não sobrescreve nada).
Testar: abra `levels/world/region_<id>.tscn`/rode o jogo (`playtest.ps1 -Fresh -World`).

## Dungeons
`levels/dungeons/dungeon_1..4.tscn` já são cenas editáveis: `Wall`/`Furniture` (TileMapLayers y-sort), containers de móveis/inimigos/portas.
Ajuste layout, props e posições de inimigos direto no editor. Para manter a conclusão: não remova as portas/chave/cartas
de recompensa nem os inimigos exigidos pela porta de saída.

## Abertura do mapa (item 15)
Barreiras sem função narrativa foram removidas; as pontes da rota abrem desde o início. Obrigatório: ponte `05_06` (5 chaves),
portas das dungeons (1/2/3 chaves; D4 livre). Novas barreiras opcionais: `Barriers` na cena de arte da região.
