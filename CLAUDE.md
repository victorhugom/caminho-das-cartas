# O Mistério das Cartas — guia para o Claude Code

Jogo 2D top-down de ação com cartas (Godot **4.7.2**, GDScript, Forward+). O repositório remoto é de outro dono
(`origin` = victorhugom/caminho-das-cartas): **nunca `git push`** sem autorização explícita.
Documentação do ambiente: `docs/ai-dev-environment/README.md` (estado real, procedimentos, limitações).

## Regras invioláveis

1. **Não altere mecânicas nem arquitetura** sem pedido explícito. Refatorar ≠ corrigir bug.
2. **Não modifique assets artísticos** (`assets/`, `*.png`, `*.svg`, `*.mp3`, `*.wav`, `*.import`).
3. **Não edite `.tscn`/`.tres` como texto**: use as ferramentas MCP do Godot (mantêm UIDs coerentes).
4. **Sem commit/push/reset/descarte** sem autorização. Ponto de recuperação: `docs/ai-dev-environment/recovery.md`.
5. **Migração 4.3 → 4.7 não consolidada** (formato sem volta, remoto de outro dono). Plano: `tools\git_groups.ps1`.
6. Sem skills/plugins/addons de terceiros sem auditoria e autorização. Sem serviços pagos.
7. **Nunca feche/reinicie o editor do usuário** nem mate processos que não sejam seus (o sistema bloqueia; peça).
8. Segredos: o token do MCP (`%LOCALAPPDATA%\godot-mcp\auth_token`) nunca vai para log, argumento, repositório ou resposta.

## Estrutura e autoloads

`player/` jogador+transformações+projéteis · `cards/` cartas (`cards/configs/*.tres` = `CardConfig`+`CardData*`) ·
`enemies/` (eye, tri-eye, void boss) · `conversation/` diálogos (`Conversation`→`ChatMessage[]`) · `interactable/`, `inventory/` ·
`gui/` landing/HUD/pausa/morte/loading · `levels/` (`Level`→`Lobby`, `main.tscn`, `dungeons/`, `_test/` playgrounds) ·
`props/` · `utils/` (shaders, materiais) · `tests/` gdUnit4 + visual · `tools/` verificação · `addons/` (`shaker`,
`virtual_joystick`, `safe_resource_loader` de terceiros; `godot_mcp`, `gdUnit4` ferramental — **fora das builds**).

Autoloads: `Globals` (estado: `player`, cenas next/previous, zoom, tela cheia) · `Helper` (quase vazio) · `InteractionCall`
(UI de interação) · `Enums` (`CARD_TYPE`, `ELEMENTS`, `TransformationsENUM`, `ITEM_TYPE`) · `Shaker` (screen shake) ·
`Hud` (HUD, inventário, joystick virtual `CardGameVirtualJoystick`) · `GlobalAudio`. Autoload = estado compartilhado/serviços;
lógica de entidade fica na cena. Não crie autoloads novos sem justificar.

## Convenções GDScript

Tabs; `snake_case`; `PascalCase` para `class_name`. `@export` de Resources em PascalCase é **intencional** (`CardConfig.Name`).
Sinais > referências diretas; `@onready var x: Tipo = $Caminho`. **Código novo tipado**; legado não se tipa em massa.
Dados = `Resource`. Camadas de física nomeadas em `project.godot`. Inputs `ui_*` (E interage, Espaço/mouse ataca, botão direito
esquiva, Q compra cartas). `gdformat --line-length 120` só em arquivos **novos** ou que você está criando.

## Protocolo de validação V2.2 (decisão da direção, 2026-12-08 — substitui testes exaustivos a cada pequena funcionalidade)

Jogo indie, não software de missão crítica: **o rigor é proporcional ao risco**. Orquestrador único: `tools\validate.ps1`.

| Modo | Quando | O que faz | Meta |
|---|---|---|---|
| `-Mode Quick` (padrão) | durante o desenvolvimento | arquivos modificados → parse/lint/format → testes relacionados numa só sessão do Godot → erros do motor → relatório compacto | ~60 s |
| `-Mode Integration` | ao concluir uma funcionalidade relevante | Quick + cenários relacionados (`coverage.json`) + integridade da árvore | ~5 min |
| `-Mode Full` | marcos e releases (nunca após cada alteração) | suíte completa + `gate.ps1` (G1–G8, regressões visuais) + auditoria; mutação selecionada por criticidade, manual | — |

Códigos de saída: 0 ok · 1 falha funcional · 2 falha de infraestrutura (timeout, nada rodou, contagem de testes diferente da esperada) · 3 outra validação em curso (trava por testbed). Passo não executado = **NÃO EXECUTADO**, nunca "aprovado"; adiado para a auditoria do marco.
Autonomia: dentro da sprint autorizada, implementar → testar → corrigir → revalidar → commit local → documentar → seguir. Parar só por regressão funcional crítica, risco de perda de dados, mudança de mecânica aprovada, decisão artística relevante ou bloqueio técnico real. Diferenças cosméticas esperadas e pendências documentais menores se agrupam para a revisão do marco. Nunca alterar código de produção só para um teste passar. Baselines continuam exigindo aprovação humana; nada de push/merge. Detalhes: `docs/ai-dev-environment/validation.md`.

## Diretriz arquitetural — cartas modulares (direção, 2026-12-08)

A expansão do catálogo de cartas é prioridade central. **Uma carta nova feita de módulos existentes não pode exigir mudança no Player, HUD, inventário, combate nem nos testes.** **F1–F5 implementadas (Sprint 03 e Sprint 06):** `CardDefinition` (Resource, `cards/defs/<id>.tres`) é a **fonte única** dos atributos de **todas** as cartas, as 6 originais (`basic water earth fire wind life`) incluídas — não há tabela paralela em `AbilityTuning` (que guarda só economia de mana, recompensas, loadouts e tempos). `CardCatalog` registra e valida; `AbilityTuning.get_def(id)` devolve o `AbilityDef` de runtime; `DeliveryModule`s reutilizáveis (projétil, múltiplos, sequencial, meteoro, área) levam os números de cada carta; ids são identificadores persistentes dos saves (nunca mude um); coleção/ordem da UI = flags `in_collection` + `sort_order` das cartas. Custo de mana = inteiro 1–10 (economia V01: capacidade 3→10, regeneração 0,5/s; valores provisórios). Balanceamento definitivo ainda não foi feito.

**Criar/consultar/editar cartas: leia `docs/card-creation.md` (receita completa para agentes)** e use `.\tools\new-card.ps1` (cria ou duplica com `-From <id>`; carta nova nasce `experimental`), `.\tools\edit-card.ps1` (`-Show` consulta, `-DryRun`, `-Mana/-Cooldown/-Damage/-Params/-Set/-Json/-Config`, troca de assets, raridade; carrega→altera→salva pelo `ResourceSaver`, valida antes de gravar, preserva uid/id) e `.\tools\playtest.ps1 -Fresh -Card <id>` (arena universal; F6/F7 trocam de carta, F9–F12 mexem na mana). Carta nova com módulos existentes = **só** um `.tres`: não edite Player/HUD/inventário/combate/testes por carta; a suíte genérica `tests/test_card_catalog.gd` valida todo o catálogo e `tests/test_original_cards_migration.gd` guarda as 6 originais contra `tests/data/original_cards_golden.json`. Comportamento inédito = um `DeliveryModule` novo (guia §7). Cartas `experimental` ficam fora de progressão/loot e de builds de release; não use as 6 originais para experimentar (duplique com `-From`). Simulador: `.\tools\export-catalog.ps1` + `node tools/balance/run_catalog.mjs` leem as cartas reais (descrevem, não rebalanceiam); `.\tools\check_export.ps1 -Boot` prova que o pacote carrega as 6 cartas pelo catálogo. Proposta e auditoria: `docs/demo-1.0/v22-integration/card-system-architecture.md`.

## Inimigos modulares (Sprint 09A)

Variante de inimigo básico = **um dado**: `EnemyDefinition` (`enemies/defs/<id>.tres`, ids `eye_t1..3`, `melee_t1..3`), registrado por `EnemyCatalog`
(`EnemyCatalog.spawn(id, parent, pos)`). Os scripts `EnemyEye`/`EnemyTriEye` têm `@export var definition` (null = original intacto). **Variante nova
sobre comportamento existente não muda código de IA**: `.\tools\edit-enemy.ps1 -Id <novo> -From <base> -Json '{"set":{...}}'` (`-List`, `-Show`).
Teleguiado/vida útil/brilho vivem em `Projectile`/`Shooter`, desligados por padrão. Arte = recolor 1-para-1 (`tools/enemy_variants/recolor.py`), nunca
imagem gerada. Playtest: `.\tools\playtest.ps1 -Fresh -Enemy`. Teste genérico: `tests/test_enemy_variants.gd`. Valores provisórios; distribuição no mapa = 09B.
Guia: `docs/enemy-variants.md`.
**Sprint 09B:** arte dos tiers = pacote `OMDC_Enemy_Tiers_V01` em `assets/enemies/tiers/` (os recolors por colormap da 09A foram **rejeitados e removidos**; `tools/enemy_variants/recolor.py` está
descontinuado: **nunca recolorir/dessaturar os sprites novos**). Xamã = `xama_t1` (suporte; `EnemyBuffs` modular, sem acúmulo, nunca altera atributos originais).
Mana: `ManaOrbs` usa o atlas V02 de 11 quadros lido do saldo real (nada de máscara/escurecimento).

## Mundo do Vazio — regiões e encontros (Sprint 09C)

Rota 01→06 + opcionais D/S/X, **tudo dado**: `WorldMap` (tabela única de regiões/portais) · `Region` (cena = raiz + `region_id`) · layouts ASCII
`world/layouts/*.txt` · `EncounterDefinition` (`encounters/defs/*.tres`, estados READY→ACTIVE→CLEARED em `RunState.world`, orçamento finito, recompensa única).
Editar encontros: `.\tools\edit-encounter.ps1` (`-List/-Show/-Json/-Config/-Regions`); playtest: `.\tools\playtest.ps1 -Fresh -World` (debug; F1–F6 saltam, nunca limpam encontros).
**Regra:** região/encontro novo = layout + registro no `WorldMap` + `.tres`; não mude Player/HUD/combate. Recompensa = mecanismos existentes (`EncounterRewards`), nunca regra de economia nova.
Guia completo: `docs/level-design.md`; relatório e análise de economia: `docs/demo-1.0/v22-integration/sprint-09c-level-design.md`. Região 06 = só estrutura (chefe = Sprint 10).
**Progressão RC12 (supera o achado antigo de capacidade 4):** perfil novo = 3 esferas de mana e 6 de vida. Cada carta de capacidade é UMA aquisição de +1 permanente (mana `upg_arcane_1..4`: 3→7, obrigatórias na rota 01/03/04/05; vida `upg_vitality_1..6`: 6→12, em 02/03/04/S/D/X), coleta automática, posição fixa no layout (diretiva `upgrade <char> <id> [mandatory] [sealed]`), nunca sorteada nem drop. Descoberta coletada é permanente e não reaparece no mapa em runs futuras. A ponte principal de saída de uma região só abre depois da carta de mana obrigatória dela. Saves antigos migram por derivação (capacidade = base + 1 por aquisição válida; `balance_version` `rc12`). Relatório, manifesto e política de migração: `docs/demo-1.0/progression-rc12/`.

**Identidades das dungeons (Sprint 09D):** `world/dungeon_identity.gd` é a tabela única (3 identidades × 4 dungeons reais: 1,2 Castelinho · 3 Alçapão · 4 Fortaleza V02). Entrada exterior = `DungeonEntrance` (diretiva `entrance` do layout; colisão **manual**, nunca do alfa;
não liga cenas). Interior = `VoidChromatic.identity` troca só o `Tilesets.png`; a textura original do TileSet compartilhado é guardada em `_pristine` (não volte a gravar "o que estiver lá" como original). Assets via `tools/dungeons/build_identity_assets.py`
(a Fortaleza V02 vale sempre por último; hash em `tests/test_dungeon_identity.gd`). Relatório: `docs/demo-1.0/v22-integration/sprint-09d-dungeons.md`.

## Fluxo de desenvolvimento (obrigatório — a profundidade depende do risco)

**Os 9 passos** valem para toda implementação, na profundidade do protocolo acima (Quick por padrão); o que muda é *quanto* se faz em cada um. Não transforme tarefa simples em burocracia.

1. **Entender** o pedido e a arquitetura afetada (ler os scripts/cenas envolvidos, autoloads usados, `tests/visual/coverage.json`). Dúvida real → perguntar; senão, decidir e registrar.
2. **Snapshot inicial**: `.\tools\gate.ps1 -Snapshot` (registra o que já estava modificado).
3. **Planejar** (curto): o que muda, onde, como será provado. Mecânica nova ou mudança de comportamento → usar `superpowers:brainstorming`/plano e **apresentar antes** de implementar.
4. **Testes proporcionais**: o teste/cenário que **falha antes** (gdUnit para lógica/dados; cenário com `expect` para comportamento de jogo). Correção de bug = teste que reproduz o bug primeiro.
5. **Implementar** só o escopo pedido (sem refatoração oportunista; cenas/recursos via MCP, nunca texto).
6. **Executar e inspecionar o jogo**: rodar os cenários afetados e **olhar os PNGs/o resumo** (`summarize.mjs`), não só o veredito.
7. **Corrigir** o que apareceu e repetir 5–6 até estável (mensagens do motor e logs contam: erro novo = falha).
8. **Gates aplicáveis** (`gate.ps1 -AllowedPaths "<globs>"`): os não aplicáveis aparecem como SKIP com motivo.
9. **Evidências para aprovação**: o que mudou, saídas dos comandos, capturas antes/depois, diferenças visuais esperadas × inesperadas, limitações. **Baselines só com aprovação humana explícita.**

| Risco da alteração | Exemplos | Mínimo exigido |
|---|---|---|
| **Trivial** | texto, comentário, nome de variável local, constante sem efeito em jogo, documentação | passos 1, 5 e `check.ps1`; sem snapshot/cenário |
| **Padrão** | ajuste/bug em 1 mecânica ou tela, novo dado (carta/diálogo), balanceamento | 2 + teste proporcional (4) + cenários mapeados (6) + `gate.ps1` |
| **Alto** | mecânica nova, `Player`/`Hud`/autoloads/combate/inimigos, cena principal, assets, exportação, entrada/mobile | tudo: plano apresentado (3), cenário novo + regra em `coverage.json` (determinismo medido), inspeção visual, gate completo, aprovação humana |

Atalhos de laço interno (rápidos, não substituem o gate):
```powershell
.\tools\check.ps1                             # parse + lint + format dos arquivos tocados
.\tools\run_tests.ps1                         # gdUnit4 headless em cópia isolada (seguro com o editor aberto)
.\tools\visual\run_suite.ps1 -Only <cenários> # mecânica afetada (veja tests\visual\coverage.json)
```
Cenas/recursos só via MCP (`mcp__godot__*`, 126 ferramentas; editor aberto). Se `godot_status` disser desconectado: `docs/ai-dev-environment/godot-mcp-local.md`.
Não inicie funcionalidade nova sem pedido explícito. Achado fora do escopo → registrar em `docs/ai-dev-environment/technical-backlog.md`, não corrigir de passagem.

## Exportação

`export_presets.cfg` é local (não versionado). Após criar/recriar presets em qualquer máquina: `.\tools\apply_export_filters.ps1` (mescla filtros que mantêm
dev/testes/arquivos sensíveis fora da build, preservando os existentes) e `.\tools\check_export.ps1 -Boot` (prova o que vai no pacote).

## Validação visual/comportamental (como o agente "vê" o jogo)

* `tools\visual\run_scenario.ps1 -Scenario <nome>` roda o jogo em **janela real** (testbed isolado, `--fixed-fps`, seed fixa) e
  gera `report.json`, PNGs reais do Viewport, hash de **cada quadro**, estado por quadro (sondas), erros do motor **com o quadro**.
  Resumo para ler: `node tools\visual\summarize.mjs <runDir>`; veredito: `compare.mjs compare` (HTML com baseline×run×diferença).
* **Leia os PNGs** (ferramenta Read) ao validar algo visual; não confie só em hash. Mudança visual intencional ⇒ revisar e
  `run_suite.ps1 -Approve` (decisão humana, nunca automática).
* Cenários novos: JSON em `tests\visual\scenarios\` (formato em `docs\ai-dev-environment\visual-validation.md`), seed fixa,
  sondas que provem a mecânica (estado, não só imagem), `coverage.json` mapeando os arquivos. Teste determinismo
  (`determinism.ps1 -Runs 3`) antes de aprovar o baseline. Cena com carregamento assíncrono ⇒ âncora por evento.
* Headless **não captura imagem**; testes lógicos = headless, visuais = janela. A janela aparece ~5 s por cenário.
* Entradas simuladas **não** equivalem a toque físico em aparelho (documente como "simulado").

## Critérios de pronto (gates G1–G8 de `tools\gate.ps1`)

G1 escopo · G2 parse/lint/format (novos limpos; legados não pioram) · G3 gdUnit4 (≥1 caso, 0 falhas) · G4 sem erro de parse ·
G5 cenários mapeados passam (**estado exato**, sem erro novo no log; script de gameplay sem cenário ⇒ falha) · G6 evidência
visual se houver mudança gráfica · G7 build sem gdUnit4/godot_mcp/tests/tools/docs · G8 limitações documentadas em `docs/`.
"Cena carregou" ou "exit 0" **não** aprovam uma mecânica. Relate saídas dos comandos, nunca "deve funcionar".

## Godot MCP (infraestrutura LOCAL)

O addon `addons/godot_mcp` e o servidor MCP **não** são versionados: reproduza com `tools\mcp\setup.ps1` (upstream pinado + patches de loopback/autenticação +
hashes esperados; `-DryRun` só verifica). WebSocket só em `127.0.0.1:6505` com autenticação HMAC. Instalação, versão, autenticação e recuperação:
`docs/ai-dev-environment/godot-mcp-local.md`. Conferir a postura de segurança: `tools\mcp\verify-auth.ps1`. Clientes MCP sem autenticação são recusados: use sessão nova.
Não use `npm audit fix --force`.

## Configuração local

Nada da máquina é versionado: `tools/lib/config.ps1` resolve `OMDC_GODOT` / `OMDC_TOOLS` (variável → `tools/local.config.ps1` ignorado →
autodetecção). Documentos usam `<TOOLS>`, `<PROJETO>`, `<GODOT_EXE>`. Resultado dos testes: confie no **resumo do gdUnit**, não no código de
saída do Godot.

## Estado conhecido (não "consertar" sem pedido)

* Migração 4.7 **não consolidada** (nada commitado; plano em `docs/ai-dev-environment/git-consolidation.md`). Baselines com diferença
  **esperada** (defeitos A e B) e 3 cenários novos aguardam aprovação humana: até lá G5/G6 reprovam de propósito.
* Corrigidos: `VirtualJoystick`→`CardGameVirtualJoystick`; tocar no joystick não ataca mais (filtro do mouse emulado; emulação **mantida**);
  `HealthBar` respeita `max_health` e o jogador começa com vida cheia.
* Pré-existentes: `props/chair.tscn`; 14 `*.tmp` versionados; `Health.increase_health` não limita ao máximo; `HealthBar.health` reconecta o
  sinal sem desconectar; `Hud` rotaciona pelo joystick; aviso de navegação (572 arestas); lint legado 18; 48/58 scripts fora do `gdformat`.
* Sem cenário: chefe, TriEye, diálogos, portas/chaves, perseguição por navegação. Joystick/ataque **sem teste em aparelho móvel**.

**Fechamento do Mundo do Vazio (Sprint 09E):** regiões se ligam por **pontes físicas** (`WorldMap.BRIDGES`, `RegionBridge`; portão físico + costura; a ponte da rota só abre com o encontro CLEARED); `RegionPortal` e a diretiva `portal` não existem mais. Dungeons: `entrance` → `DungeonEntrance` abre `Door` real com `DungeonIdentity.ACCESS` (= portas legadas), volta segura 44 px à frente da fachada; chave inicial via `key`. `Region._bake_navigation` faz inimigos contornarem as fachadas. Interiores: `DungeonDecor` (receitas; 1 e 2 diferem). Piloto: `playtest.ps1 -Fresh -World -Route`. Relatório: `docs/demo-1.0/v22-integration/sprint-09e-world-closure.md`.

**Chefe e Ultimate (Sprint 10):** região 06 (`"boss": true` no `WorldMap`) monta `BossEncounter` (`world/boss_encounter.gd`); `VoidBoss` com `BossDefinition` (`enemies/defs/boss_void_shadow.tres`, números configuráveis) usa cérebro de estados com antecipações; sem definição é o legado. Ultimate = `UltimateState` (`RunState.ultimate`), destrava só pela integração da sombra, carrega por abates, **Q** transforma. Tab/Esc = inventário = pausa real. Relatório: `docs/demo-1.0/v22-integration/sprint-10-boss.md`.

**Audio (Sprint 11):** gameplay so emite ids de evento (`GlobalAudio.cue(&"combat.hit_enemy", at, opts)`); arquivo/bus/volume/pitch/cooldown/vozes/prioridade vivem em `SoundEvent` (`audio/events/*.tres`, editados por `tools\edit-sound.ps1`). Musica = `MusicDirector` (estados EXPLORATION→ALERT→COMBAT→BOSS→RESOLUTION; masters sem stems; nunca reinicia o mesmo tema). Inventario = pausa real: UI toca, mundo congela, trilha so sofre duck. Playtest: `playtest.ps1 -Fresh -Audio`. Guia, mapeamento, lacunas e **licenca comercial NAO verificada**: `docs/audio.md`; relatorio: `docs/demo-1.0/v22-integration/sprint-11-audio.md`.

**Balanceamento (Sprint 12A):** diagnóstico em `docs/demo-1.0/v22-integration/sprint-12a-balance.md` (modelo `node tools/balance/run_12a.mjs` × medição; **nenhum valor de jogo alterado**). Painel de áudio no inventário; Ultimate em `player/player_ultimate.gd`; `RunTelemetry` por região/chefe; `playtest.ps1 -Fresh -World -Bot` = bot sem assistência (linha de base, não jogador). Perfis Atual/Moderado/Desafiador = rascunhos de modelo, não aplicados.

**Menu principal V0.2 (branch `feature/menu-v02`, aguardando playtest/aprovação):** `gui/menu/` (cena principal = `main_menu.tscn`; `gui/landing.tscn` é legado e os cenários `boot_landing`/`landing_to_lobby` o fixam). Relatório, gates e medições: `OMDC_Menu_Implementation_Report_V02.md`, evidências em `docs/menu-v02/evidence/`. Medição de performance: `tools/perf/run_menu_perf.ps1`; responsividade em resolução exata (maior que o monitor): `tools/visual/run_menu_res.ps1`. `MenuSettings` só mexe no tamanho da janela depois de uma escolha de vídeo do jogador. MUS_002 e a fonte/título do menu são provisórios; baselines dos cenários `menu_*` ainda não existem.
