# Variantes de inimigos — como criar, editar e testar (Sprint 09A)

Cada variante é **um dado**: `enemies/defs/<id>.tres` (`EnemyDefinition`). A IA continua sendo a dos scripts existentes
(`EnemyEye` = Olhinho, `EnemyTriEye` = Porradeirinho): a definição troca números, arte e o comportamento de ataque entre os
que o script já sabe fazer. **Variante nova baseada em comportamento existente = só um `.tres`; nenhum código de IA muda.**
Os inimigos originais (`enemies/enemyEye.tscn`, `enemyTriEye.tscn`) continuam sem definição = tier 1; ids e cenas preservados.

## Peças
| Peça | Arquivo |
|---|---|
| Dado | `enemies/enemy_definition.gd` (`EnemyDefinition`) + `enemies/defs/*.tres` |
| Registro/criação | `enemies/enemy_catalog.gd`: `EnemyCatalog.spawn(&"eye_t2", parent, position)`, `ids()`, `family()`, `get_def()` |
| Aplicação | `definition.apply(enemy)` no `_ready` do inimigo (vida, velocidade, alcance, arte, luz, dano corpo a corpo) |
| Teleguiado | `Projectile` (`homing_*`, `lifetime`) e `Shooter` (`homing_*`, `projectile_lifetime`): desligado por padrão, só inimigos o ligam |
| Arte | `assets/enemies/variants/*.png`, gerada por `tools/enemy_variants/recolor.py` a partir dos PNG originais (troca 1-para-1 de paleta) |

## Campos principais
`id` (`<familia>_t<tier>`), `family` (`eye`|`melee`), `tier` 1–3, `scene_path`, `max_health`, `speed_scale` (× a velocidade da
cena; arredondada, a velocidade é inteira), `chase_range_scale`, `attack_behavior` (`STRAIGHT`|`HOMING`|`MELEE`), `damage`
(PV, fracionário), `attack_cooldown`, `telegraph_seconds`/`telegraph_pulses` (antecipação), `projectile_count`,
`burst_interval`, `burst_spread_degrees`, `projectile_speed`, `projectile_scale`, `homing_turn_degrees` (velocidade angular
máxima), `projectile_lifetime`, `homing_delay` (voo reto antes de curvar), `sprite_sheet`, `projectile_sheet`, `light_color`,
`projectile_glow`. Validação: `EnemyDefinition.problems()` (teleguiado sem curva/vida útil, rajada sem intervalo, cena
inexistente...).

## Criar / editar (nunca edite o `.tres` como texto)
```powershell
.\tools\edit-enemy.ps1 -List                                   # as variantes e seus números
.\tools\edit-enemy.ps1 -Id eye_t2 -Show                        # todos os campos de uma
.\tools\edit-enemy.ps1 -Id eye_t4 -From eye_t2 -Json '{"set":{"max_health":7,"projectile_count":2,"burst_interval":0.3,"homing_turn_degrees":70}}'
.\tools\edit-enemy.ps1 -Id melee_t2 -Json '{"set":{"speed_scale":1.25,"damage":1.4}}'        # editar
.\tools\edit-enemy.ps1 -Config variantes.json                  # várias: [{"id","from","set":{...}}]
```
Cores `"#rrggbb"`, texturas `"res://...png"`, `attack_behavior` por nome. Valida antes de gravar (~35 s por causa do import).
**Arte nova:** ajuste as rampas e os acentos do tier em `tools/enemy_variants/recolor.py` (colormap por luminância; acentos saturados), rode `python -I tools/enemy_variants/recolor.py` e aponte
`sprite_sheet`/`projectile_sheet` na definição. Nunca gere imagem para recriar o inimigo.

## Testar
* `tests/test_enemy_variants.gd` é **genérico**: percorre `EnemyCatalog` (dados válidos, tier 1 = original, números aplicados à cena,
  rajada configurada, teleguiado: curva limitada, voo reto inicial, esquiva possível, vida útil, parede, limpeza, dano acumulado).
  Variante nova entra nas regras sozinha. `.\tools\validate.ps1 -Mode Quick -Tests tests\test_enemy_variants.gd`
* Visual: cenários `enemy_variants_lineup`, `enemy_homing_combat`, `enemy_burst_t3`, `enemy_melee_race` (op `spawn_enemy`/`clear_enemies`
  do driver).
* Arena de playtest: `.\tools\playtest.ps1 -Fresh -Enemy` — F1 família, F2 tier, F3 um (na direção do mouse), F4 grupo de 4,
  F5 grupo misto (as 6), F6 corrida dos 3 Porradeirinhos a 300 px, F7 paredes de teste, F8 limpar/reiniciar, F9 encher vida e mana,
  F10 / Shift+F10 perfil ambiental (compara contraste nas regiões frias e quentes), F11 painel (vida, velocidade em px/s, dano), F12 relatório.

## Decisão de dano (registrada)
A vida do jogador é inteira (1 PV), mas `Health.apply_damage` já acumula o resto fracionário (é o que as cartas usam). Variantes
usam esse mesmo caminho (`HurtBox.take_hit`) quando `MeleeCollisionBox.damage_amount >= 0`: 1,3 PV = 1, 1, 2, 1, 1, 2... (média
1,3), 1,6 PV = 1, 2, 1, 2, 2... Inimigos sem variante seguem pelo caminho inteiro de sempre. Nenhuma mecânica nova, HUD intocada.
