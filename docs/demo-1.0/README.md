# Demo 1.0 — Mundo do Vazio (documentação de produção) · Roadmap V2.2

Documentação de **produto** (o que o jogo deve ser e como provamos). Ferramental, gates, MCP e recuperação **não** se repetem aqui:
ficam em [`../ai-dev-environment/`](../ai-dev-environment/README.md). Defeitos técnicos conhecidos: [`technical-backlog.md`](../ai-dev-environment/technical-backlog.md).

| Arquivo / pasta | Marco V2.2 | Conteúdo | Estado |
|---|---|---|---|
| [roadmap.md](roadmap.md) | todos | marcos, correspondência com a V2.1, dependências, backlog, riscos, critérios de aceite, governança, branches | **vigente (V2.2)** |
| [decisions.md](decisions.md) | todos | decisões e hipóteses (D-00..D-53); as superadas ficam marcadas, não apagadas | vivo |
| [m1-combat-2.0/](m1-combat-2.0/) | M1 | plano, refinamento, polimento final, **closure.md** (G5/G6, baselines, `.uid`), roteiros de playtest, evidências | combate aprovado; aguarda baselines, merge e tag (closure.md §13) |
| [m2-chromatic-adaptation/strategy.md](m2-chromatic-adaptation/strategy.md) | M2 | estratégia de palette swap | executada; ver `void-world.md` e `color-map.md` (aguarda aprovação final) |
| [m3-cards-mana-inventory/spec.md](m3-cards-mana-inventory/spec.md) | M3 | cartas-habilidade, mana, cooldown, inventário, tiragem de tarô | proposta |
| [m4-balance-progression/spec.md](m4-balance-progression/spec.md) | M4 | valores experimentais e análise da economia | hipóteses |
| [m4-balance-progression/plan.md](m4-balance-progression/plan.md) | M4 | **plano de implementação** — ordem oficial revisada na §0 (metaprogressão) | plano revisado (D-98) |
| [m4-balance-progression/audit-m4-0.md](m4-balance-progression/audit-m4-0.md) | M4.0 | **auditoria** de cartas, inimigos, recursos e economia | entregue |
| [m4-balance-progression/proposal-m4.md](m4-balance-progression/proposal-m4.md) | M4 | **proposta inicial** de game design (tabelas atual → proposto) | substituída em parte pela D-98 |
| [m4-balance-progression/metaprogression.md](m4-balance-progression/metaprogression.md) | M4 | **perfil permanente**, coleção/deck/mão, catálogo de upgrades, distribuição, HUD de esferas, artes | proposta |
| [m4-balance-progression/report-m4-0b.md](m4-balance-progression/report-m4-0b.md) | M4.0b | **relatório do simulador**: comparativos, recomendações, decisões abertas, 1º lote | entregue |
| [m4-balance-progression/simulation-m4-0b.md](m4-balance-progression/simulation-m4-0b.md) | M4.0b | resultados **gerados** por `tools/balance/run_m4_0b.mjs` | gerado |
| [m5-monster-transformation/spec.md](m5-monster-transformation/spec.md) | M5 | ultimate de transformação | proposta |
| [m6-level-design-narrative/](m6-level-design-narrative/) | M6 | `scope.md` + `content-audit.md` (auditoria do Vazio) | proposta |
| [m7-score-ranking/spec.md](m7-score-ranking/spec.md) | M7 | pontuação e ranking global | proposta |
| [m8-polish-release/scope.md](m8-polish-release/scope.md) | M8 | polimento e publicação (itch.io) | proposta |
| [archive/](archive/) | — | roadmap V2.1 e spec do Card System V2.1, **superados** (com aviso no topo) | histórico |

Regras deste diretório: um documento por assunto; decisão só em `decisions.md` (os demais apontam para o ID); resultado comprovado ≠ proposta ≠ hipótese
(marcar `PROPOSTA`/`HIPÓTESE`/`IMPLEMENTADO`/`VALIDADO`); nada em `archive/` é especificação ativa; imagens pesadas fora do Git até decidirmos LFS.

- M3 (em andamento): [primeira entrega](m3-cards-mana-inventory/first-delivery.md) · [regras de deck](m3-cards-mana-inventory/deck-rules.md) · [fechamento técnico](m3-cards-mana-inventory/closure-first-delivery.md) · [estado da run](m3-cards-mana-inventory/run-state.md) · [roteiro de playtest](m3-cards-mana-inventory/playtest-m3.md) · [revisão: cartas originais](m3-cards-mana-inventory/revision-original-cards.md) · [refinamento final](m3-cards-mana-inventory/final-refinement.md) · [encerramento](m3-cards-mana-inventory/closeout.md)
