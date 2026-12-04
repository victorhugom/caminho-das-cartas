# Testes executados e resultados

## Suíte gdUnit4 (`.\tools\run_tests.ps1`) — **12/12 aprovados, exit code 0**

Execução headless, Godot 4.7.2, numa cópia do projeto (≈47 s no total, 7,7 s de testes).

| Suíte | Teste | Resultado |
|---|---|---|
| `test_data_resources.gd` | `test_card_configs_are_valid` (nome, uso máximo, CardData) | ✅ |
| | `test_card_data_matches_card_type` (subtipo × `CardType`) | ✅ |
| | `test_projectile_cards_have_sane_numbers` (DPS/velocidade/config > 0) | ✅ |
| | `test_conversations_are_valid` (mensagens não vazias) | ✅ |
| `test_project_integrity.gd` | `test_all_game_scripts_load` (todos os `.gd` do jogo compilam) | ✅ |
| | `test_all_game_scenes_load` (todas as `.tscn`, exceto dívida conhecida) | ✅ |
| | `test_all_game_resources_load` (`.tres`) | ✅ |
| | `test_all_shaders_load` (6 `.gdshader`) | ✅ |
| | `test_autoloads_resolve` (7 autoloads) | ✅ |
| | `test_main_scene_exists` | ✅ |
| | `test_required_input_actions_exist` (14 ações `ui_*`) | ✅ |
| | `test_known_broken_allowlist_has_no_stale_paths` | ✅ |

Todos são **somente leitura** (carregam e inspecionam; não instanciam cenas nem gravam arquivos).

### Reprovações encontradas durante o desenvolvimento (úteis, não escondidas)

1. **1ª execução: 11 casos, 1 erro** — `res://props/chair.tscn` não carrega:
   `Parse Error: "class_name" isn't allowed in built-in scripts` (script embutido declara `class_name Chair`).
   Arquivo commitado e inalterado, sem referências: dívida **pré-existente**, não da migração. Ficou numa
   lista explícita (`KNOWN_BROKEN_SCENES`) em vez de ser ignorada; não foi corrigida (regra: sem mudar o jogo).
2. **Erros de motor 4.7 que os testes NÃO cobrem** (aparecem no log do import e da execução real):
   `Parse Error: Class "VirtualJoystick" hides a native class` em `addons/virtual_joystick/virtual_joystick.gd`
   e `Trying to assign value of type 'Control' to a variable of type 'VirtualJoystick'` (`gui/hud.gd`).
   Reproduzido ao **executar o lobby de verdade** (Movie Maker). É o bloqueador da migração 4.7.

### Falhas de ferramental corrigidas (para não se repetirem)

| Problema | Causa | Correção |
|---|---|---|
| Godot em loop infinito, log de 582 MB | flag `-d` (depurador) + parse error → "Debugger Break" repetido | removido `-d`; **timeout rígido** em toda chamada |
| `gdlintrc` ignorava `.gdlintrc` | arquivo padrão gerado por engano na raiz tem precedência | removido |
| PowerShell tratava stderr do Godot como erro | `ErrorActionPreference=Stop` + `2>&1` | `Start-Process` com redirecionamento a arquivo |
| Exit code vazio | `WaitForExit(ms)` não popula `ExitCode` | `WaitForExit()` sem argumento depois |

## Verificações estáticas (`.\tools\check.ps1`) — **OK**

- `gdparse`: 61/61 scripts do jogo parseiam.
- `gdlint` baseline (todos os scripts, informativo): **18 problemas legados** (linhas > 120, `else` após `return`).
  Sem `.gdlintrc` eram 623 (429 whitespace, 122 ordem de classe, 37 linhas > 100...).
- Gate (arquivos alterados/novos): lint **sem problemas**; `gdformat --check`: 3 arquivos inalterados.
- `gdformat --check` em todo o legado: 48 de 58 arquivos seriam reformatados → **por isso nada foi formatado em massa**.

## MCP — testes de conexão

| Teste | Resultado |
|---|---|
| Servidor fixado original × editor vivo | 126 ferramentas, `get_project_info` OK |
| Servidor atualizado (SDK 1.32.2, ws 8.23.1) × editor vivo | 126 ferramentas, `get_project_info` OK |
| Servidor atualizado × editor **headless do testbed** com addon corrigido (loopback) | `godot_status: connected: true`, `connected_clients: 1`, 126 ferramentas |
| Testes do próprio servidor (vitest), baseline × atualizado | 790 aprovados / 5 todo / 1 arquivo skip — **iguais** |
| `tsc --noEmit` (typecheck) | sem erros, antes e depois |
| `netstat` da porta de teste 6599 (addon corrigido) | `TCP 127.0.0.1:6599 LISTENING` — **sem** `0.0.0.0`/`[::]` |
| `netstat` da porta 6505 (editor vivo, código antigo ainda em memória) | `0.0.0.0:6505` e `[::]:6505` — **pendente de reinício** |

## Experimentos da Fase 2 — ver phase2-visual-validation-plan.md

---

# Etapa 3 — resultados (2026-12-02)

## Resumo

| Verificação | Resultado |
|---|---|
| gdUnit4 headless (`run_tests.ps1`) | **30/30**, exit 0 (12 anteriores + 13 joystick + 5 auth) |
| `check.ps1` | OK: 64 scripts parseiam; novos limpos; `hud.gd` 1→0 problemas de lint |
| Suíte visual (`run_suite.ps1 -StrictHash`) | **9/9 PASS** em 3 execuções independentes (hash exato dos pixels de cada quadro + estado + sem erro novo) |
| Determinismo, 3 execuções | `lobby_walk` (movimentação, 115/120 quadros distintos) **DETERMINÍSTICO**; `combat_attack` (combate, 260/260 distintos) **DETERMINÍSTICO**; `landing_to_lobby` estado idêntico (pixels por SSIM, declarado) |
| Movie Maker (`-Record`) | `movie.avi` MJPEG 30 fps, 121 quadros, 14 MB; execução gravada = baseline em modo estrito |
| Build (`check_export.ps1 -Boot`) | PASS: 7.180 arquivos, 0 de desenvolvimento; pacote inicia sem erro (antes: 309 vazando) |
| Servidor MCP (vitest/tsc/eslint) | 806/806 (16 novos), typecheck e eslint limpos |
| Autenticação E2E (editor isolado) | 13/13 PASS + T0 (sem token ⇒ sem listener); caminho real com token real: conectado |
| Smoke no projeto real (somente leitura) | 126 ferramentas, `connected:true`, cena `lobby` (servidor sem auth, editor atual) |

## Aprovados e reprovados (nada omitido)

**Reprovações durante o desenvolvimento (todas corrigidas):**

1. `landing_to_lobby` falhou no modo estrito: trilha de quadros/estado divergia (lobby surge nos quadros 54, 73 ou 76).
   Causa: `ResourceLoader` em thread. Correção: âncora por evento no driver; depois restou diferença de pixels por fase de
   shaders com `TIME` (SSIM 0,9998/0,983) ⇒ declarado `image_determinism:false` + SSIM; **estado exato** mantido.
2. Cliente Node: timeout de autenticação não valia com o socket aberto (peer mudo pendurava). Achado pelos testes; corrigido.
3. Meus próprios scripts novos reprovaram `gdformat`/lint no gate G2 até serem formatados; `gdlintrc` padrão gerado por engano
   na raiz (anterior) removido.
4. Scripts do runner: `Start-Process` perdia o código de saída; `Write-Host` não era capturado; promessa do script de teste
   não resolvia em conexão derrubada. Todos corrigidos.
5. Joystick/cartas: 1ª versão dos cenários não produzia efeito (conversão de coordenadas do `stretch`; mão de cartas cheia).
   Reformulados após leitura do código.
6. Um comando `Remove-Item` com curinga em `omdc-runs` foi bloqueado pela proteção do ambiente; nada foi removido por ele.

**Ação negada (não contornada):** fechar o editor do jogo (permissão); a ativação da autenticação ficou com você.

## Controles negativos (devem FALHAR — e falharam)

| Controle | Contra | Resultado |
|---|---|---|
| `max_health=5` | baseline `combat_attack` | FAIL por 2 erros de motor novos (`HealthBar.update_hearts`, `health_bar.gd:47`) — **defeito real pré-existente** exposto |
| `CanvasModulate` esverdeado (visual puro, estado igual) | `lobby_idle` | FAIL: SSIM 0,9848 < 0,995, estado igual |
| chamada a método inexistente | `lobby_walk` | FAIL: erro novo; snapshots idênticos |
| alteração em `utils/helper.gd` fora do escopo | `gate -AllowedPaths tests/**` | G1 FAIL |
| mesma alteração dentro do escopo, sem `docs/` | gate completo | G8 FAIL (G5 rodou os 9 cenários: PASS) |
| presets de exportação originais | `check_export` | FAIL: 309 arquivos de desenvolvimento |
| token errado / sem autenticar / replay / pacote grande / JSON ruim / peer mudo / força bruta | addon com auth | todos rejeitados (T2–T10) |

## Evidências visuais

PNGs reais em `<TOOLS>\omdc-runs\<cenário>\<rótulo>\snapshots\` e baselines em `tests\visual\baselines\<cenário>\`
(36 arquivos: 27 PNG + 9 JSON, ~7,8 MB). Folha de contato de revisão: `<TOOLS>\omdc-captures\contact_sheet.png` (pausa, loading,
lobby, joystick deslocado, mão de cartas com poções, inimigo sob fogo). Relatórios HTML em `…\<cenário>\<rótulo>\compare\report.html`.

---

# Etapa 4 — resultados (2026-12-02)

| Verificação | Resultado |
|---|---|
| Segurança no editor real | listener único `127.0.0.1:6505`; autenticação legítima OK; sem autenticar e token errado rejeitados (`verify-auth.ps1`: ALL PASSED); 126 ferramentas via servidor autenticado |
| gdUnit4 | **44/44** (30 anteriores + 5 `test_input_filters` + 9 `test_health_bar`), 0 erros/falhas/órfãos |
| `check.ps1` | OK (66 scripts parseiam; 8 novos limpos; 5 legados 0→0) |
| Defeito A — `touch_attack_inputs` | **antes: 1 falha (a do defeito, quadro 71) de 6; depois 6/6** |
| Defeito B — `test_health_bar` | **antes: 22 erros, 46 falhas, 10 órfãos; depois 9/9, 0 órfãos** |
| Defeito B — `health_save_max_low/high` | antes: `hp=9`, `hearts=1`, erro `Array[Node]` / `p_frame=-2`; depois 5/5 asserções cada |
| Determinismo dos 3 cenários novos | 3 execuções idênticas cada (pixels por quadro, estado, snapshots) |
| Suíte visual (estrita) | 5 cenários **idênticos** ao baseline (boot, lobby_idle, lobby_walk, hud_pause, landing_to_lobby); 4 com diferença esperada; 3 novos sem baseline |
| Gate completo | G1–G4, G7, G8 PASS; G5/G6 reprovam **de propósito** até a aprovação dos baselines |
| Build | 7.194 arquivos, 0 de desenvolvimento; pacote inicia |

## Diferenças visuais — esperadas × inesperadas (nada foi aprovado)

| Cenário | Diferença medida | Classe | Causa comprovada |
|---|---|---|---|
| `combat_attack` (`mid_fight`) | 135 px em um bloco de 17×26 px no canto dos corações; estado igual | **esperada** | defeito B: coração de PV 6 desatualizado (mostrava 1/3, agora vazio) |
| `card_use_and_draw` (`after_draw`) | 135 px, mesmo bloco; estado igual | **esperada** | idem (PV 3) |
| `damage_taken` | 54/240 quadros diferem, **só** com `player_hp ∈ {3, 6}`; estado igual | **esperada** | idem |
| `joystick_touch` | estado muda: movimento começa no quadro 15 (antes 27); quadros atacando 15→0; imagens diferem a partir do toque | **esperada** | defeito A |
| `boot_landing`, `lobby_idle`, `lobby_walk`, `hud_pause`, `landing_to_lobby` | **idênticos** | — | — |
| **Inesperadas** | **nenhuma** | — | — |

Folha de revisão: `<TOOLS>\omdc-captures\review_diffs.png` (corações antes/depois; joystick antes/depois) e `hearts_sheet.png` (máx. 5 e 12).
Para aprovar após revisar: `run_suite.ps1 -Approve -Only card_use_and_draw,combat_attack,damage_taken,joystick_touch,health_save_max_low,health_save_max_high,touch_attack_inputs`.

## Reprovações e falhas encontradas nesta etapa (todas corrigidas)

1. `activate-auth.ps1` abortou (sem alterar nada): arquivo sem BOM + caminho com acento no PowerShell 5.1.
2. `run_tests.ps1` não reprovava testes quebrados (exit 0 com 46 falhas) — corrigido e verificado (exit 100).
3. Comparação padrão por SSIM aprovou uma mudança de HUD de 135 px — agora estrita por padrão no mesmo ambiente.
4. `check.ps1` contava 1 problema espúrio nas cópias do `HEAD` (BOM) — corrigido.
5. `git_groups.ps1`: contagem `@($null).Count = 1` e patches sem `\n` final (2 de 5 "corrupt patch") — corrigidos e validados em `HEAD` limpo.
6. Cenário de cura meu (`increase_health(max)`) estava errado por desconhecer que `Health` não limita ao máximo — ajustado.
7. O editor, ao reabrir, gerou 244 `.uid`/`.import` no gdUnit4, 27 `.png.import` nos baselines e reserializou `levels/lobby.tscn`: classificados; baselines protegidos com `.gdignore`.
