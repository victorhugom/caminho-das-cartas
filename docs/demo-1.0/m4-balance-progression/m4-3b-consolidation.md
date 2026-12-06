# M4.3b — consolidação da coleção permanente (entregue; aguarda aprovação visual)

Preserva `16d0e9f`, `56f8f67`, `59a94cd`. Nenhum número de balanceamento mudou; nada do M5.

## 1. Painel dos quatro baselines
`D:\Dev\Gamedev\_tools\omdc-review\m4-3b\index.html` (baseline × atual × diferença; as duas telas novas só "atual"). Nada foi aprovado.
- `deck_fan_screen` e `drag_real_mouse`: a única diferença é o botão de depuração **"Modo:"** (mantido, como pedido). As 4 capturas do ritual de `drag_real_mouse` são IDÊNTICAS.
- `collection_panel` e `ritual_send_to_collection`: cenários novos (estado exato passa); o primeiro agora mostra o marcador **NOVA**.
- Aprovar (decisão sua): `run_suite.ps1 -Only collection_panel,ritual_send_to_collection,deck_fan_screen,drag_real_mouse -Approve`.

## 2. `landing_to_lobby` — causa e correção
Causa: o snapshot `loading` era tirado no quadro absoluto 35, mas o carregamento é assíncrono: com cache quente (ou sob carga) o lobby já está pronto antes do quadro 35, e a captura mostrava a cena errada (estado e imagem diferentes).
Correção (sem tolerância nova, sem ignorar): o driver ganhou **snapshots por evento** (`"when_scene": <cena>, "frames_after": n`): a captura sai n quadros depois que a cena aparece, em qualquer quadro absoluto. `loading` = 3 quadros após a tela de carregamento. Passou 3/3 isolado contra o **baseline existente** (sem reaprovar) e no gate (ver §8).

## 3. Classes de recompensa (revisão da regra de pontos vazios) — D-106
| Classe | Exemplo | Ponto no mundo | Permanente |
|---|---|---|---|
| **Recorrente por run** | chaves, cartas comuns de tiro/skill | volta em TODA run (estado só da run) | — |
| **Desbloqueio permanente de carta** | 1ª coleta de Fogo | o mesmo ponto recorrente; a 1ª coleta desbloqueia | `collection` (1 cópia, idempotente) |
| **Upgrade permanente único** | Vitalidade (futuro) | **único**: esvazia depois de encontrado | `found` → `consumed`; consumida nunca concede de novo |
| **Habilidade única** | Salsicha (M5) | **único** | idem upgrades |

Implementado: o ponto de uma carta **comum** não esvazia mais (revertia a regra do M4.3 que o tratava como único). Coletar de novo só põe a carta no deck da run; o desbloqueio nunca duplica (limite de cópias da coleção, não o ponto). `claimed_spots` segue registrando "onde foi achada". Cartas de uso único (Salsicha, upgrades) mantêm ponto único; já consumida/encontrada não concede de novo (testes).
Testes: `test_collection` (ponto recorrente), `test_profile_rewards` (idempotência, consumida não concede), `test_pickups` (Salsicha única).

### Proposta: recompensa alternativa para pontos de conquista já usados (NÃO implementada)
Problema: se cada upgrade/habilidade esvazia seu ponto, as dungeons ficam vazias com o tempo. Opções (sem alterar a distribuição atual):
- **A. Eco do ponto (recomendada):** o ponto usado passa a dar, só na run, uma **esfera de mana** (+10 MP, uma vez) — ligada à economia de mana e à esfera do HUD futuro; sem poder permanente, sem farm. Cura/mana cheia isolada é fraca (a auditoria mostrou cura/mana já quase ilimitadas fora do combate).
- **B. Carta comum recorrente da área:** o ponto passa a oferecer a carta do elemento da área (já recorrente); reforça exploração mas encolhe o valor do ponto.
- **C. Marco de conquista:** o ponto vira um objeto de lore/relíquia sem efeito de jogo (só registro); barato, mas não incentiva passar por lá.
- **D. Chave extra da run:** adia o problema para o design de portas.
Decisão aberta **O-11**: A (recomendada), B, C ou mistura. A distribuição dos pontos não foi tocada.

## 4. Aviso de carta nova
`PlayerProfile.examined` (persistido; perfis anteriores ao marcador não têm "novas"). Carta recém-desbloqueada: botão **"Coleção (n) ● k nova(s)"** e etiqueta **NOVA** na carta, até examiná-la (tooltip por passar o mouse ou clicar), então some para sempre, salvo na hora. A Básica nasce examinada. Sem mudança artística além da etiqueta e do texto.

## 5. Playtest instrumentado com perfil seguro
`.\tools\playtest.ps1` (coleção real, perfil **isolado** em `user://profiles/playtest/`):
- `-Fresh`: **move** os arquivos do slot para `profiles\_archive\<slot>-<data>` (nunca apaga) e começa do zero;
- `-Slot <nome>`: outro slot; `-Main`: usa o perfil real (progresso real); `-DryRun`: só mostra.
O perfil real (`profile.json`, `.bak`) e `legacy_backup` nunca são lidos/escritos nem movidos em modo slot. Equivalente manual: `OMDC_PROFILE=<nome>` + `OMDC_START_MODE=real`, ou `-- --real-collection --profile=<nome>`. Telemetria marca `start_mode`, `profile_state` e `profile_slot`.
Relatório: `.\tools\telemetry_report.ps1 -Today -StartMode real_collection -ProfileState new`.

## 6. Mais
- `landing_to_lobby`, aviso de carta nova, slots e recompensas recorrentes têm testes (339 gdUnit4 no total).
- Plano do lote 1 de upgrades: `upgrades-batch1-plan.md`. Aposentadoria do legado: `legacy-retirement-plan.md`.
