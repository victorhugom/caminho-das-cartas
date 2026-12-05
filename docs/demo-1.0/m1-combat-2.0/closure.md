# M1 — Encerramento técnico (2026-12-04)

Branch `demo/m1-combat-aim` (último commit de código: `df9ec4e`). **Sem push, sem merge.** Nenhum baseline foi alterado ou aprovado nesta etapa.
Relatório do gate: `D:\Dev\Gamedev\_tools\omdc-gate-m1-final\last-gate.md`. Nada aqui é aprovação visual ou de "feeling".

## 1. Gates
| Gate | Resultado | Situação para encerrar o M1 |
|---|---|---|
| G1 escopo | PASS (52 mudanças, todas em caminhos permitidos) | ok |
| G2 estático | PASS | ok |
| G3 testes | PASS (101 gdUnit4) | ok |
| G4 parse | PASS | ok |
| **G5 comportamento** | **FAIL** (5 baselines antigos) | **depende da sua aprovação** (§3) |
| **G6 visual** | **SKIP — não aplicável ao escopo do M1** | ver §2 |
| G7 export | PASS | ok |
| G8 limitações | PASS | ok |

## 2. G6 — não aplicável (justificativa)
O G6 só se aplica quando uma extensão gráfica de `tests/visual/coverage.json` (`graphics_extensions`) muda em arquivos do diff; então exige a suíte completa e os relatórios HTML. O M1 **não adicionou nem alterou nenhum asset gráfico**: o crosshair e a carta orbital são desenhados em código; `assets/` está intacto (G1 confirma, e o gate registrou SKIP "no graphics file changed"). A revisão humana das mudanças visuais que o G6 protegeria **já é feita pelo G5 + sua aprovação dos baselines** (§3). Rodar o G6 não é necessário para encerrar o M1. **Critério do gate não foi alterado.** O G6 passa a ser aplicável no M2 (assets recoloridos).

## 3. G5 — por que falhou e o que precisa de aprovação
Os 25 cenários rodam sem erro e sem erro novo no log. Os 14 cenários novos aparecem como `NO-BASELINE` com **todas as expectativas atendidas** (isso não reprova). A falha vem de 5 cenários com baseline de 2026-12-02 cujo resultado difere (limite SSIM ≥ 0,995, modo estrito):

| Cenário | SSIM | Estado do jogo | Causa |
|---|---|---|---|
| `lobby_idle` | 0,9987 | igual | carta orbital sobre o jogador |
| `lobby_walk` | 0,9987 (1 de 3 snapshots idêntico) | igual | idem |
| `damage_taken` | 0,9990 | igual | idem |
| `card_use_and_draw` | 0,9986–0,9990 | igual | idem |
| `combat_attack` | 0,9924–0,9987 | **difere** (D-32) | carta orbital + projéteis comuns não se anulam |

Nos 4 primeiros a diferença de pixels está num quadrado de ≈ 26–34 px sobre o jogador (região medida do diff) e o estado é idêntico. No `combat_attack` o estado difere **de propósito** (D-32): `first_shot` enemy_hp 3→2; `mid_fight` enemy_hp 2→1, enemy_attacking true→false, player_being_hit true→false, player_hp 6→8; `after` player_hp 5→7.
Pranchas (baseline × atual × diferença + zoom): `D:\Dev\Gamedev\_tools\omdc-evidence\m1g5_sheet_pixel_only.png` e `m1g5_sheet_combat_attack.png`. Relatórios HTML: `D:\Dev\Gamedev\_tools\omdc-runs\<cenário>\suite-20261204-183403\compare\report.html`.
Os demais baselines (`boot_landing`, `hud_pause`, `joystick_touch`, `landing_to_lobby`) não reprovam neste gate (o `joystick_touch` já diferia do baseline velho antes do M1).

## 4. Proposta de versionamento e aprovação dos baselines (nada executado)
1. **Revisão humana**: você abre as duas pranchas (e, se quiser, os `report.html`) e responde por cenário: *aprovar* / *ajustar* / *rejeitar*. Eu não aprovo por você.
2. **Aprovar só o que você aprovar**, cenário a cenário: `run_suite.ps1 -Only <cenários> -Approve` (regrava `baseline.json` + snapshots com `approved_at`). O `combat_attack` é aprovado **separadamente**, citando a D-32 no commit.
3. **Versionar**: hoje `tests/visual/baselines/` está **não rastreada** (8,1 MB). Proposta: um commit local `test(visual): approve baselines after M1 (<lista>)` por grupo aprovado, com a prancha de revisão referenciada em `evidence.md`. Decidir **Git LFS antes do M2** (as imagens recoloridas somarão dezenas de MB).
4. **Cenários novos (14)**: proposta de baseline apenas para os visualmente estáveis e determinísticos (`combat_orbit_depth`, `combat_orbit_full`, `combat_crosshair*`, `combat_impacts`, `combat_walls_corners`); os de áudio/estado (`combat_shot_audio`) ficam só com expectativas. Só depois do seu OK.
5. Depois de aprovados: G5 volta a PASS por **evidência**, sem mudar critério nenhum.

## 5. Arquivos `.uid` não rastreados (inspeção)
| Arquivo | UID | Conteúdo |
|---|---|---|
| `player/character_components/aim_crosshair.gd.uid` | `uid://dy2kobwhimswa` | 1 linha |
| `tests/test_aim_crosshair.gd.uid` | `uid://dnotkxtut5osa` | 1 linha |
| `tests/test_card_depth.gd.uid` | `uid://cagqsfc5cl0t3` | 1 linha |
| `tests/test_wall_births_and_impacts.gd.uid` | `uid://tm3x0ru35u2l` | 1 linha |

Verificado: cada `.gd` correspondente **está rastreado**; os 4 UIDs são **únicos** no repositório (nenhum duplicado em outros `.uid`/`.tscn`/`.tres`/`.gd`); o projeto já versiona 366 `.uid`. **FEITO (autorizado em 2026-12-04):** commit local isolado `fb7a530` `chore(godot): track .uid files of the M1 final-polish scripts`, staging por caminho dos 4 arquivos, sem `project.godot` e sem `tests/visual/baselines/`.

## 6. `project.godot`
O hunk local do plugin MCP (uma linha em `[editor_plugins]`) continua **não commitado**, por decisão anterior.

## 7. Pendências objetivas para encerrar o M1
1. Você revisar as pranchas e decidir os 5 baselines (e se quer baselines novos).
2. Playtest manual com o [roteiro final](playtest-final.md) .
3. Decisões abertas do M1: som de impacto (D-40), raios da órbita 14×10, tamanho da cruz, tiro paralelo encostado.
4. (feito) commit dos 4 `.uid` — `fb7a530`.
5. Autorização explícita para o merge em `production/demo-1.0` e a tag `demo-m1-accepted` (**não concedida ainda**).
6. Só depois: M2 (que ainda exige a paleta oficial, X-1).

## 8. Investigação: tiros paralelos à parede (read-only, comportamento ATUAL, nada alterado) — D-56
Preferência do usuário: tiros paralelos permitidos **quando existir trajetória livre**, sem atravessar parede. Medição com física real, nos mapas `main`, `dungeon_2` e `lobby` (diagnóstico descartável, não commitado): 3.675 posições caminháveis com parede a ≤ 30 px em algum eixo × 2 sentidos paralelos = **7.350 tiros**. "Trajetória livre" = o casco do projétil (15,5×6) sem sobrepor parede em todos os pontos de 6 a 66 px do centro (critério A) ou do bico da carta (18 px) em diante (critério B).

| Distância do centro à parede | Tiros paralelos | Bloqueados | % |
|---|---|---|---|
| < 3 px (encostado) | 1.482 | 1.264 | 85 % |
| 3–6 px | 370 | 39 | 10,5 % |
| 6–10 px | 600 | 46 | 7,7 % |
| ≥ 10 px | 4.898 | 31 | 0,6 % |

* **Critério A:** **0** tiros bloqueados tinham trajetória livre a partir do corpo. Encostado (< 3 px) **nenhum** tiro paralelo tem trajetória livre a partir do corpo: o colisor da parede é alto e sobrepõe o casco de 6 px ao longo do caminho (o centro da mira, no peito, fica dentro ou a < 3 px do colisor).
* **Critério B (o que sua preferência questiona):** **47 de 7.350 (0,64 %)** foram bloqueados embora o casco estivesse livre do bico da carta em diante (main 33, dungeon_2 5, lobby 9). **45 de 47** com o centro do peito **dentro** do colisor (jogador logo abaixo/ao lado de uma parede alta): o caminho do pé até o bico roça o colisor e os 3 raios o acusam. Esse é o caso que o comportamento atual nega e a sua preferência permitiria.
* Sem tunelamento: nos tiros que saem, o caminho âncora→origem passa nos 3 raios (nenhum atravessa uma barreira fina). 234 tiros (3,2 %) saem com a parede tocando o casco entre o centro e a origem, **98 % deles com o jogador encostado (< 3 px) ou dentro do colisor**: a origem fica além do fim da parede ou fora do colisor alto. Se isso parece "atravessar" na tela, só o playtest diz.
* Conclusão: hoje **já** se permite tiro paralelo com trajetória livre a partir do corpo; o bloqueio restante é (1) real, quando o colisor sobrepõe o projétil (85 % encostado), e (2) 0,64 % de casos de borda com o peito dentro do colisor. **Nenhuma regra foi alterada.** Se o playtest confirmar o incômodo, a mudança candidata é, quando o centro estiver dentro de um colisor, validar só o casco no bico + a varredura do bico em diante (e rejeitar se uma parede fina separar o corpo do bico); exigirá teste de regressão dos nascimentos (`test_wall_births_and_impacts`) e nova medição.

## 9. Estratégia de versionamento dos baselines (nada executado) — D-57
* **Tamanho atual:** `tests/visual/baselines/` = 8,1 MB (27 PNGs, média 301 KB), 9 cenários. O repositório tem pacote de ≈ 49 MiB (+ objetos soltos). PNG não comprime nem faz delta no git: **cada aprovação nova de um PNG alterado adiciona ≈ o tamanho dele** ao histórico.
* **Impacto estimado:** adicionar os 9 baselines atuais ≈ +8,1 MB (≈ +16 % do pacote); regravar os 5 reprovados ≈ +3,9 MB (`combat_attack` 1,11, `card_use_and_draw` 1,11, `damage_taken` 0,83, `lobby_walk` 0,48, `lobby_idle` 0,38); baselines novos propostos: núcleo (`combat_orbit_depth` 2,2 MB, `combat_crosshair` 1,5, `combat_impacts` 0,8, `combat_walls_corners` 1,1) ≈ +5,6 MB; variantes pesadas (`combat_crosshair_1080p` 4,5 MB, `combat_crosshair_zoom` 2,4 MB) ≈ +6,9 MB só se você as quiser. Total realista do M1 ≈ **+9 a +10 MB** sem as variantes pesadas.
* **Recomendação (concorda com a sua):** **não introduzir Git LFS agora**; o custo é aceitável. Para limitar o crescimento: aprovar em **lote por marco** (um commit por grupo, não por ajuste); não aprovar as variantes 1080p/zoom (a prova delas é por estado, já feita); reduzir snapshots por cenário quando um basta. **Reavaliar o LFS** antes do M2 (imagens recoloridas) ou se os baselines passarem de ≈ 30 MB.
* **Fluxo por cenário (só com autorização explícita sua, cenário a cenário):** (1) você aprova o cenário X; (2) `run_suite.ps1 -Only X -Approve`; (3) revisão do `git diff --stat`; (4) commit `test(visual): approve baseline X (<motivo>)`. `combat_attack` fica **sozinho** em commit próprio citando a D-32.

## 10. Ambiente de playtest (preparado, nada alterado)
Estado do repositório: branch `demo/m1-combat-aim`, código idêntico ao do gate final (`df9ec4e`); só `project.godot` (hunk MCP local) modificado e `tests/visual/baselines/` não rastreado. Roteiro: [playtest-validacao-final.md](playtest-validacao-final.md).
**Achado:** `levels/_test/playgroundMapPres.tscn` contém **só piso + Player** (sem paredes e sem inimigos): serve para crosshair, mira, órbita, profundidade e som de tiro, **não** para parede/impactos. Para paredes e inimigos use o mundo real (F5 → landing → lobby → porta → mapa com paredes e Eyes). Uma arena de teste (`levels/_test/combat_arena.tscn`) só pode ser criada via MCP; **não foi criada** (decisão sua).
