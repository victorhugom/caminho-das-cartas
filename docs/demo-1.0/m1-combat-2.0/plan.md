# Marco 1 — Combat 2.0: plano de implementação

Status: **proposta — aguardando aprovação** (decisões D-01 a D-06 em [../decisions.md](../decisions.md)).
Risco (CLAUDE.md): **Alto** (Player, combate, entrada/mobile) ⇒ fluxo completo dos 9 passos.

## 1. Como o combate funciona hoje (lido no código, não suposto)

```
_input(ui_attack)  ──►  Player.prepare_attack()            player/player.gd:172
                          is_atatcking = true
                          animation_player.play("attack_<last_anim_direction>", speed = CardDataProjectile.shoot_speed)
                               │  (faixa de chamada de método da animação)
                               ▼
                        Player.attack()                     player/player.gd:180
                          shooter.shoot(last_anim_direction, DPS)   ← direção = STRING "left/right/up/down"
                          card_hand.use_selected_card()             ← consome 1 uso da carta selecionada
                               ▼
                        Shooter.shoot(direction:String, count, target_location)   player/character_components/shooter.gd
                          origem = 1 de 4 Marker2D fixos (left/right/up/down)
                          count>1 ⇒ tween com shoot_interval (todos da MESMA posição travada)
                               ▼
                        Projectile.shoot(direction:String, target_location)        player/projectile.gd
                          Area2D movida em _process por position += dir*speed*delta (sem raycast)
                          some ao tocar Area/Body ou ao fim do DestructionTimer
```

Consequências medidas na leitura:

| Problema | Onde | Efeito para o jogador |
|---|---|---|
| Mira = direção do último movimento, 4 direções | `update_animation()` → `last_anim_direction` | não dá para recuar atirando; ângulos intermediários impossíveis |
| Movimento **bloqueado** durante a animação de ataque | `_physics_process`: `if ... current_animation.begins_with("attack"): return` e `if is_atatcking == false` antes de `move_and_slide()` | personagem "congela" a cada tiro; cadência real = duração da animação ÷ `shoot_speed` |
| Disparo atrasado pela animação | tiro sai no keyframe da faixa de método, não no clique | latência perceptível entre clique e projétil |
| Ataque via `_input` (não `_unhandled_input`) | `player.gd:120` | clique sobre a UI (cartas do HUD) também atira |
| Origem fixa por marcador | `Shooter` | com 360° a origem precisa girar |
| Projétil nasce sem checar parede | `Shooter._shoot` | marcador do outro lado de parede fina ⇒ projétil "atravessa" |
| `Shooter` é **compartilhado** com `EnemyEye` (`enemies/enemy_eye.gd:176`, usa `target_location`) | — | a API em string precisa continuar funcionando |

Cadência e dano preservados = referência a manter: dano por projétil vem de `ProjectileConfig.damage`; quantidade de projéteis = `CardDataProjectile.DPS`
(nome enganoso: é contagem, não dano/s); intervalo entre eles = `shoot_interval`; ritmo entre cliques = duração de `attack_*` ÷ `shoot_speed`.

Valores medidos em `player/player.tscn`: `attack_down/left/up` = 0,5 s, `attack_right` = 0,6 s (assimetria a decidir: manter ou igualar);
`attack()` é chamado aos 0,3 s (0,4 s em `attack_down`). Ou seja, hoje: **latência de 0,3–0,4 s** entre clique e projétil (÷ `shoot_speed`; ar e água
usam 2) e cadência de ~2 disparos/s com a carta básica. Marcadores do `Shooter`: esquerda (-15,-16), direita (15,-16), cima (1,-50), baixo (1,-3).
Atenção: `ui_dash` e `ui_block` compartilham RMB/Shift, e `ui_draw_cards` e `ui_special_attack` compartilham `Q` — resolver no M1 (dash) e no M2 (Q).

## 2. Arquitetura proposta (mínima, aditiva)

Novo componente **`CardAim`** (`player/character_components/card_aim.gd` + `.tscn`), filho do `Player`:

```
Player (CharacterBody2D)
├── CardAim (Node2D)                 posição = centro do corpo (offset ~ (0,-8), ajustável)
│   ├── Pivot (Node2D)               rotation = ângulo da mira (atualizado em _process → sem 1 quadro de atraso)
│   │   └── OrbitCard (Sprite2D)     a carta mágica, a `orbit_radius` px; não gira de cabeça para baixo (flip_v quando |ângulo|>90°)
│   │       └── Muzzle (Marker2D)    ponto de emissão (ponta da carta)
│   ├── MuzzleFlash / Particles      feedback local (CPUParticles2D: barato e determinístico p/ cenários)
│   └── (sem física própria)
├── Shooter (existente)              ganha API vetorial; API string intacta para inimigos
```

Responsabilidades:

* **`CardAim`** — só mira: `aim_direction: Vector2`, `aim_angle`, `get_muzzle_position()`, `get_safe_spawn(origin_from)`, `play_recoil()`.
  Não decide *quando* atirar nem *qual* carta (isso continua no `Player`/`CardHand`).
* **Fonte da mira** (estratégia simples, sem classes extras no início): `aim_source` enum `MOUSE | MOVE_DIRECTION | STICK`
  * `MOUSE` (PC, padrão): `get_global_mouse_position()` no próprio `CardAim` (CanvasItem ⇒ já inclui câmera, zoom e stretch `canvas_items`).
  * `MOVE_DIRECTION` (mobile atual): mira = último vetor de movimento **contínuo** (não mais só 4 direções). Mantém o `AttackButton` como está.
  * `STICK` (futuro): eixo direito/joystick virtual direito; previsto no enum e em `aim_override`, **não** implementado no M1.
  * `aim_override: Vector2` (testes e cenários): se definido, ignora o mouse. Torna os cenários determinísticos sem depender de
    como o motor injeta movimento de mouse (risco R-T2).
* **`Shooter`** — adiciona `shoot_vector(origin: Vector2, direction: Vector2, count: int)`; `shoot(direction: String, ...)` passa a ser um
  adaptador para o novo (mesmo comportamento para o `EnemyEye`, coberto por teste de caracterização antes da mudança).
* **`Projectile`** — adiciona `launch(direction: Vector2)`: `rotation = direction.angle()`, sem `flip_h`. `shoot(String)` continua.
  Anti-túnel: velocidade atual máx. 300 px/s ⇒ 5 px/quadro a 60 FPS, menor que as paredes de 16/32 px ⇒ `ShapeCast` por quadro **não** é necessário
  agora (fica P2 se surgir carta rápida).
* **Origem segura (paredes)** — no disparo: `intersect_ray(centro_do_corpo → muzzle)` com a máscara das paredes do projétil.
  Se bater: o projétil nasce no ponto de colisão recuado 2 px e **dispara o impacto imediatamente** (faísca na parede, consome o uso, como no mundo real).
  Alternativa a decidir (D-06): não disparar e não consumir. Recomendo impacto imediato (feedback claro, sem "clique morto").

### Animação (decisão D-03)

A arte atual tem corpo em 4 direções e `attack_*` substitui o ciclo de caminhada. Opções:

| | Como fica | Prós | Contras |
|---|---|---|---|
| **A (recomendada p/ protótipo)** | Corpo continua em `walk_/idle_` mas **virado para o quadrante da mira** enquanto atira (e por ~0,4 s depois). Toda a leitura 360° vem da carta orbitando + flash. Sem bloqueio de movimento. | zero arte nova; responsivo; "moonwalk" controlado comum em top-down | andar para trás usa a caminhada de frente (pode parecer estranho; validar no playtest) |
| B | `attack_*` toca como pose curta (~0,15 s) **sem** bloquear o movimento | aproveita a pose de conjuração existente | a pose desliza pelo chão enquanto anda |
| C (P1/P2, arte) | Camada de braço/mão separada ou frames "andar conjurando" | o mais polido | exige produção de arte (M3) |

O disparo deixa de esperar o keyframe: sai **no clique** (no quadro da entrada). A faixa de método `attack` nas animações deixa de ser o gatilho
(remover a chamada da faixa via MCP, não editar `.tscn` como texto).

### Cadência e entrada

* `fire_cooldown` explícito por carta = **derivado do ritmo atual** (duração de `attack_<dir>` ÷ `shoot_speed`) para não mudar o balanceamento
  no M1. Novo campo opcional em `CardDataProjectile` (`fire_cooldown: float = -1` ⇒ "usar valor derivado"), retrocompatível com os `.tres`.
* Segurar para atirar (D-04): proposta = segurar o botão dispara na cadência; clique isolado continua funcionando.
* Ataque migra de `_input` para `_unhandled_input` (clique em UI não atira). O filtro `Helper.is_touch_emulated_mouse` **permanece** — continua
  impedindo ataques involuntários pelo joystick (cenários `joystick_touch` e `touch_attack_inputs` são regressão obrigatória).
* Espaço (`ui_attack`) também atira na direção do mouse no PC.
* Cursor: retícula simples de pixel art (`Input.set_custom_mouse_cursor`) com hotspot central — placeholder até o design system (M4).

### Feedback ("proporcional ao estilo")

Recuo da carta (−3 px no raio, retorno em 0,08 s via tween) · flash aditivo curto na carta · 4–6 partículas na boca · partículas de impacto no
`show_hit` do projétil · leve brilho na cor do elemento da carta selecionada (`ProjectileConfig.element`). **Sem** screen shake no tiro do jogador
(reservar o `Shaker` para dano/explosões). Sem `PointLight2D` no M1 (custo e leitura; reavaliar no M3).

## 3. Etapas (cada uma verificável e reversível)

| # | Etapa | Prova (antes ⇒ depois) | Tam. |
|---|---|---|---|
| 0 | `gate.ps1 -Snapshot`; branch `demo/m1-combat-aim` a partir da base consolidada | snapshot registrado | P |
| 1 | **Testes de caracterização** do que deve ser preservado: `Shooter.shoot("left", n)` (origem, direção, n projéteis) usado pelo `EnemyEye`; consumo de 1 uso por ataque; carta básica infinita | gdUnit verde no código atual | P |
| 2 | Driver de cenários: op `aim` (define `aim_override`) e op `mouse_move` (InputEventMouseMotion) — **única extensão de ferramental**, necessária para provar a mira | cenário mínimo executa as duas ops | P |
| 3 | `Projectile.launch(Vector2)` + `Shooter.shoot_vector` + adaptador string | testes do passo 1 continuam verdes; novos testes de ângulo (0°, 45°, 135°, 200°, 315°) | P |
| 4 | `CardAim` (cena + script tipado): pivô, carta orbitando, muzzle, `aim_override`, fontes MOUSE/MOVE_DIRECTION | gdUnit: ângulo/posição do muzzle para alvos conhecidos, com câmera em zoom 1/2/3 (transformações de canvas) | M |
| 5 | Ligar no `Player`: disparo no clique a partir do muzzle; remover bloqueio de movimento; corpo vira para o quadrante da mira (opção A); `_unhandled_input` | cenário `combat_aim_360` (abaixo) | M |
| 6 | Origem segura junto a paredes | cenário `combat_aim_wall` + gdUnit do `get_safe_spawn` | P |
| 7 | Cadência explícita derivada + segurar para atirar | gdUnit: N disparos em T segundos = cadência antiga ±1 quadro | P |
| 8 | Feedback (recuo, flash, partículas, impacto, retícula) | inspeção dos PNGs + gravação | M |
| 9 | Regressão: suíte completa (`joystick_touch`, `touch_attack_inputs`, `combat_attack`, `card_use_and_draw`, `damage_taken`), `determinism.ps1 -Runs 3`, `gate.ps1` | relatórios + resumo `summarize.mjs` | P |
| 10 | **Gravação real** (`run_scenario.ps1 -Record`) de uma luta + sessão manual sua no editor | `movie.avi` + nota de playtest | P |

### Cenários novos (com `expect` sobre estado, não só imagem)

* `combat_aim_360`: inimigo estacionário; 8 ângulos + 3 intermediários (ex.: 22°, 157°, 290°) via `aim`; sondas: `aim_angle`, posição do muzzle,
  direção de cada projétil criado (±0,5°), origem = muzzle (±1 px).
* `combat_move_and_shoot`: segurar `ui_left` e atirar para a direita; espera: `velocity.x < 0` em **todos** os quadros do disparo; projéteis com `dir.x > 0`.
* `combat_aim_wall`: jogador encostado na parede, mira através dela; espera: nenhum projétil com posição do outro lado; impacto registrado.
* `combat_aim_camera`: mira com mouse real (`mouse_move`) enquanto a câmera segue o jogador e com zoom 1 e 3; espera: direção do projétil = direção
  (jogador → ponto do mundo sob o cursor) ±1°. **Se** a injeção de movimento do mouse não atualizar `get_global_mouse_position()` no motor, este
  cenário vira teste gdUnit da conversão tela→mundo + checagem manual (registrado como limitação).
* `combat_cadence`: segurar ataque 3 s; espera: nº de projéteis e usos consumidos = cadência de referência.
* Resoluções: rodar `combat_aim_camera` em janelas 960×540, 1280×720 e 1920×1080.

## 4. Critérios de aceite do M1

1. Disparo em qualquer ângulo, inclusive intermediários (erro ≤ 0,5° entre mira e direção do projétil) — cenário + gdUnit.
2. Mover e atirar ao mesmo tempo, em direções opostas, sem parada do personagem — cenário.
3. Projétil sempre nasce no muzzle **ou** no ponto seguro antes da parede; nenhum projétil do jogador do outro lado de parede — cenário.
4. Mira correta com câmera em movimento, zoom 1–3 e 3 resoluções — cenário/gdUnit (ver ressalva acima).
5. Dano por projétil, nº de projéteis por carta e cadência iguais aos de hoje (±1 quadro); consumo de usos igual — gdUnit.
6. `EnemyEye` atira exatamente como antes — teste de caracterização.
7. Nenhum ataque involuntário: `joystick_touch`, `touch_attack_inputs` verdes; clique em carta do HUD não atira.
8. Latência clique→projétil ≤ 1 quadro de física (medido pela sonda).
9. Sem erro novo no log; determinismo 3/3; `gate.ps1` verde (exceto pendências de baseline já conhecidas, se ainda não aprovadas).
10. Gravação de gameplay entregue + sua avaliação de sensação ("game feel") — **aceite humano**, não automatizável.

## 5. Fora do escopo do M1

Mudança de regras de cartas (M2), arte nova do personagem (M3), retícula final e HUD (M4), mira por joystick direito (só preparada), balanceamento.
