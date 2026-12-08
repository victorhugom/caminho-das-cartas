# Sprint 02 — Fogo V04 (meteoro): fechamento

Data: 2026-12-08 · Branch `demo/v22-earth-spikes` (sem push/merge) · Regra: [fire-meteor.md](fire-meteor.md) · Decisão: D-112.

## Estado: ENTREGUE PARA PLAYTEST (validação proporcional; auditoria completa adiada para o marco)

Durante a sprint a direção trocou a metodologia (rigor proporcional ao risco, `tools\validate.ps1`; ver
`docs/ai-dev-environment/validation.md`). A bateria exaustiva de 30 mutações foi **encerrada** a pedido.

## O que foi validado
| Item | Resultado |
|---|---|
| gdUnit do Fogo (`test_fire_meteor` 16, `test_fire_meteor_player` 10, `test_fire_playtest` 5) | PASS |
| `validate.ps1 -Mode Quick -BaseRef cb33717` (38 suítes relacionadas, 375 testes, uma sessão) | PASS 375/375, sem erros do motor |
| Cenários do Fogo (5): expectativas | atendidas (sem baseline: aguardam aprovação) |
| Cenários da Terra (4) | PASS contra as baselines aprovadas |
| `ability_mana_cooldown`, `ritual_draw_flow` | expectativas atendidas; diferem da baseline antiga **só** pela recarga do Fogo 0,5 → 0,9 s (intencional); baseline pendente |
| `ritual_draw_flow`: janela da expectativa "recarga do Fogo termina" | 84–100 → 110–125 (a recarga passou a 0,9 s; mesma tolerância; sem baseline tocada) |
| Pendentes herdados do M4.5 (`deck_fan_screen`, `drag_real_mouse`, `mana_orbs_hud`, `ritual_send_to_collection`) | inalterados, aguardam aprovação |
| `playtest.ps1 -Fresh -Fire -DryRun` | OK |

## Mutação: parcial, NÃO concluída
Resultados **válidos** (suítes estáveis, uma por vez, 2ª rodada): **F01–F17 = 16 mortas, 1 sobrevivente (F10)**.
- F10 ("o mesmo inimigo leva dano mais de uma vez"): sobrevive porque a consulta de área devolve cada hurt box uma única vez; é provavelmente
  um **mutante equivalente** (a guarda `_damaged` é redundante hoje). Fica para a auditoria do marco.
- **F18–F30 não executadas** (alcance mín./máx., recarga, custo, escala 1×, limpeza, prévia, anel vermelho, dano dobrado, queda lateral,
  arte sem girar, nó fora do ponto, contador de recusa): **adiadas para a auditoria de marco**. A 1ª rodada (anterior) deu 26/30 mortas, mas foi
  contaminada por um teste instável e por um script que lia a estatística errada; **não vale como evidência**. Arquivos:
  `evidence/mutation_fire_s02.json` (parcial), `mutation_fire_s02_run1.json` (1ª rodada, não confiável).
- Verificado após o encerramento: nenhum arquivo ficou mutado (worktree e árvore principal limpos; editor PID 10124 intacto).

## Correções de teste feitas no caminho (nenhum código de produção mudou para isso)
- `test_fire_meteor_player`: esperava 2 quadros de física para a parede existir (instável com a máquina carregada) → agora sonda até a parede
  estar no espaço físico; e fixa o cursor, porque outras suítes deixam `CardAim.deterministic_input` e posição de mouse para trás.

## Pendências (agrupadas para o marco)
Baselines (Fogo ×5 + `ability_mana_cooldown`, `ritual_draw_flow` e os 4 do M4.5 em aberto) · mutação F18–F30 e F10 · determinismo 3× dos cenários do
Fogo · som (ElevenLabs, etapa de áudio) · simulador não modela o meteoro · nova economia de mana (não implementada, por ordem).
