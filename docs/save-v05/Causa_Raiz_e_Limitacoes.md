# V0.5 — Causa raiz e limitações atuais

## 1. Causa raiz de "Novo Jogo começa com todas as cartas"

**Reproduzida antes de corrigir** (`tests/test_save_v05_root_cause.gd`: 2 de 3 testes falhavam no código original).

O **modo de início da partida** (`Globals.start_mode`) não depende do perfil. O padrão de `Globals._dev_deck_default()` era `OS.is_debug_build()`: em qualquer build de debug o jogo iniciava em `DEV_DECK`, que entrega o `AbilityTuning.playtest_deck()` inteiro (fogo, água, vento, terra, vida, mais duplicatas) sem consultar o perfil. A APK de playtest é exportada com `--export-debug` (`tools/android/export_apk.ps1`), então **todo Novo Jogo no celular começava com tudo**, mesmo com perfil recém-criado (só a carta básica). Reprodução: perfil novo + padrão de boot → `starting_build()` = `[fire, water, wind, earth, life, fire, water]`.

Hipóteses investigadas e descartadas (com evidência):

| Hipótese | Resultado |
|---|---|
| Perfil anterior reutilizado | Não: `MenuFlow.begin_new_profile` arquiva e recria o perfil; teste de Novo Jogo após campanha avançada passa. |
| Coleção inicializada errada | Não: `PlayerProfile.create_new()` só tem `basic` (D-105). |
| Catálogo confundido com desbloqueadas | Não no caminho real: `collection_ids()` filtra por `has_card`. Só o `DEV_DECK` ignora isso. |
| Flags de desenvolvimento / debug | **Sim, é a causa** (`playtest_reserve` por `is_debug_build`). |
| Estado residual de autoload | Parcial: o toggle do dev deck e `Globals.run` sobreviviam a um Novo Jogo no mesmo processo (corrigido). |
| Contaminação por testes | Não: `TestIsolationGuard` + APPDATA descartável; teste de isolamento incluído. |
| Migração de saves antigos | Não concede cartas (campos ausentes ⇒ nada; ids inválidos são descartados). |

Falha vizinha encontrada na auditoria: após `reset_progress`, o `.bak` guardava a **campanha arquivada**; se o `profile.json` novo corrompesse, a recuperação ressuscitava a campanha antiga (todas as cartas de volta). Corrigido.


## 10. Decisões de design (2026-12-11) e limitações atuais

Decididas pelo responsável; **nenhuma implementada nesta rodada**. Detalhes e planejamento preliminar: `next-stage-requirements.md`.

- **P1 — Progressão permanente:** a campanha deverá persistir mundos desbloqueados, bosses derrotados, conquistas narrativas e melhorias; só Novo Jogo reinicia. Requisito da próxima etapa.
- **P2 — Continuidade de tentativa:** distinguir morte (reinicia a tentativa, preserva a campanha) de encerramento voluntário/inesperado (restaura checkpoint seguro na entrada da dungeon). Requer planejamento técnico específico.
- **P3 — Estatísticas:** deverão ser independentes da campanha e sobreviver ao Novo Jogo. Auditoria: ver `next-stage-requirements.md` seção P3.
- **P4 — Cartas iniciais:** D-105 permanece (campanha nova = só a Básica). A doc antiga do M3 ("Escolha suas 3 cartas iniciais") está **superada** (aviso inserido no topo dela). Uma mão de 3 slots não implica 3 cartas disponíveis.

Limitações atuais:
- Não há save de partida em disco; Continuar = campanha + nova jornada no lobby.
- Mundos, bosses, narrativa e checkpoints não persistem (partida em memória).
- `stats` vive na campanha e `record_run_end` nunca é chamado pelo jogo; e `has_progression()` conta `stats.runs`, ligando estatística a Continuar.
- Builds release não foram executadas: que release usa coleção real vale por leitura do código (o padrão já não consulta `is_debug_build`); debug está provado por teste.
- A APK V0.4 existente mantém o defeito; correção só em APK futura (não gerada, por instrução). Nada validado em aparelho Android.
- Avisos de nós órfãos do gdUnit4 (173) permanecem, iguais à V0.4; registrados em `evidence/suite_v05_batches.md`.
- Saves reais do jogador não foram lidos nem alterados; testes e sonda usaram APPDATA descartável.
