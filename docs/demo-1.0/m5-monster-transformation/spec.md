# M5 — Transformação do Monstro (ultimate) (V2.2)

Status: **PROPOSTA — nada implementado.** Valores são **experimentais**. Decisões: D-47, D-30 em [../decisions.md](../decisions.md).

## 1. Mudança [V2.2]
A transformação **sai do sistema de cartas** (hoje existe `CardDataTransformation`; no M3 deixa de ser carta) e vira uma **ultimate independente**, **desbloqueada narrativamente após derrotar o Monstro**.

## 2. Parâmetros experimentais [V2.2]
| Parâmetro | Valor |
|---|---|
| Energia máxima | 100 |
| Inimigo comum | +10 |
| Inimigo de elite | +25 |
| Duração | 8 s |
| Ataques próprios | **sem consumo de mana** |

## 3. Regras de proteção (PROPOSTA)
* **Sem ciclo infinito:** durante a transformação a energia **não** é ganha; ao terminar a energia vai a 0; só reabre com a barra cheia (100). Mínimo teórico entre usos: 10 abates comuns (ou 4 de elite).
* Sem ganho de energia por inimigos que não reaparecem em loop nem por dano a si mesmo; teto em 100.
* Teste de propriedade: qualquer sequência de abates/eventos mantém `energia ∈ [0,100]` e o intervalo entre transformações ≥ tempo para enchê-la.
* Efeito da transformação sobre vida/dano/mobilidade: **não definido** (depende do design e da arte; ver D-30 e D-47). Não será inventado.

## 4. Garantir que o jogador experimente na demo [V2.2]
A ultimate só existe depois do Monstro. Para a demo isso exige que **o Monstro seja derrotado antes do fim da jornada** e que haja inimigos suficientes depois dele (10 comuns ≈ cheia). Verificação: na jornada de playtest (M6), o jogador deve conseguir **acumular 100 de energia e ativar ao menos uma vez** após o desbloqueio; se não, ajustar a posição do Monstro ou a energia (decisão de level design, M6).

## 5. Avaliação pedida: momento narrativo do desbloqueio (D-55)
Você pediu para **avaliar o momento narrativo mais adequado** para desbloquear a transformação. Critérios que posso medir (não decido a narrativa): (a) deixar tempo de jogo depois do desbloqueio para acumular 100 de energia e usar ao menos uma vez (§4); (b) não depender de o jogador derrotar o chefe final; (c) coerência com a cena que você definir (D-30). Opções a discutir quando você fornecer os fatos narrativos: logo após o Monstro (meio da jornada) · ao fim da 2ª ou 3ª dungeon · como recompensa de cena. Não decidido.

## 5b. Perguntas em aberto
* Qual inimigo/encontro é "o Monstro" na jornada atual (o Monstro-Salsicha? outro)? Fica antes do chefe final?
* O que a transformação faz (stats, ataque, visual) e quem é o personagem transformado (D-30)?
* Botão de ativação (PC/mobile).

## 6. Testes
Energia: ganho por tipo, teto, zero durante a transformação, duração de 8 s medida · desbloqueio só após o Monstro (persistido no save) · nenhuma dependência de `CardData*` · ataques próprios sem custo de mana.

## 6. Carta de desbloqueio único e barra de energia (D-89, D-91, D-92) — arquitetura definida no M3, implementação no M5
A transformação passa a ser **desbloqueada por uma carta** da categoria **Desbloqueio único** (`AbilityDef.Kind.UNLOCK`, já existente e ignorada pelo `Player`). A primeira carta da categoria é a **Salsicha original** (arte `assets/cards/especial/*`, `card_config_transform_sausage.tres`, preservadas; hoje fora do deck: não está em `LEGACY_CARD_TO_ABILITY`).
Fluxo: (1) o jogador recebe a carta; (2) usa-a **uma única vez**; (3) animação especial do **despertar do Monstro**; (4) a carta é **consumida** após o desbloqueio bem-sucedido (falha = não consome); (5) a ultimate é desbloqueada; (6) o HUD passa a mostrar a **barra de energia da transformação** (implementação funcional no M5; revisão artística no M8); (7) a energia recarrega ao derrotar inimigos (valores da §2).
Esta §6 **complementa** a §1 (que previa a ultimate "desbloqueada narrativamente"): o gatilho passa a ser a carta; o momento narrativo (§5) continua em aberto. **Decisão pendente (D-91):** o desbloqueio é persistente entre partidas ou exclusivo da run?

