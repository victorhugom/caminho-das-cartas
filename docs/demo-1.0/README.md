# Demo 1.0 — Mundo do Vazio (documentação de produção)

Documentação de **produto** (o que o jogo deve ser e como provamos). Ferramental, gates, MCP e recuperação **não** se repetem aqui:
ficam em [`../ai-dev-environment/`](../ai-dev-environment/README.md). Defeitos técnicos conhecidos: [`technical-backlog.md`](../ai-dev-environment/technical-backlog.md).

| Arquivo | Conteúdo | Quando nasce |
|---|---|---|
| [roadmap.md](roadmap.md) | marcos, dependências, backlog P0/P1/P2, estimativas, riscos, critérios de aceite, branches | agora |
| [decisions.md](decisions.md) | decisões de design/arte/narrativa: opções, recomendação, status | agora (vivo) |
| `m1-combat-2.0/plan.md` | plano de implementação do Combat 2.0 | agora |
| `m1-combat-2.0/evidence.md` | saídas, cenários, gravações, avaliação de sensação | ao concluir M1 |
| `m2-card-system-2.0/spec.md` | estado atual, regras, fluxo, migração, testes | agora |
| `m3-visual-identity/` | `asset-audit.md`, `palettes.md` (guia dos 5 mundos), `void-sample/` antes×depois | início do M3 |
| `m4-ui-ux/` | `wireframes.md`, `design-system.md` (tokens → `Theme` do Godot) | início do M4 |
| `m5-void-world/` | `content-audit.md`, `journey.md` (estrutura da jornada), `narrative-questions.md` | agora (auditoria) / M5 |
| `m6-demo/` | `playtest-plan.md`, `playtest-log.md`, `release-checklist.md` | M6 |

Regras deste diretório: um documento por assunto; decisão só em `decisions.md` (os demais apontam para o ID); resultado comprovado ≠ hipótese
(marcar `HIPÓTESE`); imagens pesadas fora do Git até decidirmos LFS.
