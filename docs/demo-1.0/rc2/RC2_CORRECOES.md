# RC2 — correções pós-playtest humano

Base: `release/demo-1.0-rc1` → branch `release/demo-1.0-rc2` (commits locais, sem push). Histórico do RC1 intacto em `docs/demo-1.0/rc1/`.

| # | Frente | Causa-raiz / decisão | Commit |
|---|---|---|---|
| 01 P0 | Porta da 2ª região não abria após a Dungeon I | A ponte `02_03` só abria com o encontro (8 inimigos) CLEARED; ao sair para a Dungeon I o encontro **reiniciava do zero** (abates perdidos, gatilho a recruzar) e a porta trancada não dizia o que faltava. Corrigido estruturalmente: mapa semiaberto (pontes abertas desde o início), progresso do encontro persistido (`killed_by_id`/`apply_progress`), mensagem "Trancada: precisa de N chave(s) de ouro". **O relato exato não foi reproduzido pelo piloto** (que força limpezas); o piloto ganhou um passo de caminho humano na região 02. | `5ccd6280` |
| 02 P1 | Sem som ao liberar a 1ª carta de água | O som tocava no pickup e o reveal pausava a árvore (eventos não tocavam pausados); `card.discover` era só gancho sem arquivo. Agora `card.discover` (wav existente, `edit-sound.ps1`) toca 1× no flash, com `plays_when_paused`. Vale para toda descoberta inédita. | `8d0d5b1e` |
| 03 P1 | Inimigo "exageradamente rápido" na Dungeon I | **Não reproduzido como anomalia.** Medido em todos os inimigos das 4 dungeons: TriEye sustenta 128 px/s (declarado 64 × `LEGACY_SPEED_FACTOR` 2), Eye 32. Sem dupla chamada de movimento. Teste-guarda `test_dungeon_enemy_speeds`. **Decisão de balanceamento para o Mateos:** TriEye = 4× o Eye e 80% da velocidade do jogador (160); `melee_t3` ≈180 px/s e `melee_t2` ≈154 px/s ultrapassam/aproximam o jogador. Nada alterado. | `…` (teste) |
| 04 P1 | Tiro bloqueado junto à parede | Com o jogador colado, o centro da órbita ficava dentro do colisor e **todas** as direções eram bloqueadas. `CardAim.solve_shot` agora resolve o tiro a partir de um ponto logo abaixo da face da parede; só o tiro PARA a parede continua bloqueado. Teste com as tiles reais da Dungeon I (74 contatos, 0 bloqueios livres; antes 233). O teste antigo que exigia bloqueio "ao longo da parede" foi atualizado de propósito. | `a245ad65` |
| 05 P1 | Props do mapa externo | Auditoria objetiva (`test_region_props_audit`): props nunca em fachada, ponte, ponto de chegada, chave/pedestal, vazio nem empilhados. Direção de arte intacta. | `0a471e86` |
| 06 P1 | Editor visual | Ver `GUIA_EDICAO_MAPAS.md`. Cena aditiva `levels/world/art/art_<id>.tscn` por região + preview `@tool`. | `b45bcc67` |
| 07 P2 | Dungeon I para intervenção manual | **Sem redesenho.** As dungeons já são cenas `.tscn` editáveis (TileMapLayers Wall/Furniture, containers); condições de conclusão intactas. Guia na seção Dungeons do guia de edição. | — |
| 08 P1 | HUD | Retrato+vida (triângulos, sem números) no canto superior esquerdo; mana à esquerda da mão (cresce para a esquerda; só unidades desbloqueadas); munição na faixa inferior onde estava a mana; ultimate à direita; chaves sob o retrato. Touch inalterado. Verificado por captura em 1152×648 e testes de geometria em 4 resoluções. **Baseline do cenário `hud_leque_states` NÃO atualizado (aprovação humana).** | `0af10040` |
| 09 P1 | Spawn | Regiões povoadas na chegada, ondas semeadas (1–2 inimigos, intervalo 3–6× base), teto `max_alive`, orçamento finito, nunca sobre o jogador, progresso persistido; encontros legados com gatilho mantidos. | `5ccd6280` |
| 10 P1 | Y-sort | A camada `Walls` das regiões não ordenava por Y (jogador sempre por cima das paredes); corrigido. Auditoria (`test_ysort_audit`): Region/Walls/Enemies/Player ordenados; corpos das dungeons sem `z_index` privado; camadas independentes deliberadas: chão (z<0), pontes (z −1), decoração plana, HUD. | `c6dde7ae` |
| 15 P1 | Abertura do mapa | Pontes da rota abertas desde o início; lutar nunca fecha nada; único portão = ponte `05_06` até 5 chaves douradas; voltar a regiões anteriores permitido. Barreiras/pontos extras configuráveis no editor (`Barriers`, `SpawnPoints`, `PointsOfInterest`). | `5ccd6280` |

## Não resolvido / pendente
- Relato P0 exato e inimigo rápido: não reproduzidos; correções são estruturais/guardas — **precisam de segundo playtest humano**.
- Re-entrada pós-final (4 passos do piloto) e "Ultimate retorno" (flaky): pré-existentes, documentados no RC1.
- `levels/lobby.tscn` segue modificado e **não commitado** (zoom 2.5 removido pelo editor): decisão do Mateos.
- Ouvido humano (som do reveal), dispositivo Android, baseline visual do HUD: NÃO EXECUTADO.
- Camada `Barriers` do editor: inimigos usam malha de navegação assada dos tiles; barreiras extras bloqueiam, mas a malha não as conhece.
