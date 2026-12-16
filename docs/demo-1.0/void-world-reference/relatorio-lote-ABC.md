# Mundo do Vazio — montagem definitiva (REFERENCIA.png): relatório do estágio atual

Branch `feature/void-world-reference` (sem push; baselines visuais intactos). **Aprovação artística: pendente (Mateos).**
Commits: `8c9e5d7a` (motor: pontes por caminho/curvas em L, origem global de layout, composição fixa, D2 sem fachada) e
`e121ece9` (layouts, pontes e ferramentas de medição/composição).

## O que foi feito
- Medição da referência (`tools/world_map/extract_islands.py`): 9 ilhas, escala global **1,0** (1 px da imagem = 1 px do jogo; tile 32 px).
  Nenhum pixel da referência é textura; só máscaras/coordenadas.
- Layouts regenerados (`build_world.py`) com silhuetas orgânicas, `origin:` global, marcadores remapeados por posição relativa.
- 8 pontes (`world/layouts/world_bridges.json`, caminhos em coordenada global): P01, P03, P04 e P08 são curvas em L (4), costura em trecho reto.
- Objetos fixos por coordenada (`world_art.json` → `RegionComposition`): árvores, braseiros, discos, estátua, círculo, brotos, pedras;
  sprites reais do projeto; decor procedural desligado nas regiões com composição.
- Região 03: fachada da D2 oculta (`entrance … hidden`): sem sprite nem colisão de base; porta, brilho, condição de chaves e retorno mantidos.
- Pipeline de captura: `tools/world_map/run_inspect.ps1` (cenas reais do Godot, 1:1) + `compose_world.py` (composição **offline** por coordenada).

## Verificações
- Teste completo (gdUnit): 1002 casos; 2 falhas iniciais (premissa do teste de decor; ilhota X) corrigidas; reexecução dos suítes de mundo/pontes/entradas/chefe/arte: 63 casos, 0 falhas.
  Suíte completa NÃO reexecutada após o último ajuste do X. `check.ps1` OK.
- 9 silhuetas, 8 pontes, 4 curvas, 4 dungeons + 1 chefe: presentes (dados e capturas).

## Divergências conhecidas
- Ilhas têm ~40% da área dos layouts antigos (a referência é menor); orçamentos de encontro não foram alterados — rever no playtest.
- Ilha X (Segredo) é um retângulo 6×5 tiles (a máscara da referência é minúscula/furada); silhueta não é orgânica nem fiel.
- Sem muros de ruína (`#`): a referência não os tem. Aliás, faixa roxa na cabeceira da ponte P05 = portão físico (comportamento do jogo).
- Fundo cósmico/atmosfera: a composição offline usa cor lisa; o céu real é do `EnvironmentController` (capturas `atmos` só de 01 e 02 geradas).
- Rótulos/título da referência são apresentação e não existem no jogo. Largura de pontes e comprimentos seguem a referência (variam).
- Pendências: lotes D (percurso jogável lobby→chefe, entrada/saída de dungeon, save, **medição de desempenho PC e Android — Tab S9 FE NÃO medido**), capturas da câmera de jogo, tolerância de 1 célula medida numericamente, comparação de cor por região, `boss_encounter.gd:325` (célula absoluta da região 06), exportação/APK.
- Capturas: `D:\Dev\Gamedev\_tools\omdc-mapa-def\out\` (mapa_completo_godot, lado_a_lado, sobreposicao_50, regiao_*).
