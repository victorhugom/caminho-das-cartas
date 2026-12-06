# M4.0 — Auditoria do conteúdo e da economia (2026-12-06)

Status: **AUDITORIA ENTREGUE — nada foi alterado no jogo.** Base: estado do código no commit `605380e` (tag `demo-m3-accepted`), branch `demo/m4-balance-progression`.
Método: leitura do repositório (scripts, `.tscn`/`.tres` lidos como texto, nunca editados) e contas reproduzíveis com as fórmulas da §7. O que **não** foi medido em jogo está listado na §10.
Proposta que decorre desta auditoria: [proposal-m4.md](proposal-m4.md). Plano geral: [plan.md](plan.md). Decisão: D-97.

## 1. Resumo executivo (o que a auditoria achou)
1. **Só a Terra supera o Básico em DPS sustentado** (2,40 × 2,22). Todas as outras cartas pagas têm DPS limitado pela regeneração **abaixo** do Básico gratuito: depois da barra cheia (≈ 4 s de combate), o ótimo é voltar ao Básico. As cartas pagas valem por **explosão de dano**, não por identidade.
2. **O Vento é uma carta dominada nos três eixos** contra inimigos de 3 de vida: 30 de mana por abate (Fogo 24, Água 16, Terra 10), 0,75 s de cadência, menor dano/mana (0,133). Hoje não há motivo mecânico para equipá-lo; o "repulsão" é só cor.
3. **A Terra mata qualquer inimigo comum (3 de vida) com 1 tiro e 10 de mana**, o melhor custo por abate e a melhor eficiência (0,30 dano/mana): é a estratégia dominante no ritmo atual.
4. **Cura ilimitada fora de combate:** mana regenera 8/s, Vidinha custa 25 e recarrega em 8 s ⇒ 3 PV a cada 8 s, indefinidamente (vida cheia de 9 PV em 24 s). O shuffle (−1 PV) fica, na prática, **ilimitado**.
5. **A recompensa de mana por abate (5) vale ≈ 0,6 s de regeneração passiva**: não influencia decisões.
6. **Perda silenciosa de recompensas:** coletas sem mapeamento (o **Tiro Duplo** da dungeon 4 e a **Salsicha** do `main`) são consumidas pelo `PickableItem` (`queue_free`) e **não concedem habilidade nem aviso**. Com inventário cheio, recusar a troca também perde a carta.
7. **TriEye anda ao dobro da velocidade declarada** (2 × `move_and_slide()` por quadro): 128 px/s efetivos contra 160 px/s do jogador (80 %). O playtest aprovado foi feito com esse comportamento.
8. **O loot não acompanha a dificuldade:** o `main` (318 PV de inimigos comuns + chefe) concentra 9 das 17 coletas; a dungeon mais fácil tem 2. **Vidinha aparece 6 vezes** (40 % das cartas mapeadas).
9. **Sem fonte de melhorias** (vida, mana, capacidade): `RunState.add_upgrade` existe, mas nada no mundo o chama.
10. **Duas coisas já estão prontas e sem uso:** o comportamento de projétil `PIERCING`/`AREA` (testado, sem carta) e o `power_projectile.tres` (sem referência).

## 2. Inventário de cartas
| Carta (id) | `CardConfig` | Arte original (`assets/cards`) | Projétil (veloc. base ×1,15 do M3) | Valores M3 (dano × / mana / cooldown) | Estado |
|---|---|---|---|---|---|
| Básico (`basic`) | `card_config_basic_shoot` | `neutral/*` | `basic_projectile` (180 → 207) | 1,0 / 0 / 0,45 s | em jogo, gratuita e infinita (D-88) |
| Tiro Duplo | `card_config_basic_shoot_double` (legado: DPS 2, intervalo 0,3 s) | `neutral/*` | `basic_projectile` (mesmo do Básico) | **sem mapeamento** | **1 coleta (dungeon 4), ignorada** |
| Fogo (`fire`) | `card_config_fire_shoot` | `fire/*` | `fire_projectile` (180 → 207) | 2,5 / 12 / 0,50 | em jogo |
| Água (`water`) | `card_config_water_shoot` | `water/*` | `water_projectile` (200 → 230) | 1,5 / 8 / 0,35 | em jogo |
| Vento (`wind`) | `card_config_air_shoot` | `air/*` | `air_projectile` (300 → 345, o mais rápido) | 2,0 / 15 / 0,75 | em jogo (dominada, §8) |
| Terra (`earth`) | `card_config_earth_shoot` | `earth/*` | `earth_projectile` (150 → 172, o mais lento) | 3,0 / 10 / 1,10 | em jogo (dominante, §8) |
| Vidinha (`life`) | `card_config_health_potion` | `neutral/hpicon` + fundo neutro | — (instantânea) | cura 3 PV / 25 / 8 s | em jogo |
| Salsicha | `card_config_transform_sausage` | `especial/*` (`transformationicon`) | — | — | reservada ao M5 (Desbloqueio único, D-89); coleta **ignorada** |

Artes disponíveis sem criar nada: fundos `neutral`, `fire`, `water`, `air`, `earth`, `especial` e um ícone por elemento + `hpicon` + `transformationicon`. **Não existe ícone para habilidades novas** (escudo, investida, explosão…): ver a proposta.

## 3. Projéteis, efeitos e mecânicas reaproveitáveis
| Recurso | Onde | Estado | Uso potencial |
|---|---|---|---|
| `power_projectile.tres` + `assets/props/projectile/powershoot.png` (128×32) | `player/projectile/playerProjectile` | **sem nenhuma referência** | aparência do disparo gratuito pesado (a confirmar visualmente) |
| `Projectile.Behavior.PIERCING` / `AREA` | `player/projectile.gd` | implementado e testado (`test_projectile_behavior`), **nenhuma carta usa** | Vento perfurante, Terra em área, habilidades direcionáveis |
| `AbilityDef.Kind.TARGETED` + pré-visualização (`target_range` 120 px, `target_radius` 24 px, `area_radius` 32 px) | `ability_def.gd`, `card_aim.gd` | pronto (`test_card_targeted`) | explosão/área dirigida sem editar o `Player` |
| `AbilityEffect` (`can_use`/`execute`/`describe`) + `AbilityTuning.register` | `ability_effect.gd` | pronto; só `HealEffect` existe | qualquer instantânea nova sem tocar no `Player` |
| `CombatFx` (impacto por cor do elemento, recuo da carta, *fizzle*, `hit_flash`) | `combat_fx.gd` | pronto | feedback das cartas novas |
| Dash do jogador (320 px/s por 0,35 s, recarga 1 s) | `player.gd` | pronto | habilidade de mobilidade |
| `RunState.add_upgrade` (capacidade +3) e `extensions` | `run_state.gd` | pronto, **sem fonte no mundo** | melhorias de vida/mana/capacidade |
| `PickableCard` + `item_id` único por coleta | `inventory/pickable_items` | funcionando | recompensas por exploração (só precisa de mapeamento) |

As **identidades elementais (queimadura, desaceleração, repulsão) hoje são só cor e impacto**: não existe sistema de estados (veneno, lentidão, repulsão) em `Health`/`HurtBox`.

## 4. Inventário de inimigos
| Inimigo | Vida | Velocidade (cena) | Ataque / dano | Percepção | Observações |
|---|---|---|---|---|---|
| Eye (`enemyEye`) | 3 | 32 px/s (20 % do jogador) | projétil de 1 de dano; animação 0,6 s + 0,3 s de espera ≈ **1,1 PV/s** de pressão com linha de visão | rastreia a ≤ 250 px (300 no `main`, 200 na dungeon 1); exige linha de visão | atira parado; 1 `move_and_slide()` por quadro |
| TriEye (`enemyTriEye`) | 3 | 64 declarado, **128 efetivo** (2 × `move_and_slide()`) | corpo a corpo (`MeleeCollisionBox`, dano 1), animação de ataque 1,0 s, distância 24 px | idem (250/300/200) | segue o jogador pelo lado (offset 24 px); **65 dos 106 inimigos do `main`** |
| Void Boss | 50 | 80 (a cena sobrepõe o 48 do script) | contato 2 de dano; ataque sorteado a cada decisão: 30 % giro (1,9 s, **invulnerável**), 20 % super (3,0 s, **invulnerável**, gera tentáculos), resto golpe corpo a corpo | rastreia a ≤ 300 px | `super_attack()` no script é vazio (a ação vem da animação); `GAMBIARRA` de cartas/mensagem ao morrer |
| Tentáculos (`voidTentacles`) | — | — | corpo a corpo (dano padrão 1) | — | gerados em raio de 500 px pelo chefe |

Jogador (para comparação): 9 PV, 160 px/s andando, dash 320 px/s por 0,35 s (recarga 1 s).
**Recompensa por abate:** todo inimigo comum morto por projétil do jogador dá +5 de mana; **o chefe não paga** (`player.gd:on_enemy_killed` exclui `VoidBoss`). Não existe a categoria "elite" (a spec do M5 prevê +25 de energia para ela).

## 5. Distribuição real de recursos (contada nas cenas)
| Cena | Eye | TriEye | PV total de comuns | % TriEye | Chave | Coletas de carta |
|---|---|---|---|---|---|---|
| dungeon 2 | 6 | 0 | 18 | 0 % | 1 | Vidinha, Terra |
| dungeon 4 | 5 | 10 | 45 | 67 % | 1 | **Tiro Duplo (ignorado)**, Vidinha, Água |
| dungeon 1 | 5 | 14 | 57 | 74 % | 1 | Fogo |
| dungeon 3 | 14 | 14 | 84 | 50 % | 1 | Vidinha, Terra |
| `main` | 41 | 65 | 318 (+ chefe 50) | 61 % | 1 | Salsicha (ignorada), Vento ×2, Terra, Fogo, Água, Vidinha ×3 |

* **Ordem natural de dificuldade por massa de inimigos:** dungeon 2 → 4 → 1 → 3 → `main`. A rota real escolhida no playtest deve ser confirmada pelo usuário.
* **Cartas mapeadas no mundo: 15** (Vidinha 6, Terra 3, Fogo 2, Água 2, Vento 2) + Básico inicial = **16**, contra capacidade **12**: o inventário **estoura em 4** se o jogador coletar tudo (a troca/recusa já existe).
* Vento só aparece no `main`; Fogo e Água, uma vez nas dungeons e uma no `main`.
* Chaves: 1 por área (5 no total); portas: 5 no `main`, 2 em cada dungeon. Sem cura, mana ou melhoria no mundo além da carta Vidinha.

## 6. Dados de partida
Mana máx. 100, regeneração 8/s, +5 por abate; vida 9; capacidade 12; mão de 3; tiragem de 3 opções, **uma gratuita por partida**, depois −1 PV por shuffle (recusado com 1 PV); ritual com mundo a 0,2× (a regeneração desacelera junto).

## 7. Economia: fórmulas e resultados
Fórmulas: tiros para matar 3 PV = ⌈3 ÷ dano⌉ (o dano fracionário **acumula** em `Health.apply_damage`); DPS máx. = dano ÷ cd; mana/s no máx. = mana ÷ cd; DPS sustentado (só regeneração) = dano × min(1 ÷ cd, 8 ÷ mana); dano da barra cheia = dano × ⌊100 ÷ mana⌋.

| Carta | DPS máx. | Mana/s no máx. | **DPS sustentado** | Dano/mana | Tiros p/ 3 PV | Mana p/ abate | Dano da barra cheia |
|---|---|---|---|---|---|---|---|
| Básico | 2,22 | 0 | **2,22** | ∞ | 3 | 0 | ∞ |
| Fogo | 5,00 | 24,0 | 1,67 | 0,208 | 2 | 24 | 20,0 |
| Água | 4,29 | 22,9 | 1,50 | 0,188 | 2 | 16 | 18,0 |
| Vento | 2,67 | 20,0 | 1,07 | 0,133 | 2 | 30 | 12,0 |
| Terra | 2,73 | 9,1 | **2,40** | 0,300 | **1** | **10** | 30,0 |

Outros números: chefe de 50 PV levaria 22,5 s de golpes puros com o Básico (10,0 s com Fogo; as janelas de invulnerabilidade de 1,9 s e 3,0 s alongam isso). Renda de mana num ritmo de 1 abate a cada 1,5 s = 8 × 1,5 + 5 = **17** (regeneração = 70 %).
Vida: cura sustentada **0,375 PV/s** (3 PV a cada 8 s); pressão de um Eye com linha de visão ≈ 1,1 PV/s; vida cheia em 24 s. Cada shuffle custa 1 PV, então 3 shuffles a cada 8 s são neutros de forma indefinida fora de combate.

## 8. Estratégias dominantes identificadas
| # | Estratégia | Evidência | Efeito |
|---|---|---|---|
| D1 | Básico + Terra + Vidinha | Terra: 1 tiro/abate comum, 10 mana, DPS sustentado 2,40; Vidinha cura de graça entre combates | tudo o resto fica sem papel |
| D2 | "Esperar e curar" | cura 0,375 PV/s ilimitada, sem recurso finito | a vida não é recurso; só importa o dano em rajada |
| D3 | "Reroll à vontade" | shuffle −1 PV + cura gratuita | a tiragem não tem custo real de oportunidade |
| D4 | Básico puro | DPS sustentado das pagas < Básico (exceto Terra) | mana é só para explosão |
| D5 | Alternar cartas sem custo | tecla troca a carta de tiro sem custo e o cooldown é **por carta** (sem limite global) | cadência combinada acima da de qualquer carta: a medir (§10) |

## 9. Bloqueios e perdas de progressão
| # | Situação | Gravidade |
|---|---|---|
| B1 | Coleta sem mapeamento (Tiro Duplo, Salsicha) some sem aviso e sem efeito | **alta** (recompensa perdida) |
| B2 | Inventário cheio + recusar a troca ⇒ a carta é perdida (a coleta já foi consumida) | média |
| B3 | Comentário desatualizado em `player.gd:acquire_card` ("unmapped legacy card (e.g. earth)"), e Terra hoje está mapeada | baixa (documentação) |
| B4 | Nenhum bloqueio de jogabilidade: sem mana o Básico funciona; a regra "a mão precisa de uma carta de tiro" evita beco sem saída; vida 1 só bloqueia o shuffle | — (confirmado, D-88) |
| B5 | `VoidBoss` depende de `../../PickableCard2` e `../../LiliaMessage` por caminho fixo (`GAMBIARRA`) | média (frágil para qualquer mudança de cena) |
| B6 | `Health.increase_health` legado não limita ao máximo (a Vidinha do M3 limita pelo seu próprio caminho) | baixa (já no backlog) |

## 10. O que a auditoria NÃO mediu (a medir antes de fixar valores)
* **Velocidade real do TriEye em jogo** (o 128 px/s vem da leitura do código; não há cenário de inimigo). Medir px/s com `ShapeCast`/probe em cenário dedicado.
* **DPS efetivo de combinações** (alternar cartas, D5) e a taxa real de acerto contra inimigos em movimento.
* **Rota real do playtest** e o tempo gasto em cada área (confirma a ordem da §5).
* **Dano real recebido por dungeon** (para calibrar vida e cura).
* O simulador de economia (fase 4.0b do plano) ainda **não existe**; as tabelas acima são analíticas, não simuladas.
