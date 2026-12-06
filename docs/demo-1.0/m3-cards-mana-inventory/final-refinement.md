# M3 — Refinamento final da experiência

Decisões D-84 a D-87 (`../decisions.md`). Tudo aqui é **experimental até o M4**; nenhum baseline foi aprovado.

> **Revisão posterior (D-88, encerramento do M3):** a carta básica **deixou de ser fixa na mão** e a tecla 0 foi removida; ver [closeout.md](closeout.md). O texto abaixo é o histórico da entrega D-84; onde falar de "fixa na mão", "`is_pinned`" ou "tecla 0", vale D-88.

## 1. Deck e tela em leque
- `DeckManager` (`player/abilities/deck_manager.gd`) substitui as três linhas repetidas (`BuildSelect`, removido). Mostra **uma instância por carta real** do deck (`RunCardState.owned`); nada é duplicado na interface. Funciona de 1 a 12 cartas e com slots vazios.
- Leque (`FanLayout`, puro e testado): espaçamento e inclinação adaptativos; 12 cartas se sobrepõem parcialmente e cabem na largura. Slots 1/2/3 embaixo, indicador "Deck n/12" (vermelho quando cheio).
- Hover: eleva, reduz a inclinação, aumenta a escala, vai à frente, destaque e **tooltip** (nome, regra, dano ou efeito, mana, recarga).
- Arrastar do leque ao slot (equipa/substitui), entre slots (troca), do slot ao leque (devolve), soltar fora cancela (a carta volta). Clique em carta + clique em slot/leque é a alternativa. Esc fecha **sem** iniciar a jornada; "Começar a jornada" confirma (1× por run).
- Juice: entrada em cascata com overshoot, antecipação (aperto) ao pegar, pouso com overshoot (`TRANS_BACK`), flash dourado no encaixe, flash vermelho e som de recusa. Sons **existentes** reaproveitados (pulling-a-lever, powerupupgrade, vanishing, hit); nenhum som novo.
- Regras em `RunCardState` (`equip`, `unequip`, `is_pinned`), testáveis sem tela. Durante a partida o deck **não** abre: a troca continua sendo a das 3 opções da tiragem de tarô (a regra anti-abuso do shuffle fica intacta; um teste cobre).

## 2. Carta básica
- Carta real do deck (conta para as 12), arte original, grátis e infinita, equipada no início. **Fixa na mão**: muda de posição, mas não volta à reserva, não é substituída e a tiragem não a troca (`Result.PINNED`, com feedback). Assim o ataque básico é acessível sem mana **sem** ser uma habilidade fora do baralho. Tecla 0 segue como atalho; sem a carta na mão (só mãos de teste legadas) a tecla 0 ainda seleciona o ataque básico.
- Produção (`PRODUCTION_LOADOUT`): só a básica, dois slots vazios. Playtest (`PLAYTEST_LOADOUT`/`PLAYTEST_DECK`): Básico/Fogo/Água equipados, reserva Vento, Terra, Vidinha, Fogo, Água (8/12).

## 3. Valores (`AbilityTuning`)
| Carta | Dano | Mana | Cooldown |
|---|---|---|---|
| Básico | 1 | 0 | 0,45 s |
| Fogo | 2,5 | 12 | 0,50 s |
| Água | 1,5 | 8 | 0,35 s |
| Vento | 2 | 15 | 0,75 s |
| Terra | 3 | 10 | 1,10 s |
| Vidinha | cura 3 HP | 25 | 8 s |

Velocidade dos projéteis +15 % (`PROJECTILE_SPEED_FACTOR`); bases 180/200/300/150 (Fogo/Água/Vento/Terra); a Terra continua a mais lenta e pesada. Velocidade de voo e cadência (cooldown) são independentes. Terra com 3 de dano abate um Eye de 3 HP num golpe (teste).

## 4. Comportamento do projétil
Causa do dano duplo: cada `HurtBox` aplicava o dano por conta própria ao tocar o projétil; dois inimigos sobrepostos (ou vários sinais no mesmo quadro, ou entradas durante a animação de dissipação) feriam o mesmo tiro mais de uma vez. Agora o projétil decide (`claim_hit`): **Convencional** (padrão): 1 alvo, 1 vez, destruído; **Perfurante** (só cartas que declararem): atravessa, cada alvo 1×; **Área**: no 1º contato fere todos os alvos válidos no raio, 1× cada. `AbilityDef.behavior` escolhe; nenhuma carta atual é perfurante ou de área. Colisão entre projéteis e a proteção de parede do M1 não foram tocadas.

## 5. Vidinha
Cura até 3 HP por ativação (limitada à vida máxima), 25 MP, 8 s, instantânea, sem munição. **Risco para o M4 (prioridade):** cura repetida combinada com o shuffle pago pode tornar a vida praticamente infinita; revisar custo/cooldown/limites.

## 6. Testes
`test_deck_manager`, `test_projectile_behavior`, cura em `test_card_types`; testes antigos atualizados para os valores novos e para a mão de teste explícita. Cenário novo `deck_fan_screen` (baseline adiado). `combat_move_and_shoot`: cadência do básico 0,45 s (6 salvas em 2,3 s, antes 5 em 0,5 s) e `card_select_fire`: cura 3.

## Limitações
Não há carta perfurante nem de área no jogo (infraestrutura testada). O arrastar com mouse real foi testado por chamadas aos manipuladores de ponteiro (entradas simuladas), não em aparelho; não há suporte de toque específico.
