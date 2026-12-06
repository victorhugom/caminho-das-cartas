# Fase 4.3 — Coleção permanente e seleção de até 12 cartas por jornada (PREPARAÇÃO; não implementada)

Base já pronta (M4.1): `PlayerProfile` (`collection`, `seen`, `claimed_spots`), `ProfileStore`, `PickupResolver`, `RunState.cards`. Nada abaixo altera mana, vida ou dano.

## Escopo proposto
1. **Coleção permanente:** `PickupResolver.GRANTED` de uma carta de disparo/habilidade passa a chamar `profile.unlock_card(id, spot)` (idempotente) e salvar; a carta continua entrando no baralho da run como hoje. Cartas já na coleção não "somem" do mundo por isso (o estado do mundo continua por run).
2. **Seleção da jornada:** antes da run, tela funcional (reaproveitar `DeckManager`/leque, sem arte nova) lista a **coleção**; o jogador marca **até 12** cartas (inclui as 3 da mão); o conjunto vira `RunState.cards` inicial. Produção começa só com o Básico se a coleção estiver vazia (D-88 e D-98 mantidos).
3. **Regras:** coleção sem limite; deck ≤ 12 (`INVENTORY_CAPACITY`); durante a run valem as regras atuais (tiragem, substituir/recusar); "mão precisa de uma carta de tiro" (D-88).
4. **Telemetria/validação:** testes de coleção (desbloqueio duplicado, perda zero ao recusar, run nova usa só o selecionado), cenário de seleção (janela), `coverage.json` mapeando os arquivos novos.

## Decisões que preciso de você antes de implementar
* O jogador que já passou pelo M3 começa com coleção vazia (só Básico) — confirma? (os arquivos legados não viram desbloqueios, regra do M4.1).
* Em playtest/debug a reserva de teste (`PLAYTEST_DECK`) continua ignorando a coleção?
* Cartas encontradas na run que o jogador **não** selecionou para a jornada seguinte: ficam na coleção (proposto: sim, desbloqueadas ao serem encontradas).

## Dependências e ordem
`item_id` das cenas corrigidos (MCP) → 4.3 → atributos permanentes (4.4+). Estimativa de risco: **Alto** (Player/HUD/fluxo do lobby; exige cenário novo e gate completo).
