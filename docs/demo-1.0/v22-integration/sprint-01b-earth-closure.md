# V22 Sprint 01B — Fechamento da Terra V04

Data: 2026-12-08 · Branch `demo/v22-earth-spikes` (sem push, sem merge) · Parâmetros inalterados: 5 espigões, 32 px, alcance 160 px, 0,08 s, raio 14 px, área final 32 px, dano 3 (uma vez por inimigo), 1,10 s, 10 MP, usos atuais. A economia global de mana não foi tocada.

## 1. Correção da altura dos espigões

**Diagnóstico.** A linha nascia na posição da carta orbital: a carta gira a ~18 px do centro do jogador, que fica ~16 px acima da posição dele (os pés), então a base dos espigões ficava ~16–34 px acima do chão, conforme a direção. Descer só o sprite deixaria o dano e a parede no plano antigo; por isso foi corrigido o **plano** da linha, não o desenho.

**Solução (dentro da arquitetura atual).** `EarthSpikes.cast(..., ground_y)`:
- a **carta continua sendo a origem visual** (o sprite `cast` fica nela e o disparo continua validado por `solve_shot` no plano da carta);
- a linha começa **sob a carta, na linha de pés do jogador** (`ground_start = (x da carta, y dos pés)`) e segue a mira em 360° nesse plano;
- os **espigões, os círculos de acerto de 14 px e a área final de 32 px** usam esse mesmo ponto do chão; o hurt box de um Eye alcança 33 px acima dos pés, então um alvo em pé na linha é atingido pelo espigão cuja base está sob ele;
- o **raio da parede** corre no mesmo plano (agora com `hit_from_inside`, para uma parede que já contém o ponto de partida cortar a linha);
- cada espigão é **um nó próprio sob a cena**, na posição da base: níveis com y-sort ordenam espigão e atores pela base (espigão ao norte fica atrás do jogador, ao sul fica na frente); nenhum deslocamento fixo.

Arte: os mesmos 6 sprites aprovados, nenhum regenerado.

Limite conhecido: se os pés do jogador estiverem dentro de um colisor de parede (a carta passou no `solve_shot`), a linha sai vazia (só o sprite da carta) e a mana é gasta; é raro, e o mesmo caso existia antes sem o corte.

## 2. Evidências visuais

`img/before_after_ground.png` (6 direções × antes | depois; antes = execução da Sprint 01, depois = esta): nas 6 direções a base dos espigões passa da altura da carta para a linha dos sapatos do jogador; a vertical para cima fica atrás do jogador e para baixo na frente. As pranchas de 8 direções e de paredes foram regeradas nesta sprint (execuções `s1b`); as da Sprint 01 continuam em `img/board_*.png`.

## 3. Validação

- **Cenários repetidos** (3 de 4 já com a linha no chão): `ability_earth_directions` (8 direções), `ability_earth_wall` (4 casos), `ability_earth_spikes`, `ability_earth_arena` — expectativas atendidas, 0 erros do motor. `ability_earth_spikes` ganhou a expectativa de que a linha esteja na linha de pés (`ground_start` = `Vector2(900, 790)`).
- **Alinhamento sprite × hitbox:** testes `test_the_line_lies_on_the_ground_row_under_the_card`, `test_the_ground_row_decides_who_is_hit` (alvo na linha de pés é atingido; alvo 25 px acima não) e `test_the_wall_ray_runs_on_the_ground_row`; no jogo, todo Eye a 110 px na linha de pés morre e só ele, nas 8 direções.
- **gdUnit:** 422/422; Terra 13 casos.
- **Mutação (preservada e ampliada):** 22 mutações, **22 mortas** (as 17 da Sprint 01 + 5 novas do plano do chão):

| # | Mutação | Resultado | Quem pegou |
|---|---|---|---|
| M01 | Earth stays a projectile (delivery table empty) | MORTA |  |
| M02 | another card (water) also becomes spikes | MORTA | `test_the_other_shot_cards_still_fire_projectiles` |
| M03 | 4 spikes instead of 5 | MORTA | `test_the_last_spike_bursts_over_the_area_but_middle_spikes_do_not`, `test_the_line_lies_on_the_ground_row_under_the_card`, `test_the_wall_ray_runs_on_the_ground_row` |
| M04 | spacing 48 px instead of 32 | MORTA | `test_the_last_spike_bursts_over_the_area_but_middle_spikes_do_not`, `test_the_line_lies_on_the_ground_row_under_the_card`, `test_the_wall_ray_runs_on_the_ground_row` |
| M05 | line ignores the wall (no cut) | MORTA | `test_the_first_wall_stops_the_line`, `test_the_wall_ray_runs_on_the_ground_row` |
| M06 | wall ray does not test bodies | MORTA | `test_the_wall_ray_runs_on_the_ground_row` |
| M07 | same enemy hurt more than once per cast | MORTA | `test_an_enemy_on_the_line_takes_the_card_damage_once` |
| M08 | burst on every spike | MORTA | `test_the_ground_row_decides_who_is_hit`, `test_the_last_spike_bursts_over_the_area_but_middle_spikes_do_not` |
| M09 | no final burst | MORTA | `test_the_last_spike_bursts_over_the_area_but_middle_spikes_do_not` |
| M10 | cast node never frees itself | MORTA | `test_the_cast_frees_itself_after_its_animation` |
| M11 | invulnerable hurt boxes are hit | MORTA | `test_an_enemy_that_cannot_be_hurt_is_ignored` |
| M12 | double damage | MORTA | `test_an_enemy_on_the_line_takes_the_card_damage_once`, `test_the_ground_row_decides_who_is_hit`, `test_the_last_spike_bursts_over_the_area_but_middle_spikes_do_not` |
| M13 | aim direction ignored (always right) | MORTA | `test_the_line_lies_on_the_ground_row_under_the_card` |
| M14 | all spikes at once (no interval) | MORTA | `test_spikes_rise_one_after_another` |
| M15 | no damage at all (spikes are decoration) | MORTA | `test_an_enemy_on_the_line_takes_the_card_damage_once`, `test_the_ground_row_decides_who_is_hit` |
| M16 | hit radius 0 px (line never touches) | MORTA | `test_the_hit_radius_of_a_spike_is_14_px` |
| M17 | Player ignores delivery (always projectile) | MORTA pelo cenário | `ability_earth_spikes` (5 expectativas falham) |
| M18 | ground row ignored (line starts at the card height) | MORTA | `test_the_ground_row_decides_who_is_hit`, `test_the_line_lies_on_the_ground_row_under_the_card` |
| M19 | wall ray runs from the card, not the ground row | MORTA | `test_the_ground_row_decides_who_is_hit`, `test_the_line_lies_on_the_ground_row_under_the_card` |
| M20 | spike nodes are never freed | MORTA | `test_the_cast_frees_itself_after_its_animation` |
| M21 | hit circle centred at the card height instead of the spike base | MORTA | `test_an_enemy_on_the_line_takes_the_card_damage_once`, `test_the_ground_row_decides_who_is_hit` |
| M22 | o `Player` não passa a linha de pés (`ground_y`) | MORTA pelo cenário | `ability_earth_spikes`: `ground_start` nunca chega a `Vector2(900, 790)` |

- **Arena de playtest:** `ability_earth_arena` passa (14 dummies, 1 lançamento mata exatamente o grupo alinhado, 4 renascimentos) com a linha no chão.

## 4. Gate (`gate.ps1 -BaseRef c06e455`, lista estrita de 21 caminhos; log `<TOOLS>/gate-v22-sprint01b.txt`)

| Gate | Estado |
|---|---|
| G1 escopo | **PASS** (44 mudanças, todas dentro da lista estrita; nenhum curinga genérico; nada preexistente de terceiros) |
| G2, G3 (422/422), G3-recolor, G4, G7, G8 | PASS |
| G3-infra, G5, G6 | FAIL só por baselines aguardando aprovação humana: 10 diferenças e 8 cenários sem baseline (4 do M4.5 + 4 da Terra) |

Nos 10 cenários que reprovam o estado do jogo é idêntico ao do M4.5 (`probe_digest`) e a diferença de pixels é a mesma da Sprint 01 (0 quadros em 7 deles; `card_select_fire` 9, `deck_fan_screen` 30, `drag_real_mouse` 3 = texto da dica e lançamento da Terra). Nenhum baseline foi atualizado nem exceção de `scenario_policy` criada.

## 5. Fogo V04

Só planejamento: `fire-v04-technical-plan.md` (nada implementado).
