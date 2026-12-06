# M4.1 — Fundação técnica da metaprogressão (entrega)

Escopo: infraestrutura, correções técnicas e medição. **Nenhum número de gameplay de produção foi alterado** (9 PV = 3 corações, 100 MP, +8 MP/s, +5 MP por abate, custos e cooldowns das cartas intactos). Os valores de [D-101/D-102](../decisions.md) são direção e hipóteses, **não aplicados**.

> **Unidades:** PV (pontos de vida) ≠ corações. **1 coração = 3 PV.** Toda tabela, log e parâmetro deste documento diz a unidade.

## 1. Estado de persistência

| Estado | Onde vive | Quando zera |
|---|---|---|
| Chaves, coletas do mundo, cartas do baralho, PV/MP atuais, cooldowns, tiragem | `RunState` (memória) | nova run (lobby) / morte |
| Cartas desbloqueadas, cartas de uso único encontradas/consumidas, lugares de recompensa única resgatados, estatísticas | `PlayerProfile` → `user://profile.json` | só no "reiniciar progresso" (guarda cópia) |
| Legado `inventory_data.tres`, `user_data.tres` | intactos em `user://`; cópia única em `user://legacy_backup/` | **nunca lidos** pelo fluxo novo, **não migrados**, **não apagados** |

* O bug: `Inventory` gravava cada item em `inventory_data.tres` e nada o apagava, então chaves e coletas viravam permanentes entre partidas (confirmado lendo o arquivo real desta máquina, somente leitura).
* Os itens antigos **não** viram cartas desbloqueadas: não provam aquisição válida (decisão do pedido). O jogador que já tinha esse arquivo simplesmente começa o perfil novo vazio.
* Dentro da mesma run, trocar de cena mantém chaves e coletas (`RunState.items` / `collected_spots`); testado em `tests/test_pickups.gd`.
* Resíduo: `user_data.tres` (SavedGame) ainda é gravado pela mão antiga (ver backlog).

## 2. Arquitetura do `PlayerProfile`

```
Globals.profile (PlayerProfile, lógica pura)  <-- Globals.profile_store (ProfileStore, E/S)
        ^ ProfileCatalog: ids aceitos (coleção, uso único)       ^ caminho injetável, falhas injetáveis
```
* `PlayerProfile`: `unlock_card`, `find_single_use`, `consume`, `mark_seen`, `record_run_end` — todas **idempotentes** (repetir devolve `ALREADY` sem efeito); lugar de recompensa = `claimed_spots` (id do lugar ≠ id da carta); níveis/desbloqueios **derivados** de `consumed` (sem contador que possa divergir). `from_dict` valida tipos, descarta ids desconhecidos (lista em `dropped`), limita cópias, `consumed` vence `found`.
* `ProfileStore`: salvar = `.tmp` → reler e validar → copiar o atual para `.bak` → substituir; qualquer falha deixa o arquivo anterior intacto. Carregar: principal → `.bak` → quarentena (`profile.corrupt-<data>.json`, **nunca apaga**) → perfil novo. Versão **maior** que a do jogo: somente leitura, arquivo intocado. Migração encadeada por `profile_version` (`PlayerProfile.migrate`, tabela de passos injetável). Reinício guarda `profile.reset-<data>.json`. Falhas de escrita simuladas (`fail_step`): `write_tmp`, `verify`, `backup`, `replace`.
* O perfil **não** altera atributos de gameplay ainda; o catálogo aceita hoje as 6 cartas e a Salsicha (`unlock_monster`). As 17 cartas de upgrade seguem como catálogo conceitual (não registradas).
* Testes: `tests/test_player_profile.gd` (16): perfil novo, salvar/carregar, nova run sem perda, desbloqueio duplicado, corrupção (backup bom / ambos ruins / estrutura errada), ids desconhecidos, migração, versão futura, falhas de escrita nos 4 passos, local não gravável, reinício, cópia do legado.

## 3. Coletas: resultado nomeado (`PickupResolver`)

| Resultado | Quando | Consequência |
|---|---|---|
| `GRANTED` | carta mapeada com vaga, ou chave | entra na run; some do mundo até a próxima run |
| `ALREADY_UNLOCKED` | recompensa única que o perfil já tem | some; nada é concedido de novo |
| `DECK_FULL` | baralho de 12 cheio | abre substituir/recusar; **recusar deixa o item no mundo**; substituir consome |
| `NOT_IMPLEMENTED` | Tiro Duplo (sem habilidade ainda) | fica no mundo e o aviso diz "(em breve)" |
| `RESERVED` | Salsicha (M5) | registrada no perfil como **encontrada** (não usada), some; transformação **não** implementada |
| `CONFIG_ERROR` | sem recurso de carta, caminho não mapeado, tipo desconhecido | fica no mundo, aviso no log |

Chave de run de um pickup: `cena | item_id | nome do nó`. Assim `item_id` duplicado ou vazio nunca esconde outro item.

## 4. `item_id`
`tests/test_item_ids.gd` varre todas as `.tscn` (texto, somente leitura): id vazio, malformado ou duplicado na cena/no jogo. Achou **6 casos reais** (3 defeitos + o par duplicado visto dos dois lados + a chave do playground), todos em `KNOWN_VIOLATIONS`. **Corrigir exige o MCP do Godot** (regra 3), indisponível nesta sessão: são 3 edições de uma linha, sem mudar posição nem composição. A lista só pode encolher.

## 5. Medições (reais, em física do Godot)
| Item | Declarado | Medido |
|---|---|---|
| Eye | `speed = 32` | **32,0 px/s** |
| TriEye (antes e depois da correção) | `speed = 64` | **128,0 px/s** (2 × `move_and_slide()`); mantido em 128 pela correção |
| Dash: duração | 0,35 s | 0,367 s |
| Dash: próximo dash aceito | 0,35 + 1,0 = 1,35 s | **0,867 s** (recarga decrementada 2×/quadro) |

Proposta P-DASH (não aplicada): ver backlog. Recomendação: preservar o ritmo e tornar o número honesto (`dash_cooldown = 0,5`, 1 decremento).

## 6. Telemetria de playtest (somente desenvolvimento)
`RunTelemetry` observa, **nunca** altera o jogo. Ativa só em build de depuração **com janela** (`OS.is_debug_build()` e não *headless*: os testes automáticos nunca gravam registros); em exportação de produção está inerte (nenhum arquivo, nenhuma alocação). Sem rede. Um JSON por run em `user://telemetry/run_<id>_<data>.json`, gravado quando a run termina: **morte** (`cause = death`) ou quando uma **nova run começa** sem a anterior ter morrido (`cause = new_run_started`, é o caso de quem venceu o chefe e volta ao lobby; ainda não existe evento de vitória, M6).
Campos: duração; ordem das áreas; chaves; inimigos enfrentados/derrotados; dano recebido (**PV**) e por fonte; disparos; acertos; cartas usadas; mana gasta; mana recuperada naturalmente, **por abates** e **desperdiçada com a mana cheia** (MP); curas (PV); embaralhamentos; tempo em combate / fora de combate (combate = união de janelas de 5 s abertas por cada dano causado/recebido); causa da morte.
Limitação: o dano recebido é medido nos `HurtBox`; fontes sem `HurtBox` (se houver) não aparecem.

**Como fazer um playtest instrumentado:** 1) abra o jogo pelo editor (build de depuração); 2) jogue normalmente da jornada até morrer, ou até vencer e voltar ao lobby/começar outra run; 3) abra `%APPDATA%\Godot\app_userdata\O Misterio das Cartas\telemetry\` e envie o(s) `run_*.json`; 4) uma run por arquivo. Fechar o jogo no meio da run **não** grava.

## 7. Gate e validação deste lote
Ver o relatório final da conversa (testes gdUnit, `check.ps1`, simulador, cenários, gate). Itens que dependem de você: aprovar os baselines só se houver diferença visual (não há mudança gráfica neste lote), autorizar/fornecer o MCP para os `item_id`, decidir P-DASH.

## 8. Próximo lote recomendado
1. Corrigir os 3 `item_id` pelo MCP e esvaziar `KNOWN_VIOLATIONS`. 2. Decidir P-DASH. 3. Rodar 2–3 playtests instrumentados e **recalibrar o simulador** com o dano real. 4. Fase 4.3: coleção + escolha de até 12 cartas por jornada (UI funcional) sobre o perfil. 5. Só depois: economia de mana (O-1..O-3) e o HUD de esferas.

## 9. Consolidação (M4.1b, 2026-12-06)

**Dash corrigido (aprovado):** uma única atualização da recarga por quadro (`player.gd`) e `dash_cooldown = 0,5`. Medido de novo (`tests/test_dash_cooldown.gd`, quadros de física a 60 Hz):

| | antes (2 decrementos, `dash_cooldown = 1,0`) | depois (1 decremento, `dash_cooldown = 0,5`) |
|---|---|---|
| fim do dash | 0,367 s | 0,367 s |
| próximo dash aceito | 0,867 s | **0,883 s** (+1 quadro, 16,7 ms) |

A diferença de 1 quadro vem da ordem de comparação do contador (antes o 2º decremento zerava a recarga dentro do mesmo quadro); é imperceptível e está dentro da tolerância do teste (±20 ms). Efeito colateral documentado: com o jogador sofrendo dano (animação de *hit*) a recarga agora conta também (antes só o 1º decremento contava): a recarga termina até 0,5 s mais cedo nessa janela rara. O TriEye segue a 128 px/s (teste `test_enemy_speed.gd`).

**`item_id` das cenas — BLOQUEADO nesta sessão:** o servidor MCP `godot` está registrado no perfil `~/.claude.json`, mas esta sessão usa `CLAUDE_CONFIG_DIR=~/.claude-pres`, onde ele não existe (`claude mcp list` não o mostra). O editor e o listener (`127.0.0.1:6505`, `verify-auth.ps1` passou) estão ativos. Sem as ferramentas `mcp__godot__*` não há edição legítima das `.tscn` (regra 3); as 6 exceções continuam em `KNOWN_VIOLATIONS`.

**Backup do legado no início do jogo:** `Globals._ready` copia `inventory_data.tres` e `user_data.tres` para `user://legacy_backup/` uma única vez (antes só ocorria no primeiro uso do perfil). Teste: o hash dos originais não muda e as cópias são idênticas.

**Telemetria:** o relatório das últimas partidas sai com `.\tools\telemetry_report.ps1 -Last 5 -Today` (ou `-Since '2026-12-06 14:30'`; corridas com menos de 10 s são ignoradas por padrão, `-MinDuration`` (lê só leitura, escreve um JSON combinado sem usuário/máquina/caminhos). Os registros distinguem mana natural / por abates / desperdiçada, dano recebido por fonte (PV), disparos e acertos, tempo em combate e fora, cartas usadas, curas, shuffles, ordem das áreas e resultado (`cause`: `death` ou `new_run_started`). Não altera a gameplay: os 36 cenários do gate comparam estado exato com a telemetria ativa (debug + janela) e passaram, e `test_run_telemetry.gd` prova que os contadores de mana não mudam o comportamento.

**Import headless — verificação:** (a) numa cópia parcial (130 arquivos de cache) o helper completou o import: 6 894 arquivos, 3 476 `.import` (≈ 2 por recurso) e cache de classes presente, em 127 s, sem parar cedo; (b) sem o marcador no prazo devolve 124 (testado com 2 s); (c) **limitação:** o log do `--import` não imprime erro de parse de script (um `class_name` quebrado não aparece); esses erros são pegos como antes por G2 (`gdparse`) e G4/G3 (descoberta de testes do gdUnit, que falha com "Script errors were detected"). O helper não mudou isso.
