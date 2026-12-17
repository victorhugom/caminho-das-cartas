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

## M4.1 — import headless: causa isolada e solução (2026-12-06)
**Achado:** o `--import` **termina o trabalho** (o log chega a `[ DONE ] loading_editor_layout` e ao `EditorSettings: Save OK`, em ~12 s com cache) e **depois o processo não encerra**. Não é falha de importação: é a **saída** do processo.
**Hipóteses testadas no testbed (cada uma com limite de 60–75 s; todas travaram igual):** padrão · sem o plugin `godot_mcp` · sem o autoload do controle de versão (`GitPlugin`, ausente no testbed; só gera um erro no `stderr`) · sem os dois · **sem nenhum plugin** · `--import` sem `--quit`. **Única variante que sai:** `--editor --quit-after 60` (9 s), mas ela **não** conclui a importação de uma cópia limpa (130 de ~14 000 arquivos do cache; `Unrecognized UID`), então **não** substitui o `--import`.
**Solução aplicada (sem relaxar critério):** `tools/lib/godot_import.ps1` (`Invoke-GodotImport`) usa o **marcador de término** do próprio Godot como prova de importação concluída; depois do marcador espera 15 s pela saída espontânea e só então encerra o processo filho (nosso). Sem o marcador dentro do prazo continua sendo **falha de infraestrutura (124)**, como antes. Usado por `run_tests.ps1` e `visual/run_scenario.ps1`. Efeito medido: `run_tests.ps1` de **> 300 s** (só o import) para **~40 s** no total. `check_export.ps1` e `git_replay.ps1` continuam com o `--import` direto (não alterados neste lote).
**Causa raiz no motor:** não isolada (não há erro; o editor headless não finaliza). Candidata para relatar ao projeto Godot com o log mínimo; não bloqueia mais o trabalho.

## M4.1 — medições e correções técnicas (2026-12-06)
* **TriEye:** velocidade **medida** em mundo de física com navegação (`tests/test_enemy_speed.gd`): **128,0 px/s** com `speed = 64` (o dobro: 2 × `move_and_slide()` por quadro); Eye: **32,0 px/s** com `speed = 32` (confere). **Correção técnica:** 1 única chamada de `move_and_slide()` + `LEGACY_SPEED_FACTOR = 2.0` no script, mantendo os **128 px/s medidos** (nada de rebalanceamento; a cena continua com `speed = 64`). O rebalanceamento do inimigo é decisão posterior (fase 4.11), que trocaria o fator por um `speed` real na cena (via MCP).
* **Dash (medido, `tests/test_dash_cooldown.gd`, **não corrigido**):** o dash dura 0,367 s (22 quadros; declarado 0,35 s) e um novo dash é aceito **0,867 s** depois do comando (declarado: 0,35 + 1,0 = 1,35 s), porque `dash_cooldown_timer` é decrementado duas vezes por quadro (`player.gd`, `_physics_process`). **Proposta P-DASH (aguarda decisão):** (A) preservar o ritmo aprovado: remover o 2º decremento e declarar `dash_cooldown = 0,5` (mesmo ritmo, número honesto); (B) adotar o 1,0 s declarado (dash ~55 % mais raro: muda o ritmo e a sobrevivência, só com playtest); recomendação: **A**. O teste de caracterização falha de propósito se o ritmo mudar sem decisão.
* **Coleta/persistência:** corrigida (ver `m4-balance-progression/m4-1-foundation.md`). Resíduo registrado: `Player._on_inventory_item_added` ainda grava `user_data.tres` (mecânica antiga de mão em `cards_owned`, aposentada na D-74 mas ainda gravando) — limpar junto do `SavedGame` na migração para o perfil.
* **Cenas com `item_id` defeituoso:** 3 correções de uma linha dependem do MCP do Godot (indisponível nesta sessão; regra 3 do CLAUDE.md): `dungeon_2.tscn` (`PickableCard2` = `DUENGON_02_CARD_01`), `main.tscn` (`PickableCard9` = `maindoubleshoot2`; `PickableGoldKey` sem id) e a chave do playground de teste. O teste `tests/test_item_ids.gd` lista exatamente esses 6 casos e falha se aparecer um novo ou se algum for corrigido sem sair da lista. O jogo já **não** depende dos ids únicos para o estado de run (chave = cena + id + nome do nó).

## M4.1b — resíduos revisados (2026-12-06)
* **Arquivos `.uid`:** o Godot 4.7 cria `<script>.gd.uid` quando o editor abre o projeto; scripts novos ficam sem `.uid` até lá. Convenção do repositório: os `.uid` **são versionados**. Depois de criar `.gd` novos, abrir o editor (ou rodar o import com janela) e commitar os `.uid` gerados; nunca editá-los à mão.
* **`user_data.tres` (legado):** `Player._on_inventory_item_added` e `save_game` ainda gravam o `SavedGame` (mão antiga `cards_owned`, aposentada na D-74, e `max_health`). Não afeta o perfil novo nem a run; continua sendo escrito a cada coleta e nos testes que criam `Player` (por isso o arquivo muda de data). Plano: remover a mão antiga e migrar `max_health` para o perfil na fase do perfil/upgrades (4.4+), junto da revisão do `SavedGame`. Cópia de segurança única em `user://legacy_backup/`.
* **Arquivos temporários dos experimentos (não versionados, fora do repositório):** `D:\Dev\Gamedev\_tools\omdc-testbed-fresh` (cópia descartável do import), `D:\project.godot` (0 bytes, criado por engano por um script meu; a remoção foi barrada pela verificação de segurança) e, na pasta de dados do jogo, `telemetry
un_*.json` de 2026-12-06 12:22–12:25 (resíduos dos testes automáticos, antes de a telemetria ser desligada em modo *headless*). Nada disso foi apagado por mim; podem ser removidos pelo usuário. O relatório ignora corridas com menos de 10 s (`-MinDuration`) e aceita `-Today` / `-Since '2026-12-06 14:30'`.
* **Registro do MCP:** `claude mcp add` do servidor `godot` vive no perfil `~/.claude.json`; sessões com `CLAUDE_CONFIG_DIR` diferente (ex.: `~/.claude-pres`) não o enxergam. Rodar `tools\mcp\setup.ps1` com esse perfil (ou abrir a sessão pelo perfil que o registrou).
* **Pendências registradas ao fechar a Sprint 03 (2026-12-08), sem causa atribuída além do que foi medido:**
  * **Baselines visuais divergentes** (Integration da Sprint 03): `ability_mana_cooldown`, `card_select_fire`, `combat_walls_corners`, `ritual_draw_flow` (estado e/ou SSIM diferentes do baseline), mais `combat_orbit_depth`, `damage_taken`, `deck_fan_screen`, `drag_real_mouse` (SSIM). Nos que têm estado diferente, o que mudou foram valores de mana (30 × 100 no baseline) e tempos de recarga; contagem de casts/tiros/bloqueios igual. Não foi verificado em base anterior; **nenhum baseline aprovado**; decisão do diretor na revisão do marco. Cenários sem baseline: Fogo (5), `card_demo_*`, `art_*`, `collection_panel`, `mana_orbs_hud`, `ritual_send_to_collection`, `upgrade_activation`.
  * **Smoke test de exportação** (`tools\check_export.ps1 -Boot`, com carta não experimental e `res://cards/defs/` no pacote) **NÃO EXECUTADO** desde a Sprint 03: obrigatório antes do próximo marco.
  * **Lint:** continua obrigatório quando há alteração de código; só a criação exclusiva de recursos (`new-card.ps1`) o dispensa (`-NoCheck`).
* **Debito `player/player.gd` (Sprint 11):** o arquivo excede `max-file-lines` do lint (4 problemas, +1 com o componente de audio). Nao refatorado por escopo; extrair (tiro/cartas/transformacao) em sprint propria.
* **Audio (Sprint 11):** tela de opcoes de volume (Musica/Efeitos) e M no `Level._input` ainda mutam o Master; escuta humana, licenca comercial e gravacao com audio pendentes (`docs/audio.md`).
* **Retorno do Monstro não restaura `Globals.player` — CORRIGIDO na branch `fix/rc4-monster-return-restart`** (também vazava o nó do Monstro a cada retorno: agora `queue_free`). Regressão: `tests/test_monster_cycles.gd` (4 ciclos: `Globals.player`, alvo dos inimigos, vida no HUD, câmera, colisões, combate, controles).

* **Limpeza de 2026-12-15:** branches antigas viraram tags `arquivo/*` (só `main` e `develop`); `_tools` foi enxugado (testbeds extras, `omdc-rc*-src`, `replay-clone` apagados; resto em `_tools\.old`); APKs de release em `O Mistério das Cartas\builds\android`. Docs antigos podem citar pastas que mudaram de lugar ou sumiram (ver `_tools\LEIA-ME.md`).

## RC11.2 — achados fora do escopo
- `EnemyEye.is_seeing_player()` trata como "visão" qualquer colisor (camadas 8|32) cujo nome não seja `Wall`: em regiões, um prop entre o eye e o jogador conta como "vê" e o eye ataca parado do lugar (medido em 35 casos, `docs/demo-1.0/playtest-fixes-rc11/navegacao-evidencia.md` §9). Não alterado (padrão do atirador); decidir se props devem bloquear a visão.
- `test_dungeon_enemy_speeds`: 1 falha intermitente (TriEye dungeon_4, pico 153,1 ≈ 1,2 × 128) não explicada; o teste agora registra buff/escala/recuperações.
- Cada `Region` instanciada em teste deixa órfãos de `AudioStreamPlayer2D` (pré-existente).
