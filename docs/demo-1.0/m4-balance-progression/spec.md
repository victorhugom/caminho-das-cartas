# M4 — Balanceamento e progressão (V2.2)

Status: **HIPÓTESES — nada implementado.** Todos os valores abaixo são **hipóteses de balanceamento, não decisões definitivas** (sua instrução). Dependem da estrutura do [M3](../m3-cards-mana-inventory/spec.md). Decisões: D-43, D-45, D-46 em [../decisions.md](../decisions.md).

## 1. Valores iniciais experimentais [V2.2]
| Parâmetro | Valor | Hoje no código |
|---|---|---|
| Vida máxima | 6 HP | 9 HP nos cenários atuais (**não alterado**) |
| Mana máxima | 100 MP | não existe |
| Regeneração passiva | 8 MP/s | não existe |
| Mana por inimigo comum | 5 MP | não existe |
| Upgrade de capacidade | +3 cartas | não existe |

| Habilidade | Dano relativo | Mana | Cooldown | Identidade [V2.2] |
|---|---|---|---|---|
| Básico | 1× | 0 | 0,40 s | infinito, gratuito |
| Fogo | 2,5× | 12 | 0,55 s | dano + queimadura |
| Água | 1,5× | 8 | 0,40 s | desaceleração e controle |
| Vento | 2× | 15 | 0,85 s | repulsão e controle de espaço |
| Cura | +2 HP | 40 | 30 s | recuperação de vida |

**Conflito reconciliado (D-43, decidida em 2026-12-04):** o cooldown **0,40 s do Básico** difere dos **0,5 s aprovados no M1 (D-31)**. **Preservar 0,5 s e os 9 HP atuais; ambos serão reconsiderados durante o M4** (junto dos 6 HP da hipótese).

## 2. Leitura numérica das hipóteses (cálculo meu, a confirmar em simulação)
Taxa de gasto contínuo (lançando sempre que o cooldown permite) e quanto dura 100 MP com a regeneração de 8 MP/s:

| Habilidade | Gasto contínuo | Líquido (−regen) | Dura | Dano/s relativo (cooldown) | Dano/s sustentado só pela regen | Dano por MP |
|---|---|---|---|---|---|---|
| Básico | 0 | — | ∞ | 2,5 (com 0,5 s: 2,0) | 2,5 | — |
| Fogo | 21,8 MP/s | −13,8 | ≈ 7,2 s | 4,55 | 1,67 | 0,208 |
| Água | 20,0 MP/s | −12,0 | ≈ 8,3 s | 3,75 | 1,50 | 0,188 |
| Vento | 17,6 MP/s | −9,6 | ≈ 10,4 s | 2,35 | 1,07 | 0,133 |

Achados (hipóteses a verificar, nada alterado):
* **Vento tem dano/s menor que o Básico** (2,35 < 2,5): seu valor tem de vir do controle de espaço. Se for isso que se quer, ok; senão ajustar.
* Sustentado só pela regeneração, **nenhuma** habilidade supera o Básico em dano/s: habilidades valem como **rajada** e pelos efeitos. Isso favorece "gastar e esperar", que pode ser o desejado ou não.
* 20 inimigos comuns (5 MP) = 100 MP: a mana por abate pode dominar a passiva em encontros densos.

## 3. Economia de recursos — a cura (atenção especial) [V2.2]
* Cura custa 40 MP, ou **1,33 MP/s** na cadência de 30 s: a mana quase nunca limita; **só o cooldown** limita (**+4 HP/min** no máximo; com 6 HP máx., é 67 % da vida por minuto).
* **Ciclo cura → shuffle:** shuffle custa 1 HP; uma cura (+2 HP/30 s) paga **2 shuffles por 30 s** a custo líquido de vida zero e só mana regenerável. Se o menu de tiragem puder ser aberto à vontade, isso é uma **economia infinita de tiragens**.
* **Em avaliação (D-54, proposta do usuário):** a Cura com **número limitado de ativações por partida**, como exceção às habilidades reutilizáveis. É a proteção mais direta contra o ciclo cura → shuffle; medir contra as demais abaixo.
* Proteções propostas (a decidir, D-46): (a) o shuffle só existe dentro de um **evento de tiragem** da exploração, nunca por abertura livre; (b) teto de shuffles por evento (HIPÓTESE: 3); (c) shuffle bloqueado em 1 HP [V2.2] e **sem cura durante o menu**; (d) cooldown **não** reinicia na troca [V2.2] — impede "trocar para curar de novo"; (e) mana por abate sem acumular acima do máximo e sem recompensa por inimigos que não reaparecem (farm).
* Teste de invariante planejado: simulador determinístico (B-49) executa estratégias gananciosas (cura + shuffle contínuos) e verifica **HP + mana + tiragens** limitados por abates reais.

## 4. Progressão
Loot, upgrades (capacidade +3), sinergias e diversidade de builds **desenvolvidos progressivamente**, um sistema de cada vez, cada um com seu simulador/teste. Sem árvore de upgrades na demo (D-13 da V2.1 continua como direção).
Identidades elementais (B-29/B-50): queimadura (dano ao longo do tempo), desaceleração, repulsão — cada efeito com duração, não cumulativo além de um teto, para não criar combos infinitos.

## 5. Como validar
Planilha versionada com `balance_version` (usada também pelo ranking, M7) · simulador de economia · cenários de combate com expectativas · playtest comparando 0,40 × 0,5 s, 6 × 9 HP · valores finais **só com sua decisão**.

## 6. Backlog do M4 (itens já identificados)
| ID | Item | Origem |
|---|---|---|
| M4-1 | **Revisão de balanceamento do TriEye** (`enemies/enemyTriEye.tscn` / `enemy_tri_eye.gd`). Configuração encontrada: `speed = 64` (o Eye tem 32; o jogador anda a 160) **e dois `move_and_slide()` por quadro de física** (`enemy_tri_eye.gd`, ramo "longe do jogador"), o que na prática dobra o deslocamento, ≈ 128 px/s (**leitura do código, não medida em jogo**). Foi **removido da dungeon 2** (12 instâncias; 6 Eyes ficam) por tornar a experiência ruim; **continua nas dungeons 1, 3 e 4 e em `main`, sem alteração**. Cena, script, sprites e recursos preservados. Decidir: velocidade-alvo (ex.: 40–60 px/s efetivos), se o segundo `move_and_slide()` é bug ou intenção, vida (3), alcance de rastreio (250 px) e se volta à dungeon 2 (e com quantos). Registrar o achado do `move_and_slide()` duplicado **antes** de "corrigir": mexer nele muda todas as outras dungeons | usuário, 2026-12-04 (D-63) |

Nota: o ajuste de gameplay do M1 foi **só** a remoção na dungeon 2; **não** há rebalanceamento geral dos inimigos (fica para o M4).

