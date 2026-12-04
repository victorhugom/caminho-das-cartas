# Preparação para consolidação no Git (nada foi commitado nem enviado)

`tools\git_groups.ps1 -OutDir <pasta>` (somente leitura) gera as listas e patches citados aqui. `HEAD` continua `f71389d`;
`refs/backup/pre-fase0` e os backups estão preservados.

## 1. Por que "18" e "136" são números diferentes

Contam **coisas diferentes**:

* **18 arquivos auditados** = arquivos **já versionados e modificados** (`git diff`): 17 `.tres/.tscn` + `project.godot`. É a
  auditoria de *conteúdo* (o que o Godot 4.7 reescreveu dentro de arquivos existentes).
* **136 (classificação anterior)** = esses 18 **mais os ~117 arquivos novos, não rastreados, que o Godot 4.7 gerou sozinho** para a
  mesma migração: um `*.gd.uid`/`*.gdshader.uid` para cada script/shader (o Godot ≥ 4.4 recomenda versioná-los) e 1 `.import`.
  Eles não "mudam" nada que já existisse; por isso a auditoria de conteúdo não os lista.
* **Composição atual do commit de migração (exata): 130 caminhos + 2 hunks de `project.godot`** =
  18 `.tres/.tscn` reserializados (os 17 originais + `levels/lobby.tscn`, que o editor reserializou ao ser reaberto: 49 linhas
  só de `unique_id`/UIDs, **0 diferença de conteúdo**) · 60 `.uid` de scripts/shaders do jogo · 51 `.uid` de addons de terceiros
  (`shaker`, `virtual_joystick`, `safe_resource_loader`) · 1 `.import`.
  O total difere de 136 porque os `.uid` do gdUnit4 (236) e dos nossos testes (5) agora pertencem ao commit de ferramental, e o
  `.uid` do addon `godot_mcp` não é mais versionado (o addon é infraestrutura local e fica no `.gitignore`).

Nenhuma alteração **humana** foi encontrada nos 18 (auditoria da etapa 2: tudo reserialização).

## 2. O que versionar e o que não

| Categoria | Arquivos | Decisão |
|---|---|---|
| Reserialização do Godot (`.tres/.tscn`, `project.godot`) | 18 + 2 hunks | **Versionar** (commit 1) — formato de mão única 4.3→4.7 |
| `*.uid` do jogo e de addons de terceiros, `.import` novo | 112 | **Versionar** (commit 1) — recomendação oficial; mantêm UIDs estáveis |
| gdUnit4 v6.2.3 (fonte + `.uid` + `.import`) | 516 | **Versionar, commit próprio** — dependência de desenvolvimento *vendored* (como os outros addons); pinada por hash (`addon.SHA256SUMS`, fora do repo). Alternativa: não versionar e documentar a instalação |
| Nosso código: `tests/`, `tools/`, `docs/`, `CLAUDE.md`, `.gdlintrc`, `.gitignore` | ~60 | **Versionar** (commit 2) |
| 3 correções de código + seus testes/cenários | 8 + 7 + 6 | **Versionar** (commits 3–5) |
| Baselines visuais (27 PNG + 9 JSON) | 37 | **Versionar só após sua revisão** (commit 6); ~8 MB — considerar Git LFS (3.7.1 instalado; exige `.gitattributes`) |
| `addons/godot_mcp` (ponte de controle do editor) | 35 | **NÃO versionar** (decisão): infraestrutura **local**, no `.gitignore`; reproduzida por `tools/mcp/setup.ps1` (upstream pinado + patches + hashes; ver [godot-mcp-local.md](godot-mcp-local.md)). Só o hunk de `project.godot` que o habilita permanece como alteração local não commitada |
| **Dependências/artefatos NÃO versionados** | | |
| `.godot/` | — | já ignorado (cache do editor) |
| `export_presets.cfg` | — | já ignorado (local; contém o `exclude_filter` que mantém dev fora das builds) |
| `tools/local.config.ps1` | — | **ignorado** (caminhos desta máquina) — modelo versionado: `tools/local.config.example.ps1` |
| `.claude/settings.local.json` | — | **ignorado** (preferências pessoais de plugins) |
| `tests/visual/baselines/*.png.import` (27) | removidos | artefato gerado pelo editor; evitado por `tests/visual/baselines/.gdignore` |
| `_tools/*` (testbed, runs, export, gate), backups, servidor MCP pinado, token | fora do repo | nunca entram |
| `*.tmp` já versionados (14) | — | **fora do escopo** (dívida antiga); não foram tocados |

## 3. Credenciais e dados pessoais (verificado)

Varredura de **todos** os arquivos candidatos a commit (texto, exceto gdUnit4/binários): nome de usuário, e-mail, domínio de
rede, pastas de perfil do usuário e de dados de aplicativos, URLs de sessão, palavras de segredo e cadeias hex de 64 caracteres.

| Resultado | Evidência |
|---|---|
| **Token do MCP** ausente | busca literal do valor real em **5.509 arquivos** do projeto e no `HEAD`: 0 ocorrências (o valor nunca é impresso) |
| Nome de usuário, e-mail, domínio, sessão, segredos | 0 ocorrências |
| Cadeias hex de 64 | só vetores de teste **públicos** (`tests/test_mcp_auth.gd`, mesmo vetor do servidor) e hashes SHA-256 de quadros/arquivos |
| **Caminhos da máquina** (pastas de desenvolvimento e da biblioteca Steam desta máquina) | estavam em 14 arquivos → **removidos**: scripts leem `tools/lib/config.ps1` (variável `OMDC_GODOT`/`OMDC_TOOLS` → `tools/local.config.ps1` ignorado → autodetecção Steam/PATH → `%LOCALAPPDATA%\omdc-dev`); documentos usam marcadores `<TOOLS>`, `<BACKUPS>`, `<PROJETO>`, `<GODOT_EXE>`. Releitura: 0 ocorrências |

Observação: o repositório `origin` é de outro usuário; os commits levarão o autor configurado no seu Git (revise
`git config user.name/email` antes de commitar).

## 4. Proposta de commits (independentes, reversíveis)

Ordem recomendada; cada item pode ser revertido com `git revert <hash>` sem afetar os demais (exceto a dependência indicada).
Os hunks de `player/player.gd` e `project.godot` são separados por patch (testados: aplicam em um `HEAD` limpo e reproduzem
exatamente os arquivos atuais; aplicar só o patch A não traz a correção B, e só a migração não habilita o `godot_mcp`; o hunk que o habilita fica local).

| # | Mensagem sugerida | Conteúdo | Observação |
|---|---|---|---|
| 1 | `chore: migrate project to Godot 4.7.2 (engine reserialization + uid files)` | 130 caminhos + 2 hunks de `project.godot` | **mão única**; combinar com o dono do remoto antes de qualquer push |
| 2 | `chore(dev): add gdUnit4 6.2.3, tests, visual scenario runner, quality gates, MCP reproducible setup, docs` | ~577 arquivos (516 são gdUnit4) | base das fases seguintes (testes e runner); inclui `tools/mcp/` (patches, lockfile, setup, verify), `tools/apply_export_filters.ps1`, `docs/` |
| 3 | `fix: rename virtual joystick class for Godot 4.7 (VirtualJoystick -> CardGameVirtualJoystick)` | 8 | depende do 2 (teste) |
| 4 | `fix: touching the virtual joystick no longer triggers an attack` | 6 paths + hunk A | mantém `emulate_mouse_from_touch` ligado |
| 5 | `fix: HealthBar respects max_health; player starts at full health` | 5 paths + hunk B | |
| 6 | `test(visual): add reviewed visual baselines` | 37 | **só após você aprovar** (`run_suite -Approve`) |
| 7 | *(não é commit)* hunk local de `project.godot` que habilita o `godot_mcp` | 1 hunk | permanece não commitado; `addons/godot_mcp` está ignorado |

Como preparar cada commit (exemplo; **não executado**):

```powershell
git checkout -b chore/godot-4.7-migration                         # branch dedicada
git add --pathspec-from-file=<PLANO>\1_migration.paths.txt
git apply --cached <PLANO>\1_migration.project_godot.1.patch ; git apply --cached <PLANO>\1_migration.project_godot.2.patch
git commit -m "chore: migrate project to Godot 4.7.2 (engine reserialization + uid files)"
# ... idem para 2..5 (4 e 5 usam também o patch de player/player.gd) ...
```
Validação sugerida por commit: `tools\run_tests.ps1` (≥ 44 casos) após o 2; `tools\visual\run_suite.ps1` após 3–5; `tools\gate.ps1`
no final. Não há dependência circular: 1 é independente; 3–5 só precisam do 2 para seus testes; 6 depende de 3–5.

## 5. Riscos desta consolidação

1. O commit 1 muda o formato dos arquivos (quem usa 4.3 não abre corretamente; **não testado em 4.3**).
2. O commit 2 é grande (24 mil linhas de terceiros); discuta vendoring × instalação documentada.
3. Os baselines (commit 6) valem para esta GPU; em outra máquina os cenários usam SSIM + estado exato.
4. Se `export_presets.cfg` for recriado em outra máquina, o `exclude_filter` precisa ser reaplicado (o gate G7 detecta).

## 6. Dependências entre commits e validação da sequência

* Os commits 3–5 trazem **seus próprios testes** (gdUnit e cenários com `expect`, que **não dependem de baseline**); precisam do commit 2 (gdUnit4 + runner).
* Os baselines visuais só existem a partir do commit 6: até lá `run_suite.ps1` mostra `NO-BASELINE` (esperado, não é falha oculta) e a suíte completa só fica verde no commit 6.
* `addons/godot_mcp` e `tools/mcp/tests/test_mcp_auth.gd` não entram em `tests/`: o jogo não depende do addon local em nenhum commit.
* A validação da sequência (reprodução numa cópia descartável do repositório, com testes por commit) está em [test-results.md](test-results.md).
