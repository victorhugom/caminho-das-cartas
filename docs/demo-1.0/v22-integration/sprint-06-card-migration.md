# Sprint 06 — Consolidação da arquitetura modular de cartas (F5)

## 1. Fechamento da Sprint 05: `test_fire_meteor_player`
Não era instabilidade da máquina. Causa raiz: o teste fixava o cursor (`set_mouse_view_position`) **antes** de a câmera assentar; a conversão tela→mundo usa o transform do canvas do momento, e um transform ainda em movimento deixava o ponto de mira a ~153 px (e, no teste da parede, fora da linha da parede), daí "alcance 192 px" e "parede" falharem. Correção só no setup do teste (fixar o cursor depois de dois quadros de física). Código de produção intacto. Antes: 1–7 falhas por rodada isolada; depois: 10/10 e suíte completa verde.

## 2. Migração das 6 cartas
`basic water earth fire wind life` agora são `cards/defs/<id>.tres` (`CardDefinition`), gerados do `AbilityDef` antigo por `ResourceSaver` e **provados idênticos** por `tests/test_original_cards_migration.gd` contra `tests/data/original_cards_golden.json` (dump feito ANTES da migração: ids, tipo, entrega, dano, custo, recarga, alcance, área, raridade, arte, números dos módulos, cura). `CardDefinition` ganhou `kind` (SHOT/INSTANT), `effect` (Vidinha = `HealEffect.amount`, agora `@export`) e `sort_order`. Fogo = `MeteorDelivery`, Terra = `SequentialDelivery`, Água/Vento/Básico = `ProjectileDelivery` com `projectile_config`/velocidade (×1,15 já aplicada).

### Duplicações eliminadas
| Removido | Agora |
|---|---|
| `AbilityTuning._TABLE`, `_ART`, `_TEXT`, `_CARD_FOR`, `_DELIVERY`, `_KIND`, `_BEHAVIOR`, `PROJECTILE_SPEED_FACTOR`, `HEAL_AMOUNT` | o `.tres` de cada carta |
| `EARTH_SPIKE_*`, `FIRE_METEOR_*` (constantes) | campos do módulo em `fire.tres` / `earth.tres` |
| `ProfileCatalog.COLLECTION_IDS` | `in_collection` + `sort_order` → `ProfileCatalog.collection_ids()` |
| `AbilityTuning.shot_ids()` / ramo "carta original" do `new_card.gd` / leitura por regex do simulador | `CardCatalog.shot_ids()/ordered_ids()`, `-From` genérico, `catalog.json` |
| `AbilityTuning.is_legacy_id` protegendo ids das originais | duplicata no catálogo (as originais são cartas do catálogo); continua reservando ids de upgrades/unlocks |
Permanecem de propósito (distribuição/progressão, consumidores legítimos): `CARD_IDS`, `PLAYTEST_DECK/RESERVE`, loadouts, `LEGACY_CARD_TO_ABILITY` (pickups das masmorras), `legacy_module` (padrões para dublês de teste). Pendência: os `cards/configs/*.tres` legados (`CardConfig`, widget `Card` antigo e pickups) ainda carregam os próprios números legados; não alimentam mais o combate.

## 3. Ferramentas
`tools/edit-card.ps1` (consultar `-Show`, `-DryRun`, atributos, `-Params`, `-Set` genérico, `-Json/-Config`, assets, raridade; carrega→altera→salva, valida antes de gravar, preserva uid), `tools/card_editor.gd` (lógica comum a `new-card`/`edit-card`), `tools/export-catalog.ps1`. Tempo medido (`ember`: mana 8→3, recarga 1,2→0,8, `impact_scale` 1,5→1,8): editado em 32 s, validado (Quick da suíte do catálogo) em 69 s no total; recusa `mana 11` sem alterar nada.

## 4. Simulador
`tools/balance/run_catalog.mjs` + `lib/catalog_sim.mjs` consomem `tools/balance/data/catalog.json` (o Godot lê os `.tres`); relatório em `simulation-catalog.md`. Os relatórios históricos M4.x reproduzem-se do snapshot `data/legacy/code_baseline_m4_5.json`. Achado descritivo (não rebalanceado): com capacidade inicial 3, Fogo (4), Vento (5) e Vidinha (6) **não podem ser conjuradas** até a capacidade crescer; sustentado (0,5/s): Básico 0,5, Água 0,38, Terra 0,5 DPS (a mana segura todas).

## 5. Exportação
`check_export.ps1 -Boot` agora roda `cards/catalog_smoke.gd` dentro do pacote: as 6 cartas estão no pacote, carregam pelo catálogo, custo inteiro 1–10, arte e camadas orbitais presentes, nenhuma experimental no release. Resultado: `CATALOG_SMOKE_OK 6`.

## 6. Achado técnico
Carregar os `.tres` recarrega `card_catalog.gd` por referências cíclicas e reinicializa as variáveis estáticas **no meio** de `reload()`; por isso o registro é gravado no fim, por `CardCatalog._commit`, e `CardCatalog.scan(as_release)` devolve o resultado sem tocar em estado estático (testes e smoke usam `scan`).
