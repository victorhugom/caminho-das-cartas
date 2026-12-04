# Auditoria dos 18 arquivos modificados (migração Godot 4.3 → 4.7)

Método: `git diff` por arquivo; para `.tscn/.tres` foi feita comparação **multiconjunto de linhas** após
normalizar o ruído de serialização do 4.7 (`load_steps`, `uid=` de ext_resource, `unique_id=` de nós, prefixo
`&"` de StringName); o que sobra é mudança de conteúdo. Valores de propriedades "podados" foram conferidos
contra os defaults dos scripts.

**Conclusão: 0 alterações humanas; 0 alterações funcionais de gameplay; 17 reserializações do Godot 4.7;
1 arquivo misto (`project.godot`).**

| # | Arquivo | Classe | O que mudou |
|---|---|---|---|
| 1–8 | `cards/configs/card_config_{air,basic,basic_double,earth,fire,water}_shoot.tres`, `…health_potion`, `…transform_sausage` | Reserialização | `load_steps` removido; `uid=` nos scripts; linhas de valor **igual ao default** removidas (`projectile_speed=180`, `projectile_scale=1`, `shoot_speed=1`, `shoot_interval=0.1`, `CardType=0` — todos conferem com `card_data_projectile.gd`/`card_config.gd`) |
| 9–12 | `conversation/conversations/{lilia_choose_cards,lilia_dont_go,lilia_message1,void_map_end}_conversation.tres` | Reserialização | idem; `has_cancel=false`, `message_id=""` = defaults de `chat_message.gd`; **textos dos diálogos intactos** |
| 13 | `utils/materials/burn_dissolved_material.tres` | Reserialização | `load_steps`, uid do shader |
| 14 | `utils/materials/star_material.tres` | Reserialização | só reordenação de propriedades (0 linhas diferentes após normalizar) |
| 15 | `utils/screen_shaker.tres` | Reserialização | defaults podados (`seed=0`, `amplitude=Vector2(1,1)`, `offset=Vector2(0,0)`, `fade_*`, arrays vazios) — conferidos com `ShakerTypeRandom2D.gd` |
| 16 | `assets/mainTileAsset.tres` | Reserialização **de mão única** | 47× `occlusion_layer_0/polygon` → `occlusion_layer_0/polygon_0/polygon` (mesmos SubResources; formato de oclusores múltiplos do 4.5+) — só 1 linha extra (cabeçalho) |
| 17 | `levels/main.tscn` | Reserialização **de mão única** | `unique_id` em cada nó, `&"` em StringName, uid de ext_resources, `libraries = {"": X}` → `libraries/ = X` (4×). Após normalizar: **nenhuma outra diferença** (1071 → 1063 linhas só pela sintaxe das bibliotecas) |
| 18 | `project.godot` | **Misto** | (a) migração: `config/features` 4.3→4.7, nova seção `[animation] compatibility/default_parent_skeleton_in_mesh_instance_3d=true`, `boot_splash/fullsize=false` → `stretch_mode=0` (equivalente), autoload `Shaker` por caminho → `uid://ei4y8t77ovak` (= `Shaker.gd.uid`, mesmo script); (b) **ferramental**: `res://addons/godot_mcp/plugin.cfg` habilitado em `editor_plugins` |

Também existem 151+ arquivos **não rastreados** gerados pelo 4.7: `*.gd.uid` (um por script; o Godot ≥ 4.4 recomenda
versioná-los), `addons/godot_mcp/` e `assets/cards/especial/specialcardbgss.png.import`.

## Riscos da migração (por isso NÃO foi consolidada)

1. **Formato sem volta (provável)**: `unique_id`, `polygon_0` e `libraries/` são sintaxe nova; o 4.3 pode ignorá-los
   ou lê-los errado (**não testado em 4.3** — não há 4.3 instalado). O repositório remoto é de outro dono e
   `config/features` original era `4.3`: consolidar pode afetar quem ainda usa 4.3.
2. **~~Bloqueador funcional~~ RESOLVIDO na etapa 3 — `VirtualJoystick`** (correção mínima + 13 testes + cenário visual:
   ver [joystick-validation.md](joystick-validation.md)). Registro original do problema: o 4.7 ganhou a classe nativa `VirtualJoystick`;
   `addons/virtual_joystick/virtual_joystick.gd` declara `class_name VirtualJoystick` ⇒
   `Parse Error: Class "VirtualJoystick" hides a native class` e, no `Hud` (autoload), `gui/hud.gd:7`
   (`@onready var virtual_joystick: VirtualJoystick = $"MobileButtons/Virtual Joystick"`) falha com
   *Trying to assign value of type 'Control' to a variable of type 'VirtualJoystick'*. Reproduzido ao
   rodar o lobby de verdade. **Impacto provável nos controles mobile** (não verificado em dispositivo/emulação de
   toque); o HUD desktop renderizou normalmente (contador de chaves "x 0" e dicas de botão visíveis).
   Correção sugerida (fora do escopo desta etapa; toca addon + `hud.gd`): renomear o `class_name` do addon
   (ex.: `VirtualJoystickControl`) e atualizar `hud.gd`/cena, **ou** migrar para o `VirtualJoystick` nativo do 4.7.
3. **Validação da migração em ambiente isolado (etapa 3)** — o 4.7 foi exercitado de ponta a ponta na cópia: todos os
   scripts/cenas/recursos/shaders carregam (gdUnit4, exceto `props/chair.tscn`, defeito pré-existente), os 9 cenários
   (boot, lobby, movimentação, HUD/pausa, transição, cartas, combate, dano, joystick) rodam com **0 erros de motor novos**
   e logs só com 2 avisos pré-existentes (configuração do joystick; malha de navegação com 572 arestas sobrepostas, que
   é mensagem do 4.x sobre a geometria da navegação do jogo). O que **não** foi possível: comparar com o comportamento em
   4.3 (não instalado) — logo "sem regressão vs 4.3" não está provado, só "funciona e é determinístico em 4.7".

## Plano de consolidação (versão da etapa 3; a atual, de 7 commits, está em [git-consolidation.md](git-consolidation.md), que também explica 18 × 136)

Agrupamento atual da árvore (somente leitura): **grupo 1 migração = 136 arquivos** (17 `.tres/.tscn` reserializados,
`project.godot`, `*.uid`, 1 `.import`), **grupo 2 joystick = 3 arquivos**, **grupo 3 ferramental = 381 arquivos** (gdUnit4 272,
godot_mcp, tests, tools, docs, baselines, CLAUDE.md, .gdlintrc), **não classificados = 0**.

1. Branch dedicada `chore/godot-4.7-migration`.
2. **Commit 1 — migração**: grupo 1. `project.godot` é misto: `git add -p project.godot` e **deixar de fora** o hunk que habilita
   `res://addons/godot_mcp/plugin.cfg` (vai no commit 3). Os `*.gd.uid` devem ir junto (recomendação do Godot ≥ 4.4).
3. **Commit 2 — compatibilidade**: grupo 2 (3 arquivos) + `tests/test_virtual_joystick.gd` (teste que o prova).
4. **Commit 3 — ferramental**: grupo 3 (exceto o teste do commit 2), incluindo o hunk do `godot_mcp` de `project.godot`.
   Opção: baselines PNG (7,8 MB) em Git LFS (`git lfs` 3.7.1 instalado; exige `.gitattributes`) — decisão sua.
5. Antes de qualquer push: alinhar com o dono do remoto o requisito de Godot 4.7 (as mudanças de formato são de mão única).
6. `export_presets.cfg` não entra (ignorado pelo git); o `exclude_filter` precisa ser reaplicado se ele for recriado.
**Nada disso foi executado**; `git status` tem as 18 modificações rastreadas da migração + as 3 do joystick (21 no total)
mais os não rastreados; `HEAD` continua `f71389d`.
