# Proposta: camada artística editável por região (NÃO implementada — aguarda aprovação)

## Situação
`Region._ready()` constrói tudo em runtime a partir de `world/layouts/*.txt`: `Ground`/`Walls` (`TileMapLayer` via terrain-connect + `TerrainCache`), pontes, entradas, pedestais, chaves, encontro, navegação. Decoração (rim/vegetação/corrupção) é gerada por `EnvironmentController` → `CorruptionDecor.build(level, perfil, seed)` (seed = hash do caminho da cena). Luz/névoa/atmosfera = `EnvironmentProfile` (`environment/profiles/*.tres`). As cenas `region_*.tscn` têm só a raiz `Region`. Por isso hoje nada é visível/editável no editor e **tudo que você posicionar à mão seria apagado/ignorado** — o que se vê vem de código.

## Recomendação (a mais simples): "Art scene" aditiva por região, instanciada pela Region
1. Para cada região, uma cena **`levels/world/art/art_<id>.tscn`** (9 cenas) com nós fixos:
   * `Terrain` (`TileMapLayer`, mesmo TileSet) — ajustes decorativos de terreno por cima do `Ground` gerado;
   * `Vegetation` e `Props` (`Node2D`, `y_sort_enabled`) — onde você arrasta cenas/sprites;
   * `Lighting` (`PointLight2D`/`Light2D` livres) e `Atmosphere` (nó opcional com override de cor/névoa);
   * `Reference` (visível **só no editor**): sprite/overlay do layout para você ver onde estão paredes, spawns e chaves.
2. `Region._ready()` ganha ~10 linhas: se `art_<id>.tscn` existir, `add_child(instance)` com z/ordem definidos. Nada do layout, colisão, spawn, chave, porta, nav ou progressão é tocado (a camada é puramente visual, sem física; colisões continuam só do layout).
3. **Visualizar no editor**: um script `@tool` pequeno (`RegionPreview`) na raiz da cena de arte que, no editor, constrói `Ground/Walls` da região (reuso de `_build_terrain`) como filhos **sem `owner`** → aparecem mas **não são salvos**. Alternativa mais barata: só gerar uma imagem de referência por região (`tools/world`), sem @tool.
4. **Persistência**: o que você edita fica em `.tscn` versionados (as 9 art scenes), nunca regenerado por código.
5. **Decoração procedural**: por região, uma flag (`profile.rim_density = 0` ou novo bool `procedural_decor`) desliga o gerador onde você assumir a composição; sem a flag, as duas coexistem.
6. Luz/atmosfera: continuam nos perfis (`edit-environment.ps1`); a `Lighting` da art scene soma luzes locais.

## Complexidade e esforço
Baixa-média: 1 script de ~40 linhas (`RegionArt`, instanciação + flag), 9 cenas vazias criadas via MCP, 1 teste gdUnit (cena existe → é filha; layout/colisões idênticos), `coverage.json`. Sem alterar layouts/WorldMap/encontros. Preview @tool: +1 sprint curta e é opcional.

## Riscos
| Risco | Mitigação |
|---|---|
| Props sobre áreas lógicas (bloquear visualmente porta/ponte/chave) | camada `Reference` + teste que alerta props em células `no_decor`/pontes; sem colisão nos props |
| Duplicar com decoração procedural | flag por região |
| Ordem de desenho (y-sort entre `Props` e jogador/inimigos) | `Props` como filho de `Region` (y_sort já ativo) |
| `@tool` no editor com autoloads (`Globals`) ausentes | preview sem usar `Globals`; ou só imagem de referência |
| Edição via editor reserializa `.tscn` (diffs ruidosos) | mantê-los em cenas pequenas separadas, não nas cenas lógicas |
| Baselines visuais mudam | esperado; aprovação humana |
| Cache `TerrainCache` / perfis por hash de caminho de cena | não muda (cena lógica permanece) |

## Alternativas descartadas
* Converter cada região em cena totalmente estática (perde o layout `.txt` como fonte da verdade; refatoração grande).
* Editar o `.txt` para arte (não expressa props/luz).
Decisão pedida: aprovar (a) camada aditiva e (b) com/sem preview `@tool`.
