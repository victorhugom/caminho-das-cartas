# M4 — Plano de implementação: balanceamento e progressão

Status: **M4 INICIADO em 2026-12-06 (após o fechamento do M3, D-96): auditoria M4.0 entregue em [audit-m4-0.md](audit-m4-0.md) e proposta inicial em [proposal-m4.md](proposal-m4.md); nada foi implementado nem rebalanceado.** Este plano permanece como estrutura geral; a ordem de fases revisada está na §9 da proposta. Próximo ponto de aprovação humana: a direção de game design do M4 (D-97).
Base: [spec.md](spec.md) (hipóteses V2.2, backlog M4-1 do TriEye), [decisões D-84..D-94](../decisions.md) e o estado real do código após o M3.
Princípio: **reaproveitar** cartas, sprites, efeitos e mecânicas já desenvolvidos; criar o mínimo; nenhum valor é decisão definitiva sem a sua aprovação.

## 1. Auditoria do conteúdo existente (lida do repositório, não de memória)

### 1.1 Cartas (`cards/configs`) e como entram no jogo
| Config original | Arte original (`assets/cards`) | Estado após o M3 | Aproveitamento no M4 |
|---|---|---|---|
| `card_config_basic_shoot` | `neutral/*` | carta Básico (Disparo, 1 / 0 MP / 0,45 s) | arquétipo "equilibrado" de disparo gratuito |
| `card_config_basic_shoot_double` (DPS 2, intervalo 0,3 s) | `neutral/*` | **sem mapeamento**; existe como coleta na **dungeon 4** (ignorada pelo M3) | **candidata nº 1 a "disparo gratuito rápido e fraco / em rajada"**: o projétil, a arte e a coleta já existem |
| `card_config_fire_shoot` | `fire/*` | Fogo (2,5 / 12 / 0,50) | manter; base da identidade "queimadura" |
| `card_config_water_shoot` | `water/*` | Água (1,5 / 8 / 0,35) | manter; base de "desaceleração" |
| `card_config_air_shoot` | `air/*` | Vento (2 / 15 / 0,75) | manter; base de "repulsão" |
| `card_config_earth_shoot` | `earth/*` | Terra (3 / 10 / 1,10), tiro pesado | manter; é o arquétipo "pesado e lento" **pago**; falta o equivalente **gratuito** |
| `card_config_health_potion` | `neutral/hpicon` | Vidinha (cura 3 / 25 MP / 8 s) | rever economia (§4) |
| `card_config_transform_sausage` | `especial/*` | **fora do deck** (D-89: Desbloqueio único, M5) | não mexer no M4; só garantir que a coleta não quebre |

Projéteis jogador (`player/projectile/playerProjectile`): `basic`, `fire`, `water`, `air`, `earth` e **`power_projectile.tres` (não referenciado por nenhuma cena/script)**: reaproveitável como aparência de um disparo gratuito pesado (a confirmar visualmente antes de usar).
Efeitos já prontos: `CombatFx` (impacto em inimigo/parede por cor do elemento, recuo da carta orbital, fizzle), troca animada da carta orbital, partículas e sons do ritual. **As identidades elementais (queimadura/desaceleração/repulsão) hoje são só cor e impacto, sem efeito de jogo.**
Mecânicas prontas: classificação de cartas (4 categorias), `AbilityEffect` (carta nova sem editar o `Player`), comportamento de projétil (convencional/perfurante/área, ainda sem carta que use perfurante/área), `AbilityTuning.register`.

### 1.2 Inimigos
| Inimigo | Dados atuais | Observação |
|---|---|---|
| Eye (`enemyEye`) | 3 HP, velocidade 32, atira | comum; base da recompensa de mana (5 MP) |
| TriEye (`enemyTriEye`) | 3 HP, velocidade 64, rastreio 250 px, **dois `move_and_slide()` por quadro** (≈ 128 px/s efetivos, leitura do código) | backlog M4-1; removido da dungeon 2; **continua nas 1, 3, 4 e no `main`** |
| Void Boss (`VoidBoss`) | 50 HP, velocidade 80, contato 2 de dano, ataques sorteados (`randi_range`) | derrotado no playtest; sem recompensa de mana |
| Tentáculos / Salsicha (`void_tentacles`, `sausage_monster`) | scripts próprios; `sausage_monster.gd` = modo transformado do jogador (177 linhas) | o modo transformado existe parcialmente (M5) |

### 1.3 Distribuição atual de recursos (contagem das instâncias nas cenas)
| Cena | Eyes | TriEyes | Chave | Cartas coletáveis |
|---|---|---|---|---|
| `main` (hub/chefe) | 41 | 65 | 1 | 9: transformação 1, vento 2, terra 1, fogo 1, água 1, vida 3 |
| dungeon 1 | 5 | 14 | 1 | fogo 1 |
| dungeon 2 | 6 | 0 | 1 | vida 1, terra 1 |
| dungeon 3 | 14 | 14 | 1 | vida 1, terra 1 |
| dungeon 4 | 5 | 10 | 1 | disparo duplo 1, vida 1, água 1 |

Achados: (a) **TriEye = 65 de 106 inimigos do `main`**, ou seja, a revisão do TriEye mexe na maior parte do desafio; (b) **vento só aparece no `main`**; (c) a **carta de disparo duplo (dungeon 4) é ignorada** pelo sistema atual; (d) **vida aparece 6×** (a maior fonte de cura) e a economia de cura precisa ser medida; (e) o `main` concentra a maioria das cartas, mas a jornada passa antes pelas dungeons; (f) as coletas só chegam à reserva se o id tiver mapeamento (`LEGACY_CARD_TO_ABILITY`).

## 2. Escopo e ordem proposta (cada item com seu teste/simulador; um sistema de cada vez)

| Fase | Entrega | Reaproveita | Prova |
|---|---|---|---|
| **4.0** | **Instrumentação e linha de base:** simulador determinístico de economia (mana, cura, shuffle, abates) + planilha com `balance_version`; telemetria opcional de playtest (cartas usadas, dano, mana, HP) | `AbilityTuning`, `RunState`, `ManaPool` | simulador em gdUnit; planilha versionada |
| **4.1** | **Aquisição progressiva de cartas:** tabela de recompensas por exploração (qual carta, onde, quando); mapear as coletas legadas ignoradas (disparo duplo); produção começa só com o básico (D-88) | `pickableCard`, `LEGACY_CARD_TO_ABILITY`, `acquire` | testes de aquisição; cenário de coleta |
| **4.2** | **Arquétipos de disparo gratuito (escolha de estilo):** (a) equilibrado = Básico; (b) **rápido e fraco / rajada** = disparo duplo original; (c) **pesado e lento** gratuito = projétil `power`/Terra sem custo (a decidir); todos grátis e infinitos, cadência e velocidade distintas | `basic_shoot_double`, `power_projectile`, comportamento de projétil | números na tabela; teste de "sempre há ao menos um tiro" já existente (D-88) |
| **4.3** | **Identidades elementais com efeito de jogo:** queimadura (dano ao longo do tempo), desaceleração, repulsão — com duração e teto (sem acúmulo infinito) | cores/impactos do `CombatFx`, `HurtBox`/`Health` | teste de propriedade dos efeitos; cenário por elemento |
| **4.4** | **Novas cartas de habilidade (poucas, só onde falta papel):** instantânea (escudo curto?), direcionável (área, usando a infraestrutura de preparar/confirmar e o comportamento "área"), perfurante (atravessar) — **propostas, a escolher com você** | `AbilityEffect`, preview direcional, `Behavior` | cada carta com `AbilityEffect` + teste; nenhuma edição no `Player` |
| **4.5** | **Sinergias entre elementos:** poucas regras simples e testáveis entre os efeitos da 4.3 (combinações a propor com você), sempre com teto de dano e de duração | efeitos 4.3 | simulador de dano; teste de teto |
| **4.6** | **Economia de cura e shuffle:** medir e fechar o ciclo cura → shuffle (D-46): opções = limite de ativações da Vidinha por partida (D-54), teto de shuffles por evento, shuffle sem cura durante o menu | `RunCardState.shuffle`, `HealEffect` | invariante do simulador: HP+mana+tiragens limitados por abates reais |
| **4.7** | **Upgrades:** capacidade (+3, já em `RunState.add_upgrade`), vida máxima; fontes por exploração; sem árvore na demo | `RunState.upgrades` | testes de upgrade |
| **4.8** | **Inimigos e curva de dificuldade:** revisão do **TriEye** (decidir se o segundo `move_and_slide()` é bug ou intenção **antes** de mexer; velocidade-alvo, vida, rastreio, volta à dungeon 2), densidade por sala, chefe; **sem rebalanceamento geral sem sua aprovação** | cenas/sprites existentes | cenário por inimigo (hoje não existe); medição de px/s em jogo |
| **4.9** | **Distribuição de recursos nas dungeons e diversidade de builds:** onde ficam cartas, cura, chaves e upgrades; verificar que ≥ 3 builds distintas completam a jornada | níveis existentes (edição de posições via MCP, nunca texto de `.tscn`) | simulação de builds + playtest |

## 3. Aberto para decisão sua (não decidido)
1. **Vidinha:** limite de ativações por partida (D-54) × só cooldown/custo; revisar custo, cooldown e cura de 3 HP (risco D-86).
2. **Disparo gratuito pesado:** reutilizar `power_projectile` ou Terra sem custo? Ambos mantêm a arte original.
3. **TriEye:** velocidade-alvo e se volta à dungeon 2.
4. **Persistência do desbloqueio da transformação** (D-91) — afeta quando medir a energia de transformação (M5).
5. Quais **novas cartas de habilidade** (4.4) valem a pena, dado que 4 categorias já existem.
6. Valores do M4 partem dos do M3 (D-86), que são experimentais.

## 4. Riscos e mitigação
* **Cura infinita (cura × shuffle):** simulador e invariante antes de qualquer valor final (fase 4.0 e 4.6).
* **Regressão do que foi aprovado (combate, mana, cooldowns, cartas):** os cinco comparativos G5 e os cenários `ability_*`, `card_select_fire`, `ritual_draw_flow`, `drag_real_mouse` seguem como rede de segurança.
* **TriEye:** mexer no script muda 3 dungeons e o `main`; registrar a leitura antes de corrigir, com medição.
* **Conteúdo original:** nada é substituído; arte, projéteis e cenas existentes são reaproveitados; qualquer arte nova só com a sua aprovação.
* **Memória/tempo dos testes:** rodar suites incrementalmente e o gate completo só na consolidação.

## 5. Critérios de aceite do M4 (propostos)
Simulador de economia verde com os invariantes; ≥ 3 arquétipos de disparo gratuito selecionáveis; coleta progressiva funcional; cura/shuffle sem ciclo infinito comprovado; TriEye revisado e medido; playtest completo aprovado por você; baselines novos aprovados **por você**.
