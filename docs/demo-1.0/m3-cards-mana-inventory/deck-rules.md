# M3.3 — Regras de deck, inventário e tiragem (implementadas)

Lógica pura em `player/abilities/run_card_state.gd` + `draw_state.gd` (sem cena); a UI (`tarot_ritual.gd`) só pede e anima.
Testes: `tests/test_run_card_state.gd` (propriedades incluídas) e `tests/test_tarot_ritual.gd`.

## Modelo
* `owned`: uma entrada por **unidade** de carta (duplicatas permitidas). **Capacidade 12 inclui as 3 equipadas**: com o
  inventário cheio restam **9 espaços de reserva**.
* `equipped[3]`: índices de unidades (-1 = posição vazia). Reserva = unidades não equipadas.
* Cooldown é por **habilidade** (`AbilityCooldowns`, chave = id), não por posição nem por unidade.
* O ataque básico não é carta: não ocupa slot nem capacidade.

## Tiragem
| Regra | Implementação |
|---|---|
| Opções | até **3** unidades sorteadas da **reserva** (nunca a mão), sem repetição de unidade |
| Primeira tiragem | **grátis uma vez por partida** (`free_used`) — D-51 |
| Tiragens seguintes | só por **shuffle: 1 HP**; com `hp ≤ 1` é **recusado, sem custo e sem trocar opções**; antes da 1ª tiragem não existe shuffle |
| Fechar/reabrir | `open_draw()` devolve as **mesmas** opções (`created=false`, custo 0); a animação do ritual **não** toca de novo |
| Semente | `DrawState.seed` é persistida e avança a cada sorteio: recarregar o save não permite re-rolar |
| Salvar/carregar | `to_dict/from_dict` (JSON); dados corrompidos nunca excedem a capacidade nem apontam unidades inexistentes |

## Regra de troca (impede acesso ilimitado e grátis à reserva)
Uma **troca grátis** permuta uma opção da mesa com uma posição da mão: a carta da mão **assume o lugar da opção na mesa**.
É uma **permutação das mesmas 6 unidades** (3 na mão + 3 na mesa). Logo, para qualquer sequência de trocas e reaberturas,
o jogador **nunca vê uma carta que já não estivesse na mão ou na mesa**; só um **shuffle pago** revela outras.
* Trocar de volta restaura exatamente o estado anterior (sem custo, sem ganho).
* Posição vazia na mão: a opção é consumida (a mesa fica com 2).
* **Invariante testado** (propriedade, 40 sequências × 60 passos aleatórios, com argumentos inválidos): ≤ 6 unidades vistas entre shuffles; conservação (cada unidade em exatamente um lugar: mão **ou** mesa **ou** reserva; nunca equipada duas vezes).

## Aquisição e inventário cheio (D-49)
* Cartas achadas na exploração (`Player._on_inventory_item_added` → `acquire_card`) vão **direto para a reserva**, **não** para a mesa
  (não ficam visíveis até um shuffle pago): o limite de 6 cartas vistas continua valendo. Com limite de acessos: 6 + as cartas adquiridas.
* **Cheio**: abre o menu em modo "substituir": clicar numa carta **a substitui** (a antiga se perde; a nova assume o mesmo papel — mão, mesa ou reserva);
  **Recusar** (ou fechar o menu) descarta a carta nova. Nada é consumido sem escolha.
* Cartas legadas sem habilidade no M3 (ex.: Terra) são **ignoradas** (`AbilityTuning.LEGACY_CARD_TO_ABILITY`).

## Cartas duplicadas e abusos de cooldown (avaliação)
* Duas cópias da mesma habilidade **compartilham um só cooldown** (chave = id): equipar duas Fogo não dobra a cadência (testado).
* Mandar uma carta para a reserva **não** reinicia seu cooldown, e ele continua a contar com o relógio do jogo; trocar para uma carta
  que já está pronta é o uso pretendido (testado: `test_swapping_keeps_cooldowns_...`).
* Mana: o menu não regenera nada por si só (a regeneração é por *tick* de jogo; a 20 % corre a 20 %). Teste: abrir/fechar 5× não altera mana nem cooldowns.
* Com o menu aberto o Player recusa ataque básico, habilidades e esquiva (sem disparo acidental); **não** há invulnerabilidade.
* Risco residual (para o M4): ciclo cura → shuffle (D-46). Não há cura no menu.

## Pendências assumidas
* **Seleção inicial das 3 habilidades**: a lógica existe (`RunCardState.new_run(chosen, reserve)`, `AbilityTuning.DEFAULT_LOADOUT/STARTING_RESERVE`),
  mas a tela de escolha no lobby **ainda não foi feita**: a partida começa com Fogo/Água/Vento e uma reserva de teste (1 de cada).
* O estado da partida vive em `Globals.run_cards` (o lobby inicia uma partida nova); **não é salvo em disco** ainda (`to_dict/from_dict` prontos).
* Mana e cooldowns são do `Player` e reiniciam ao trocar de cena (lobby → dungeon).
