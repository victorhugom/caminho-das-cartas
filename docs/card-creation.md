# Criação de cartas (guia para agentes e humanos)

Uma carta nova feita de **módulos existentes** é só um arquivo `cards/defs/<id>.tres`. Nenhum código do Player, HUD, inventário ou combate muda.
Arquitetura e decisões: `docs/demo-1.0/v22-integration/card-system-architecture.md` (D-113). Metodologia de testes: `docs/ai-dev-environment/validation.md`.

## 1. Criar (um comando, ~1 min)
```powershell
.\tools\new-card.ps1 -Id ember -Name "Brasa" -Element Fire -Delivery meteor -Damage 1.5 -Mana 8 -Cooldown 1.2 `
    -RangeMin 40 -RangeMax 150 -AreaRadius 24 -Params @{ conjure = 0.2; fall = 0.2; height = 120; impact_scale = 1.5 }
.\tools\new-card.ps1 -Config tools\cards\minha_carta.json        # ou -Json '{...}' (ideal para agentes)
.\tools\new-card.ps1 ... -DryRun                                  # só valida/mostra a configuração
```
A ferramenta valida id/parâmetros/assets, **recusa sobrescrever** carta existente, gera o `.tres` pelo Godot headless (`ResourceSaver`; nunca edite `.tres` como texto), roda o Quick com a suíte genérica e imprime o comando do playtest e o tempo. Códigos de saída: 0 ok · 1 config inválida/conflito/validação falhou · 2 infraestrutura · 3 outra validação em curso.

## 2. Duplicar uma carta existente
`-From <id>` copia uma carta do catálogo **ou uma original** (`fire`, `water`, `wind`, `earth`) e aplica por cima o que você informar:
```powershell
.\tools\new-card.ps1 -Id water_lance -From water -Name "Lança d'água" -Damage 2 -Mana 10 -Cooldown 0.6 -Params @{ count = 2; interval = 0.12 }
```
A cópia sempre nasce `experimental`, fora da coleção e de qualquer reserva.

## 3. Playtest
```powershell
.\tools\playtest.ps1 -Fresh -Card ember     # arena genérica: 1 alvo, grupos, alvos móveis, parede, sala fechada, Eyes vivos,
                                            # anéis de alcance da carta, números dela na tela; mão = Básico, a carta (tecla 2), Fogo
```
Dentro da arena (só debug): **F6/F7** troca para a carta anterior/próxima (as 5 originais + o catálogo) sem reiniciar; **F8** percorre as raridades da carta orbital; mana (Sprint 05): **F9** / **Shift+F9** capacidade +1 / −1 (3..10), **F10** velocidade de regeneração (0,25 · 0,5 · 1 · 2 /s), **F11** encher, **F12** regeneração ×3 por 8 s; a linha de mana na arena mostra saldo, capacidade e taxa. Mana, recarga e conjuração são os reais. Funciona para cartas originais e do catálogo.

## 4. Campos (`CardDefinition`, JSON do `new-card`)
| Grupo | Campo (JSON) | Notas |
|---|---|---|
| Identidade | `id` | `^[a-z][a-z0-9_]{1,31}$`, **estável** (é o id nos saves), único, = nome do arquivo; ids das cartas originais e upgrades são reservados |
| | `name`, `description`, `element` (Neutral Water Earth Fire Air SUPER), `rarity` (COMMON UNCOMMON RARE EPIC) | |
| Números | `damage` (× dano base 1,0), `mana` (**inteiro de 1 a 10 unidades**; o `new-card` e o catálogo recusam fracionário, 0 ou >10), `cooldown` (0,05–60 s), `range_min`, `range_max`, `area_radius` | faixas validadas; `provisional=true` até a nova economia de mana |
| Entrega | `delivery` + `params` | ver §5; `from` herda de outra carta |
| Arte | `art.card_bg`, `art.card_icon`, `art.sheet_dir`, `art.orbit_key` (carta orbital: basico rajada pesado fogo agua terra ar; vazio = pelo elemento; a raridade da carta escolhe borda e aura) | sem arte ⇒ `placeholder` automático (só em carta `experimental`) |
| Som | `sounds.cast/travel/impact` | só referência; nada toca ainda (etapa de áudio) |
| Disponibilidade | `experimental` (padrão **true**; só em build de debug), `placeholder`, `in_collection`, `playtest_reserve`, `provisional` | padrões **false**: estar no catálogo **não** põe a carta em progressão, loot nem reserva inicial |

## 5. Módulos de entrega (`player/abilities/delivery/`)
| `delivery` | Faz | `params` |
|---|---|---|
| `projectile` | projétil simples ou rajada (múltiplos) | `count`, `interval`, `speed`, `scale`, `behavior`, `projectile_config` (caminho de um `ProjectileConfig` existente; obrigatório se não vier de `-From`) |
| `sequential` | golpes em linha, um após o outro, parando na parede (EarthSpikes); o último explode em `area_radius` | `count`, `spacing`, `interval`, `hit_radius`; arte: 6 folhas em `sheet_dir` (`cast dust small medium large aoe`) |
| `meteor` | ponto no chão (cursor limitado a `range_min..range_max`) → conjuração → queda → dano só no impacto, paredes protegem, ponto ilegal recusado sem custo | `conjure`, `fall`, `height`, `impact_scale`; arte: `conjuracao percurso impacto` em `sheet_dir` |
| `area_burst` | o meteoro sem queda: área no ponto, instantânea ou após `conjure` s | `conjure` (atraso), `impact_scale`; arte: `impacto` |

Exemplos de JSON: `{"id":"spark","from":"water","name":"Faísca","damage":1,"mana":4,"cooldown":0.3}` ·
`{"id":"quake","delivery":"sequential","element":"Earth","damage":2,"mana":9,"cooldown":1.4,"params":{"count":7,"spacing":24}}` ·
`{"id":"blast","delivery":"area_burst","element":"Fire","damage":2,"mana":10,"cooldown":1,"range_min":30,"range_max":120,"area_radius":40,"art":{"sheet_dir":"res://assets/props/projectile/fire_v04"}}`.

## 6. Convenções de assets
- Folhas de sprite: PNG em faixa horizontal, 8 quadros 32×32 (12 FPS), em `assets/props/projectile/<nome>/`; a pasta vai em `art.sheet_dir`. Pivôs/ordem como em `fire_v04` e `earth_v04`.
- Carta orbital (V2.2, Sprint 04): `assets/cards/orbital_v03/` = camadas 16×24 (base, símbolo) + borda por raridade + aura 12×40×40; composição e escala nativas em `OrbitalArt`. Projétil: pasta com `conjuracao/percurso/impacto.png` (8×32×32, 12 FPS) apontada por `ProjectileConfig.art_dir` (já há `basic_v02 water_v02 air_v02 burst_v02 heavy_v02`). Mapeamento e auditoria: `docs/demo-1.0/v22-integration/sprint-04-visual-integration.md`.
- Face da carta: `assets/cards/<elemento>/<elemento>cardbg.png` e `...shooticon.png` (usados como placeholder pelo elemento quando faltam).
- Placeholders são **explícitos** (`placeholder=true`, `experimental=true`); arte definitiva só com aprovação do diretor. Nunca gerar áudio/arte nova aqui.

## 7. Comportamento inédito (a única situação que exige código)
1. `player/abilities/delivery/<nome>_delivery.gd`: `class_name XDelivery extends DeliveryModule`; campos `@export` = parâmetros da carta; sobrescreva `kind_name`, `cast(ctx)` (e `target_ok`, `ground_point`, `validate`, `required_sheets` se precisar). `CastContext` traz jogador, `def`, mira, tiro, ponto, máscara e shooter.
2. Uma linha em `DeliveryModule.KINDS` (chave → caminho). 
3. Um teste do comportamento novo (como `tests/test_delivery_modules.gd`); a suíte genérica já cobre catálogo, assets, mana/recarga e execução.
Não ponha números de uma carta dentro do módulo: eles vêm do módulo/def da carta.

## 8. Testes
```powershell
.\tools\validate.ps1                                  # Quick: o que mudou
.\tools\validate.ps1 -Tests tests/test_card_catalog.gd   # só o catálogo (o que o new-card roda)
.\tools\validate.ps1 -Mode Integration                # ao fechar um conjunto de funcionalidades
```
`tests/test_card_catalog.gd` valida **todas** as cartas do catálogo (integridade, ids, assets, módulo, registro, mana/recarga/execução num Player real) e detecta configurações inválidas: **não escreva suíte por carta**. Sem mutação para variações de carta.

## 9. Limites conhecidos
- As 6 cartas originais ainda vivem em `AbilityTuning` (migração = F5, após a economia de mana); o simulador de balanceamento **não** representa as cartas do catálogo.
- Cartas `experimental` só existem em builds de debug. O catálogo lista `cards/defs/` com `ResourceLoader.list_directory` (feito para builds exportadas); a exportação real com cartas não-experimentais ainda não foi exercitada.
- Sons e arte de carta não têm reprodução/seleção por carta além das referências guardadas.
