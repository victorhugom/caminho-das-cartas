# M3 — Primeira entrega: ataque básico, mana, cooldowns, 3 habilidades e HUD

Branch `demo/m3-cards-mana-inventory`, criada a partir de `production/demo-1.0` no merge `6ba64cb` (**M2 encerrado**: tag `demo-m2-accepted`,
registro em `../m2-chromatic-adaptation/closure-m2.md`). Nenhum push.

## O que mudou
| Área | Mudança |
|---|---|
| Ataque básico | botão esquerdo/Espaço; **grátis, infinito, independente de cartas**; mesmos números do M1 (1 projétil, dano 1, cadência 0,5 s) |
| Habilidades | teclas **1/2/3** disparam as 3 equipadas na direção da mira 360°; custo de mana + **cooldown individual** (`AbilityCooldowns`, por id) |
| Mana | 100 máx., +8/s, +5 por abate **comum** (olho/TriEye; o chefe não paga); recompensa 1× por morte (`Health.apply_damage` → `source.on_enemy_killed`) |
| Dano | fracionário (2,5× / 1,5× / 2×) com **resto acumulado no `Health`**; inteiros se comportam como antes |
| Tabela | `player/abilities/ability_tuning.gd` (**único ponto de balanceamento**; M4 refina) |
| Cartas antigas | mão consumível aposentada (oculta; Q abre o ritual); o **Deck Builder legado não abre mais sozinho** (pausava o jogo na 1ª partida) |
| HUD | `AbilityHud` (código): barra de mana, 3 cartas com tecla/custo/cooldown/indisponível, **piscada vermelha** (mana insuficiente), **pulso verde** (disponível de novo), espaço reservado p/ a barra de transformação |

## Parâmetros (todos em `AbilityTuning`)
Básico 1× · 0 MP · 0,5 s · Fogo 2,5× · 12 · 0,55 s · Água 1,5× · 8 · 0,40 s · Vento 2× · 15 · 0,85 s.

## Cenários e testes atualizados (autorizado pelo usuário: a mecânica consumível foi substituída de propósito)
* `card_use_and_draw` **removido** (cenário e baseline: testava poção consumível/compra com Q); substituído por
  `ability_mana_cooldown` (baseline adiado ao M3) e `ability_blocked_by_wall` (expectations_only).
* `combat_aim_wall` / `combat_walls_corners`: trocados os asserts de "uso da carta" por **mana cheia** (o básico é grátis); mantidas **todas** as demais
  expectativas (geometria, nascimento do projétil, bloqueio, contagem de tiros) e adicionada "tiro bloqueado não cria projétil".
* `ability_blocked_by_wall` verifica **separadamente**: básico bloqueado não cria projétil; habilidades bloqueadas **não gastam mana nem iniciam cooldown**.
* `tests/test_visual_policy.gd`: o teste dos adiamentos exigia "M2" no campo `until`; agora exige **um marco `M<n>`** (os adiamentos do M2 já não existem; o rigor — citar o marco — é o mesmo).
* Cobertura de compra e troca **fica no backlog** para o M3.3 (ver `docs/ai-dev-environment/technical-backlog.md`).

## Pendências visuais (baselines **não** aprovados)
`combat_attack`, `combat_impacts`, `combat_orbit_depth`, `damage_taken` (SSIM ≈ 0,95: só o HUD novo) e `combat_walls_corners` (HUD + probes trocadas);
`ability_mana_cooldown` aguarda o playtest do HUD. Prancha: `D:\Dev\Gamedev\_tools\omdc-m3\hud-board.png`.

## Gates
Ver `closure-first-delivery.md`.
