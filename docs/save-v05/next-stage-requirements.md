# V0.5 — Requisitos da próxima etapa e planejamento preliminar

Nada deste documento foi implementado. É requisito/planejamento para avaliação depois do playtest desktop.

## P1 — Progressão permanente da campanha (requisito)

A campanha deverá persistir: mundos desbloqueados, bosses derrotados, conquistas narrativas e melhorias permanentes (estas últimas já existem em `consumed`). Só **Novo Jogo** reinicia.

Planejamento preliminar:
1. Estender `PlayerProfile` (mesmo `profile.json`, `profile_version` 2) com `worlds_unlocked`, `bosses_defeated`, `narrative_flags`. Migração v1→v2 com `PlayerProfile.migrate` (já suporta passos); campos ausentes = vazios, nunca concedem nada.
2. Mesmas garantias dos campos atuais: idempotente (`DONE/ALREADY`), validado contra catálogos de ids (`WorldMap`, definição do chefe), ids desconhecidos descartados.
3. Gatilhos orientados a evento, gravados com o caminho atômico existente: boss derrotado, mundo desbloqueado, marco narrativo.
4. `reset_campaign_state`/`reset_progress` já reiniciam tudo do perfil; a campanha nova nasce com os conjuntos vazios.
5. Decisão a tomar: o que `WorldMap` (rota 01→06 + opcionais) considera "mundo desbloqueado" hoje é derivado do estado da partida (`RunState.world`, encontros CLEARED); é preciso definir qual parte vira permanente.
Testes necessários: os mesmos cenários da V0.5 aplicados aos novos campos (Novo Jogo, recuperação de backup sem ressuscitar, migração, duplicação).

## P2 — Continuidade de tentativa (planejamento técnico a apresentar depois)

Requisito: distinguir **morte** (reinicia a tentativa, campanha preservada) de **encerramento voluntário ou inesperado** (restaura checkpoint seguro). Proposta: checkpoint na entrada das dungeons, sem reconstruir inimigos e objetos transitórios.

Esboço (a detalhar no planejamento específico):
- Novo arquivo `user://attempt.json` (separado do perfil, mesma rotina atômica de `ProfileStore`, versionado), contendo um **snapshot mínimo da tentativa**: vida, mana, `RunCardState.to_dict` (cartas, mão, reserva, sorteio, **cargas** já validadas na V0.5), ultimate, chaves, região/entrada da dungeon, estados de encontro já concluídos.
- Inimigos, projéteis e props transitórios **não** entram: a dungeon é reconstruída a partir da planta e dos encontros CLEARED.
- Escrita só no evento "entrar na dungeon" e na saída segura; apagada/arquivada na morte e na vitória. Encerramento inesperado deixa o arquivo ⇒ Continuar oferece retomar no checkpoint.
- Consistência com o perfil: o snapshot guarda um `campaign_id` (`profile_id`) e um contador de recompensas; ao carregar, recompensas já gravadas no perfil não são reaplicadas (idempotência existente) e um snapshot de outra campanha é descartado (Novo Jogo apaga/arquiva o snapshot).
- Riscos a tratar no planejamento: edição manual do arquivo (mana/cargas, mitigado pelas validações), ordem salvar-perfil/salvar-snapshot, recompensas coletadas entre o checkpoint e o fechamento, e o que significa "morte" para quem fecha o jogo com 0 de vida.
Aprovação necessária antes de qualquer implementação (altera regras de morte/continuidade).

## P3 — Estatísticas: auditoria

- **Responsabilidade atual:** `PlayerProfile.stats` = `{runs, victories}`, parte da campanha (`profile.json`). Reiniciada pelo Novo Jogo.
- **Ausência de chamadas:** `PlayerProfile.record_run_end` **não é chamado por nenhum código do jogo**; só por testes (`tests/test_player_profile.gd`, `tests/test_save_v05.gd`). Logo `runs` e `victories` nunca aumentam em partidas reais.
- **Acoplamento a corrigir ao implementar:** `has_progression()` (que habilita **Continuar**) conta `stats.runs > 0`. Ao tornar as estatísticas independentes, `has_progression` deve deixar de depender delas, senão estatísticas de uma campanha anterior habilitariam Continuar numa campanha vazia.
- **Requisito futuro:** estatísticas gerais em arquivo próprio do perfil do jogador (junto de `settings.cfg`/`audio_settings.cfg`), sobrevivendo ao Novo Jogo; `RunTelemetry` (diagnóstico local em `user://telemetry/`) não é fonte de estatística do jogador.
- Nada de novas estatísticas nesta rodada.

## P4 — Cartas iniciais

D-105 mantida: campanha nova = somente a Básica; a primeira carta extra vem do fluxo aprovado de obtenção (pontos de recompensa do mundo → `CardReward.unlock`, revelação especial uma vez por campanha). A documentação do M3 sobre três cartas iniciais foi marcada como superada (`docs/demo-1.0/m3-cards-mana-inventory/playtest-m3.md`). Não confundir mão de 3 slots (`PlayerProfile.HAND_SLOTS`) com 3 cartas disponíveis.
