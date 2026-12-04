# Alterações realizadas e evidências

## Esclarecimento: "280 linhas" × "280 itens"

O relatório da etapa anterior dizia "ADDED 280". Eram **280 arquivos** (itens), **não** linhas. Discriminação:

| Categoria | Arquivos | Linhas | Natureza |
|---|---|---|---|
| **Dependência de terceiros**: `addons/gdUnit4/` (v6.2.3, cópia fiel e auditada) | **272** | 24.892 (236 `.gd` = 21.213) | não é código nosso; hashes em `_tools/gdunit4-v6.2.3/addon.SHA256SUMS` |
| **Código/configuração próprios** naquele momento | **8** | ~330 | `tests/` (3: `support/file_scan.gd`, `test_project_integrity.gd`, `test_data_resources.gd`), `tools/` (2: `check.ps1`, `run_tests.ps1`), `.gdlintrc`, `CLAUDE.md`, `.claude/settings.local.json` (local, não versionável) |
| Total | **280** | | (+ 9 arquivos de `docs/`, criados depois e fora dessa contagem) |

Hoje, o **código próprio** (sem terceiros, sem baselines) é: testes gdUnit4 5 arquivos/390 linhas · `scenario_driver.gd`
400 linhas · `tools/` 11 arquivos/811 linhas (ps1+mjs) · cenários+baselines JSON 20 arquivos/1.223 linhas · `CLAUDE.md`+`.gdlintrc`
96 linhas · docs 433+ linhas. Os baselines são 36 arquivos (27 PNG + 9 JSON, ~7,8 MB).
Fora do repositório: servidor MCP pinado (`_tools/godot-mcp`), scripts de ativação/verificação, testbed, runs, backups.

## Alterações desta etapa (etapa 3)

### Código do jogo — única mudança (autorizada): compatibilidade do joystick

| Arquivo | Mudança |
|---|---|
| `addons/virtual_joystick/virtual_joystick.gd` | `class_name VirtualJoystick` → `CardGameVirtualJoystick` (+ comentário) |
| `gui/hud.gd` | tipo da variável `virtual_joystick` (1 linha) |
| `addons/virtual_joystick/test/player.gd` | 2 tipos `@export` (demo do addon) |

Nenhum asset, cena (`.tscn`), recurso, mecânica ou `props/chair.tscn` foi alterado. `project.godot` **intocado** (idêntico ao do backup).

### Ferramental no repositório

| Arquivo(s) | Para quê |
|---|---|
| `addons/godot_mcp/mcp_auth.gd` (novo), `addons/godot_mcp/plugin.gd` (loopback; a versão com auth está **staged** fora do repo — ver mcp-auth.md) | autenticação |
| `tests/test_virtual_joystick.gd` (13), `tests/test_mcp_auth.gd` (5) | testes novos (total 30 com os 12 anteriores) |
| `tests/visual/scenario_driver.gd`, `scenarios/*.json` (9), `baselines/*` (9), `log_allowlist.json`, `coverage.json` | infraestrutura visual |
| `tools/visual/{run_scenario,run_suite,determinism}.ps1`, `{compare,summarize}.mjs` | executar, comparar, relatar |
| `tools/{gate,check,check_export,git_groups}.ps1`, `tools/check_export_pck.mjs` | gates, build limpa, plano de commits |
| `CLAUDE.md`, `docs/ai-dev-environment/*` | procedimentos reais |

### Fora do repositório

| O quê | Detalhe |
|---|---|
| `export_presets.cfg` (local, não versionado) | `exclude_filter` nos 3 presets (backup `_backups/export_presets.cfg.pre-excludefilter-20261202`) |
| `%LOCALAPPDATA%\godot-mcp\auth_token` | token real (64 hex, ACL só do usuário) |
| `_tools/godot-mcp/server-0.1.0-dd8d105-auth1` | servidor MCP com autenticação (16 testes novos; 806 passam) |
| `_tools/godot-mcp/scripts/` | `generate-token`, `activate-auth`, `verify-auth`, `verify_live.mjs`, `auth_e2e.mjs`, smoke tests |
| `_tools/godot-mcp/auth-dev/addon/` | `plugin.gd` + `mcp_auth.gd` finais (staged) e baseline loopback-only |
| `~/.claude.json` | servidor `godot` (escopo usuário) — **atualmente** o build sem auth (`…-deps1`), compatível com o editor aberto |
| `.git/info/exclude` | `.claude/settings.local.json` |
| `_tools/omdc-testbed`, `omdc-runs`, `omdc-export`, `omdc-gate`, `omdc-captures` | cópia de testes, execuções, PCKs, estado dos gates, capturas |

### Não feito / não tocado

Sem `git push`, `commit`, `reset`, descarte; backups preservados (`refs/backup/pre-fase0` e pastas `_backups`); sem
`npm audit fix --force`; sem skills de terceiros; sem serviços pagos. O editor do jogo **não** foi fechado nem reiniciado.
Outros projetos Godot (3) apenas lidos (para verificar interferência).

## Fases anteriores (resumo; detalhes no git/backup)

Backup verificado; patch de loopback no `plugin.gd`; MCP fixado com dependências atualizadas (30 → 8 vulnerabilidades);
auditoria dos 18 arquivos (0 alterações humanas); gdUnit4 6.2.3 + gdtoolkit 4.5.0; `CLAUDE.md`; 12 plugins desativados só no projeto.

---

# Etapa 4 (2026-12-02)

**Código do jogo (autorizado, pontual):** `utils/helper.gd` (+`is_touch_emulated_mouse`), `player/player.gd` (2 linhas: filtro do ataque; vida inicial cheia),
`player/sausage_monster.gd` (1 linha), `gui/healthBar/health_bar.gd` (corações `ceili`, clamp, redesenho completo, liberação de nós).
Nada de assets, cenas, mecânicas além dos dois defeitos, nem `project.godot` (não alterado por mim; o editor reserializou `levels/lobby.tscn` ao reabrir).

**Ferramental:** asserções `expect` e operador `mouse` no driver; `compare.mjs` (`assert`, `no_errors`, estrito por padrão); `run_suite.ps1` (asserções, recusa de
aprovação); `run_tests.ps1`/`gate.ps1` (resultado pelo log do gdUnit); `check.ps1` (cópia do HEAD sem BOM); `tools/lib/config.ps1` + `local.config.example.ps1`;
`git_groups.ps1` (commits, listas, patches por hunk); novos testes (`test_input_filters`, `test_health_bar`) e cenários (`touch_attack_inputs`, `health_save_max_low/high`);
`coverage.json` atualizado; `.gitignore` (+2 linhas); `tests/visual/baselines/.gdignore`.

**Segurança (fora do repo + addon):** `activate-auth.ps1` executado (addon `plugin.gd`/`mcp_auth.gd` com autenticação instalados; backup do anterior em `<BACKUPS>\godot_mcp-addon-pre-auth-*`);
MCP `godot` → build `…-auth1`; projeto reaberto no editor; verificado.

**Documentação:** novos `health-bar-validation.md`, `git-consolidation.md`; atualizados README, limitações, joystick, mcp-auth, gates, visual, testes, CLAUDE.md; caminhos da máquina trocados por marcadores.

**Não feito:** nenhum commit/push/reset; baselines **não** aprovados; processos `node` do plugin antigo **não** encerrados (vinculados a sessões vivas); `emulate_mouse_from_touch` mantido.
