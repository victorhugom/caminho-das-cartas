# Validação visual e comportamental autônoma (implementada)

Substitui o plano `phase2-visual-validation-plan.md` (mantido como registro dos experimentos). Tudo abaixo existe,
foi executado e tem evidência em [test-results.md](test-results.md).

## Visão geral

```
tests/visual/scenarios/*.json ──► tools/visual/run_scenario.ps1 ──► Godot JANELA real (--fixed-fps, testbed isolado)
        (seed, usuário, entradas,        │                                   │  ScenarioDriver (autoload só no testbed)
         snapshots, sondas)              │                                   ▼
                                         │              <run>/report.json  snapshots/*.png  godot.stdout|stderr.log  [movie.avi]
                                         ▼
tools/visual/compare.mjs ──► hash · SSIM · PSNR · mapa de diferença x8 · estado exato · varredura de logs ──► report.html
tools/visual/run_suite.ps1 (todos os cenários + baselines)   tools/visual/determinism.ps1 (N execuções)   tools/visual/summarize.mjs
```

Princípios: **Viewport + Movie Maker é o método principal** (pixels exatos do jogo, tempo fixo). Captura da janela do
SO ficou como método complementar *não implementado* (só serve para o editor/DPI; ver "Limitações"). Em **headless
não há captura** (`get_image()` = `null`, renderer dummy): por isso os testes gdUnit rodam headless e os cenários
rodam em janela. O projeto vivo nunca é tocado: tudo roda no testbed (cópia) com `user://` isolado
(`OMdC_testbed`), logo os saves reais do jogador estão seguros.

## Comandos

```powershell
.\tools\visual\run_scenario.ps1 -Scenario lobby_walk [-Record] [-WindowMode OffScreen]   # um cenário
.\tools\visual\run_suite.ps1 [-StrictHash] [-Only a,b]                                  # todos vs baselines
.\tools\visual\run_suite.ps1 -Approve                                                  # registra baselines (REVISE ANTES)
.\tools\visual\determinism.ps1 -Scenario combat_attack -Runs 3                         # prova de determinismo
node tools\visual\summarize.mjs <runDir>                                               # leitura rápida (para o agente)
node tools\visual\compare.mjs compare <runDir> tests\visual\baselines\<cenário>        # relatório HTML + exit code
node tools\visual\compare.mjs scan <runDir>                                            # erros/avisos do log
```
Saídas em `<TOOLS>\omdc-runs\<cenário>\<rótulo>\` (`compare\report.html` tem baseline × run × diferença).
`-Record` grava o jogo inteiro com **Movie Maker** (`movie.avi`).

## Limites e segurança do runner

| Limite | Valor padrão | Comportamento |
|---|---|---|
| Tempo por execução | `-TimeoutSec 180` | Godot morto, exit 124 |
| Tamanho de log | `-MaxLogMB 20` | Godot morto, exit 3 |
| Quadros por cenário | ≤ 3600 (driver e runner) | cenário rejeitado |
| Snapshots / mensagens / erros no relatório | 60 / 400 / 200 | excedente só é contado |
| Retenção | 6 execuções por cenário; teto global 2 GB (apaga as mais antigas) | só dentro de `omdc-runs` |
| Isolamento | cópia `omdc-testbed` + `user://` próprio | projeto e saves reais intocados |
| Janela | `-WindowMode OffScreen` posiciona a janela fora da área visível (**não testado**) | padrão: visível, ~5 s |

## Formato do cenário (`tests/visual/scenarios/<nome>.json`)

```jsonc
{ "name": "combat_attack", "description": "...", "scene": "res://levels/_test/playgroundMapPres.tscn", // "" = cena principal
  "seed": 4242, "window": [960,540], "fps": 30, "frames": 260,
  "user_data": { "max_health": 9, "deck": [ {"card": "res://cards/configs/card_config_basic_shoot.tres", "quantity": 20} ] },
  "inputs": [ {"op":"spawn","frame":1,"scene":"res://enemies/enemyEye.tscn","parent":".","name":"TestEye","pos":"Vector2(758, 790)"},
              {"op":"set","frame":1,"node":"TestEye","prop":"speed","value":0},
              {"op":"hold","frame":6,"until":8,"action":"ui_left"},
              {"op":"action","frame":20,"action":"ui_attack","pressed":true}, ... ],
  "snapshots": [ {"frame":45,"name":"first_shot"} ],
  "probes": [ {"name":"player_hp","node":"Player/Health","prop":"current_health"}, {"name":"hand","node":"…/CardContainer","method":"get_child_count"} ] }
```
Operações: `action` (InputEventAction pelo pipeline real), `hold` (atalho press/release), `key`, `touch`, `drag`
(posições em **coordenadas de canvas**, convertidas para janela; aceitam `{"node_center":"<Control>","offset":"Vector2(..)"}`),
`set`, `call`, `spawn`, `change_scene`, `quit`. Valores são expressões `str_to_var` (`"Vector2(1, 2)"`). Nós são caminhos
relativos à cena atual (`Player/Health`), `/root/...` absolutos ou `@tree` (sondas do SceneTree, ex. `paused`).
`user_data` grava `user://user_data.tres` no usuário isolado (sem isso a cena começa como jogo novo).
**Âncora por evento** (`"anchor":{"scene":…,"frames_after":N}` + `"rel":true` em ops/snapshots) conta quadros a partir do
momento em que uma cena fica ativa — necessário quando há carregamento assíncrono (ver `landing_to_lobby`).
Cenário pode declarar `"image_determinism": false` + `"image_determinism_reason"` + `"ssim_min"` (justificado, nunca por padrão).

## O que cada execução registra (`report.json`)

Hash SHA-256 (16 hex) **de cada quadro renderizado** + `trail_digest`; snapshots PNG com hash e estado; trilha de sondas
(estado do jogo por quadro) + `probe_digest`; `ops` aplicadas; **erros do motor com o quadro em que ocorreram**
(`Logger` do 4.7) e mensagens do jogo (`print_debug`: dano, vida...) amarradas aos quadros; GPU, renderer, versão, seed.
O runner/comparador também varre `godot.stdout|stderr.log`, porque erros de *parse* acontecem antes de o driver existir.

## Veredito do `compare` (PASS só se todos valerem)

1. execução completa; 2. cada snapshot idêntico por hash **ou** SSIM ≥ limiar (0,995; 0,97 no cenário declarado);
3. **estado do jogo exato** (digest das sondas — portável entre GPUs); 4. nenhum erro/aviso novo no log além do baseline +
`tests/visual/log_allowlist.json` (cada entrada com motivo; allowlist inválida **falha alto**); 5. `--strict-hash`
exige também igualdade da trilha quadro a quadro (use na mesma máquina/driver: RTX 3060, driver 610.88 no baseline).

## Cenários (9) — o que cada um prova

| Cenário | Cobre | Evidência registrada |
|---|---|---|
| `boot_landing` | inicialização do jogo | tela inicial; **estática** (1 hash distinto): determinismo trivial, o comparador avisa |
| `lobby_idle` | lobby | cena animada (velas/NPC) |
| `lobby_walk` | **movimentação** | posição (974,650)→(1147,7,650)→(1147,7,810); direção, velocidade; 115/120 quadros distintos |
| `hud_pause` | interface/HUD, pausa | pausa aberta por `ui_pause` via pipeline; `paused` |
| `landing_to_lobby` | **transição de cenas** | landing → loading → lobby; âncora (lobby surge entre os quadros 54–77 por carregamento em thread) |
| `card_use_and_draw` | **compra e uso de cartas** | vida 1→2→3→4 (poção usada 3×), carta sai da mão (3→2), compra: baralho 3→2, mão 2→3, vida 4→3 |
| `combat_attack` | **ataques, colisões, inimigo** | inimigo atira a cada ~27 quadros; vida do jogador 9→5; vida do inimigo 3→0 (`enemy_dying` no quadro 131) |
| `damage_taken` | **dano recebido**, comportamento do inimigo | vida 9→1 em degraus de 27 quadros, estado de "hit" |
| `joystick_touch` | **joystick virtual** (toque simulado) | saída (0,31,0)→(0,92,0)→(0,0,77)→(0,0); jogador anda e para na soltura |

## Determinismo (medido — ver test-results.md)

* 3 execuções **idênticas** em pixels por quadro, estado e snapshots: `lobby_walk` (115/120 quadros distintos) e
  `combat_attack` (260/260 distintos). Suíte completa em modo estrito: 9/9 PASS, duas vezes em processos independentes.
* `landing_to_lobby`: **estado idêntico** em todas as execuções; pixels diferem em ≤ 2 quadros de fase dos shaders
  (`TIME` global em crt/shine/stars/wind; SSIM 0,9998 e 0,983) → declarado em `image_determinism:false`.
* Fontes de aleatoriedade do jogo (4 chamadas em `void_boss.gd`/`card_hand.gd`) ficam determinísticas com `seed()`.

## Controles negativos (o gate precisa reprovar mudanças deliberadas)

`max_health=5` (exposto erro real do `HealthBar`) → FAIL por erro novo; tonalidade `CanvasModulate` (visual puro, estado
igual) → FAIL por SSIM 0,9848 < 0,995; chamada inexistente → FAIL por erro novo. Registro em test-results.md.

## Como corrigir e repetir (ciclo do agente)

1. `run_suite.ps1 -Only <cenários afetados>` → `compare` falhou? abrir `compare\report.html` e `summarize.mjs`.
2. O resumo mostra **quando** cada estado mudou e **qual log** o motor/jogo emitiu naquele quadro → localizar a causa.
3. Corrigir → repetir. Mudança visual *intencional*: revisar os PNG e só então `run_suite.ps1 -Approve` (decisão humana).

## Limitações (honestas)

* **Hardware**: baselines pixel-exatos valem para esta GPU/driver/Godot; em outro ambiente o comparador usa SSIM e o
  estado (portável) e avisa. Nada foi medido em outra GPU.
* **SSIM global pode deixar passar mudanças pequenas e locais** (ex.: 1 coração do HUD): o controle `max_health=5` só foi
  pego pelo log. Mitigação: `-StrictHash` na máquina de referência + estado + log.
* A janela **aparece** durante a execução (~5–7 s por cenário); `OffScreen` não foi validado.
* Entradas são injetadas no motor (`Input.parse_input_event`): provam a lógica do jogo, **não** o toque físico/OS.
* Navegação de inimigos (`NavigationAgent2D`) não foi usada nos cenários (inimigo estacionário `speed=0`): perseguição
  não tem cobertura. Chefe (`VoidBoss`), inimigo `TriEye`, diálogos e chaves/portas também não têm cenário.
* Áudio: gravado pelo Movie Maker, **não** comparado (driver de áudio Dummy nos cenários).
* A comparação de captura de janela (método complementar) não foi implementada.

## Acréscimos da etapa 4

* **12 cenários.** Novos: `touch_attack_inputs` (defeito A), `health_save_max_low` e `health_save_max_high` (defeito B, via carregamento de save).
  Todos determinísticos em 3 execuções (pixels por quadro + estado + snapshots).
* **Asserções `expect`** no cenário (regressão que não depende de baseline; falha antes da correção, passa depois):
  `{"probe":"player_attacking","never":"true","from":70,"to":108}`, `always`, `eventually`, `final`, `{"no_errors":true}`.
  `compare.mjs assert <run>` as avalia; `compare` e `run_suite` também (e `-Approve` recusa se falharem).
* **Novos operadores do driver:** `mouse` (clique de mouse **real**, `device 0`, ≠ mouse emulado de toque) e `node_center` também para
  `TouchScreenButton`/`Node2D`.
* **Comparação estrita por padrão no mesmo ambiente** (ver quality-gates.md). `--lenient` força SSIM.
* Configuração de caminhos: `tools/lib/config.ps1` (nada da máquina no repositório).
* `tests/visual/baselines/.gdignore`: o Godot não importa os PNG dos baselines (antes o editor gerava 27 `.png.import`).

## Política de cenários sem baseline (2026-12-05)

Um cenário **sem baseline aprovado** só passa se estiver classificado em `tests/visual/coverage.json` → `scenario_policy` (`expectations_only` ou `baseline_deferred`, com `reason`; o diferido também com `until`). Passa se todas as expectativas forem atendidas e não houver erro/aviso fora da lista `known_log`. Cenário não listado e sem baseline **reprova**. Baseline existente é sempre comparado. `node tools/visual/policy.mjs check` valida o arquivo; `node --test tools/visual/test_policy.mjs` testa a lógica; o `gate.ps1` roda os dois. O G6 exige a suíte completa, todos os baselines íntegros e nenhum cenário não classificado. Detalhes e lista dos 19 cenários: `docs/demo-1.0/m1-combat-2.0/closure.md` §14.
