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
Os 25 cenários rodam sem erro e sem erro novo no log. Os 14 cenários novos apareciam como `NO-BASELINE` com todas as expectativas atendidas. **Correção (§14): na época isso REPROVAVA no código; a afirmação "não reprova" estava errada e foi resolvida com a política de cenários.** A falha vem de 5 cenários com baseline de 2026-12-02 cujo resultado difere (limite SSIM ≥ 0,995, modo estrito):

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

## 11. Prompt "E - Entrar" engolia cliques (D-60) — corrigido, mas NÃO era o bug do portal (ver §12)
* **Sintoma:** no lobby, sobre a plataforma do portal, mirando para baixo/esquerda numa região livre, o clique não atirava.
* **Hipóteses descartadas:** (a) validação de parede: `shots_blocked = 0` durante o cenário; a varredura com física real em volta de portas e Voidicon nos 6 mapas só achou bloqueios a ≤ 23 px de colliders de tile reais (Wall/Constructions/Furniture), nenhum no portal; (b) a área do portal (`Interactable`) está na camada 16 e fora da máscara de obstáculos (12); (c) o `Voidicon` (portal) não tem collider; (d) o corpo do jogador (camada 1) não entra na máscara.
* **Causa:** o prompt "E - Entrar" só existe dentro da área interativa (portal/porta) e fica logo abaixo do personagem (y ≈ 340–362 em 960×540). O `RichTextLabel` dele tinha filtro STOP: o clique sobre o texto era consumido pela UI e nunca chegava ao `Player._unhandled_input`. Era a pendência já anotada no playtest (item F), mas o efeito real é maior do que "só em cima do texto" imaginávamos, porque aparece exatamente onde o jogador está parado.
* **Reprodução (antes de corrigir):** cenário `combat_click_over_prompt` (janela real, cliques reais, prompt visível): clique no mundo dispara (1), **clique no texto do prompt não dispara (continua 1)**, no ícone da tecla e ao lado dispara. Expectativas: FAILED.
* **Correção:** `interactable/interaction_ui.gd`, 6 linhas: `scroll_active = false` e filtro IGNORE em todos os controles do prompt (é só exibição). `.tscn` intocado.
* **Provas:** cenário → ALL EXPECTATIONS MET (4 disparos em 4 cliques), determinístico em 3 execuções; `test_interaction_prompt_clicks.gd` (falha antes, passa depois); gdUnit4 completo 103/103; `combat_click_over_ui` continua com as expectativas atendidas. `coverage.json`: `interactable/**` agora também mapeia o cenário novo. **Sem baseline aprovado** (o cenário novo está sem baseline).
* **Efeito colateral a saber:** clicar sobre o prompt agora atira (antes não fazia nada). O prompt não é botão: interagir continua sendo a tecla E.

## 12. Bug do portal, causa real (D-62): o projétil nascia e morria no primeiro quadro
* **Sintoma (2º playtest):** acima/à direita do portal vermelho do lobby, mirando para baixo e na diagonal inferior esquerda, o disparo "não acontece"; aparecem partículas junto à carta.
* **Método:** diagnóstico temporário com o `Player` real do lobby, física real e `try_fire` real: 16.368 disparos (31 × 22 posições em 6 px, 24 ângulos de 15°), cada projétil observado por 5 quadros de física, registrando quem ele toca (nome, camada), `hit_kind`, bloqueio por `solve_shot` e consumo. (Em lotes de 400 por quadro; os projéteis não colidem entre si.)
* **Resultado antes:** 4.558 sobreviveram, **11.810 morreram nos primeiros quadros**; **11.805 por `/root/Lobby/CheckDeckArea` (Area2D, camada 4)** e 5 por uma quina real de mobília. `solve_shot` bloqueou **0**: o tiro era resolvido, a carta recuava e o projétil era criado e destruído na hora (`hit_kind = "other"`, faíscas `impact_enemy` junto à carta).
* **Causa:** a máscara do projétil do jogador (268 = furniture 4 + wall 8 + enemy_hurtbox 256) contém a camada 4, onde está a `CheckDeckArea`, um gatilho de conversa/deck que cobre x≈683–905, y≈900–997 (a plataforma do portal e a região acima/à direita). `Projectile._on_area_entered` e `_on_area_shape_entered` chamavam `show_hit` para qualquer `Area2D`. `CardAim` consulta só corpos (`intersect_shape` sem áreas), por isso nunca viu a área; as zonas "falhas" eram todo o retângulo, em todos os ângulos.
* **Descartado:** prompt (era outro bug real, D-60); validação de parede (`shots_blocked = 0`); camada 16 do `Interactable` (fora da máscara); `Voidicon` (sem collider); corpo do jogador; carta × origem física (idênticos, `last_shot_card_error_deg = 0`).
* **Correção:** `player/projectile.gd`: `stops_projectile(area)` = `HurtBox`, `MeleeCollisionBox` ou `Projectile`; os dois handlers de área só chamam `show_hit` nesses casos. Corpos (paredes/mobília) continuam matando como "wall"; `solve_shot` intocado (a proteção contra atravessar paredes não mudou). Varredura de áreas em todas as cenas: só a `CheckDeckArea` e a `MeleeCollisionBox` estão em camadas da máscara.
* **Resultado depois (mesma varredura):** **16.364 de 16.368 sobrevivem**; 4 morrem por uma quina real de mobília a poucos px (parede legítima, longe do portal); **0 bloqueios**; nenhum atravessa parede (corpos intactos). Evidências: `_tools\omdc-evidence\diag-fire-BEFORE.txt` e `diag-fire.txt`.
* **Provas:** `test_projectile_trigger_areas.gd` (4 casos: gatilho em camada 4 e 8 não mata; `HurtBox` ainda mata como "enemy"; corpo ainda mata como "wall"; falha antes, passa depois) e cenário `combat_shot_in_deck_area` (janela real, 6 tiros de ângulos diferentes de dentro da área: antes `kind=other` no 1º tiro e expectativas FAILED; depois ALL MET; determinístico em 3 execuções). gdUnit4 completo 107/107. Cenários de combate reexecutados com expectativas atendidas. Sem baseline aprovado.
* **Consumo de munição:** tiro bloqueado por `solve_shot` continua sem consumir carta (coberto desde o polimento); tiro que sai consome 1 uso (comportamento inalterado).
* **Limitação honesta:** o fix está provado por física real e janela real, **não** por você jogando; a confirmação final é o seu playtest.

## 13. Encerramento do M1 — registro da aprovação manual e estado final (2026-12-05)
**Aprovação manual do usuário (registrada):** "aprovo explicitamente a mecânica de combate atual; os disparos estão funcionando corretamente; a experiência de combate está satisfatória; o problema do portal não ocorre mais; sem novos refinamentos de combate" (D-64). Isso aprova a **mecânica**; **não** aprova baselines (D-57), merge ou tag.

**Último ajuste de gameplay (D-63):** TriEye removido da dungeon 2 (ver `m4-balance-progression/spec.md` §6, M4-1). Dungeon de "duas chaves" = `requires_key` + `required_quantity = 2` na porta `Dungeon2` de `main.tscn`. Config do TriEye: `speed = 64` e dois `move_and_slide()` por quadro (≈128 px/s, 4× o Eye; **leitura do código, não medida em jogo**). 12 instâncias removidas, 6 Eyes ficam; chave (`PickableGoldKey`), saída, interruptor e cartas não dependem de inimigos (sem contagem/drop). Cena/script/sprites intactos; segue nas dungeons 1, 3, 4 e em `main`. Teste: `test_dungeon2_enemies.gd`. **Desvio de regra, declarado:** `dungeon_2.tscn` foi editado por **remoção de blocos de nó** em texto (a ferramenta MCP do Godot não estava disponível nesta sessão); nenhum UID nem recurso foi tocado, e o `ext_resource` do TriEye ficou na cena (não usado). Abrir a cena no editor e salvá-la o normaliza, se quiser.

**Commits desta etapa (locais):** `fe71da0` (prompt) · `69a1647` (projétil × áreas-gatilho, D-62) · `7a5b6f1` (`check.ps1`, B8) · `4502b51` (TriEye na dungeon 2). Os `.uid` dos três testes novos foram versionados (o do `test_dungeon2_enemies.gd` foi gerado pelo editor depois, e entrou em commit próprio).

**Gates (`gate-m1-close.txt`, snapshot de `omdc-gate-m1-final`, `-BaseRef 1a4744a`):**
| Gate | Resultado |
|---|---|
| G1 escopo | PASS (77 alterações, todas dentro do escopo declarado) |
| G2 estático | PASS (`check.ps1` OK) |
| G3 gdUnit4 | PASS — **110/110** (0 falhas/erros/órfãos) |
| G4 parse | PASS |
| G5 comportamento | **FAIL por design** — 7 baselines antigos (tabela abaixo); 2 passam (`boot_landing`, `landing_to_lobby`) |
| G6 visual | **FAIL, agora APLICÁVEL**: `dungeon_2.tscn` é extensão gráfica. Não há cenário da dungeon 2; o critério não mudou: é satisfeito pela suíte visual aprovada + revisão humana |
| G7 export | PASS (pck 48,1 MB, sem arquivos de desenvolvimento) |
| G8 limitações | PASS |
(a D-53 "G6 não aplicável" valia até a edição da cena; fica **superada** por este registro)

**G5 — os 7 baselines (pranchas `m1g5_final_*.png` e relatórios HTML em `_tools\omdc-evidence\g5-final-reports\<cenário>
eport.html`):**
| Cenário | Estado do jogo | Diferença visual | Natureza |
|---|---|---|---|
| `lobby_idle`, `lobby_walk`, `damage_taken`, `card_use_and_draw`, `hud_pause` | **idêntico** | SSIM 0,9986–0,9992 (modo estrito por hash) | só a carta orbital/crosshair novos |
| `combat_attack` | **difere (D-32, intencional)** | SSIM 0,992–0,9987 | projéteis não colidem mais |
| `joystick_touch` | **difere** | `pushed_*`: SSIM 0,34–0,41 | **anterior ao M1** (defeito A: baseline velho, tocar no joystick atacava); idêntico ao pré-M1 |

**Baselines novos propostos (nada criado ainda; dois a dois só com a sua autorização):** núcleo da D-57/§9: `combat_orbit_depth`, `combat_crosshair`, `combat_impacts`, `combat_walls_corners`; mais as duas regressões dos bugs do playtest: `combat_shot_in_deck_area` (D-62) e `combat_click_over_prompt` (D-60). Todos determinísticos (3 execuções). Não proponho `combat_crosshair_1080p`/`_zoom` (prova por estado). Crescimento estimado: ≈ +9–10 MB sem LFS (D-57).

**Plano de encerramento (NÃO executado; aguarda a sua ordem):**
1. Você aprova (ou ajusta) cada baseline; eu rodo `run_suite -Approve` por cenário (`combat_attack` em commit próprio citando D-32; `joystick_touch` como "defeito A antigo").
2. G5/G6 passam por evidência; gate completo de novo.
3. Merge `--no-ff` de `demo/m1-combat-aim` em **`production/demo-1.0`** (hoje em `18effb7`, ancestral direto da branch: sem conflito), mensagem citando D-41..D-64. **`main` e o remoto não são tocados** (outro dono; sem push).
4. Tag anotada `demo-m1-accepted` no commit do merge.
5. Só então o M2 começa (paleta oficial ainda não localizada: D-58).

## 14. Infraestrutura de validação: política de cenários (2026-12-05, autorizada pelo usuário) — D-65/D-66

**Por que:** o §3 acima afirmava que `NO-BASELINE` "não reprova", mas o código reprovava (o `run_suite` e o `gate.ps1` tratavam cenário sem baseline como falha). A estratégia aprovada (baseline só para os visualmente estáveis; os demais só com expectativas) não cabia no gate. Correção **sem enfraquecer** critérios:

| Categoria | Como é julgada |
|---|---|
| **Baseline obrigatório** (padrão: cenário *não listado*) | precisa de baseline aprovado; sem baseline ⇒ **FAIL** |
| **`expectations_only`** (listado em `tests/visual/coverage.json` → `scenario_policy`, com `reason`) | todas as expectativas explícitas atendidas **e** nenhum erro/aviso inesperado no log |
| **`baseline_deferred`** (idem, com `reason` e `until`) | igual ao anterior, mas aparece como **DEFERRED** (pendência rastreada), nunca como PASS comum |

Garantias (testadas): baseline existente é **sempre** comparado (entrada de política com baseline é "stale" e reprova o `policy.mjs check`); expectativa não atendida reprova; cenário sem nenhuma expectativa não pode ser classificado; erro/aviso de log fora de `known_log` reprova (lista compartilhada `scenario_policy_known_log`: `emulate_mouse_from_touch` — emulação mantida de propósito — e o aviso do navmesh do lobby, 572 arestas, backlog; ambos já constam no `log_baseline` dos cenários com baseline); cenário não classificado sem baseline reprova. **G6 tem critérios próprios** (não é "G5 passou"): suíte **completa**, **todos** os baselines aprovados em disco comparados e PASS, nenhum cenário não classificado, política válida, relatórios HTML; a revisão humana de gráficos sem cenário (cenas de dungeon) continua valendo.

**Código:** `tools/visual/policy.mjs` (lógica pura + `check`), `compare.mjs nobaseline`, `run_suite.ps1` (EXPECT-ONLY/DEFERRED, `last-suite-summary.json`), `gate.ps1` (G3 infra, G5, G6). **Testes da infraestrutura:** `tools/visual/test_policy.mjs` (14 testes node, rodam no gate como "G3 infra") e `tests/test_visual_policy.gd` (6 casos gdUnit4).

**Os 19 cenários sem baseline (justificativas em `coverage.json`, repetidas aqui):**

| Cenário | Categoria | Justificativa |
|---|---|---|
| `combat_aim_360` | expectations_only | Aiming/shot geometry is proven by exact probe state (angles, origin, hit result); pixels add nothing and the card/crosshair art is already covered by the combat_orbit_depth baseline. |
| `combat_aim_wall` | expectations_only | Aiming/shot geometry is proven by exact probe state (angles, origin, hit result); pixels add nothing and the card/crosshair art is already covered by the combat_orbit_depth baseline. |
| `combat_aim_eye` | expectations_only | Aiming/shot geometry is proven by exact probe state (angles, origin, hit result); pixels add nothing and the card/crosshair art is already covered by the combat_orbit_depth baseline. |
| `combat_aim_cursor_while_moving` | expectations_only | Aiming/shot geometry is proven by exact probe state (angles, origin, hit result); pixels add nothing and the card/crosshair art is already covered by the combat_orbit_depth baseline. |
| `combat_aim_camera_540` | expectations_only | Same aim proof at another window size: the claim is that coordinates stay correct (probe state); three more full-frame baselines would only bloat the repository (D-57, no LFS). |
| `combat_aim_camera_720` | expectations_only | Same aim proof at another window size: the claim is that coordinates stay correct (probe state); three more full-frame baselines would only bloat the repository (D-57, no LFS). |
| `combat_aim_camera_1080` | expectations_only | Same aim proof at another window size: the claim is that coordinates stay correct (probe state); three more full-frame baselines would only bloat the repository (D-57, no LFS). |
| `combat_crosshair_1080p` | expectations_only | Crosshair size/position at 1080p and zoom 3.5 is proven by state (centre pixel, symmetry); heavy baselines (4.5 and 2.4 MB) were declined in closure.md section 13. |
| `combat_crosshair_zoom` | expectations_only | Crosshair size/position at 1080p and zoom 3.5 is proven by state (centre pixel, symmetry); heavy baselines (4.5 and 2.4 MB) were declined in closure.md section 13. |
| `combat_click_over_ui` | expectations_only | Behaviour scenario: a click over a UI control must not shoot; proven by explicit expectations (shots and ammo), not by pixels. |
| `combat_move_and_shoot` | expectations_only | Movement plus simultaneous shots: proven by state expectations (positions, shot count, ammo); frames are in motion and the orbit baseline covers the visuals. |
| `combat_orbit_full` | expectations_only | Full 360 degree orbit sweep: expectations prove depth switches (only two per turn, at the extremes); combat_orbit_depth holds the approved key-angle baseline. |
| `combat_shot_audio` | expectations_only | Audio balance (one sound per shot fired, zero per rejection) is a counter, not an image; the mixer is not reproducible frame by frame. |
| `health_save_max_low` | expectations_only | Health bar / save-state behaviour proven by explicit expectations; scenario never had a baseline (pre-M1). |
| `health_save_max_high` | expectations_only | Health bar / save-state behaviour proven by explicit expectations; scenario never had a baseline (pre-M1). |
| `touch_attack_inputs` | expectations_only | Simulated touch vs mouse attack input routing proven by state expectations (not a physical-device test). |
| `combat_crosshair` | baseline_deferred | Runs in the lobby (crosshair, pause and resume over the lobby floor), whose colours change in the M2 chromatic adaptation: a baseline now would be approved twice. Functional expectations stay active and mandatory. **Pendência obrigatória do M2** (M2 (after the approved lobby recolor): create and approve this baseline; MANDATORY M2 pending item). |
| `combat_shot_in_deck_area` | baseline_deferred | Runs in the lobby (shots near the portal/deck trigger (D-62)), whose colours change in the M2 chromatic adaptation: a baseline now would be approved twice. Functional expectations stay active and mandatory. **Pendência obrigatória do M2** (M2 (after the approved lobby recolor): create and approve this baseline; MANDATORY M2 pending item). |
| `combat_click_over_prompt` | baseline_deferred | Runs in the lobby (clicks over the 'E - Enter' prompt (D-60)), whose colours change in the M2 chromatic adaptation: a baseline now would be approved twice. Functional expectations stay active and mandatory. **Pendência obrigatória do M2** (M2 (after the approved lobby recolor): create and approve this baseline; MANDATORY M2 pending item). |

**Pendência obrigatória do M2:** criar e aprovar os baselines de `combat_crosshair`, `combat_shot_in_deck_area` e `combat_click_over_prompt` **depois** da recoloração aprovada do lobby (os testes funcionais continuam ativos e obrigatórios). O M2 não fecha sem isso.

**`tests/visual/baselines/.gdignore`** (arquivo vazio, versionado): impede o Godot de importar os PNG dos baselines (sem ele o editor gerava 27 `.png.import`); a suíte lê os baselines do disco via node, então não a afeta (os 12 baselines passam com ele presente).

**Baselines versionados (sem Git LFS, 13 MB):** `269b04a` (5 "só carta" + `boot_landing` e `landing_to_lobby` inalterados), `c0e7809` (`combat_attack`, D-32), `2b7bd58` (`joystick_touch`, defeito A pré-M1), `5cca4a7` (`combat_orbit_depth`, `combat_impacts`, `combat_walls_corners`). Aprovação do usuário: pranchas `m1g5_final_*` e `m1g5_final_new_scenarios` (2026-12-05).

**Gates finais (`gate-m1-close3.txt`):** G1 PASS · G2 PASS · G3 PASS (**116** casos gdUnit4 = 110 anteriores + 6 novos; 0 falhas) · G3 infra PASS (14 testes node) · G4 PASS · G5 PASS (31 cenários: 12 baselines PASS estritos, 16 expectations-only, 3 deferred) · **G6 PASS** (12/12 baselines íntegros, 31 relatórios HTML) · G7 PASS (pck 48,1 MB) · G8 PASS.
