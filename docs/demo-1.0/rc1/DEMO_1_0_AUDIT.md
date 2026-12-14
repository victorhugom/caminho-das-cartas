# Demo 1.0 — Auditoria final (RC1)

Data: 2026-12-14 · Branch: `release/demo-1.0-rc1` · HEAD de validação: `5e5ec111` (+ este commit de docs) · Nada enviado (sem push/merge).
Legenda de estado: **P**lanejado · **I**mplementado · **T**estado (automático) · **A**provado por humano. Nenhum percentual é estimado.
**Nenhum item abaixo está "A" (aprovado em playtest humano)**: nenhum playtest humano foi executado nesta rodada.

## 1. Estado do repositório

* Todas as branches locais (`demo/m1..m4`, `demo/v22-earth-spikes`, `feature/android-playtest`, `audio-polish-v03`, `menu-v02`, `polish-v03`, `save-v05`, `stabilization-v04`, `technical-consolidation-v03`, `production/demo-1.0`, `chore/godot-4.7-migration`, `main`) são **ancestrais** de `feature/art-v03-integration` (0 commits fora). Os commits `a41d754f` (áudio), `11e18d14`/`5da8571f`/`cc7f9a7a` (arte) e `7069b6c2`/`1814c677` (menu) já estão no HEAD. **Nenhum merge foi necessário**; a RC nasce do HEAD (a base mais completa).
* Um worktree; um stash antigo (`!!GitHub_Desktop<main>`), intocado. Tags: `demo-base`, `demo-m1/m2/m3-accepted`.
* A working tree tinha 504 entradas não commitadas. Commits locais organizados na RC1:
  1. `.uid` dos scripts · 2. assets V03 referenciados pelo código mas nunca versionados (`mana_v03`, `ultimate_v03`, `pickups_v03`, `ember_v01`, `tela_final`, `pedestais`, `portal`; **um checkout limpo anterior não carregava `test_art_v03`**) · 3. `.import` faltantes + doc save V05 · 4. HUD Leque V01 · 5. `.import`/`.uid` da HUD · 6. correção `LifeTriangles` · 7. estes documentos.
* **NÃO commitados de propósito (reserialização do editor; decisão do Mateos)**: `project.godot` (features 4.7→4.8, remove `window/handheld/orientation=0`, troca uid do autoload `Shaker`, liga plugin `godot_mcp`, reformata input map), `levels/lobby.tscn` (**remove `camera_zoom = 2.5`** → possível mudança de gameplay), `assets/enemies/xama/xama_sprite_frames.tres` (1046 linhas), 21 `.import` reformatados. Recomendação: descartar manualmente (`git restore`) ou revisar um a um; o `orientation=0` removido afeta o Android (o APK RC1 foi gerado **com a árvore suja**, ou seja, com essa remoção — ver pendência P1-3).

## 2. Matriz de diagnóstico

| Sistema | Estado real | Evidência | Pendência | Prio | Dono |
|---|---|---|---|---|---|
| Combate/mira | I+T | suíte gdUnit 924/924 ; cenários `combat_*` com estado idêntico ao baseline | Joystick/toque real nunca testado em aparelho | P1 | Mateos |
| Cartas/shuffle (mão 3, 1 PV) | I+T | `test_card_catalog`, `test_original_cards_migration`, scenario `card_select_fire` | `card_select_fire` com mana 10.0 vs baseline 100.0 (diferença pré-existente da economia V01) | P2 | Claude (baseline) / Mateos aprova |
| Economia de mana 3→10, regen | I+T | testes; HUD central 3–10 (`test_hud_fan`) | Balanceamento definitivo não feito (Sprint 12A só diagnóstico); vento(5)/vida(6) não conjuráveis com cap 4 na rota | P2 | Mateos (decisão de design) |
| Vida/Ultimate | I+T | rota `-Route`: Q transforma, Monstro assume, retorno OK; `LifeTriangles` corrigido | Ultimate só desbloqueia pela integração da sombra (por desenho) | — | — |
| HUD/hotbar (leque V01) | I+T (suíte + 15/15 expectativas) | `docs/hud-leque-v01/RELATORIO.md` | Playtest humano NÃO executado; baselines visuais divergem (esperado); nó antigo `HealthBar` ainda em `HUD.tscn` (removido em runtime; limpeza via MCP) | P1 | Mateos |
| IA/spawn por região | I+T | encontros finitos; rota 01→06 | Sem balanceamento humano | P2 | Mateos |
| Áudio V0.3 | I (+T lógico) | `docs/audio.md`, boot do pacote | **Audição humana e licença comercial NÃO verificadas** | **P0 para release comercial; P2 para playtest interno** | Mateos |
| Menu V0.2 | I+T | `OMDC_Menu_Implementation_Report_V02.md`; pacote boota | Aguarda playtest; baselines `menu_*` inexistentes | P1 | Mateos |
| Level design/progressão (4 dungeons, 2 chaves na D2, pontes) | I+T | `-Route` 70/74 (abaixo): chaves 1+1/dungeon=5, portas, pontes, persistência | 4 passos de re-entrada pós-chefe falham (§3) | P1 | Claude |
| Chefe do Mundo do Vazio | I+T | cenário `boss_fight_region_06` 930 quadros, 0 erros, ALL EXPECTATIONS MET; rota: intro→luta→purificação→integração | Dificuldade não medida por humano | P2 | Mateos |
| Final da demo | I+T | rota: "tela final da demo" e "tela final pausa o jogo" PASS | Leitura humana do texto/arte | P2 | Mateos |
| Save | I+T | `docs/save-v05` | Região quente/corrompida NÃO executada | P2 | Claude |
| Exportação desktop | I+T | `check_export.ps1 -Boot` PASS (CATALOG 6, WORLD 9, REGION 9; nenhum arquivo de dev no pacote) | PCK roda com o executável do editor (sem templates desktop) | P2 | — |
| Exportação Android | I (APK gerado e assinado debug) | 79 MB, SHA-256 abaixo | **Nunca instalado/rodado nesta rodada**; touch usa arranjo antigo da HUD; ver orientation | P1 | Mateos |
| Narrativa (Lília/Narrador) | I | diálogos no jogo; sem cenário | Sem teste automatizado de diálogos/portas/chaves em UI | P2 | Mateos |
| Controles plataforma-alvo | T simulado | `touch_hud_20x9`, `touch_attack_inputs` PASS (simulados) | Sem aparelho físico | P1 | Mateos |

## 3. Achados desta rodada

1. **Bug corrigido (P1, commit `5e5ec111`)**: `LifeTriangles.health` reconectava o sinal sem desconectar o `Health` anterior → erro de motor "already connected" na transformação do Monstro e potencial atualização dupla. Teste novo em `test_hud_fan.gd`. O mesmo defeito legado existe em `HealthBar` (registrado no CLAUDE.md), não tocado.
2. **Piloto `-World -Route` (janela real)**: 70/74 passos. **Falham 4 passos APÓS a tela final/Ultimate**: "06 → 05 reentra", "05 nada reaparece", "05 → 04 volta", "04 nada reaparece" (o 4º `SCRIPT ERROR` `04_05` é consequência da 1ª falha: a troca de região 06→05 não acontece). Cabeça→fim da demo, 4 dungeons e chefe **passam**. Mesmo resultado no commit anterior à HUD (`8839a430`, verificado com cópia sem os arquivos de HUD) → **pré-existente, não introduzido pela HUD**. O relatório de 2026-12-10 mostrava 60/60 antes de a Sprint 12A estender o piloto com Ultimate/fim da demo. Não confirmado se é artefato do piloto (jogo continua pós-`end_demo`, projéteis residuais feriam o jogador) ou bug real. Impacto no critério de conclusão: **não bloqueia** (a demo termina na tela final); P1 a investigar.
3. Em modo `--headless` o piloto tem 2 falhas extras de tempo (intro do chefe de 3 s não elapsa com `Engine.time_scale`/frames) — artefato de headless; o piloto deve rodar em janela.
4. Piloto/`validate` precisam de ~590 s de timeout para o primeiro `check_export` após arquivos novos (import); default de 240 s estoura.

## 4. Classificação

**P0 abertos que impeçam jogar do menu ao final: nenhum encontrado por testes automáticos.**
**Ressalva obrigatória**: nenhum item foi aprovado por humano. A build é **"pronta para playtest" no sentido técnico** (inicia, cruza o Mundo do Vazio, 4 dungeons, chefe, tela final — comprovado pelo piloto automático), **não é aprovada** como qualidade final: áudio sem audição/licença, Android sem teste em aparelho, árvore com alterações do editor não decididas.

## 5. Identificação das builds

| Artefato | Caminho (fora do repo) | Commit | SHA-256 |
|---|---|---|---|
| Desktop (PCK + `Jogar.bat`) | `D:\Dev\Gamedev\_tools\omdc-export\demo-1.0-rc1\` | `5e5ec111` + árvore suja* | PCK `3DBD933F743E651D5B9478740B805D35A90E06BF0B4F5EA7F9A2EA3276550B25` |
| Android debug-signed ARM64 | `D:\Dev\Gamedev\_tools\omdc-export\O-Misterio-das-Cartas-Demo1.0-RC1.apk` | idem | `8e403f8918e7db231fb6623338d4f3d03dd38dc1cf5b2ffdaf56e7693d13d609` |

\* os exports usam cópia espelhada da working tree, que inclui as alterações do editor NÃO commitadas (`project.godot`, `lobby.tscn`…). Para uma build reprodutível do commit, descarte/decida essas alterações e reexporte.

## 6. Testes não executados (NOT RUN)

Playtest humano; Android em aparelho/emulador; `gate.ps1` completo e aprovação de baselines; região quente/corrompida; audição de áudio; mutação. (Suíte gdUnit completa **pós-correção: 924/924, 0 falhas**, 173 órfãos em suítes de mundo/dungeon — exit 101 por órfãos, pré-existente.)

## 7. Atualização pós-aprovação (fechamento)
* **Re-entrada pós-fim (P1, documentado, sem correção):** `DemoEnd` pausa o jogo e só oferece "Voltar ao início" (`gui/.../DemoEnd`: `change_scene_to_packed(loading_screen)`); não há caminho do jogador de volta à região 06→05 após o fim. Antes do fim, o jogador pode voltar normalmente (a ponte reabre em `_on_boss_defeated`). Logo as 4 falhas do piloto só ocorrem porque o piloto remove a tela final e continua jogando → não é softlock nem quebra de progressão acessível. Testes não alterados.
* **Diffs não commitados auditados** (backup integral em `D:\Dev\Gamedev\_tools\backups\editor-reserialization-2026-12-14\`):
  | Arquivo | Natureza | Ação |
  |---|---|---|
  | 21 `.import` | só chaves novas do formato 4.8 (`uastc`, `rdo`, `channel_remap`…); nenhuma opção existente mudou | restaurados (reformatação) |
  | `xama_sprite_frames.tres` | reserialização (uid adicionado, ids de ext_resource, `duration`); 1046 linhas | restaurado |
  | `project.godot` | `features` 4.7→4.8; `Shaker` uid→caminho; plugin `godot_mcp` ligado (ferramental local); mapa de input **idêntico** (comparado sem espaços); `orientation=0` removido = **valor padrão do Godot (paisagem)**, sem efeito funcional | restaurado; Android continua paisagem |
  | `levels/lobby.tscn` | (a) **`camera_zoom = 2.5` removido** → o script `level.gd` tem padrão 2, então o Lobby passaria de 2,5 para 2 (**mudança funcional**); (b) `only_exit/requires_key/required_quantity = null` em `DoorMain` (artefato; o script espera bool/int) | **MANTIDO modificado, não commitado — decisão sua**: o zoom 2.5 foi mudança intencional sua? Se não, `git restore levels/lobby.tscn`. |
* **Build reproduzível:** `git archive HEAD` (19021bf6, só docs diferem de 77b4aa2e) → `omdc-testbed-clean` + apenas o `export_presets.cfg` local (por desenho não versionado) → `check_export -Boot` PASS (CATALOG 6, WORLD 9, REGION 9, sem arquivos de dev). PCK limpo SHA-256 `BF043D0798BCDAE38375F2FCD3E58EB93F376AD1571668CAE096A554CE3683FB`. Nenhum arquivo local não versionado além do preset foi necessário. Esse PCK usa o Lobby commitado (zoom 2.5). APK limpo e exportação definitiva: após o seu veredito sobre o lobby e a validação final.
* Novos: `PROPOSTA_CAMADA_ARTISTICA.md`, `DEMO_1_0_PLAYTEST_CHECKLIST.md`, `AUDIO_LICENSE_INVENTORY.csv` (148 arquivos, todas as licenças NÃO VERIFICADAS).
