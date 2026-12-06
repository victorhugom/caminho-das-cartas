# M5 — Transformação do Monstro (ultimate) (V2.2)

Status: **PROPOSTA — nada implementado.** Atualizado em 2026-12-06: a direção de **desbloqueio permanente no perfil** foi **confirmada pelo usuário (D-99)**; ver a §8, que prevalece sobre as seções anteriores onde houver conflito (as anteriores ficam como histórico). Valores são **experimentais**. Decisões: D-47, D-30 em [../decisions.md](../decisions.md).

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


## 7. PROPOSTA para aprovação (2026-12-06): desbloqueio permanente no perfil, energia por partida (D-95)
Status: **proposta, não implementada e não decidida.** Se aprovada, resolve a D-91 no sentido persistente. Nenhum código do M5 foi escrito.

### 7.1 Fluxo proposto
1. A carta original da Salsicha (arte `assets/cards/especial/*`, preservada) é recebida na partida e usada **uma única vez**.
2. Uma **animação especial** representa o despertar do Monstro.
3. Após o desbloqueio **bem-sucedido**, a carta é **consumida** (falha ou cancelamento = não consome).
4. A ultimate fica **desbloqueada permanentemente no perfil do jogador**.
5. A **energia da ultimate reinicia a cada partida** (começa em 0) e **recarrega ao derrotar inimigos** (valores experimentais da §2; proteção contra ciclo infinito da §3).
6. O HUD mostra a barra de energia depois do desbloqueio (funcional no M5; revisão visual no M8, D-92).

### 7.2 Avaliação de coerência narrativa e de sistema (análise, não decisão de roteiro)
**A favor da persistência**
* O desbloqueio é um **marco narrativo** (o Monstro desperta), não um ganho de poder numérico: persistir faz sentido porque "o Monstro continua desperto dentro de quem o acordou". Resetá-lo a cada partida repetiria o despertar como se fosse novidade e esvaziaria o momento.
* A energia reinicia por partida: o poder permanente é **o acesso**, não a vantagem acumulada. Cada partida recomeça do zero de energia, mantendo o ritmo do M3 (partida começa só com o Básico, D-88).
* É a **única** meta-progressão proposta, então não transforma o jogo em progressão infinita.

**Tensões a resolver (pedem decisão sua)**
1. **Ranking (M7):** o ranking é por partida e por `balance_version`. Com a ultimate no perfil, a primeira partida (sem ultimate) e as seguintes (com) deixam de ser comparáveis. Opções: (a) registrar o estado "ultimate desbloqueada" no resumo da run e **separar as categorias**; (b) só pontuam partidas com o mesmo estado; (c) a ultimate fica fora do ranking. **Recomendação:** (a), com a flag no resumo e validada no servidor.
2. **A carta some do loot:** como é consumida de forma permanente, em partidas seguintes a coleta da Salsicha não pode reaparecer (ou vira outra recompensa). O momento da descoberta só acontece uma vez; a animação do despertar pode ser **reprisável** (galeria/diário) sem reconceder o desbloqueio.
3. **Gatilho no meio da partida:** se o jogador morre depois de desbloquear, o desbloqueio **persiste** (gravado no ato da animação concluída, independente do resultado da partida). Sem isso a persistência seria injusta.
4. **Primeira partida × demais:** a demo precisa garantir que o jogador encontre a carta e use a ultimate ao menos uma vez (§4); depois do desbloqueio, a ultimate está disponível desde o início das partidas seguintes (energia 0).
5. **Perfil:** exige um **arquivo de perfil separado do `RunState`** (que hoje é só em memória), com `profile_version` e migração, e uma opção de **reiniciar o perfil** nas configurações. ~~Hoje há `SavedGame` com `save_version`~~ **Correção (2026-12-06, M4.0b):** o `SavedGame` atual **não tem** campo de versão (`player/saved_game.gd`); o perfil proposto está em [m4 metaprogression.md §3](../m4-balance-progression/metaprogression.md).
6. **Segurança do dado:** o perfil é local e editável; como o ranking é validado no servidor (M7), a flag do perfil não pode ser a única fonte de verdade para pontuação.

### 7.3 Regras testáveis propostas (para o M5, após aprovação)
* Usar a carta com sucesso: `unlocked == true`, carta removida do inventário/reserva, **uma única vez** (idempotente).
* Falha/cancelamento: carta e estado **inalterados**.
* `profile.unlocked` persiste entre partidas (carregar/salvar com `profile_version`), a energia **sempre** inicia em 0 em `RunState.new_run()`.
* Energia: ganho só por abates válidos, teto, zero durante a transformação (§3); sequência qualquer de eventos mantém `energia ∈ [0, 100]`.
* A carta não reaparece no loot quando `unlocked == true`.
* Morte após o desbloqueio **não** desfaz o desbloqueio.

### 7.4 Pendências antes de implementar
Aprovação desta proposta (D-95) · decisão sobre a categoria de ranking (7.2.1) · definição do que a transformação faz (§5b) · onde fica a carta na jornada (§4) · animação do despertar (arte nova só com sua aprovação).

## 8. DECISÃO (usuário, 2026-12-06, D-99): desbloqueio permanente, energia por run — especificação atualizada
Confirma a D-95 e resolve a D-91 (persistente). **Nada implementado; o M5 não foi iniciado.** O M4 entrega só a infraestrutura compartilhada (perfil permanente e cartas de uso único, [metaprogression.md §3–§4.2](../m4-balance-progression/metaprogression.md)); a transformação, suas animações e a energia continuam no M5.

### 8.1 Fluxo (aprovado)
1. O jogador encontra a carta original da Salsicha (coleta `transformsausicha1` do `main`, hoje ignorada). **A coleta já grava a carta em `profile.found`**: morrer antes de usá-la não a perde.
2. Usa a carta **uma única vez** (pela tecla da mão ou na tela de preparação do lobby).
3. Animação especial do **despertar do Monstro** (arte nova: só com aprovação, M5).
4. A ultimate é desbloqueada: `profile.consume("unlock_monster")` grava **antes** da animação terminar (animação interrompida não perde nem duplica).
5. A carta é consumida e sai do deck da run, liberando o espaço.
6. O desbloqueio fica no perfil; vale em todas as runs seguintes.
7. A **energia** da ultimate **começa em 0 em toda run** (`RunState.new_run`) e se recupera principalmente em combate (valores da §2, a rever no M5).
8. O HUD ganha um elemento próprio para a energia (o componente de esferas do M4, fase 4.10, foi planejado para ser reutilizado com outra cor/unidade).
9. A carta consumida **não reaparece** como recompensa: o lugar de coleta entrega a recompensa alternativa (`claimed_spots`).

### 8.2 Arquitetura compartilhada com os upgrades (M4)
`AbilityDef.Kind.UNLOCK` + `SingleUseEffect` (uma classe para upgrades e desbloqueios; o Monstro só tem outro efeito). Testes do M4 cobrem idempotência, morte após obter, animação interrompida e corrupção do perfil; o M5 acrescenta os testes de energia (§3) e da ultimate.

### 8.3 Pendências que continuam no M5
O que a transformação faz (§5b), onde fica a carta na jornada (§4), a animação do despertar e a categoria de ranking (§7.2.1; com metaprogressão geral, ver M7 §5).
