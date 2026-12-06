# Backlog técnico — problemas conhecidos (registrados; **nenhum corrigido nesta etapa**)

Legenda. **Gravidade** (do defeito em si): Alta · Média · Baixa. **Impacto no jogador** (hoje): o que o jogador percebe.
**Prioridade**: **P1** antes de lançar/ampliar o que o afeta · **P2** ao mexer na área (corrigir junto, com teste) · **P3** oportunista.
"Evidência" = o que foi observado, não suposição; o que é só leitura de código está marcado.

| # | Problema | Gravidade | Impacto no jogador hoje | Prioridade |
|---|---|---|---|---|
| B1 | Sem validação em **dispositivo móvel** | **Alta** (risco) | desconhecido: joystick, ataque por botão, toque em menus e layout só foram **simulados** | **P1** (antes de qualquer build Android/iOS) |
| B2 | Mecânicas **sem cenário** automatizado | **Média** | nenhum direto; regressões em chefe, diálogos, portas etc. passariam despercebidas | **P2** (cobrir ao tocar cada área) |
| B3 | `Health.increase_health` ultrapassa a vida máxima | Média (latente) | nenhum hoje (poção cura 1 por vez e só quando `atual < máx`); apareceria com carta de cura > 1 | **P2** (antes de criar cartas de cura maiores) |
| B4 | `HealthBar` reconecta sinais sem desconectar | Baixa | nenhum observado; risco de a barra mostrar a vida do `Health` errado após transformações | P3 |
| B5 | Rotação do HUD pelo joystick | Baixa | **nenhum visível** (o conteúdo está em `CanvasLayer`s, que ignoram a rotação do pai; capturas confirmam HUD estável) | P3 |
| B6 | Script inválido em `props/chair.tscn` | Baixa | nenhum (protótipo sem referências); mas **vai na build** e gera erro ao ser carregada | P3 |

## Detalhes

**B1 — Sem validação mobile** · `Alta` (risco) · `P1`
Existe preset Android/Web e `HUD` com `MobileButtons`, mas tudo foi validado só com entradas injetadas no motor. Não testados: entrega
de toque pelo SO, multitoque real, DPI/áreas seguras, desempenho, latência e o layout real (`OS.get_name()` Android/iOS).
Sugestão: checklist de `joystick-validation.md` em 1 aparelho real; depois decidir se vale automatizar (ex.: emulador).
Critério de pronto: checklist executado e registrado; defeitos novos entram aqui.

**B2 — Cobertura de cenários** · `Média` · `P2`
Cobertos (12 cenários): boot, lobby, movimentação, HUD/pausa, transição landing→lobby, cartas (usar/comprar), combate (inimigo estacionário),
dano recebido, joystick/ataque por toque, `HealthBar` com saves 5 e 12.
**Sem cenário:** chefe `VoidBoss` (+ tentáculos), `TriEye`, perseguição por navegação dos inimigos, diálogos (`conversation`), portas/chaves e
interáveis, inventário e itens coletáveis, deck builder (UI), transformação em salsicha, tela de morte/reinício, esquiva (`ui_dash`),
ataque especial, dungeons 1–4 e `main.tscn`, saves além de `max_health`, áudio.
Política: cobrir a área **quando for alterada** (o `gate.ps1` já bloqueia script de gameplay sem regra em `coverage.json`).

**B3 — `Health.increase_health`** · `Média` (latente) · `P2`
`player/character_components/health.gd:30–38`: só recusa se `current_health >= max_health`; depois faz `current_health += value` sem limitar.
Chamadores: `player.gd:220` (`recover_life`) e `player.gd:284` (carta de vida; `health = 1` hoje). A barra já mostra o valor limitado.
Sugestão (não aplicada): `current_health = mini(current_health + value, max_health)` + teste gdUnit. Relacionado: `decrease_health` deixa PV negativo no dano excedente.

**B4 — Reconexão de sinais** · `Baixa` · `P3`
`gui/healthBar/health_bar.gd`: o setter de `health` chama `health.health_changed.connect(update_hearts)` a cada atribuição, sem desconectar o
`Health` anterior (transformar e voltar, `sausage_monster.gd:51/150`). Duplicatas são idempotentes hoje; **manifestação em jogo não demonstrada**
(achado por leitura). Sugestão: desconectar o anterior (ou checar `is_connected`) + teste.

**B5 — Rotação do HUD** · `Baixa` · `P3`
`gui/hud.gd:_process`: `rotation = virtual_joystick.output.angle()` no nó raiz `Control`. O conteúdo vive em `CanvasLayer`s (`CanvasLayer`,
`MobileButtons`), que não herdam a rotação: sem efeito visível nas capturas. Provável código legado morto; há teste de caracterização
(`test_hud_follows_joystick_state`) que precisará mudar junto. Sugestão: remover após confirmar em aparelho (B1).

**B6 — `props/chair.tscn`** · `Baixa` · `P3`
Script embutido declara `class_name Chair` (inválido): `Parse Error: "class_name" isn't allowed in built-in scripts` ao carregar. Sem referências.
Vai no pacote (`chair.scn` aparece na exportação) e está numa lista de dívidas conhecidas em `tests/test_project_integrity.gd`.
Sugestão: remover a cena ou mover o script para arquivo `.gd`; depois tirar a entrada de `KNOWN_BROKEN_SCENES`.

**B7 — `tools/check.ps1` com exatamente 1 `.gd` novo** · `Média` · `P2`
`$new = if (...) {...} else { @(git ls-files ...) | Where-Object ... }`: com um único arquivo novo o resultado é uma *string*, e `gdlint @new` /
`gdformat @new` espalham a string em caracteres (`Cannot open file 't'`) e acabam varrendo outro projeto (`/Dev\Gamedev\...`), travando por minutos.
**Corrigido (2026-12-04, M1 Final Polish):** `$new` e `$modified` agora são sempre arrays (`@(...)` em volta da expressão inteira). Testado com 0, 1 e 2 `.gd` novos: o escopo fica no repositório (71/72/73 arquivos varridos) e termina em segundos. Também: `gate.ps1 -BaseRef <commit>` faz o G1 enxergar o trabalho já commitado (antes só via a árvore de trabalho).

**B8 — `tools/check.ps1 -Files` tratava arquivo legado como novo** · `Baixa` · `P3`
Passar um `.gd` já rastreado em `-Files` o submetia à regra estrita de "novo" (lint zero + `gdformat` do arquivo inteiro), o que exigiria reformatar código legado. **Corrigido (2026-12-04):** com `-Files`, cada arquivo é classificado pelo Git (não rastreado = novo/estrito; rastreado = legado, só "não piorar"). Uso: `.	ools\check.ps1 -Files a.gd,b.gd` (com `-File` do PowerShell só o 1º argumento é lido; use `-Command` ou a chamada direta).

## Outros itens já registrados (menores)

14 arquivos `*.tmp` versionados (resíduos do Godot) · lint legado (18 avisos) e 48/58 scripts fora do `gdformat` · tipagem ~1/3 ·
aviso de navegação (572 arestas sobrepostas) · `origin` de outro dono e pastas irmãs antigas · captura de janela do SO (método complementar)
não implementada · comparação visual presa a esta GPU (fora dela: SSIM + estado) · sem teste em Godot 4.3.

## M3 — cobertura herdada do cenário `card_use_and_draw` (removido; implementar no M3.3)
O cenário antigo cobria: compra de carta (Q custa 1 HP), uso repetido de uma carta consumível e liberação de slot. As mecânicas foram substituídas
(M3: habilidades reutilizáveis). A cobertura equivalente a recriar com a tiragem: **aquisição** (carta achada → reserva; cheio → substituir/recusar),
**troca** (opção ↔ mão, cooldown preservado) e **shuffle** (−1 HP, bloqueado em 1 HP). Os testes de lógica já existem
(`tests/test_run_card_state.gd`, `tests/test_tarot_ritual.gd`); falta um **cenário visual** do ritual (ver `docs/demo-1.0/m3-cards-mana-inventory/`).

## Infra: `--import --quit` headless não encerra (achado em 2026-12-06, durante o fechamento do M3)
**Sintoma:** `run_scenario.ps1` (passo de import, *timeout* 180 s, `exit 124`), `check_export.ps1` (*timeout* 240 s) e o import de `run_tests.ps1` (300 s) não terminam: o Godot imprime `loading_editor_layout ... DONE` e fica parado. No `gate.ps1` isso reprova a **primeira** operação depois da sincronização do testbed (G5 `ability_blocked_by_wall`, G7), enquanto os demais cenários passam. O G3 passa porque `run_tests.ps1` ignora o resultado do import e roda os testes em seguida.
**Medido:** persiste com o testbed já importado e sincronizado (processo de import passou de 540 s); persiste **sem** o plugin `godot_mcp` habilitado (hipótese descartada). Não foi isolada a causa.
**Contorno usado (sem alterar critério do gate):** `robocopy` do projeto para o testbed e `run_suite.ps1 -NoSync` / `check_export.ps1 -NoSync`. Matar só o processo de import iniciado por nós.
**Proposta (não aplicada):** investigar a causa (ex.: `--import` com `--quit-after`, ou editor headless aguardando algum evento) e só então decidir se `run_scenario`/`check_export` devem tratar o import como concluído quando o log mostrar o fim do reimport. Mudança de ferramenta do gate = decisão do usuário.

## M4.0b — achados lidos do código (2026-12-06; **não corrigidos**, entram na fase 4.1 do [plano do M4](../demo-1.0/m4-balance-progression/plan.md))
Detectados pela leitura do código e pelo extrator `tools/balance/extract_levels.mjs`. **Não reproduzidos em jogo** (os cenários visuais usam um `user://` isolado e limpo).
* **Coletas e chaves permanentes por acidente:** `inventory/inventory.gd` grava todo item em `user://inventory_data.tres` e nada apaga o arquivo; `pickable_item.gd:_ready` remove a coleta se o `item_id` já está salvo. Efeito esperado: da 2ª run em diante as cartas já pegas não reaparecem (a carta em si foi perdida na morte, pois o `RunState` é só em memória) e as chaves continuam no inventário. Proposta: estado de coleta por run no `RunState`, recompensas únicas no perfil (`metaprogression.md §3.5`).
* **`item_id` duplicados / vazio:** `DUENGON_02_CARD_01` (Vidinha e Terra, `dungeon_2.tscn`), `maindoubleshoot2` (Fogo e Água, `main.tscn`); a `PickableGoldKey` do `main` não tem `item_id`. Coletar uma faz a gêmea sumir na próxima carga. Corrigir via MCP + teste que varre as cenas.
* **Recarga do dash decrementada 2× por quadro:** `player.gd:_physics_process` subtrai `_delta` de `dash_cooldown_timer` em dois lugares (≈ 0,5 s efetivos contra 1 s declarado; o dash dá invulnerabilidade). Mesmo padrão do TriEye: **medir antes** e decidir se preserva a sensação aprovada.
* **`SavedGame` sem versão nem recuperação:** `SafeResourceLoader.load` devolve `null` com arquivo corrompido e `player.gd:_ready` usaria `user_data.max_health` em `null`. O perfil novo (fase 4.2) tem recuperação; o legado continua sem uso para metaprogressão.
* **Comentário desatualizado:** a M5 spec §7.2.5 dizia que o `SavedGame` tinha `save_version` (corrigido no documento).
