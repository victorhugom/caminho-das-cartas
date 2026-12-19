# Mundo aberto por mundo — plano de produção

Status (2026-12-18): **fases 0–4 implementadas** na branch `feature/open-world-void` (a partir de `feature/progression-rc12`, RC12.2);
fase 5 (mundo da Terra) e a medição no tablet (D4) pendentes. Relatórios: `fase2-relatorio.md`, `fase3-relatorio.md`, `fase4-relatorio.md`.
Leitura obrigatória antes de começar: `CLAUDE.md`, `docs/demo-1.0/progression-rc12/mundo-continuo-avaliacao.md` (avaliação
técnica anterior; este documento a substitui onde divergirem).

## 1. Objetivo

Cada **mundo** vira um único mapa contínuo: no Mundo do Vazio o jogador anda da ilha 01 até a 06 (e às ilhas laterais d, s, x)
**sem tela de carregamento e sem troca de cena** entre ilhas. Entre **mundos** (Vazio → Terra) continua portal + troca de cena.
A atmosfera (céu, névoa, luz, cor ambiente) muda de forma **suave e contínua conforme a posição** do jogador.

## 2. Decisões do diretor (não reabrir sem perguntar)

| # | Decisão |
|---|---|
| D1 | Inimigos **podem atravessar as pontes** (perseguem o jogador de uma ilha para outra). |
| D2 | A paleta/atmosfera muda **só pela posição**. **Não** existe "purificar" depois do encontro: uma área corrompida continua corrompida. Cada área tem sua cor; a transição entre áreas é suave. |
| D3 | Uma tela de carregamento **na entrada de cada mundo** é aceitável (uma vez, vindo do portal do lobby). |
| D4 | Medição no Galaxy Tab S9 FE (USB + depuração) fica **para um segundo momento**. Até lá nada de prometer FPS; o protótipo deve vir com a instrumentação pronta. |
| D5 | Entre mundos: portal + outra cena. Dungeons continuam cenas próprias (interiores). |

## 3. Fatos do código (verificados em 2026-12-18)

* **Coordenadas já são globais.** Cada planta (`world/layouts/<id>.txt`) tem `origin` num grid único de 32 px; a composição
  (`world/layouts/world_art.json`) usa posição global em px. O Vazio inteiro cabe em ~2000 × 2560 px (x −1…63 células,
  y 1…80). Arte recolorida das regiões: ~1,5 MB (`assets/world/regions/`).
* **Estado fora das cenas.** Encontros, recompensas, `claimed`, `visits`, `arrival` vivem em `RunState.world` (`WorldState`);
  cartas/chaves/melhorias no `PlayerProfile`. Nada essencial depende do nó da região estar vivo.
* **Uma região = uma cena** (`levels/world/region_*.tscn`, script `world/region.gd`, `extends Level`). `Region._ready()`
  (linhas ~49–89) mistura **montagem** (`_plan_bridges`, `_build_terrain`, `_attach_art`, `_attach_composition`,
  `_collect_points`, `_build_bridges`, `_build_entrances`, `_bake_navigation`, `_build_keys`, `_build_pedestals`,
  `_build_encounter`, `_build_boss`), **ativação** (`_apply_locks`, `Level._ready` → câmera, `VoidChromatic`,
  `EnvironmentController`) e **entrada** (`world.current_region`, `visits`, `_audio_enter`, `RunTelemetry.region`,
  `_place_player`). Cada região cria seu próprio `CanvasModulate`.
* **Pontes**: cada região constrói **a sua metade** da ponte até a costura (`RegionBridge`, `world/region_bridge.gd`;
  geometria em `world/layouts/world_bridges.json`, ids `01_02 … 05_06`). Na costura, `WorldMap.cross()`
  (`world/world_map.gd` ~187) grava `arrival = "bridge:<id>"`, tira o jogador da árvore e troca para `loading_screen`.
* **Atmosfera**: `EnvironmentController` (`environment/environment_controller.gd`) lê um `EnvironmentProfile`
  (`environment/profiles/*.tres`) e já sabe misturar dois perfis: `EnvironmentProfile.blend_into(out, from, to, t)`. Hoje a
  mistura é **por tempo** (`transition_seconds`) e o perfil é escolhido **por cena** (`EnvironmentRegistry`). Campos
  discretos (`atlas_dir`, `corruption_region`, decoração) são reaplicados para a cena inteira em `_apply_discrete()`.
* **Tela de carregamento** (`gui/loading_screen.gd`): trata `IN_PROGRESS`, `LOADED`, `FAILED`; **não** trata
  `THREAD_LOAD_INVALID_RESOURCE` (trava em silêncio). Bug conhecido, independente deste plano.
* **Props animados** (`environment/prop_animator.gd`, um por região) já se desligam por distância (`ACTIVE_RADIUS`).
* **Testes que assumem uma região por cena**: ~17 suítes citam regiões (ex.: `test_world_bridges.gd`,
  `test_progression_rc12.gd`, `test_prop_animation.gd`) e 19 cenários visuais `world_*`.

## 4. Arquitetura escolhida

**Uma cena por mundo, todas as ilhas residentes, ativação por proximidade.** (Carga/descarga por streaming foi descartada:
o mundo é pequeno; streaming só volta à mesa se a medição no tablet mostrar falta de memória.)

```
WorldStage (Node2D, nova cena levels/world/world_void.tscn, script world/world_stage.gd)
├── CanvasModulate            (UM só, cor ambiente misturada por posição)
├── EnvironmentController     (UM só, perfil misturado por posição)
├── AtmosphereField           (novo: decide o perfil/mistura a partir da posição do jogador)
├── Islands
│   ├── Region 01_despertar   (o mesmo script Region, modo "embutido")
│   ├── Region 02_primeiro_contato
│   └── …                     (06, d, s, x)
├── IslandActivator           (novo: liga/desliga ilhas por distância, com histerese)
└── Player                    (adicionado uma vez; nunca sai da árvore entre ilhas)
```

### 4.1 Region em dois modos
`Region` continua funcionando **sozinha** (modo atual, cena standalone: testes, cenários, depuração) e ganha o modo
**embutido** dentro do `WorldStage`. Separar `_ready` em:

* `build()` — terreno, arte, composição, pontes (metade), entradas, navegação, chaves, pedestais, encontro, chefe. Sem
  efeitos de "estou aqui".
* `activate()` / `deactivate()` — IA, encontro, projéteis, `PropAnimator`, partículas, colisões de inimigos, travas.
* `enter(player)` — `world.current_region`, `visits`, `_audio_enter`, `RunTelemetry.region`. **Sem** `_place_player`
  quando a entrada é a pé.

No modo embutido a `Region` **não** cria `CanvasModulate`, **não** chama `Level._ready` (câmera/ambiente/cromático são do
`WorldStage`), **não** cria jogador.

### 4.2 Pontes inteiras
As duas metades já se encontram na costura (mesma geometria global). No modo embutido a costura **não** chama
`WorldMap.cross()`: vira só um marcador (`seam_position()`) usado pela atmosfera e pelo ativador. A trava (`_build_gate`,
`_apply_locks`: carta de mana obrigatória, chaves do chefe) vira **barreira física** na entrada da ponte, com o selo visual
atual.

### 4.3 Navegação e inimigos (D1)
* Uma `NavigationRegion2D` por ilha no **mesmo** mapa de navegação; a malha do tabuleiro da ponte liga as duas ilhas
  (bordas compartilhadas na costura, ou `NavigationLink2D` se não casarem — verificar com `NAV_SNAP`).
* Inimigo perseguindo atravessa a ponte. **Coleira**: além de `tracking_distance`, o inimigo desiste e volta ao seu ponto
  de origem (evita arrastar o encontro inteiro pelo mapa).
* O ativador nunca desliga uma ilha que contenha inimigo ativo perseguindo, nem a ilha do outro lado de uma ponte em que o
  jogador esteja.

### 4.4 Ativação por proximidade (`IslandActivator`)
* Ilha **ativa** = a do jogador + vizinhas por ponte. Desativa só depois de o jogador estar a mais de **margem de saída**
  (histerese, ex.: entra a 1 ponte, sai a 2) — nada liga/desliga na costura em vai-e-vem.
* Ilha **inativa**: desenhada (é barata), mas `process_mode = DISABLED` em `Enemies`, encontro, `PropAnimator`,
  partículas e luzes de props fora da tela; colisões de inimigos desligadas.
* Encontros só disparam na ilha ativa; o estado continua em `WorldState` (nada se perde ao desativar).

### 4.5 Câmera
Limites da câmera passam a ser os do mundo (ou nenhum, com o fundo cósmico). Zoom continua `Level.camera_zoom`.

### 4.6 Dungeons e retorno
Entrar numa dungeon troca de cena (como hoje). Ao voltar, o `WorldStage` carrega e põe o jogador diante da entrada
(`world.dungeon_return` / `arrival = "entrance:<id>"` já existem). A morte continua levando ao lobby (fim da run).

## 5. Atmosfera por posição (D2)

**Arte**: cada ilha mantém suas imagens recoloridas (atlas por região). Não há recolor em tempo real. A diferença de paleta
entre ilhas acontece sobre a ponte (madeira neutra sobre o vazio), o que disfarça a costura.

**Campo de atmosfera** (`AtmosphereField`, novo, `environment/atmosphere_field.gd`):
* Cada ilha tem um **perfil âncora** (os `.tres` atuais de `environment/profiles/`).
* Jogador **sobre a ilha** → perfil da ilha.
* Jogador **sobre a ponte** A→B → `t` = progresso ao longo do eixo da ponte (projeção da posição no caminho do
  `RegionBridge`, 0 na boca de A, 1 na boca de B), suavizado (`smoothstep`); perfil = `blend(A, B, t)`.
* **Zonas internas** (opcional por dado): um ponto com raio e perfil próprio (ex.: núcleo corrompido da 05) com borda
  suave (peso = `smoothstep` da distância).
* Sem estado de progresso: o resultado depende **só da posição** (D2). Voltar a uma área volta à cor dela.
* Anti-salto: o valor aplicado persegue o alvo com suavização exponencial curta (≈0,3 s) para cobrir teleportes (entrada
  de dungeon, renascimento) e a borda de zonas.

**Mudanças no `EnvironmentController`**: modo "conduzido" em que ele não interpola por tempo e recebe `(from, to, t)` a
cada quadro; `_apply_discrete()` deixa de trocar atlas/decoração da cena inteira no modo mundo (decoração de corrupção é
montada **uma vez por ilha** com o perfil da ilha). Um único `CanvasModulate` no `WorldStage`, cor = mistura.

## 6. Fases

Cada fase termina com commit local (sem push), testes alvo verdes e relatório curto em `docs/demo-1.0/mundo-aberto/`.
Nenhuma fase muda o jogo do jogador antes da fase 4.

### Fase 0 — base (sem tablet)
1. `gui/loading_screen.gd`: tratar `THREAD_LOAD_INVALID_RESOURCE` e `FAILED` (mensagem + voltar ao lobby em vez de travar).
   Teste unitário com caminho inválido.
2. Instrumentação: um contador barato (frame time médio/máximo, nº de nós, nº de `PointLight2D` visíveis, nº de corpos)
   ativável por variável de ambiente/flag de depuração, gravando em `RunTelemetry`. Pronto para a medição do D4.
**Aceite**: loading inválido não trava; instrumentação desligada não custa nada.

### Fase 1 — Region em montar/ativar/entrar (sem mudar comportamento)
1. Extrair `build()`, `activate()`, `deactivate()`, `enter()` de `Region._ready`; `_ready` standalone chama tudo na ordem
   atual.
2. Propriedade `embedded := false`; com `true` pula `CanvasModulate`, `Level._ready`, `_place_player`.
**Aceite**: **todas** as suítes de região e os cenários `world_*` passam sem alteração de expectativa; nenhum diff visual
novo nos cenários `world_region_*` além dos já existentes.

### Fase 2 — protótipo de 2 ilhas (01 + 02), atrás de flag de depuração
1. `levels/world/world_void.tscn` + `world/world_stage.gd` com 01 e 02 embutidas; ponte 01_02 andável; costura sem `cross()`.
2. `IslandActivator` com histerese; `AtmosphereField` com ponte + perfis âncora 01/02.
3. Navegação: inimigo de 01 persegue o jogador até a 02 pela ponte (teste com `NavigationServer` sincronizado).
4. Trava da carta de mana obrigatória como barreira física na ponte.
5. Entrada pelo atalho de depuração (não pelo portal do lobby ainda).
**Aceite (testes)**: atravessar 01→02 a pé sem troca de cena; `world.current_region` muda; travas bloqueiam fisicamente;
cor ambiente na metade da ponte = mistura (~50 %) e varia monotonicamente; inimigo cruza a ponte; ilha distante desativada
(IA parada) e reativada sem perder estado. Cenário visual novo `open_world_bridge_01_02` (sequência de 5 instantes da
travessia) — **evidência, não baseline** (baseline só com aprovação humana).
**Aceite (medição, D4, quando houver tablet)**: frame time na travessia e memória 2 ilhas × 1 ilha.

### Fase 3 — Vazio inteiro
1. As 9 ilhas (01–06, d, s, x) no `WorldStage`; todas as pontes; chefe (06, portão de 5 chaves) como barreira.
2. Zonas internas de atmosfera onde o diretor quiser (dado em JSON ao lado de `world_art.json`).
3. Coleira dos inimigos; encontros só na ilha ativa.
4. Montagem incremental na tela de entrada do mundo (uma ilha por quadro) se `build()` total passar de ~1 s no desktop.
5. Dungeons: volta ao `WorldStage` diante da entrada.
**Aceite**: rota completa 01→06 a pé em teste de integração (bot de rota existente: `world/world_route_check.gd`);
progressão RC12 intacta (cartas obrigatórias, chaves, chefe); nenhuma tela de carga entre ilhas.

### Fase 4 — ligar a rota
1. Portal do lobby → `world_void.tscn` (D3: uma tela de carga).
2. `WorldMap.cross()` deixa de ser usado no Vazio (mantido para compatibilidade/testes standalone).
3. Atualizar cenários visuais `world_*` que dependem de troca de cena; testes antigos de travessia passam a cobrir o modo
   standalone; novos testes cobrem o mundo.
**Aceite**: suíte completa sem falhas novas; APK de playtest.

### Fase 5 — próximo mundo
Mesmo molde para o mundo da Terra (`world_earth.tscn`); portal final do Vazio → tela de carga → Terra.

## 7. Riscos e como medir

| Risco | Onde | Mitigação |
|---|---|---|
| Muitas `PointLight2D` (braseiros, pedestais, inimigos) | GPU mobile | luzes de props fora da tela desligadas pelo ativador; medir nº visível |
| Tempo de montagem das 9 ilhas | entrada do mundo | montagem incremental na tela de carga |
| Navegação com 9 malhas | CPU | malhas só nas ilhas ativas + vizinhas, se necessário |
| Engasgo ao ativar ilha | costura | histerese + ativar antes da costura (na boca da ponte) |
| Inimigos presos na costura | IA | teste de perseguição pela ponte; `EnemyUnstick` já existe |
| Regressão das regiões standalone | testes | fase 1 sem mudança de comportamento; regiões continuam rodando sozinhas |

## 8. Regras do projeto (valem para todas as fases)

* Risco **Alto** pelo `CLAUDE.md` (cena principal, inimigos, navegação): seguir os 9 passos — `.\tools\gate.ps1 -Snapshot`
  no início de cada fase, teste que falha antes, cenário + regra em `coverage.json` para o comportamento novo (regra nova =
  perguntar antes, é política de gate), inspeção dos PNGs, `gate.ps1 -BaseRef <commit de início> -AllowedPaths …` no fim.
* Branch sugerida: `feature/open-world-void`, criada a partir de `feature/progression-rc12` (depende da RC12).
* Commits **locais**, sem push/merge; mensagens terminam com as linhas de atribuição do ambiente.
* Não editar `.tscn`/`.tres` como texto: usar `tools/edit-*.ps1`, scripts headless do Godot ou o MCP do editor. Não fechar
  o editor do usuário; parar só processos próprios, por PID.
* Não editar arte. Arte nova = pedido ao diretor (ele fornece).
* Não aprovar/sobrescrever baselines visuais; `NO-BASELINE` não é aprovação.
* Não mexer no perfil pessoal em `user://`; testes usam o testbed isolado.
* Testes: `tools\run_tests.ps1 -Path "res://tests/a.gd,…"`; suíte completa com `-TimeoutSec 2400` (leva ~6 min; já foi
  interrompida por falta de memória: rodar sem outra carga pesada). Cenários: `tools\visual\run_scenario.ps1`.
* Não alterar critérios dos gates (`tools/gate.ps1`, `tests/visual/coverage.json`) sem perguntar.
* APK: `tools\android\export_apk.ps1 -OutFile …` (nome com a versão); Drive privado só com pedido do diretor.

## 9. Pendências fora deste plano

* Medição no Tab S9 FE (D4).
* Árvores do lobby (quais remover/dar colisão): aguarda o diretor apontar no print.
* Arte pedida: chama dos braseiros (4–6 quadros), balanço da flor grande/arbusto, copas das árvores.
