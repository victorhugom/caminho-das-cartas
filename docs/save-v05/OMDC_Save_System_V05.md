# OMDC — Sistema de Save e Progressão V0.5

Branch `feature/save-v05` (a partir de `feature/stabilization-v04`). Sem push, sem merge, sem nova APK. Data: 2026-12-11.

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

## 2. Arquitetura (nomes reais)

Os nomes do pedido (ProfileManager, DeckManager…) mapeiam assim:

| Referência do pedido | Código real | Responsabilidade |
|---|---|---|
| ProfileManager | `Globals` (autoload) + `PlayerProfile` (dados) + `ProfileStore` (arquivo) | Perfil/campanha permanente. Não há classe "ProfileManager"; não criei uma. |
| RunState | `player/abilities/run_state.gd` (+ `RunCardState`, `DrawState`, `CardCharges`) | Partida em andamento. Só em memória. |
| DeckManager | `player/abilities/deck_manager.gd` | UI de preparação da jornada (grava o *journey* no perfil). |
| CardDefinition / catálogo | `cards/card_definition.gd`, `CardCatalog` | O que **existe**. Não é coleção. |
| Coleção | `PlayerProfile.collection` | O que a campanha **descobriu**. |
| Descoberta | `CardReward.unlock` → `PlayerProfile.unlock_card` → `CardDiscoveryOverlay.announce` | Registro idempotente + revelação. |
| Melhorias | `UpgradeCatalog`, `UpgradeActivation`, `PlayerStats.derive` | `consumed` no perfil; atributos derivados (nunca acumulam). |
| Menu / fluxos | `gui/menu/main_menu.gd` + `MenuFlow` | Continuar / Novo jogo. |

### Três categorias de dados

```mermaid
flowchart TB
  subgraph PERFIL["Perfil do jogador (independe da campanha)"]
    S1["user://settings.cfg (MenuSettings)"]
    S2["user://audio_settings.cfg (GlobalAudio)"]
  end
  subgraph CAMPANHA["Campanha (PlayerProfile -> user://profile.json)"]
    C1["collection / seen / examined"]
    C2["found / consumed (melhorias)"]
    C3["claimed_spots, stats, journey (deck+mão preparados)"]
  end
  subgraph PARTIDA["Partida (RunState, SÓ MEMÓRIA)"]
    R1["vida, mana, cooldowns, ultimate"]
    R2["RunCardState: cartas, mão, reserva, cargas, sorteio"]
    R3["progresso da região (RunState.world), chaves, encontros"]
  end
  PERFIL -. nunca tocado por Novo jogo .- CAMPANHA
  CAMPANHA -->|"starting_build / PlayerStats.derive"| PARTIDA
  PARTIDA -->|"eventos de recompensa: CardReward / UpgradeActivation"| CAMPANHA
```

```
Novo jogo:  confirmação (se há progresso)
            -> ProfileStore.reset_progress(): copia profile.json -> profile.reset-<carimbo>[-n].json
                                              grava perfil novo (tmp->verifica->bak->troca), alinha .bak ao novo
            -> Globals.reset_campaign_state(): encerra a partida, solta o perfil antigo, volta o modo ao padrão de boot
            -> loading -> lobby
Continuar:  Globals.current_profile() -> ProfileStore.load_profile() (principal -> .bak -> quarentena)
            habilitado só com progresso real (MenuFlow.can_continue)
```

## 3. Inventário dos arquivos em `user://`

| Arquivo | Dono | Categoria | Notas |
|---|---|---|---|
| `profile.json` (ou `profiles/<slot>/profile.json`) | `ProfileStore` | Campanha | Versão `profile_version`=1. JSON (nenhum script embutido). |
| `profile.json.bak` | `ProfileStore` | Campanha | Último arquivo válido anterior; **realinhado ao perfil novo após Novo jogo**. |
| `profile.json.tmp` | `ProfileStore` | Campanha | Transitório; sobra de queda é inofensiva e sobrescrita. |
| `profile.corrupt-<carimbo>.json` | `ProfileStore` | Campanha | Quarentena (nunca apagado). |
| `profile.reset-<carimbo>[-n].json` | `ProfileStore` | Campanha | Cópia da campanha arquivada no Novo jogo (agora nunca sobrescreve outra). |
| `legacy_backup/` | `ProfileStore.backup_legacy` | Legado | Cópia única de `inventory_data.tres`/`user_data.tres`; nunca lidos. |
| `settings.cfg` | `MenuSettings` | Perfil do jogador | Preservado em Novo jogo (teste). |
| `audio_settings.cfg` | `GlobalAudio` | Perfil do jogador | Idem. |
| `telemetry/*.json` | `RunTelemetry` | Diagnóstico | Uma por partida; não é save. |
| `balance_bot_report.json`, `world_playtest_report.json` | ferramentas debug | Diagnóstico | Não são save. |

Perfil do jogador "estatísticas gerais": `PlayerProfile.stats` (runs/victories) vive hoje **na campanha** e é zerada em Novo jogo. Ver pendência P3.

## 4. Política de autosave (orientada a eventos, nunca por quadro)

| Evento | Grava? | Onde no código | Observação |
|---|---|---|---|
| Início de campanha (Novo jogo) | Sim | `ProfileStore.reset_progress` | Cria save inicial válido. |
| Descoberta de carta | Sim, imediato | `CardReward.unlock` | Idempotente por carta/ponto; revelação 1× por campanha. |
| Achar carta de uso único / melhoria | Sim, antes de aplicar | `CardReward.find_single_use`, `Player` | Falha de gravação ⇒ item volta ao mundo. |
| Ativar melhoria | Sim, **salvar antes de aplicar** | `UpgradeActivation` | |
| Preparar jornada / marcar "nova" examinada | Sim | `DeckManager` | |
| Combate, movimento, cooldown, mana | **Não** | — | Nunca em tempo real. |
| Conclusão de dungeon, boss, mundo, checkpoint | **Não existe hoje** (ver P1) | — | Progresso de região é da partida (memória). |

Todas as gravações usam o caminho atômico: `.tmp` → releitura/validação → cópia para `.bak` → troca. Uma queda em qualquer etapa deixa um arquivo carregável (teste em cada etapa).

## 5. Política de checkpoints e comportamento de saída

Arquitetura aprovada (inalterada): **a campanha é o perfil; a partida não é salva no meio.**

| Situação | Comportamento |
|---|---|
| Morrer | A partida termina; o perfil mantém tudo que já foi gravado (cartas descobertas, melhorias). Nada de roguelite mudou. |
| Abandonar dungeon / voltar ao menu | Partida descartada; campanha intacta. |
| Fechar o jogo / crash | Perde-se só a partida em andamento; o último autosave por evento está íntegro (`.bak` como rede). |
| Continuar | Carrega a campanha e inicia nova jornada no lobby com o *journey* salvo (ou a coleção até 12 cartas). **Não restaura uma partida a meio** porque ela nunca foi gravada. |

Não alterei regras de morte nem de progressão roguelite.

## 6. Cargas pagas (limitação da V0.1)

Antes: cargas só em memória, perdidas ao salvar/carregar. Agora `RunCardState.to_dict` (versão 2) grava `charges: [{slot, card, left}]` e `from_dict` só aceita:
- entrada cujo **slot ainda contém aquela carta** (sem herança entre cartas ou troca de slots);
- `left` ≤ `charges_per_activation − 1` (lote já pago e parcialmente usado; cartas de 1 carga nunca guardam sobras);
- um registro por slot; entradas inválidas são ignoradas, nunca "consertadas para cima";
- arquivos versão 1 carregam sem cargas.

Mana não faz parte do estado de cargas: salvar/carregar não devolve mana, e o próximo lote continua pago. Unidade que sai da mão perde as cargas (regra existente). **Hoje não há save de partida em disco** (seção 5), então isso protege o formato quando/se um snapshot de partida for aprovado; um arquivo editado à mão ainda poderia dar até `n−1` usos gratuitos da carta equipada (jogo offline, sem ranking; registrado em P2).

## 7. Correções implementadas

1. `Globals._dev_deck_default()`: padrão **REAL_COLLECTION em toda build**; `DEV_DECK` só por opt-in explícito (`OMDC_START_MODE=dev`, `-- --dev-deck` ou o botão da tela de preparação).
2. `Globals.reset_campaign_state()` (usado por `MenuFlow.begin_new_profile`): encerra a partida, solta o perfil, restaura o modo de início padrão.
3. `ProfileStore.reset_progress`: cópia arquivada nunca sobrescreve outra; `.bak` realinhado ao perfil novo (impede ressuscitar a campanha antiga).
4. `RunCardState`: persistência validada das cargas (item 6).
5. Sem gerenciadores novos, sem mudança de balanceamento, sem arte tocada.

## 8. Testes automatizados

`tests/test_save_v05_root_cause.gd` (3), `tests/test_save_v05.gd` (25), `tests/test_save_v05_charges.gd` (7), `tests/test_card_charges.gd` (1 teste atualizado: antes afirmava que cargas não eram salvas).

Cobertura pedida → teste: primeira inicialização · Novo jogo com perfil vazio · após campanha avançada · após todas as cartas · configurações preservadas (hash de `settings.cfg`/`audio_settings.cfg`) · primeira carta · carta conhecida · salvar/carregar campanha · melhorias · cartas descobertas · cargas e mana · queda durante a gravação (cada etapa + `.tmp` solto) · save corrompido (com e sem backup) · migração de save anterior e de ids inválidos · reinício de autoloads · sem duplicação de recompensas · Continuar habilitado/desabilitado · isolamento (APPDATA descartável).
Mutação feita: removendo o realinhamento do `.bak`, 4 testes falham.

## 9. Evidências

- `evidence/save_flow_probe.txt`: fluxo real (autoload `Globals`, caminho padrão do perfil, `CardReward`, `MenuFlow`) em `user://` isolado: boot sem save (só `basic`, Continuar desabilitado) → descobrir `fire` + achar `upg_arcane_1` → Continuar (recarregado do disco) → Novo jogo (só `basic`, cópia arquivada criada) → `fire` descoberta de novo. `SAVE_FLOW_RESULT OK`.
- `evidence/suite_v05_batches.md`: suíte completa em lotes isolados.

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
