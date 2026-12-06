# M4.2 + M4.3 — coleção permanente, deck da jornada e mão equipada (entregue; aguarda aprovação)

Nenhum número de balanceamento mudou. Nenhum atributo permanente, valor de mana, disparo, skill, HUD de esferas ou Monstro foi tocado.

## 1. M4.2 — pendências técnicas (commit `16d0e9f`)
Os 4 nós com `item_id` vazio/duplicado foram corrigidos pelo Godot MCP (dungeon_2 `PickableCard2`, main `PickableCard9` e `PickableGoldKey`,
playground `PickableGoldKey`). `KNOWN_VIOLATIONS` de `tests/test_item_ids.gd` está **vazia** e o teste falha se alguém reintroduzir uma
violação. `tile_map_data` byte a byte igual, mesma contagem de nós; só ruído de serialização do Godot 4.7.

## 2. Modelo: três coisas separadas
| Conceito | Onde vive | Limite | Muda por |
|---|---|---|---|
| **Coleção permanente** | `PlayerProfile.collection` (`user://profile.json`) | nenhum | só desbloqueio (nunca remove) |
| **Deck da jornada** | `RunCardState.owned` (+ `profile.journey_deck` = última seleção) | 12 | tela de preparação; ritual durante a run |
| **Mão equipada** | `RunCardState.equipped` | 3 slots | arrastar/clicar na tela de preparação; ritual |

- Perfil novo: só a **Básica** (`BASELINE_CARD`, D-105). Dados legados (`user_data.tres`, `inventory_data.tres`) **não** concedem nada;
  backups em `user://legacy_backup/` intactos. `from_dict` repara a Básica em perfis carregados.
- `CardReward` (novo) é o único caminho de desbloqueio: idempotente, grava **na hora** (`Globals.save_profile`), id desconhecido = `INVALID`
  sem escrever, contador `cards_unlocked` na telemetria.

## 3. Respostas ao pegar uma carta inédita (deck cheio)
1. **Adicionar ao deck** (há vaga): carta entra no deck e é desbloqueada.
2. **Substituir** uma carta do deck: a antiga sai *desta jornada* (continua na coleção); a nova é desbloqueada.
3. **Enviar à coleção** (novo botão "Enviar à coleção" no menu de inventário cheio): desbloqueia, **deck e mão intactos**, o ponto do mundo é consumido.
4. **Recusar** ou fechar com Esc: nada é desbloqueado; a carta continua no mundo.

Cartas repetidas: 1 cópia por carta (`DEFAULT_MAX_COPIES`). Uma repetida pode entrar no deck de novo (`ALREADY`, sem duplicar) mas não pode
ser "enviada" outra vez (botão não aparece). Ponto de recompensa já reivindicado fica vazio nas runs seguintes (D-105).
Cartas de upgrade permanente ainda não consumidas: **não implementadas** (só o catálogo conceitual). Proposta (decisão aberta O-8):
ficam fora do deck e da coleção de cartas, guardadas como "encontradas" no perfil (`found`) até serem consumidas na tela de preparação (M4.4).

## 4. Tela de preparação (mesma linguagem do M3)
Leque, hover, tooltip, drag and drop, animações, 3 slots e "Deck n/12" preservados. Em modo **coleção real** aparece o botão **Coleção (n)**:
painel com todas as cartas desbloqueadas; clicar leva/deixa a carta na jornada (até 12; ao exceder, aviso "Jornada cheia: 12/12" e recusa).
Deixar uma carta aqui nunca a tira da coleção. Esc fecha o painel; o segundo Esc fecha a tela. A coleção só é acessível nesta tela (nunca em combate).
Regras do ritual intactas: sorteio só do deck da jornada, mão precisa de uma carta de tiro (nenhuma carta específica é obrigatória).
Ao confirmar, a seleção é gravada no perfil (`journey`) e enviada à telemetria.
Hoje existem só 6 cartas de coleção (basic, fire, water, wind, earth, life), então o limite de 12 é validado por testes com ids registrados.

## 5. Modo de início
`Globals.StartMode`: `DEV_DECK` (padrão em build de debug) ou `REAL_COLLECTION` (sempre em release). Escolha explícita:
variável `OMDC_START_MODE=real|dev`, argumento `-- --real-collection` / `-- --dev-deck`, ou o botão "Modo:" da tela de preparação (só debug, só antes de iniciar a jornada).
**Playtests instrumentados de balanceamento: usar coleção real.**

## 6. Telemetria (local, só debug)
Cada registro agora traz `start_mode` (`dev_deck`|`real_collection`), `profile_state` (`new`|`with_progression`), `collection_at_start`, `journey` (deck/mão levados)
e `cards_unlocked`. `tools\telemetry_report.ps1` ganhou as colunas e os filtros `-StartMode` / `-ProfileState` (registros antigos = `unknown`).

## 7. Investigação: remover a gravação legada de `user_data.tres`
Escritores: `Player._on_inventory_item_added` (a cada item recolhido) e `_on_deck_builder_closed` (o construtor de baralho legado, que não abre mais).
Leitores: `Player._ready` (`user_data.max_health`, sempre 9 do `default_user_data.tres`; `deck_cards`, `[]` no padrão), `build_deck` (código morto) e o
acréscimo de quantidades em `card_hand` — a mão de cartas consumíveis legada, **invisível e sem nenhuma entrada** desde o M3. Conclusão: o arquivo é efetivamente só de
escrita e não influencia nada observável; mas o `card_hand` ainda recebe `add_card_to_deck` e `Player.select_card` ainda existe. Remoção segura = aposentar
`card_hand`/`DeckBuilder`/`SavedGame` juntos (Player, risco alto, baselines do HUD). **Não feito nesta etapa**; proposta: fazê-lo em lote próprio, mantendo
`default_user_data.tres` para `max_health` até o M4.4, e **sem apagar** o `user_data.tres` existente nem os backups. Hoje o arquivo continua sendo copiado para `legacy_backup`.

## 8. Validação
- gdUnit4: **333 casos, 0 falhas** (eram 308 no M4.1; novos `test_collection.gd` e `test_journey_prep.gd` cobrem: perfil novo só com Básica, aquisição permanente,
  morte após aquisição, nova run, reinício do jogo (recarga do disco), deck cheio, envio à coleção, substituição, cancelamento/Esc, sem duplicar,
  seleção até 12, 3 slots, coleção inacessível em combate, ritual só do deck da jornada, modo de início, telemetria).
- Cenários novos: `collection_panel`, `ritual_send_to_collection` (expectativas de estado passam; **sem baseline aprovado**).
- Gate: G1, G2, G3 (333), G4, G7 PASS. **G5/G6/G3-infra falham só por baselines**: os 2 cenários novos não têm baseline e `deck_fan_screen` + `drag_real_mouse` divergem
  (SSIM 0,9968) **apenas** pelo botão de depuração "Modo: baralho de teste" (aparece só em build de debug; diff inspecionado). `landing_to_lobby` falhou uma vez sob carga
  (tempo do carregamento assíncrono, já documentado) e passou 2/2 isoladamente. Nada foi aprovado automaticamente.

## 9. Como jogar o primeiro ciclo (playtest)
1. Abra o projeto no editor e rode com **coleção real** e perfil novo: `OMDC_START_MODE=real`, ou `-- --real-collection`. Para um perfil virgem, renomeie
   `%APPDATA%\Godot\app_userdata\O Misterio das Cartas\profile.json` (não apague; backups em `legacy_backup` ficam).
2. No lobby, ao tentar sair, a tela de preparação abre com **só a Básica** (botão Coleção (1)). Comece a jornada.
3. Explore, pegue cartas. Com vaga: entram no deck. Com o deck cheio (12): menu com Substituir / **Enviar à coleção** / Recusar.
4. Morra ou vença. Feche o jogo se quiser: `profile.json` já guarda as cartas.
5. Nova run: abra **Coleção** na tela de preparação, escolha quais cartas levar (até 12), arraste 3 para a mão e comece.
6. Telemetria: `.\tools\telemetry_report.ps1 -Today -StartMode real_collection`.
Para o dev deck: `OMDC_START_MODE=dev` ou o botão "Modo:" na tela de preparação.

## 10. Decisões abertas
- **O-7** Aprovar os baselines: `deck_fan_screen`, `drag_real_mouse` (botão de debug) e os 2 novos cenários. Alternativa: esconder o botão "Modo:" atrás de uma flag para os baselines não mudarem.
- **O-8** Tratamento das cartas de upgrade permanente encontradas e não consumidas (proposta no §3).
- **O-9** Aposentar `card_hand`/`DeckBuilder`/`SavedGame`/`user_data.tres` (§7) em lote próprio.
- **O-10** Com a coleção ≥ 12 e o deck cheio ao desbloquear, a carta nova fica só na coleção (decidido assim); confirme se deseja aviso na tela de preparação ("nova").
