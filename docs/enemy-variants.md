# Variantes de inimigos — como criar, editar e testar (Sprint 09A + 09B)

> **Sprint 09B — leia antes de mexer na arte.** Os recolors da 09A (`assets/enemies/variants/eye_t*.png`, `melee_t*.png`, gerados por
> colormap) **foram rejeitados** pela direção de arte e **removidos**; `tools/enemy_variants/recolor.py` está descontinuado (recusa
> rodar). A arte dos tiers é **exclusivamente** o pacote `OMDC_Enemy_Tiers_V01`: `assets/enemies/tiers/{eye,trieye}/{basic,medium,advanced}/`
> (T1 = Basic, Coral aprovado; T2 = Medium; T3 = Advanced), auras em `assets/enemies/tiers/vfx/{medium,advanced}_{back,front}.png`
> (12 quadros 64x64, 10 FPS) e o Xamã em `assets/enemies/xama/` (V02.2; Medium/Advanced em `xama/tiers/`, arte futura, não jogável).
> **Proibido** recolorir, dessaturar ou modular os sprites novos. Só os projéteis (`variants/eye_projectile_t2/t3.png`) seguem os de 09A.
> Máscaras de emissão do pacote (`emission/`) **não** foram importadas (opcionais; a aura já dá a leitura).
> A aura é o nó `Aura` de `EnemyAura` (camadas `Back`/`Front`, y-sort, desliga na morte); Basic não tem.
> Registro de pacotes e SHA-256: `assets/enemies/tiers/LEIA-ME.md`, `manifest.json`, `assets/enemies/xama/`.

## Xamã (Sprint 09B) — suporte e encantamentos temporários
`xama_t1` (família `xama`, `attack_behavior = SUPPORT`, cena `enemies/enemyXama.tscn`, script `EnemyXama`): 7 PV, 75% da velocidade do
Olhinho (24 px/s), recua para manter `keep_distance`, procura aliados, conjura (animação `attack_*`, liberação no quadro
`support_cast_frame` = 5, **uma vez por conjuração**) e encanta todo aliado a ≤ `support_radius` (128 px): +25% de dano, +20% de
velocidade, 5 s, recarga 8 s. Não ataca, não cura, não invoca, não encanta Xamãs. A morte interrompe a conjuração e dissolve os
encantamentos que só ele sustentava; é removido só após a animação `death`. Tudo configurável em `EnemyDefinition` (grupo "Suporte").
**Sistema modular:** `EnemyBuffSpec` (o que o efeito faz) + `EnemyBuffs` (nó `Buffs` em cada inimigo; `damage_multiplier()`,
`speed_multiplier()`, fontes por efeito, renovação sem acúmulo, limpeza por morte/expiração) + `EnemyBuffMark` (marca verde
discreta). Os scripts leem o multiplicador **na hora de usar** (projéteis já disparados não mudam; dano fracionário preservado);
nenhum atributo original é alterado. Apoio novo = outro `EnemyBuffSpec`, sem tocar nos inimigos. Distribuição inicial por região
(referência da 09C): `docs/demo-1.0/v22-integration/sprint-09c-distribuicao-inimigos.md`.
Playtest: `-Enemy`, F1 até "xama"; **Ctrl+F3** Xamã sozinho · **F4** +3 Olhinhos · **F5** +3 Porradeirinhos · **F6** misto T1/T2/T3 ·
**F7** dois Xamãs · **F8** mata os Xamãs · **F9** força a conjuração · **F10** mata um Xamã conjurando (interrompe).
Gancho de áudio reservado: sinais `cast_started`, `cast_released`, `died` (sem áudio nesta sprint).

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
| Arte | `assets/enemies/tiers/...` (pacote Enemy Tiers V01, ver topo); NÃO gerada por código |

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
**Arte nova:** entregue pela direção de arte (pacote PNG); aponte `sprite_sheet`/`aura_back`/`aura_front` na definição
(`-Json '{"set":{"aura_offset":[0,-16]}}'`; vetores como `[x, y]`). Nunca gere ou recolora imagem para recriar o inimigo.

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
