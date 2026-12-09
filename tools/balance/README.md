# tools/balance — simulador de balanceamento do M4 (M4.0b)

Ferramenta de **análise**, fora do jogo e fora das builds (a pasta `tools/` é excluída da exportação). Node.js ≥ 20, sem dependências externas.
Não depende do Godot headless (cujo `--import` não encerra neste ambiente, ver `docs/ai-dev-environment/technical-backlog.md`).

```powershell
node tools/balance/read_code.mjs        # [CÓDIGO] lê AbilityTuning, cenas de inimigos e jogador -> data/code_baseline.json
node tools/balance/extract_levels.mjs   # [CÓDIGO] lê as 5 cenas (somente leitura) -> data/levels.json
node --test tools/balance/sim.test.mjs  # 9 testes: deriva dos dados, carry de dano, determinismo, mana, idempotência, limites
node tools/balance/run_m4_0b.mjs        # todos os comparativos -> docs/demo-1.0/m4-balance-progression/simulation-m4-0b.md (~4 min)
node tools/balance/run_m4_0b.mjs --quick  # mesma coisa com poucas sementes, imprime no terminal (não grava o doc)
```

| Arquivo | Conteúdo | Tipo de número |
|---|---|---|
| `lib/tscn.mjs` | leitor de `.tscn`/`.tres` **somente leitura** | — |
| `read_code.mjs`, `extract_levels.mjs` | extraem valores e conteúdo reais | **CÓDIGO** |
| `data/m4_hypotheses.mjs` | cartas, economia, Vidinha, upgrades, distribuição, perfis **em teste** | HIPÓTESE |
| `lib/sim.mjs` | combate por passos de 0,05 s com semente; `ASSUMPTIONS` lista cada premissa do modelo com o motivo | MODELO |
| `lib/run.mjs` | partida inteira e sequência de partidas com perfil permanente | MODELO |
| `run_m4_0b.mjs` | experimentos e relatório | ANALÍTICO / SIMULADO |

Regras:
* **Reprodutível:** mesmas entradas e sementes ⇒ relatório byte a byte igual (verificado com duas execuções completas e `cmp`).
* **Deriva:** se o jogo mudar (tuning, cenas), `sim.test.mjs` falha até rodar de novo os dois extratores.
* Simulação **não é medição**: o relatório separa CÓDIGO / ANALÍTICO / SIMULADO; as premissas de dano recebido serão substituídas pela telemetria de playtest (fase 4.1).
* Para testar uma nova hipótese: editar `data/m4_hypotheses.mjs` (ou uma premissa em `lib/sim.mjs`), rodar e comparar o diff do relatório.

## Sprint 06 — simulador do catálogo (economia atual) e snapshot histórico

| Arquivo | Conteúdo |
|---|---|
| `..\export-catalog.ps1` + `..\export_catalog.gd` | o Godot lê `cards/defs/*.tres` e grava `data/catalog.json` (cartas + economia de mana). **Sem regex sobre constantes.** |
| `lib/catalog_sim.mjs` | simulação por eventos, determinística: capacidade 3–10, regeneração contínua, custo inteiro, recarga, usos, entregas (projétil simples/múltiplo, sequencial, meteoro, área) e grupos |
| `run_catalog.mjs` | gera `docs/demo-1.0/v22-integration/simulation-catalog.md` (dano por unidade de mana, DPS sustentado, tempo médio entre casts, potencial em grupo, dependência da capacidade, eficiência por taxa) |
| `catalog_sim.test.mjs` | 8 testes (fórmulas, capacidade, regeneração, usos, determinismo) |
| `data/legacy/code_baseline_m4_5.json` | **snapshot versionado** do código no M4.5 (economia de 30 MP): `read_code.mjs` agora devolve esse arquivo, então `run_m4_0b` / `run_m4_5` / `run_earth_spikes` continuam reproduzíveis |

```powershell
.\tools\export-catalog.ps1                 # depois de mudar qualquer carta
node tools/balance/run_catalog.mjs          # relatório (use --experimental para incluir as cartas demo)
node --test tools/balance/catalog_sim.test.mjs
```
O simulador descreve as cartas atuais; **não rebalanceia** nada.
