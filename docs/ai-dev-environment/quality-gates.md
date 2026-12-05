# Gates de qualidade — critério objetivo de "tarefa concluída"

`tools\gate.ps1` transforma a definição de pronto em verificação executável. "A cena carregou" ou "o processo saiu
com código 0" **nunca** aprovam uma mecânica: o G5 afirma **estado de jogo exato** e **ausência de erros novos**.

```powershell
.\tools\gate.ps1 -Snapshot                                   # ANTES da tarefa: registra o que já estava modificado
# ... trabalhar ...
.\tools\gate.ps1 -AllowedPaths "player/**","tests/**","docs/**"          # AO TERMINAR (exit 0 = concluído)
.\tools\gate.ps1 -AllowedPaths "player/**" -ScopeOnly                    # pré-checagem rápida do escopo
# opções: -StrictHash (pixels exatos) -Scenarios a,b (forçar) -SkipExport
```
Relatório: `<TOOLS>\omdc-gate\last-gate.md`. Critério da tarefa = **todos os gates aplicáveis PASS**.

| Gate | Critério solicitado | Como é verificado |
|---|---|---|
| G1 escopo | ausência de alterações fora do escopo | hash de cada arquivo sujo vs. snapshot; tudo mudado deve casar com `-AllowedPaths` (as 519 alterações pré-existentes não contam contra a tarefa) |
| G2 estático | lint dos arquivos alterados; parse | `gdparse` em todos; `gdlint`: scripts **novos** limpos, scripts **legados alterados não podem piorar** vs. `HEAD`; `gdformat` obrigatório só em arquivos novos |
| G3 testes | testes automatizados aprovados | gdUnit4 headless em cópia: `exit 0` **e** ≥ 1 caso executado (hoje 30) |
| G4 parse | ausência de novos erros de parse | varredura de `SCRIPT ERROR / Parse Error / Compile Error / Failed to load script` nos logs de import e de teste |
| G5 comportamento | validação funcional da mecânica; ausência de novos erros de execução | `tests/visual/coverage.json` mapeia arquivo→cenários; os cenários mapeados precisam passar: **estado exato**, snapshots por hash/SSIM, **sem erro novo no log**. Script de gameplay **sem** cenário mapeado ⇒ FAIL ("escreva o cenário antes") |
| G6 visual | evidências visuais em alterações gráficas | arquivos gráficos alterados (`.tscn .tres .gdshader .png .svg ...`) ⇒ suíte **completa** + relatórios HTML listados; mudança *intencional* exige revisão humana e `run_suite -Approve` |
| G7 build | dev/testes fora das builds | exporta um PCK da cópia com o `export_presets.cfg` **real**, lê o diretório do PCK e falha se houver gdUnit4, godot_mcp, tests, tools, docs, .claude... (`check_export.ps1 -Boot` ainda inicia o pacote e procura erros) |
| G8 limitações | documentação das limitações remanescentes | mudança de comportamento/gráfico exige um arquivo em `docs/**` na mudança |

## Evidências de que o gate funciona (controles negativos)

* Escopo: alteração em `utils/helper.gd` com `-AllowedPaths tests/**` ⇒ `G1 FAIL` (exit 1).
* Documentação: a mesma alteração dentro do escopo, sem tocar `docs/` ⇒ `G8 FAIL`; `utils/**` mapeia para `*` ⇒ G5 rodou
  os **9** cenários (PASS); G3 PASS (30 casos).
* Estático: o gate reprovou arquivos meus mal formatados (G2) até serem corrigidos.
* Comportamento/visual: controles `max_health=5`, tonalidade e chamada inexistente reprovaram (ver visual-validation.md).
* Build: com os presets originais o G7 **falhava** com 309 arquivos de desenvolvimento; após o `exclude_filter` passa.

## Build: verificação e correção aplicada

Medido com um PCK exportado da cópia (formato v4, Godot 4.7.2):

| Situação | Arquivos no PCK | Arquivos de desenvolvimento |
|---|---|---|
| presets originais (`all_resources`, `exclude_filter=""`) | 7.493 | **309** (gdUnit4 260 + 16 cenas importadas `GdUnit*`, godot_mcp 17, tests 16) |
| com `exclude_filter="addons/gdUnit4/*, addons/godot_mcp/*, tests/*, tools/*, docs/*, .claude/*, CLAUDE.md, .gdlintrc, _probe/*"` | 7.176 | **0** |

O pacote sem esses arquivos **inicia** (executado com `--main-pack`; sem erro de script/parse).
**Aplicado** nos 3 presets de `export_presets.cfg` (arquivo local, não versionado), com backup
`<BACKUPS>\export_presets.cfg.pre-excludefilter-20261202`. Reverter: copiar o backup de volta.
Nada foi exportado no projeto real (o `export_path` aponta para a sua pasta "alpha 1.0"): só PCK na cópia.
Observação: `export_presets.cfg` não é versionado — se for recriado, reaplicar o filtro; `gate.ps1` G7 detecta.

## Limites dos gates

* Só valem para o que está mapeado: mecânicas sem cenário (chefe, TriEye, diálogos, portas/chaves, inventário) são
  cobertas apenas por G3/G4 até existir cenário (o G5 bloqueia mudanças em scripts de gameplay sem cobertura *mapeada*,
  mas `levels/**`, `props/**` etc. estão mapeados a cenários que só exercitam parte do comportamento).
* O gate não substitui revisão humana de mudanças visuais intencionais nem teste em dispositivo.

## Endurecimentos da etapa 4 (defeitos do próprio ferramental, achados na prática)

| Falha encontrada | Correção |
|---|---|
| `run_tests.ps1` imprimiu `exit code: 0` com gdUnit relatando **22 erros e 46 falhas** (o código de saída do processo do Godot não é confiável aqui) — o G3 teria aprovado testes quebrados | o runner agora deriva o resultado do **log do gdUnit** (`Exit code: N` impresso, contagem de erros/falhas, ausência de sumário) e o G3 exige `0 errors | 0 failures`; verificado: com o teste ainda falhando o exit passa a ser **100** |
| a comparação visual padrão (SSIM ≥ 0,995) **aprovou** uma mudança de 135 px no HUD (SSIM 0,9996) que só o modo estrito pegou | no **mesmo ambiente** do baseline (GPU/Godot/renderer) a comparação é **estrita por padrão** (trilha de hashes por quadro + estado); SSIM só em ambiente diferente; `--lenient` força SSIM |
| a regra "script legado alterado não pode piorar o lint" comparava com uma cópia do `HEAD` gravada com BOM (1 problema espúrio) | cópia sem BOM: contagens reais (0→0) |
| não havia como escrever um teste de regressão de comportamento que falhasse **antes** da correção sem baseline | **asserções por cenário** (`expect`: `never`, `always`, `eventually`, `final`, `no_errors`), avaliadas por `compare.mjs assert`/`compare`; `run_suite -Approve` **recusa** gravar baseline de uma execução cujas asserções falham |
| scripts com caminhos da máquina e sem BOM (o caminho com acento quebrava no PowerShell 5.1) | configuração central `tools/lib/config.ps1` (variável → arquivo local ignorado → autodetecção) |

## Estado dos gates nesta etapa (escopo: ferramental + 3 correções)

| Gate | Resultado | Detalhe |
|---|---|---|
| G1 escopo | PASS | 293 alterações (incluindo `.uid`/`.import` gerados pelo editor ao reabrir) dentro do escopo declarado |
| G2 estático | PASS | 66 scripts parseiam; 8 novos limpos; 5 legados alterados 0→0 problemas |
| G3 testes | PASS | **44** casos, 0 erros, 0 falhas, 0 órfãos |
| G4 parse | PASS | sem erro de parse/compilação |
| G5 comportamento | **FAIL (esperado)** | 8 cenários passam estritos; `joystick_touch`, `card_use_and_draw`, `combat_attack`, `damage_taken` com **diferença esperada** (defeitos A e B) e 3 cenários novos sem baseline — aguardam sua aprovação |
| G6 visual | **FAIL (esperado)** | mesmo motivo; relatórios HTML em `<TOOLS>\omdc-runs\<cenário>\suite-*\compare\` |
| G7 build | PASS | 7.194 arquivos, 0 de desenvolvimento |
| G8 limitações | PASS | `docs/**` faz parte da mudança |

## Exportação portátil: filtros reproduzíveis em qualquer máquina

`export_presets.cfg` é local (ignorado pelo Git), então o filtro de exportação não viaja com o repositório. O procedimento é versionado:

```powershell
.\tools\apply_export_filters.ps1 -Check    # só verifica (exit 1 se algum preset não exclui o necessário)
.\tools\apply_export_filters.ps1          # aplica: MESCLA em todos os presets, backup fora do projeto, idempotente
.\tools\check_export.ps1 -Boot            # prova o que vai no pacote (exporta um PCK da cópia, lê o diretório, inicia o jogo)
```
* **Preserva as configurações existentes**: cada `exclude_filter` mantém os padrões que já tinha (testado: `"*.psd, meu/*"` + vazio → mescla sem perder nada;
  segunda execução = "Nothing to do"). Nenhuma outra linha do arquivo é alterada.
* **O que fica fora das builds** (14 padrões): addons de desenvolvimento (`addons/gdUnit4/*`, `addons/godot_mcp/*`), `tests/*`, `tools/*`, `docs/*`, `_probe/*`, `reports/*`,
  `.claude/*`, `CLAUDE.md`, `.gdlintrc`, `.gitignore`, `.gitattributes`, e qualquer coisa que possa guardar segredo (`.env`, `.env.*`, `*.pem`, `*.key`, `auth_token`,
  `local.config.ps1`) e o próprio `export_presets.cfg*` (e seus backups).
* **Prova no arquivo real desta máquina**: antes faltavam 9 padrões por preset; aplicado; `-Check` = OK; pacote de 7.166 arquivos, **0** de desenvolvimento/sensível; o jogo empacotado inicia sem
  erro. O backup do arquivo original foi gravado fora do projeto (um primeiro teste o gravou dentro do projeto, onde poderia ser exportado ou parar no Git: corrigido).
* Sem `export_presets.cfg` (máquina nova): crie os presets no editor (Project → Export) e rode o script; ele explica isso se o arquivo não existir.
* O gate G7 continua sendo a verificação final (lê o diretório do PCK); `check_export_pck.mjs` também recusa `export_presets.cfg*`, `.env*`, `auth_token`, `local.config.ps1`.

**Atualização (2026-12-05):** G5 julga cenários sem baseline pela política `scenario_policy` (obrigatório / expectations_only / baseline_deferred) e G6 tem critérios próprios (suíte completa + todos os baselines comparados e íntegros + nada sem classificação); o gate ganhou "G3 infra" (testes node da política). Ver `docs/demo-1.0/m1-combat-2.0/closure.md` §14.
