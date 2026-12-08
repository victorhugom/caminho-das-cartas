# V22 — Sistema modular de cartas: auditoria e proposta incremental

Data: 2026-12-08 · Estado: **PROPOSTA (nenhum código de jogo alterado)** · Pré-requisito cumprido: Sprint 02 fechada (`sprint-02-fire-meteor.md`).
Objetivo da direção: criar novas cartas/habilidades de forma rápida e automatizável, **sem tocar** Player, HUD, inventário, combate nem a infraestrutura de testes.

## 1. Auditoria (estado real do repositório)

### Já é reutilizável (não reescrever)
| Peça | Por quê serve |
|---|---|
| `AbilityDef` (RefCounted, 72 linhas) | Já é o "o que a carta É" em tempo de execução: `kind`, `delivery`, dano, custo, recarga, alcance (`target_range`, `target_range_min`), `area_radius`, textos, arte, `projectile_config`. HUD, deck, ritual, tooltip e Player **só leem o `AbilityDef`**: nenhum id de carta aparece em `gui/`, `deck_manager`, `ability_hud`, `card_view`, `run_card_state`. |
| `AbilityTuning.register(def)` / `unregister` / `_extra` | Já existe a porta para uma carta "de fora da tabela": `get_def`, `is_card` e o resto do jogo a aceitam **sem mudança no Player** (usada por 3 suítes de teste). |
| `ProfileCatalog.register_collection(id)` | Idem para o perfil/coleção permanente (ids desconhecidos em save são descartados com aviso, nunca fatais). |
| `RunCardState` / `DrawState` / `RunState` | Operam por id e por `AbilityTuning.is_card`; o sorteio usa a reserva do jogador, **não** uma tabela de loot global. Uma carta nova só entra no jogo se alguém a colocar numa reserva/pickup: já é "explícito". |
| `CardAim` (`target_point`, `show_preview`, `PreviewStyle`) | Mira e prévia genéricas por parâmetros (`range`, `range_min`, `radius`). |
| `HurtBox.take_hit(damage, source)`, `CombatFx`, `Health` | Contrato único de dano e feedback; qualquer módulo de entrega o usa. |
| Cenários (`ops`/`expect`/`coverage.json`) e `validate.ps1` | Já dirigidos por dados. |

### Dependências rígidas, duplicações e integração manual (o que impede "carta nova sem código")
1. **Uma carta = ~12 tabelas paralelas em 2 arquivos.** `AbilityTuning`: `_CARD_FOR`, `_ART`, `_TABLE`, `_TEXT`, `_KIND`, `_BEHAVIOR`, `_DELIVERY`, `CARD_IDS`, `PLAYTEST_DECK`/`LOADOUT`/`RESERVE`, `LEGACY_CARD_TO_ABILITY`, constantes `FIRE_METEOR_*`/`EARTH_SPIKE_*`; mais `ProfileCatalog.COLLECTION_IDS`. Esquecer uma = carta que carrega mas some do perfil ou do playtest.
2. **`Player._cast` ramifica por `Delivery`** (`if GROUND_SPIKES … elif METEOR … else projétil`, linhas ~652/671/676) e guarda estado por habilidade (`last_earth_spikes`, `last_fire_meteor`, `meteors_refused`) e prévia específica (`_sync_shot_preview` → `FireMeteor.sync_preview`). Cada entrega nova hoje obriga a mexer no Player, que está em **990/1000 linhas** (limite do lint).
3. **Parâmetros de entrega são constantes globais com o nome da carta** (`FIRE_METEOR_RADIUS`, `EARTH_SPIKE_COUNT`…): uma segunda carta-meteoro herdaria os números do Fogo. `FireMeteor.SHEET_DIR` e as folhas de `EarthSpikes` fixam as pastas de arte.
4. **Arena de playtest por habilidade** (`EarthPlaytest`, `FirePlaytest`, flags `-Earth`/`-Fire`, `debug_equip([...])` com ids fixos no Player, linhas ~278/281).
5. **Testes duplicam a fonte da verdade**: no Sprint 02 a recarga 0,50→0,90 exigiu editar **7 suítes** e 2 cenários, porque os números estão escritos nos testes. Os dois arquivos de testes por habilidade (≈26 casos) são específicos de cada carta.
6. **Simulador de balanceamento** lê os valores com regex sobre `ability_tuning.gd` (`tools/balance/read_code.mjs`): mover os dados para `.tres` exige adaptar o leitor.
7. **Regra do repositório**: `.tres` não se edita como texto (UIDs). O gerador de cartas precisa criar recursos pelo próprio Godot (`ResourceSaver` em script headless), não por texto.

## 2. Proposta

### 2.1 Fonte única: `CardDefinition` (Resource)
`cards/defs/<id>.tres` (um recurso por carta, `class_name CardDefinition`). Campos (todos `@export`, tipados):

| Grupo | Campos |
|---|---|
| Identidade | `id` (StringName, **imutável** após publicado: é o id de save), `display_name`, `description`, `element`, `rarity` |
| Números | `damage_mult`, `mana_cost`, `cooldown`, `uses` (segundo as regras atuais), `range_min`, `range_max`, `area_radius` |
| Entrega | `delivery: DeliveryModule` (sub-recurso com os parâmetros **da carta**) e `effects: Array[CardEffect]` (queima, lentidão… só quando existirem) |
| Arte | `card_bg`, `card_icon`, `cast_sheet`, `travel_sheet`, `impact_sheet` (SpriteFrames-like: folha + quadros + fps + escala) |
| Som | `sfx_cast`, `sfx_travel`, `sfx_impact` (vazios por padrão; o ElevenLabs entra depois) |
| Integração | `in_collection` (entra no perfil permanente), `playtest_loadout/reserve` (explícitos, padrão falso), `provisional` (números não definitivos até a economia de mana) |

`AbilityDef` **continua sendo a visão de execução**: `CardDefinition.to_ability_def()` o monta. Nenhum consumidor (HUD, deck, ritual, Player) muda.

### 2.2 `CardCatalog`: registro automático
- Varre `res://cards/defs/` uma vez (cache), valida e registra: `AbilityTuning.get_def/is_card` consultam o catálogo antes das tabelas legadas; `ProfileCatalog.is_collection_card` consulta `in_collection`; `PLAYTEST_*` vêm das flags.
- Em build exportado a varredura trata `.tres.remap`; o catálogo gera/valida um índice no teste de exportação (`check_export.ps1`) — risco conhecido, coberto por teste.
- **Loot e progressão**: nenhuma carta entra em pickup, reserva de run ou sorteio por existir no catálogo; só pelas flags acima ou por configuração explícita da fase. Ids persistentes e saves: as 6 cartas atuais mantêm os ids; ids desconhecidos continuam sendo descartados com aviso.

### 2.3 Módulos de entrega (`DeliveryModule`, Resource com script)
Interface mínima: `cast(ctx) -> Node` (ctx = jogador, `CardAim`, definição, ponto/direção, máscara de dano), `target_ok(ctx) -> bool`, `preview(ctx)`, `describe() -> String`. Cada módulo guarda **seus** parâmetros como `@export`.

| Módulo | Implementação (reaproveita o que existe) |
|---|---|
| `ProjectileDelivery` (+ múltiplos) | `Shooter.shoot_vector` já aceita `projectiles` e intervalo; parâmetros: quantidade, leque, intervalo |
| `SequentialDelivery` (ataques sequenciais) | generaliza `EarthSpikes` (contagem, espaçamento, intervalo, parada em parede) |
| `MeteorDelivery` | `FireMeteor` com raio, tempos, altura, escala do impacto e alcance **por carta** |
| `AreaBurstDelivery` (dano em área) | pequeno: reutiliza a consulta de área e a regra de proteção por parede já escritas no `FireMeteor` (`_hurt_area`/`line_clear`); extração só se o 2º uso confirmar o ganho |

`Player._cast` passa a um único ponto: `ctx = ...; node = def.delivery.cast(ctx)`; a validação do alvo e a prévia também delegam ao módulo. Os campos `last_*` viram um `last_delivery: Node`. **O Player encolhe e não muda mais por carta nova.** Módulo novo = um script novo + registro por `class_name`, sem tocar o motor.

### 2.4 Automação: `tools\new-card.ps1`
```
.\tools\new-card.ps1 -Id ember -Name "Brasa" -Element Fire -Template meteor -Damage 2 -Mana 8 -Cooldown 1.2 -Art fire_v04
```
Passos: valida id (minúsculo, único, sem colidir com ids de save), parâmetros (faixas) e módulo → **gera o `.tres` por um script Godot headless (`tools/new_card.gd` com `ResourceSaver`)**, sem editar texto → associa assets existentes (checa existência) → marca `provisional` → adiciona a carta ao playtest **só se** `-Playtest` → roda `validate.ps1 -Mode Quick` (inclui a suíte genérica abaixo). Plugin visual do editor: **não agora**.

### 2.5 Testes: uma suíte para todas as cartas
`test_card_catalog.gd` itera o catálogo: integridade de dados, existência dos assets, módulo compatível com o `kind`, consumo de mana e início de recarga por um lançamento real (fixture de jogador), execução básica do módulo (nasce e se limpa), registro (catálogo, perfil, HUD via `AbilityDef`). Custo por carta nova: **zero código de teste**. Testes específicos só para comportamento inédito (módulo novo). Os números aprovados de Terra/Fogo continuam em testes próprios (são decisões do diretor) — migrar para ler do recurso só com aprovação. Sem mutação por variação de carta; mutação só para módulos novos, por criticidade, no marco.

### 2.6 Compatibilidade
- Economia de mana futura (máx. 10, início 3): custo é um campo de dado; nenhuma tabela é reescrita agora. `provisional=true` impede consolidar balanceamento; revisão em lote quando a economia existir.
- Terra, Fogo e demais **não são migradas na fase 1-3**; cada uma só vira `.tres` quando o módulo equivalente estiver pronto e com os testes/cenários atuais passando sem alteração de valores (migração opcional, uma por vez).
- Simulador: `read_code.mjs` ganha leitura do catálogo (ou um export JSON gerado pelo `new_card`); relatórios históricos permanecem byte a byte.

## 3. Fases (cada uma entrega valor e é reversível)
| Fase | Entrega | Risco |
|---|---|---|
| **F1** | `CardDefinition` + `CardCatalog` + gancho em `AbilityTuning.get_def/is_card` e `ProfileCatalog`; suíte genérica; **nenhuma carta existente migra** | baixo (aditivo) |
| **F2** | `DeliveryModule` + `ProjectileDelivery`, `MeteorDelivery`, `SequentialDelivery` embrulhando o código atual; `Player._cast` com 1 ponto de entrega; Fogo/Terra preservados (testes e cenários atuais, sem mudar valores) | **médio** (toca `Player._cast`) |
| **F3** | Registro automático completo (perfil, playtest, HUD) + arena genérica `playtest.ps1 -Card <id>` que lê alcance/área do recurso | baixo |
| **F4** | `new-card.ps1` + **demonstração cronometrada**: criar uma carta nova só com módulos existentes (ex.: "Brasa", meteoro menor) ponta a ponta, sem tocar combate/Player | baixo |
| F5 (opcional) | migrar Fogo, depois Terra e as demais para `.tres`; simulador lê o catálogo | médio, uma por vez |

Critério de sucesso (item 8): ao fim da F4, `git diff` da carta demonstrativa mostra **apenas** `cards/defs/*.tres` (+ assets, se houver); `Player`, HUD, inventário, `CardAim` e testes existentes intactos; tempo real medido e registrado aqui.

## 4. Decisões pedidas (sem elas sigo o padrão em negrito)
1. Começar pela **F1 → F2 → F3 → F4** nessa ordem (F2 é a única que toca `Player._cast`).
2. Criar `.tres` por **script Godot headless** (não por texto): **sim**.
3. F5 (migrar as 6 cartas atuais) **fora deste ciclo**, até a economia de mana existir.
