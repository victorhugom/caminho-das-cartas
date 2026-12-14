# HUD em leque V01 — relatório de integração (2026-12-14)

Pacote: `OMDC_HUD_Leque_V01.zip` (SHA256SUMS conferido: sem divergências; 13 dos 16 PNGs novos importados, ver "Assets").
Branch `feature/art-v03-integration`, HEAD `8839a430b0e95f12aed94211a3631d8a808ecf6e`. **Nada commitado, sem push/merge.**
A working tree já tinha ~490 entradas sujas de terceiros (`.import`, `project.godot`, `levels/lobby.tscn`, `xama_sprite_frames.tres`…); não foram tocadas. Lista pré-existente: `docs/hud-leque-v01/status_before.txt`.
Estado do playtest humano: **NÃO EXECUTADO**. Tudo abaixo é execução automatizada/simulada.

## O que mudou

| Arquivo | Mudança |
|---|---|
| `player/abilities/hud_geometry.gd` (novo) | geometria pura do leque (design 640×360 → viewport, ancorada embaixo/centro): mana 3–10, grupos de vida, poses da mão, hit-polygons, fila de munição, retângulo da Ultimate |
| `player/abilities/life_triangles.gd` (novo) | vida em grupos de 3 esferas (topo, inf. esq., inf. dir.). Mantém o contrato do `HealthBar` (`health`, 1 filho por 3 PV): `Player`, `SausageMonster` e testes seguem ligando `Hud.health_bar` |
| `player/abilities/hud_base.gd` (novo) | base: asas+terminais+retrato (atrás da vida) e centro (à frente da mão, esconde a parte baixa das cartas sem máscara) |
| `player/abilities/hand_fan.gd` (novo) | mão em leque: repouso inclinado, hover temporário (endireita/eleva), seleção persistente; hover por *polling* do cursor do `CardAim`; nenhum controle recebe mouse |
| `player/abilities/ammo_row.gd` (novo) | **uma** fila de munição, ligada à carta **selecionada** |
| `player/abilities/ability_hud.gd` | monta leque/base/munição; mana centralizada e recentrada com easing; Ultimate à direita com moldura/cadeado; toque mantém o arranjo antigo |
| `player/abilities/card_widget.gd` | `fan_overlay` (overlays 96×140 de seleção/hover), `show_charge_pips`, `hovered` |
| `gui/hud.gd` | troca o `HealthBar` superior por `LifeTriangles` + asas; sobe o contador de chaves; afasta a legenda de comandos da Ultimate |
| `tests/test_hud_fan.gd`, `tests/visual/scenarios/hud_leque_states.json`, `tests/visual/coverage.json` | 15 testes unitários, cenário visual com 15 expectativas, regras de cobertura/política |

Removidas as duplicatas superiores de vida e mana (corações em `Hud` e fila de mana no canto superior esquerdo).

## Divergências entre o pacote e o checkout (decisões aplicadas)

1. **Mana**: o plano pedia máscara/clipping vertical para mana parcial e ícones `mana/cheia|vazia`. O checkout (CLAUDE.md, Sprint 09B/M4.5) **proíbe** máscara/escurecimento e usa o atlas V02 de 11 quadros lido do saldo real. Mantido `ManaOrbs` inalterado; só reposicionado. Os PNGs de mana do pacote não foram importados. Passo entre orbes = 28 px (24+4) em vez de 27.
2. **Seleção por mouse**: o plano cita seleção por mouse, mas o contrato vigente é "clicar na HUD nunca engole um ataque" (cenários `combat_click_over_ui`, `combat_shot_in_deck_area`). Seleção segue por 1–3/toque; mouse só faz **hover visual**.
3. **Etiquetas de tecla 1–3** sobre as cartas ficam ocultas no leque (colidiriam com a fila de munição; o mockup aprovado não as tem). No toque continuam.
4. **Munição**: segue a semântica vigente (`CardCharges`: acesas = cargas pré-pagas restantes, total = `charges_per_activation`); oculta quando total ≤ 1. O Básico atual tem `charges_per_activation = 5`, logo mostra 5 pontos quando selecionado na mão. Os pips por carta foram desligados no leque (indicador único).
5. **Ultimate bloqueada visível**: seguindo as prévias aprovadas (escurecida + cadeado). A política anterior era ocultar até o desbloqueio narrativo. Interruptor: `AbilityHud.SHOW_LOCKED_ULTIMATE`. **Decisão de design pendente de confirmação.** Desbloqueio/carga por abates/tecla Q não foram alterados.
6. **Retrato**: usa o sprite original (`assets/player/littlemage-Sheet.png`, `idle_down` quadro 120, região 20×20) em vez do recorte entregue.
7. **Vida > 3 grupos**: novas fileiras empilham para cima (nunca em direção à mão). O máximo real da branch é 12 PV (4 grupos).
8. **Toque/mobile**: mão de toque (polegar direito, cartas 1,25×), Ultimate e botões ficam como estavam; vida em triângulos e mana vão no canto superior esquerdo onde ficavam os corações. Sem base em leque.

## Assets

Importados de `assets/gui/hud_leque_v01/` (13): base (4), `aro_38x38`, vida (2), munição (2), overlays de seleção/hover, moldura e cadeado da Ultimate. Não importados: `mana/*`, `retrato/maguinho_recorte`, previews, referências, `reuso/` (os equivalentes já estão integrados). Todo nó que os usa define `texture_filter = NEAREST`; sem mipmaps (padrão do import). Os `.import` ainda **não existem na working tree real** (o editor não estava aberto): serão gerados na próxima abertura do editor (a validação rodou em cópia isolada, onde foram importados).
O nó antigo `HealthBar` continua em `gui/HUD.tscn` (editar `.tscn` só via MCP; o editor está desconectado): `hud.gd` o remove em runtime. Limpeza do `.tscn` pendente.

## Validação

| Passo | Resultado |
|---|---|
| gdformat dos arquivos novos | PASS |
| gdlint novos | PASS (após correção de linhas longas) |
| gdlint legado (`ability_hud.gd`, `card_widget.gd`, `hud.gd`) | PASS: sem piora (ability_hud 1→1 problema pré-existente) |
| `tools\validate.ps1 -Mode Quick` (8 suítes relacionadas, 97 testes) | PASS |
| `tools\run_tests.ps1` suíte completa | PASS 923/923, 0 falhas; exit 101 = *orphans* em suítes de mundo/dungeon (não relacionadas) |
| Cenário `hud_leque_states` (15 expectativas) | PASS, 0 erros de motor |
| `combat_click_over_ui`, `health_save_max_low/high` | PASS (só expectativas) |
| `combat_shot_in_deck_area`, `combat_click_over_prompt`, `damage_taken`, `hud_pause` | estado idêntico ao baseline (cliques/tiros não interceptados); **pixels FAIL (esperado, HUD mudou)** |
| `card_select_fire` | pixels FAIL (esperado) + estado difere por mana 10 vs 100 do baseline: **pré-existente** (economia de mana), não causado pela HUD |
| `hud_tab_esc_inventory` | NO-BASELINE (já era assim) |
| `touch_hud_20x9`, `touch_attack_inputs` | PASS (toque **simulado**) |
| Resoluções 640×360, 800×600, 1152×648, 1920×1080, 2560×1080 | capturas OK, layout mantido (aspect keep) |
| `gate.ps1` completo, baselines | **NÃO EXECUTADO** (baselines exigem aprovação humana) |
| Playtest humano desktop/mobile, aparelho Android | **NÃO EXECUTADO** |
| Região quente/corrompida | **NÃO EXECUTADO** (capturas só no playground azul/roxo do Vazio) |

Cobertura funcional provada pelo cenário/testes: mana 3, 4, 6 (parcial), 10; vida 9→4→1 e grupos incompletos (max 5); hover sem trocar seleção; troca de carta atualiza a munição; Básico com 5 cargas e consumo; água sem fila; Ultimate bloqueada → desbloqueada → carregando → pronta; nenhum controle do leque recebe mouse (teste de árvore).

Evidências: `docs/hud-leque-v01/evidence/` (antes/depois, estados, resoluções, toque).

## Pendências

- Aprovar (ou ajustar) a decisão 5 (Ultimate bloqueada visível) e a ocultação das teclas 1–3.
- Playtest humano e, se aprovado, aprovar baselines dos cenários afetados (`run_suite.ps1 -Approve`).
- Abrir o editor para gerar `.import` e remover o `HealthBar` antigo de `HUD.tscn` via MCP.
- Verificar em aparelho Android a vida/mana no canto superior esquerdo.
- Estados Ultimate "pronta" sem brilho dedicado além do pulso existente; mana desbloqueio animado (`mana_desbloqueio`) não ligado (o `ManaOrbs` já materializa novas esferas).
