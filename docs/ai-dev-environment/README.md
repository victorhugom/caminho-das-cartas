# Ambiente de desenvolvimento assistido por IA — O Mistério das Cartas

Atualizado em 2026-12-02 (etapa 4). Estado real; evidências nos documentos ligados.

> **Convenção de caminhos.** Nada específico desta máquina é versionado. `<PROJETO>` = raiz do repositório; `<TOOLS>` = pasta de
> trabalho fora do repositório (testbed, execuções, evidências; padrão `%LOCALAPPDATA%\omdc-dev`, configurável em
> `tools\local.config.ps1` — modelo em `tools\local.config.example.ps1` — ou pela variável `OMDC_TOOLS`); `<BACKUPS>` = pasta
> de backups escolhida pelo usuário; `<GODOT_EXE>` = executável do Godot (autodetectado; `OMDC_GODOT` para forçar).
> O servidor MCP pinado e os scripts de ativação do token vivem em `<TOOLS>\godot-mcp\` (fora do repositório).

## Estado em uma tela

| Item | Estado | Evidência |
|---|---|---|
| Editor aberto só em `127.0.0.1:6505` | ✅ **ativo e verificado** (`netstat`: único listener `127.0.0.1:6505`; 0 em `0.0.0.0`/`[::]`) | [mcp-auth.md](mcp-auth.md) |
| Autenticação MCP (HMAC mútuo) | ✅ **ativada** no editor real; cliente legítimo autentica; sem autenticar (com `Origin` hostil) e token errado são rejeitados (4401) | [mcp-auth.md](mcp-auth.md) |
| `Origin` | ❌ não validável em GDScript (provado); mitigado pela autenticação obrigatória | [mcp-auth.md](mcp-auth.md) |
| MCP persistente, sem duplicata | ✅ servidor `godot` (usuário) = build com auth. ⚠️ 2 processos `node` do plugin antigo pertencem a sessões vivas; **não** foram encerrados | [mcp-and-dependencies.md](mcp-and-dependencies.md) |
| Defeito A — tocar no joystick atacava | ✅ corrigido (filtro do mouse emulado; emulação **mantida**) | [joystick-validation.md](joystick-validation.md) |
| Defeito B — `HealthBar` com `max_health` ≠ 9 | ✅ corrigido (+ coração desatualizado em PV múltiplo de 3 e vida inicial) | [health-bar-validation.md](health-bar-validation.md) |
| Testes automatizados (gdUnit4) | ✅ **44/44** (0 erros, 0 falhas, 0 órfãos) | [test-results.md](test-results.md) |
| Cenários visuais | 12 cenários; 8 passam estritos; ⏳ **4 baselines com diferença esperada + 3 cenários novos aguardam sua aprovação** | [test-results.md](test-results.md) |
| Gates | G1–G4, G7, G8 PASS; **G5/G6 reprovam de propósito** até a aprovação dos baselines | [quality-gates.md](quality-gates.md) |
| Migração 4.7 | ⛔ não consolidada; commits propostos e validados; **nada commitado** | [git-consolidation.md](git-consolidation.md) |
| Credenciais / caminhos pessoais no que seria versionado | ✅ 0 (token real ausente de 5.509 arquivos e do `HEAD`; caminhos removidos) | [git-consolidation.md](git-consolidation.md) |
| Dev fora das builds | ✅ 0 arquivos de desenvolvimento no pacote; pacote inicia | [quality-gates.md](quality-gates.md) |
| Teste do joystick em aparelho físico | ❌ pendente (só simulado) | [joystick-validation.md](joystick-validation.md) |

## Ações suas pendentes

1. **Revisar e aprovar os baselines** (diferenças esperadas na folha de revisão; comandos em [test-results.md](test-results.md)).
2. **Decidir a consolidação** (7 commits propostos, 1 opcional) e alinhar o Godot 4.7 com o dono do remoto.
3. Testar o joystick em um celular (checklist em [joystick-validation.md](joystick-validation.md)).

## Fluxo de trabalho (resumo; detalhes no `CLAUDE.md`)

```powershell
.\tools\gate.ps1 -Snapshot                              # antes da tarefa
# ... implementar com superpowers (brainstorming → plano → TDD: teste/cenário que falha primeiro) ...
.\tools\check.ps1 ; .\tools\run_tests.ps1               # laço interno rápido
.\tools\visual\run_suite.ps1 -Only lobby_walk           # cenários da mecânica afetada
.\tools\gate.ps1 -AllowedPaths "player/**","tests/**","docs/**"   # critério de pronto (exit 0)
```

## Índice

- [architecture-and-versions.md](architecture-and-versions.md) — arquitetura, versões, dependências
- [visual-validation.md](visual-validation.md) — infraestrutura visual/comportamental (uso, limites, cenários, asserções `expect`)
- [quality-gates.md](quality-gates.md) — critérios de conclusão, build limpa
- [joystick-validation.md](joystick-validation.md) — `CardGameVirtualJoystick` e o defeito A
- [health-bar-validation.md](health-bar-validation.md) — defeito B
- [godot-mcp-local.md](godot-mcp-local.md) — **MCP local reproduzível**: instalação, versão pinada, hashes, recuperação
- [mcp-auth.md](mcp-auth.md) — autenticação, evidências e rollback
- [technical-backlog.md](technical-backlog.md) — problemas conhecidos classificados (gravidade, impacto, prioridade)
- [mcp-and-dependencies.md](mcp-and-dependencies.md) — persistência do MCP, npm audit
- [git-consolidation.md](git-consolidation.md) — 18 × 136, o que versionar, varredura de dados sensíveis, commits
- [migration-4.7-audit.md](migration-4.7-audit.md) — auditoria dos 18 arquivos originais
- [changelog-and-evidence.md](changelog-and-evidence.md) — tudo que mudou
- [test-results.md](test-results.md) — testes e resultados (aprovados e reprovados)
- [recovery.md](recovery.md) — backups e recuperação
- [limitations-and-pending.md](limitations-and-pending.md) — limitações, riscos, pendências
- [phase2-visual-validation-plan.md](phase2-visual-validation-plan.md) — registro histórico dos experimentos
