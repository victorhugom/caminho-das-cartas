# M3 — Cartas, mana e inventário (V2.2)

Status: **PROPOSTA — nada implementado.** Regras marcadas **[V2.2]** vêm da sua mensagem de 2026-12-04; o que não tem a marca é interpretação minha, a confirmar.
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
| Primeira tiragem | **gratuita** |
| Troca de cartas | **gratuita** (equipada ↔ opção revelada / inventário) |
| Shuffle (nova tiragem) | custa **1 HP**; **bloqueado quando resta 1 HP** |
| Reabrir o menu | **não** renova as opções gratuitamente |
| Cooldowns | trocar de cartas **não** reinicia cooldowns |
| Uso da habilidade | **não** destrói a carta |
| Anti-abuso | trocas gratuitas **não** podem percorrer o deck sem pagar shuffle |

### 4.1 Como garantir "não percorrer o deck de graça" (PROPOSTA)
* O estado da tiragem (`DrawState`: `draw_id`, `options[3]`, `seed`) é **persistido**; reabrir o menu lê o mesmo estado. Só `shuffle` (−1 HP) ou um novo evento de tiragem da exploração gera novas opções.
* A troca grátis só permuta cartas **dentro do conjunto já revelado** (equipadas + 3 opções). A carta que sai volta ao inventário e **ocupa o lugar da opção escolhida** (permutação, não sorteio).
* **Invariante testável:** entre dois pagamentos de shuffle, o conjunto de cartas distintas que o jogador chegou a ver ≤ 3 equipadas + 3 opções = **6**, para qualquer sequência de trocas e reaberturas (teste de propriedade com sequências aleatórias).
* O sorteio da tiragem usa semente armazenada no `DrawState` (reabrir ou recarregar o save não permite "re-rolar" por fechar o jogo).
* Shuffle respeita HP: `hp ≤ 1 ⇒ recusado, sem custo, sem trocar opções`.

### 4.2 Perguntas em aberto (precisam de você)
1. "Primeira tiragem gratuita": é a primeira **de cada evento** de tiragem (baú/altar) ou a primeira **da partida**? Recomendo por evento (hipótese de trabalho).
2. Se o inventário (12) está cheio ao adquirir uma carta: recusar, trocar por uma existente ou descartar? (D-49)
3. **Como as 3 habilidades são disparadas?** O ataque básico fica no mouse; falta o gatilho das equipadas (teclas 1/2/3 lançando na direção do mouse? botão direito hoje é esquiva). (D-44)

## 5. Dados × estado [V2.2]
| Camada | Tipo | Onde |
|---|---|---|
| Definição estática | `CardConfig` + `CardData*` (custo de mana, cooldown, efeito, elemento) | `.tres` (inalterados; campos novos opcionais) |
| Estado da partida | novo `RunCardState` (Resource): `inventory`, `equipped[3]`, `cooldown_ready_at` por carta, `DrawState`, `capacity` | `user://run_state.tres` |
| Recursos do jogador | `PlayerResources`: vida, mana, energia de transformação | runtime + run_state |

Regras puras em `RunCardState` (testáveis sem cena); a UI só exibe. Cooldown guardado como **instante de prontidão** (reescalável pela câmera lenta, §7). `save_version` + migração do save atual (mantida da V2.1).

## 6. Interface de tiragem [V2.2]
Ritual de tarô com forte game juice: **embaralhamento 300 ms · distribuição 350 ms · revelação 150 ms** (total ≈ 800 ms), partículas, sons, brilho, antecipação e overshoot. Os tempos entram como constantes configuráveis e são **medidos em cenário** (quadros × 30 fps). Assets de som/partícula: usar os existentes; novos só com sua aprovação.

## 7. Câmera lenta durante a tiragem — avaliação (PROPOSTA, não decidida)
| Opção | Risco |
|---|---|
| Pausa total | simples; sem abuso; quebra o ritmo (D-11 pausa × câmera lenta) |
| Câmera lenta global | inimigos/projéteis lentos, **mas** mana, cooldown e invulnerabilidade precisam usar o **mesmo relógio**; senão regenera mais rápido, cooldown "anda" mais, e o jogador fica fora do tempo real |
| Câmera lenta só visual | seguro; é só efeito de apresentação |
Regra se houver câmera lenta: todos os relógios de jogo (regeneração, cooldown, invulnerabilidade, pontuação/tempo) escalam por `Engine.time_scale` **ou** nenhum avança; e a tiragem **não** concede invulnerabilidade. Testes: mesma duração de jogo com e sem a tiragem aberta ⇒ mesma mana, mesmos cooldowns, mesma pontuação/tempo.

## 8. Testes exigidos (gdUnit, sem cena)
capacidade (13ª recusada/regra de cheio) · equipar sem duplicar (invariante de conservação) · usar não destrói · cooldown individual e **não reiniciado na troca** · mana insuficiente bloqueia sem consumir cooldown · tiragem: 1ª grátis, 3 opções, reabrir mantém, shuffle −1 HP, bloqueado em 1 HP · **bound de 6 cartas vistas entre shuffles** (propriedade) · `DrawState` sobrevive a salvar/carregar · slow motion não altera mana/cooldown/pontuação · migração de save v0. Cenários: tiragem completa com tempos medidos; troca com cooldown ativo.
