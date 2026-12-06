# M3 — Encerramento técnico e transição para o M4

Status: **ENTREGA PARA APROVAÇÃO — o M3 NÃO está formalmente fechado.** Fecha só depois da sua aprovação técnica **e** visual (baselines). Nada foi enviado (`git push`), mesclado em produção nem etiquetado como aceito. O M4 não foi iniciado.

## 1. Aprovação do playtest (registro — D-93)
Você aprovou o playtest completo (do início da jornada pelas cinco chaves até a derrota do chefe): combate, mana, cooldowns, cartas, progressão atual e fluxo geral. Citação: "A gameplay fluiu satisfatoriamente. Aprovo o sistema de combate, mana, cooldowns, cartas, progressão atual e o fluxo geral da partida."
Isto **não** aprova baselines.

## 2. Decisões desta rodada (detalhe em [decisions.md](../decisions.md))
| Id | Resumo |
|---|---|
| D-88 | Carta Básica deixa de ser obrigatória (D-84 marcada "parcialmente superada", texto preservado). Sem tecla 0, sem ataque básico fora do deck, 3 slots livres. Regra única: a mão precisa manter **alguma** carta de tiro (qualquer uma). Tiro gratuito segue infinito. |
| D-89 | Quatro categorias: Tiro, Instantânea, Direcionável, **Desbloqueio único** (reservada ao M5; a Salsicha original é a primeira). |
| D-90 | Arrastar e soltar também no ritual de tarô (soltar em slot vazio ou sobre carta equipada para trocar); regra de permutação mão/tiragem preservada; cancelamento; clique mantido. |
| D-91 | **PENDENTE — decisão sua:** o desbloqueio da transformação persiste entre partidas ou vale só na partida? |
| D-92 | HUD aprovado provisoriamente, sem revisão artística; barra funcional de transformação no M5; revisão visual no M8. |
| D-93 | Playtest aprovado (acima). |
| D-94 | Plano do M4 em [../m4-balance-progression/plan.md](../m4-balance-progression/plan.md). |

## 3. Evidências técnicas (saídas reais)
Gate final (`gate.ps1 -BaseRef 2bcb447 -AllowedPaths "**"`):

| Gate | Resultado |
|---|---|
| G1 escopo | PASS (593 arquivos) |
| G2 estático | PASS |
| G3 gdUnit4 | PASS — 268 casos, 0 falhas, 0 erros, 0 órfãos |
| G3 infra / recolor | PASS (14 testes node; 9 testes) |
| G4 parse | PASS |
| G5 comportamento | **FAIL** — só por comparação de baseline (ver §4) |
| G6 visual | **FAIL** — 13 comparações reprovadas no gate, das quais 12 são baselines divergentes (o 13º era o `combat_shot_audio`, que **não tem baseline**: era a falha de expectativa já corrigida); esperado, aguarda aprovação |
| G7 exportação | FAIL no gate por *timeout* de 240 s (cache de importação frio após scripts novos). Reexecução isolada `check_export.ps1 -NoSync`: **PASS** (PCK 48,4 MB, nenhum arquivo de desenvolvimento no pacote) |
| G8 limitações | PASS |

Achados da rodada do gate, tratados sem relaxar critério:
* `ability_blocked_by_wall`: timeout do `--import` (infraestrutura conhecida). Reexecutado: EXPECT-ONLY, passa.
* `combat_shot_audio`: **falha real de cenário** — com a cadência nova do Básico (0,45 s, D-86) a janela de disparo contínuo gerava 5 tiros em vez de 4 e deslocava a contagem de sons. Corrigido o *tempo* do cenário (`until` 62 → 58); **nenhuma expectativa foi alterada**. Reexecutado: EXPECT-ONLY, passa.

Cenários com expectativas novas, todos atendidos: `drag_real_mouse` (eventos reais de mouse), `deck_fan_screen`, `card_select_fire`, `ability_mana_cooldown`, `ritual_draw_flow`, `combat_move_and_shoot`, `combat_aim_wall`.
Testes novos: `test_projectile_behavior`, `test_deck_manager`, `test_ritual_drag`, `test_card_rules`.

## 4. Pendências visuais consolidadas (NENHUM baseline foi aprovado)
Painel único antes/depois/diferença: `<TOOLS>\omdc-m3\m3-closeout-comparatives.png` (12 cenários; runs em `<TOOLS>\omdc-runs\*\suite-20261205-224321\compare\report.html`).

**A. Baselines existentes que divergem (12 de 14; `boot_landing` e `landing_to_lobby` passam)** — causa: HUD novo (leque de cartas, barra de mana, rótulo "Tiro:"), carta orbital, cadência/velocidade de projétil.
`combat_attack` (também muda o estado: cadência 0,45 s), `combat_impacts`, `combat_orbit_depth`, `damage_taken`, `combat_walls_corners` (SSIM ≈ 0,94, mudança do HUD de combate) e `combat_crosshair`, `combat_click_over_prompt`, `combat_shot_in_deck_area`, `hud_pause`, `joystick_touch`, `lobby_idle`, `lobby_walk` (SSIM ≈ 0,997–0,999; diferença só na carta orbital do jogador). `combat_shot_audio` **não** conta aqui: é só expectativas (passa).

**B. Cenários novos/alterados com baseline adiado (5)**: `deck_fan_screen`, `drag_real_mouse`, `card_select_fire`, `ability_mana_cooldown`, `ritual_draw_flow` (política `baseline_deferred`, expectativas atendidas; ainda não têm baseline).

## 5. Decisão pendente sua
**D-91** — persistência do desbloqueio da transformação (entre partidas × só na partida). Não bloqueia o M3; afeta o M5.

## 6. Limitações conhecidas
* Arrastar/soltar validado com eventos de mouse reais em janela e testes unitários; **sem teste em toque físico** (simulado).
* Valores de balanceamento são experimentais (D-86); balanceamento é o M4.
* `project.godot` mantém uma linha local do plugin MCP (hunk preservado, **não** commitado). Cópia: `<TOOLS>\omdc-m3\local-preserve\project.godot.mcp-hunk.diff`.
* `levels/lobby.tscn` tem alteração local **não commitada** (gravada em 2026-12-05 21:08 com o editor aberto; não foi editada por mim de propósito). Análise decodificando o `tile_map_data`: **não é só reserialização** — a camada `BG` perdeu 4 tiles (células 13,25 · 13,26 · 14,25 · 14,26); o resto do arquivo é idêntico. Nenhuma das capturas mostra diferença nessa área. Cópias (local, HEAD, diff) em `<TOOLS>\omdc-m3\local-preserve`. Restauração **só proposta**, aguardando a sua decisão.
* Instabilidade conhecida do `--import` headless após scripts novos (contorno documentado na memória do projeto; não é defeito do jogo).

## 7. Próximos passos (só após a sua aprovação)
1. Você revisa o painel e os relatórios e decide a aprovação dos baselines (`run_suite.ps1 -Approve` é decisão sua).
2. Com aprovação técnica e visual: fechamento formal do M3 (merge/tag são decisão sua) e início do M4 conforme o plano.
