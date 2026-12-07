# Lote técnico: aposentadoria do sistema legado (`card_hand`, `DeckBuilder`, `SavedGame`) — PLANO (não executado)

Aprovado como lote dedicado. **Sem mudança de balanceamento, sem apagar backups, sem tocar nos arquivos do jogador.** Auditoria feita em 2026-12-06 por busca em todo o repositório (código, cenas, cenários, testes, ferramentas, exportação).

## 1. O que é o sistema legado
| Peça | Arquivos | Papel hoje |
|---|---|---|
| `CardHand` (mão de cartas consumíveis) | `player/character_components/card_hand.gd`, `cardHand.tscn` | instanciada em `Player.create_deck_hand()`; `visible=false` desde o M3; **sem entrada**; recebe `add_card_to_deck` a cada carta coletada |
| `Card`/`DeckCard`/`DeckCardItem` | `cards/card.gd/.tscn`, `deck_card.gd/.tscn`, `deck_card_item.gd` | widgets e dados da mão legada |
| `DeckBuilder` | `cards/deck_builder.gd`, `deckBuilder.tscn` | construtor de baralho legado; só abre por `Player.build_deck()`, chamado por `props/lilia.gd:35` |
| `SavedGame` / `user_data.tres` | `player/saved_game.gd`, `default_user_data.tres` | gravado a cada item coletado; lido para `max_health` (sempre 9) e `deck_cards` (vazio) |

## 2. Dependências encontradas (todas)
1. **`player/player.gd`** (57 referências): `user_data`/`load_game`/`save_game`/`USER_DATA_PATH`; `bind_health(health, user_data.max_health)` (**ÚNICO uso funcional**: o 9 vem daqui); `create_deck_hand`, `_on_card_selected_changed` (Projectile/Transform/Life da mão legada), `select_card`, `build_deck`, `_on_deck_builder_*`, `_on_inventory_item_added` (grava `user_data.tres`), `card_hand.visible=false` por quadro, getter de uso em `player.gd:93`.
2. **`props/lilia.gd:35`** chama `player.build_deck()` (conversa "lilia_choose_cards"): hoje abre o DeckBuilder legado. Precisa decisão: a Lilia passa a abrir a tela de preparação nova ou fica sem função.
3. **Testes:** `tests/test_combat_characterization.gd` (7 refs: `CardHand` + `DeckCardItem` caracterizam a mão legada). `tests/test_item_ids.gd` não depende.
4. **Cenários:** `combat_click_over_ui.json` referencia o nó `Player/CardHand`; **todos os cenários com `"user_data": {"max_health": …}`** dependem do `scenario_driver._prepare_user_data`, que escreve `user_data.tres` com `SavedGame`/`DeckCardItem` (inclui `health_save_max_low/high`, que provam a vida máxima vinda do "save"). `tools/m2_chromatic/**` (≈60 cenários) trazem a chave `user_data`.
5. **Infra:** `player/profile/profile_store.gd` (`LEGACY_FILES` e `backup_legacy`: **manter**, é o backup), `export_presets.cfg` (só flags de exportação, sem dependência), `default_user_data.tres` (UID usado só por `Player`).
6. **Arquivos do jogador:** `user://user_data.tres` e `inventory_data.tres` existem em máquinas de playtest: continuam copiados para `user://legacy_backup/` na inicialização e **nunca apagados**.

## 3. Plano de remoção segura (etapas pequenas, cada uma com gate)
0. **Rede de segurança:** snapshot do gate; manter a baseline do `health_save_*` (vida máxima 9/3 vindas do save).
1. **Fonte nova da vida máxima:** uma constante/`Resource` `PlayerBaseStats` (9 PV = 3 corações) lida por `Player`; `bind_health(health, PlayerBaseStats.MAX_HEALTH)`. O driver passa a injetar a vida máxima do cenário por uma chave nova (`"base_max_health"`, aplicada ao `PlayerBaseStats` de teste) em vez de escrever `user_data.tres`. Migrar `health_save_*` e os outros cenários; manter a chave antiga `user_data` aceita e ignorada (compatibilidade dos ≈60 cenários M2) até o fim do lote. Prova: `health_save_max_low/high` iguais ao baseline.
2. **Parar de gravar `user_data.tres`:** remover `_on_inventory_item_added` legado, `save_game`/`load_game`/`USER_DATA_PATH`. Teste novo: coletar itens não cria nem altera `user_data.tres` (já existe para `inventory_data.tres`; estender).
3. **Aposentar a mão legada:** remover `create_deck_hand`, `card_hand`, `_on_card_selected_changed`, `select_card`, getter de uso (`player.gd:93`) e o nó `CardHand` da cena do Player (via MCP). Substituir o teste de caracterização (`test_combat_characterization`) por testes das habilidades M3 que cubram o mesmo comportamento de tiro; ajustar `combat_click_over_ui` (remover a chamada a `Player/CardHand`, mantendo a prova de "clique sobre UI não atira").
4. **Aposentar o DeckBuilder e a Lilia:** decidir O-12 (Lilia abre a tela de preparação ou sem função); remover `deck_builder.gd`, `deckBuilder.tscn`, `build_deck`, `_on_deck_builder_*`.
5. **Remover dados mortos:** `SavedGame`, `DeckCardItem`, `Card`, `DeckCard`, `default_user_data.tres`, `ProfileStore` mantém só a cópia de backup (lista `LEGACY_FILES` e seu teste intactos).
6. **Gate completo:** parse sem referência quebrada (busca por `SavedGame|CardHand|DeckBuilder|DeckCardItem` deve voltar vazia fora do backup), 339+ testes, cenários mapeados (Player/** + `health_save_*`), exportação sem arquivos órfãos.

## 4. Testes de regressão exigidos
- Vida máxima inicial = 9 PV e continua respeitando upgrades de run (`RunState.bind_health`); `health_save_max_low/high` idênticos.
- Coletar itens/cartas: nenhum arquivo legado criado/alterado; backup legado continua feito uma única vez e sem apagar originais.
- Atirar/trocar/ritual idênticos (cenários `combat_*`, `ritual_draw_flow`, `deck_fan_screen`, `drag_real_mouse`).
- Nenhuma referência residual às classes removidas (teste de varredura de texto, como `test_item_ids`).
- `ProfileStore` e perfil: inalterados.
Risco: **Alto** (Player, cenas, cenários em massa). Fazer em branch/commits separados, nunca misturado com balanceamento ou upgrades. Decisão aberta **O-12** (Lilia).

## 5. Estado (2026-12-06): etapas executadas
Concluído em 3 commits locais, separados do gameplay: `eccff46` (fonte `PlayerBaseStats`), `06a08a4` (runtime legado e escrita do `user_data.tres` removidos; Lilia como guia), `1ac02cd` (arquivos mortos removidos). Mantidos de propósito: `cards/card.gd`/`card.tscn`, `ProfileStore.LEGACY_FILES`/`backup_legacy`. Detalhes em [m4-4-upgrades-batch1.md](m4-4-upgrades-batch1.md) §2.
