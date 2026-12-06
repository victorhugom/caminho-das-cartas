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
