# M3 — Cartas, mana e inventário (V2.2)

Status: **PROPOSTA — nada implementado.** Regras marcadas **[V2.2]** vêm da sua mensagem de 2026-12-04; **[P-1]** = proposta sua de 2026-12-04 (registrada, implementação futura); o que não tem marca é interpretação minha, a confirmar.
Substitui [archive/m2-card-system-spec-v2.1.md](../archive/m2-card-system-spec-v2.1.md) (estado do código na §1 daquele arquivo continua válido). Decisões: D-41..D-52 em [../decisions.md](../decisions.md).
Valores numéricos de custo/cooldown/dano vivem no [M4](../m4-balance-progression/spec.md): aqui só a **estrutura**.

## 1. Mudança de paradigma [V2.2]

| Antes (V2.1) | Agora (V2.2) |
|---|---|
| Carta = "pente" de N usos; esgota e some | **Carta = habilidade reutilizável**; usar **não destrói** a carta |
| Limite = munição | Limites = **mana** (custo) e **cooldown individual** |
| Compra aleatória com `Q` (1 HP) | **Tiragem de tarô** (3 opções) durante a exploração |
| Transformação é uma carta | Transformação **sai** das cartas (M5) |

Recursos: **Vida**, **Mana regenerável**, **Energia de transformação** (esta só nasce no M5; o recurso é reservado aqui).

## 2. Ataque básico [V2.2]
Infinito, gratuito, independente das cartas, dano **menor** que o das habilidades. Não ocupa slot nem capacidade. O M1 já o implementa como disparo do mouse (cadência 0,5 s — ver D-43).

## 3. Inventário [V2.2]
* **3 cartas equipadas**; capacidade total inicial **12** (HIPÓTESE), expansível por upgrades (+3, M4).
* **Configuração inicial escolhida pelo jogador** (no lobby, reaproveitando a preparação existente com a Lilia; PROPOSTA).
* Cartas adquiridas **durante a exploração**, por tiragem.
* Cartas duplicadas: PROPOSTA — agrupadas por carta na reserva; equipar uma unidade não a duplica.

## 4. Tiragem [V2.2]
| Regra | Texto |
|---|---|
| Opções | **3 por tiragem** |
| Primeira tiragem | **gratuita, apenas uma vez por partida [P-1]** (D-51) |
| Troca de cartas | **gratuita** (equipada ↔ opção revelada / inventário) |
| Shuffle (nova tiragem) | custa **1 HP**; **bloqueado quando resta 1 HP** |
| Reabrir o menu | **não** renova as opções gratuitamente; fechar e reabrir o inventário **não altera** as opções [P-1] |
| Cooldowns | trocar de cartas **não** reinicia cooldowns |
| Uso da habilidade | **não** destrói a carta |
| Anti-abuso | trocas gratuitas **não** podem percorrer o deck sem pagar shuffle; **não dão acesso ilimitado às cartas da reserva** [P-1] |

### 4.1 Como garantir "não percorrer o deck de graça" (PROPOSTA)
* O estado da tiragem (`DrawState`: `draw_id`, `options[3]`, `seed`) é **persistido**; reabrir o menu lê o mesmo estado. Com a primeira tiragem grátis só uma vez por partida [P-1], **novas opções só nascem por `shuffle` (−1 HP)**; como a exploração entrega cartas depois da primeira tiragem (loot, baús) é **pergunta aberta**: cartas encontradas entram direto no inventário (sem tiragem) ou abrem uma tiragem paga?
* A troca grátis só permuta cartas **dentro do conjunto já revelado** (equipadas + 3 opções). A carta que sai volta ao inventário e **ocupa o lugar da opção escolhida** (permutação, não sorteio).
* **Invariante testável:** entre dois pagamentos de shuffle, o conjunto de cartas distintas que o jogador chegou a ver ≤ 3 equipadas + 3 opções = **6**, para qualquer sequência de trocas e reaberturas (teste de propriedade com sequências aleatórias).
* O sorteio da tiragem usa semente armazenada no `DrawState` (reabrir ou recarregar o save não permite "re-rolar" por fechar o jogo).
* Shuffle respeita HP: `hp ≤ 1 ⇒ recusado, sem custo, sem trocar opções`.

### 4.2 Pontos resolvidos como proposta [P-1] e perguntas restantes
* **Primeira tiragem gratuita apenas uma vez por partida** (D-51). Consequência a medir: as tiragens seguintes só ocorrem pagando shuffle (1 HP); o ritmo de aquisição de cartas depende então dos eventos de loot do M6 — o design de eventos deve prever isso.
* **Inventário cheio:** o jogador pode **substituir uma carta existente ou recusar a nova** (D-49). A carta substituída sai do inventário (destino a definir: perdida ou devolvida ao chão — **pergunta aberta**).
* **Disparo (D-44):** ataque básico no botão esquerdo; esquiva no botão direito; habilidades equipadas nas teclas **1, 2 e 3**, seguindo a direção da mira. Hoje, no M1, 1/2/3 apenas seleciona a carta e o clique atira a selecionada; **nada mudou**. Implica remover a "seleção" por 1/2/3 e o disparo de carta no clique quando o M3 entrar.
* Pergunta aberta: o que acontece quando duas teclas são pressionadas juntas ou com o cooldown ativo (recusa silenciosa com feedback sonoro/visual)?

## 5. Dados × estado [V2.2]
| Camada | Tipo | Onde |
|---|---|---|
| Definição estática | `CardConfig` + `CardData*` (custo de mana, cooldown, efeito, elemento) | `.tres` (inalterados; campos novos opcionais) |
| Estado da partida | novo `RunCardState` (Resource): `inventory`, `equipped[3]`, `cooldown_ready_at` por carta, `DrawState`, `capacity` | `user://run_state.tres` |
| Recursos do jogador | `PlayerResources`: vida, mana, energia de transformação | runtime + run_state |

Regras puras em `RunCardState` (testáveis sem cena); a UI só exibe. Cooldown guardado como **instante de prontidão** (reescalável pela câmera lenta, §7). `save_version` + migração do save atual (mantida da V2.1).

## 6. Interface de tiragem [V2.2]
Ritual de tarô com forte game juice: **embaralhamento 300 ms · distribuição 350 ms · revelação 150 ms** (total ≈ 800 ms), partículas, sons, brilho, antecipação e overshoot. Os tempos entram como constantes configuráveis e são **medidos em cenário** (quadros × 30 fps). Assets de som/partícula: usar os existentes; novos só com sua aprovação.

## 7. Câmera lenta durante a tiragem — **proposta [P-1]: slow motion experimental de 20 %** (D-52)
A interface de tiragem é animada em **tempo real** (relógio não escalado, para os tempos 300/350/150 ms valerem); **mana e cooldowns seguem o tempo de gameplay** (relógio escalado: a 20 %, avançam a 20 % durante a tiragem). Interpretação minha, a confirmar. Abaixo, a avaliação de opções original (mantida como análise de risco):
| Opção | Risco |
|---|---|
| Pausa total | simples; sem abuso; quebra o ritmo (D-11 pausa × câmera lenta) |
| Câmera lenta global | inimigos/projéteis lentos, **mas** mana, cooldown e invulnerabilidade precisam usar o **mesmo relógio**; senão regenera mais rápido, cooldown "anda" mais, e o jogador fica fora do tempo real |
| Câmera lenta só visual | seguro; é só efeito de apresentação |
Regra se houver câmera lenta: todos os relógios de jogo (regeneração, cooldown, invulnerabilidade, pontuação/tempo) escalam por `Engine.time_scale` **ou** nenhum avança; e a tiragem **não** concede invulnerabilidade. Testes: mesma duração de jogo com e sem a tiragem aberta ⇒ mesma mana, mesmos cooldowns, mesma pontuação/tempo.

## 8. Testes exigidos (gdUnit, sem cena)
capacidade (13ª recusada/regra de cheio) · equipar sem duplicar (invariante de conservação) · usar não destrói · cooldown individual e **não reiniciado na troca** · mana insuficiente bloqueia sem consumir cooldown · tiragem: 1ª grátis, 3 opções, reabrir mantém, shuffle −1 HP, bloqueado em 1 HP · **bound de 6 cartas vistas entre shuffles** (propriedade) · `DrawState` sobrevive a salvar/carregar · slow motion não altera mana/cooldown/pontuação · migração de save v0. Cenários: tiragem completa com tempos medidos; troca com cooldown ativo.

## 9. Exceção em avaliação: Cura com ativações limitadas por partida [P-1] (D-54)
O sistema geral é de habilidades **reutilizáveis**; a carta de Cura é a candidata a **exceção** (quantidade limitada de ativações por partida), para fechar o ciclo cura → shuffle (ver M4 §3). Não decidido. O modelo de dados deve **permitir** `max_activations_per_run` opcional em `CardConfig` (nulo = ilimitado) e um contador no `RunCardState`; a decisão de usar, e o número, ficam para o playtest do M4.
