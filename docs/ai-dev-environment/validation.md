# Validação proporcional ao risco (protocolo V2.2, 2026-12-08)

Decisão da direção: jogo indie, rigor proporcional ao risco. Orquestrador: `tools\validate.ps1` (reutiliza `check.ps1`,
`run_tests.ps1`, `visual\run_suite.ps1`, `gate.ps1`). Resumo normativo no `CLAUDE.md`.

```powershell
.\tools\validate.ps1                       # Quick: arquivos modificados -> check -> testes relacionados -> erros do motor
.\tools\validate.ps1 -BaseRef <ref>        # idem, incluindo o que foi commitado desde <ref>
.\tools\validate.ps1 -Tests tests/test_x.gd  # força suítes específicas
.\tools\validate.ps1 -Mode Integration     # + cenários relacionados (coverage.json) + integridade da árvore
.\tools\validate.ps1 -Mode Full -BaseRef <ref> -AllowedPaths "<globs>"   # marcos: gate completo (suíte inteira, G1-G8, visual)
```

## Como decide
- **Arquivos**: `git status` (+ `git diff <BaseRef>..HEAD`); ignora `.import`/`.uid`.
- **Testes relacionados**: os `tests/test_*.gd` alterados + os que citam o nome do arquivo ou o `class_name` de um script alterado.
  Todos rodam **numa única sessão do Godot** (`run_tests.ps1 -Path a,b,c`): uma cópia do projeto, uma importação.
- **Contagem esperada**: soma dos `func test_` das suítes escolhidas; se o gdUnit executar outro número, é falha de
  **infraestrutura** (suíte que não carregou), não aprovação.
- **Códigos de saída**: 0 ok · 1 falha funcional · 2 infraestrutura (timeout, sem resumo, contagem divergente) · 3 trava
  (outra validação usando o testbed; arquivo `validate.lock` com o PID).
- Passos não executados saem como `NOT RUN`/`SKIP`, nunca como aprovados. Relatório: tela + `<TOOLS>\validate-last.txt`.
- Não altera código de produção; só lê o repositório e escreve no testbed/`<TOOLS>`.

## Limites conhecidos / melhorias futuras
- O Quick leva ~1-4 min quando a seleção é grande (um script central como `player.gd` ou `ability_tuning.gd` é citado por dezenas de
  suítes); a meta de 60 s vale para alterações pequenas. Melhorias: mapa explícito arquivo -> suítes, cache de importação do testbed
  (hoje `run_tests.ps1` espelha o projeto com `robocopy /MIR` e reimporta a cada chamada), execução paralela em testbeds separados.
- Integration usa os cenários de `coverage.json` da regra do arquivo (`player/**` mapeia ~30 cenários): para uma única habilidade,
  rode `run_suite.ps1 -Only ...` com os cenários dela.
- Mutação: **manual**, escolhida por criticidade (dano, custo, validade de alvo, limpeza), em worktree descartável, **uma execução por
  vez**; nunca por sprint inteira. Uma suíte de mutação só vale se a suíte sem mutação passar na mesma sessão.
- Armadilhas já vistas (registradas para não repetir): execuções concorrentes no mesmo testbed; testes que esperam um número fixo de
  quadros de física (use sondagem até a condição); estado estático deixado por outra suíte (`CardAim.deterministic_input`).
