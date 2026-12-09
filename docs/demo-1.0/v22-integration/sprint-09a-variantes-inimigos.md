# Sprint 09A — Variantes modulares de inimigos

Guia de criação/edição: `docs/enemy-variants.md`. Capturas reais e prancha: `sprint-09a-inimigos/`.
**Todos os valores novos são PROVISÓRIOS** (balanceamento e distribuição pelo mapa = Sprint 09B). Cartas, mana e HUD intactos.

## Auditoria
`EnemyEye` (Olhinho: alinha, atira reto) e `EnemyTriEye` (Porradeirinho: persegue e dá soco, `LEGACY_SPEED_FACTOR` 2 = 128 px/s medidos)
já eram cenas parametrizáveis por `speed`, `Health.max_health`, `MeleeCollisionBox.damage` e `Shooter`. Ponto de extensão escolhido:
`@export var definition: EnemyDefinition` nos dois scripts (null = original) + teleguiamento opcional em `Projectile`/`Shooter`.

## Arquitetura
`EnemyDefinition` (Resource, `enemies/defs`) + `EnemyCatalog` (registro/spawn) + `definition.apply()`. Nenhum script de IA duplicado.
Mudanças compartilhadas, todas desligadas por padrão: `Projectile` (teleguiado, vida útil, brilho), `Shooter` (repasse), `HurtBox`/
`MeleeCollisionBox` (dano fracionário só quando uma variante o define), driver de cenários (`spawn_enemy`, `clear_enemies`).
Antecipação (Olhinho T2/T3): parada + pulsos de brilho do sprite (`self_modulate`) e da luz do inimigo antes de atirar; cancelada se
ele apanha ou morre. A leitura do perigo não depende só da cor: T2 = 1 pulso/0,4 s, T3 = 2 pulsos/0,7 s + rajada em leque.

## Seis variantes
| id | Nome | Vida | Velocidade | Dano (PV) | Ataque |
|---|---|---|---|---|---|
| `eye_t1` | Olhinho Comum | 3 | 32 (igual) | 1 | tiro reto 180 px/s, ciclo 0,9 s (original) |
| `eye_t2` | Incandescente | 5 | 32 | 1,3 | 1 teleguiado: 140 px/s, curva ≤ 90°/s, 3,5 s de vida, voo reto 0,3 s; carga 0,4 s; pausa 0,6 s |
| `eye_t3` | Ardente | 9 | 32 | 1,0 por tiro (3 por rajada) | rajada de 3 teleguiados em leque 44°, 0,22 s entre tiros, 150 px/s, curva ≤ 75°/s; carga 0,7 s (2 pulsos); pausa 0,9 s |
| `melee_t1` | Porradeirinho Comum | 3 | 64 (128 px/s) | 1 | soco (original) |
| `melee_t2` | Acelerado | 6 | ×1,2 (77 → ~154 px/s) | 1,3 (≈130%) | soco |
| `melee_t3` | Frenético | 9 | ×1,4 (90 → ~179 px/s) | 1,6 (≈160%) | soco |
Velocidade do jogador = 160 px/s (esquiva 320): os teleguiados são mais lentos que a caminhada e curvam de forma limitada, então
andar em linha reta ou fazer um desvio lateral os escapa (teste `test_the_player_can_dodge_a_homing_shot_by_moving_sideways`).

## Arte
`tools/enemy_variants/recolor.py`: **colormap** (gradient map) sobre os PNG originais. As cores de corpo são ordenadas por luminância e lidas
em uma rampa por tier (mesma relação luz/sombra em todos os tiers, saturação baixa, corpo terroso: âmbar no T2, brasa no T3); os
**acentos** (pupila, detalhe, brilho do olho) ficam fora da rampa e são os pontos de saturação do inimigo; mesmas dimensões, alfa, contornos, silhueta e quadros. Contorno escuro levemente aquecido para não sumir em fundo
vermelho. Projétil teleguiado: arte laranja/vermelha própria, escala 1,3 e brilho próprio. `prancha_variantes.png`.

## Leitura no terreno vermelho (revisão)
O chão das regiões quentes ficava tão saturado quanto o inimigo. Agora `tools/enemy_variants/desaturate_regions.py` dessatura os atlas
04/05/06 (×0,80 / ×0,50 / ×0,42, idempotente a partir do commit 9e2b1ef9) e os perfis 05/06 tiveram ambiente, luz e névoa menos saturados
(`ambient_color` 05 = 0,58/0,50/0,54; 06 = 0,56/0,48/0,49). O terreno vira um vinho/terra apagado e os inimigos são os pontos de
saturação: `lineup_boss.png`, `terreno_05_dessaturado.png`, `terreno_06_dessaturado.png`.

## Resultados
Quick: lint/format limpos nos arquivos novos; `tests/test_enemy_variants.gd` 20/20. Integration (base Sprint 08): testes 241/241 (relacionados), lint e motor limpos, 51 cenários sem erro novo (32 reprovam só por diferença visual esperada ou falta de baseline).
Capturas: `lineup_cold.png`, `lineup_boss.png` (6 variantes no perfil frio e no perfil do boss), `race_mid.png` (T2/T3 chegam antes
do T1: x = 1023/1025 × 1069 aos 50 quadros), `rajada_t3_sequencia.png` (carga com 2 pulsos, rajada de 3 em leque, curvando).
Baselines dos 4 cenários novos: **não aprovados**.

## Limitações reais
* A leitura no perfil 06 melhorou com o terreno dessaturado, mas o T3 (brasa) e o chão quente continuam na mesma família de matiz;
  confira no playtest humano (`-Enemy`, F10 troca o perfil) e ajuste `SAT` em `desaturate_regions.py` ou o `ambient_color` do perfil.
* Dano fracionário depende do acúmulo de `Health.apply_damage` (padrão 1,1,2...), não de um dano real de 1,3.
* Os Olhinhos só atiram quando o jogador está alinhado ao seu raio de visão (IA original, não alterada).
* A arena `-Enemy` aumenta o alcance de perseguição para grupos distantes (só nela). Sem teste em aparelho móvel.
* Variantes não colocadas nos mapas (09B). `.import` dos PNG novos não versionados (o Godot os gera ao abrir o projeto).
