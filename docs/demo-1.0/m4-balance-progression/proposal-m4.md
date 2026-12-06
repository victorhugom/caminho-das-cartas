# M4 — Proposta inicial de direção de game design (para aprovação)

Status: **PROPOSTA — nada foi implementado nem rebalanceado.** Todos os números são **valores iniciais experimentais**, derivados da [auditoria M4.0](audit-m4-0.md), a validar em simulador e playtest antes de virarem decisão (D-97).
Próximo ponto de aprovação humana: **esta direção de game design.**

## 0. Princípios e o que NÃO muda
* **Gameplay aprovada no M3 preservada:** Básico gratuito e infinito, 3 slots livres, a mão precisa de uma carta de tiro (D-88), cooldowns por carta, ritual de tarô, arrastar e soltar, HUD. Nenhuma carta específica obrigatória.
* **Reaproveitar antes de criar:** cartas, projéteis, comportamentos e efeitos existentes; arte nova só com a sua aprovação.
* **Nenhuma carta deve ser versão superior de outra:** cada carta ocupa um papel (o critério é testável, §8).
* **Aplicação em duas camadas:** (A) mudanças só de dados/configuração e (B) mecânicas novas (estados como queimadura/lentidão), em fases separadas, cada uma com teste.
* **Não-metas:** M5 (transformação, perfil permanente) e arte do HUD (M8) ficam fora; a D-95 continua só como proposta.

## 1. Catálogo de cartas proposto
| Carta | Categoria | Papel proposto | Recurso reaproveitado | Camada |
|---|---|---|---|---|
| Básico | Tiro (gratuito) | equilibrado, confiável | existente | — |
| **Rajada** (Tiro Duplo) | Tiro (gratuito) | rápido e fraco: muitos disparos leves, projétil veloz | `card_config_basic_shoot_double` + `basic_projectile` | A |
| **Pesado** | Tiro (gratuito) | lento e forte: 1 tiro mata inimigo comum, errar custa caro | `power_projectile.tres` + `powershoot.png` (a confirmar visualmente); precisa de um `CardConfig` novo (via MCP) | A |
| Fogo | Tiro (pago) | explosão de dano e, depois, queimadura | existente | A → B |
| Água | Tiro (pago) | cadência e controle (lentidão) | existente | A → B |
| Vento | Tiro (pago) | **perfurante**: acerta todos na linha; projétil mais veloz | `Projectile.Behavior.PIERCING` (já testado) | A |
| Terra | Tiro (pago) | **em área**: pesado e caro; compensa contra grupos | `Projectile.Behavior.AREA` (já testado) | A |
| Vidinha | Instantânea | cura com limite de usos (§4) | existente | A |
| **Explosão** | Direcionável | área dirigida: o jogador escolhe o ponto | `TARGETED` + pré-visualização + `AREA` | A |
| **Escudo** | Instantânea | proteção: absorve o próximo dano por pouco tempo | `AbilityEffect` novo; feedback com `hit_flash`/`CombatFx` | B (mínima) |
| **Investida** | Instantânea | mobilidade: dash curto que ignora a recarga do dash | dash do jogador | A/B |
| Nova gélida | Instantânea | controle: lentidão em área ao redor | depende da lentidão (4.3) | B |
| Raio perfurante | Direcionável | linha longa, perfurante | `PIERCING` + pré-visualização | A |
| Salsicha | Desbloqueio único | reservada ao M5 | `especial/*` preservada | — |

**Arte:** as cartas novas precisam de ícone próprio (não existe ícone de escudo/investida/explosão). Provisório sem pedir arte: fundo elemental existente + ícone de elemento. **Ícones novos só com a sua aprovação.**
Prioridade de implementação das habilidades: **Explosão → Escudo → Investida**; as demais ficam como candidatas.

## 2. Balanceamento das cartas: valores atuais → propostos
Dano em múltiplos do tiro básico; cooldown em segundos. Colunas derivadas pelas fórmulas da auditoria §7 (DPS sustentado = regeneração de 8/s).

| Carta | Dano | Mana | Cooldown | Veloc. proj. | DPS sust. | Mana p/ abate (3 PV) | Comportamento |
|---|---|---|---|---|---|---|---|
| Básico (atual → proposto) | 1,0 → **1,0** | 0 → 0 | 0,45 → **0,45** | 207 → 207 | 2,22 | 0 | convencional → convencional |
| Rajada (nova) | **0,5** | 0 | **0,25** | **259** (×1,25) | 2,00 | 0 (6 tiros, 1,25 s) | convencional |
| Pesado (nova) | **3,0** | 0 | **1,60** | **155** (×0,75) | 1,88 | 0 (1 tiro) | convencional |
| Fogo | 2,5 → **2,5** | 12 → 12 | 0,50 → 0,50 | 207 | 1,67 | 24 | convencional (queimadura na camada B) |
| Água | 1,5 → **1,5** | 8 → 8 | 0,35 → 0,35 | 230 | 1,50 | 16 | convencional (lentidão na camada B) |
| Vento | 2,0 → **1,5** | 15 → **12** | 0,75 → **0,70** | 345 | 1,00 | 24 **por alvo**, vários alvos na linha | convencional → **perfurante** |
| Terra | 3,0 → **3,0** | 10 → **18** | 1,10 → **1,30** | 172 | 1,33 | 18 (vários alvos no raio) | convencional → **área** (raio 32 px) |
| Vidinha | cura 3 → **3** | 25 → 25 | 8,0 → **8,0** | — | — | — | + limite de usos (§4) |

Justificativas:
* **Básico/Fogo/Água não mudam:** foram aprovados no playtest (D-93) e não têm falha mecânica comprovada. Fogo e Água só ganham identidade quando os estados existirem (camada B).
* **Rajada e Pesado** igualam o DPS sustentado do Básico (1,9 a 2,2) de propósito: o que muda é o **estilo** (volume × impacto), não a potência. Não há versão "superior", só preferência. O Pesado mata 1 inimigo comum por tiro (reduz exposição ao Eye, que atira a cada ≈ 0,9 s), mas errar custa 1,6 s e o projétil é lento.
* **Vento:** passa de carta dominada (30 mana por abate) a **perfurante** a 12 de mana, com o projétil mais veloz. Perde em alvo único, ganha em fileiras (65 TriEyes no `main`).
* **Terra:** deixa de ser a melhor em tudo (10 de mana por abate, DPS sustentado 2,40 acima do Básico): sobe para 18 de mana e 1,3 s, vira **área** e fica **pior que a Água em alvo único** (18 × 16) mas melhor contra grupos.
* Todos os valores acima dão 1 ou mais "nichos" e **nenhuma carta é melhor em todos os eixos** (verificado na matriz do §8).

## 3. Habilidades especiais (instantâneas e direcionáveis)
| Habilidade | Tipo | Efeito | Mana / cooldown (inicial) | Reaproveita | Novo código |
|---|---|---|---|---|---|
| Explosão | Direcionável | dano 3 em raio 32 px no ponto escolhido (alcance 120 px) | 25 / 6 s | `TARGETED`, pré-visualização, `AREA` | só um `AbilityEffect` |
| Escudo | Instantânea | absorve o próximo dano recebido, expira em 4 s | 20 / 14 s | `AbilityEffect`, `hit_flash` | estado "escudo" no `Player` (mínimo) |
| Investida | Instantânea | dash de 0,25 s a 320 px/s, não consome a recarga do dash | 15 / 6 s | dash do jogador | reuso da função de dash |
| Nova gélida | Instantânea | lentidão de 40 % por 2 s em raio 64 px | 18 / 10 s | cor/efeito de Água | **depende do sistema de lentidão (camada B)** |
| Raio perfurante | Direcionável | linha de 200 px, 2 de dano em todos | 22 / 7 s | `PIERCING` | só um `AbilityEffect` |
| Cura de apoio | Instantânea | (candidata) cura 2 PV em área pequena, sem alvo no solo | — | `HealEffect` | só se existir aliado; **fora do escopo da demo** |

Função de cada papel: área, perfurante, controle, proteção, mobilidade e suporte já aparecem acima; **suporte** continua sendo a Vidinha (não há aliados na demo).

## 4. Economia de recursos
### 4.1 Mana
| Parâmetro | Atual (M3) | Proposto | Justificativa |
|---|---|---|---|
| Mana máxima | 100 | **100** | aprovado |
| Regeneração passiva | 8/s | **6/s** | 8/s faz as cartas pagas serem "spam" a meio-tempo; a recompensa por abate passa a importar |
| Mana por abate comum | 5 | **8** | mantém a **renda do ritmo atual** (1 abate/1,5 s: 6 × 1,5 + 8 = 17 = 8 × 1,5 + 5), mas **liga a mana ao combate**: 25 % menos entre combates, mais em grupos densos |
| Mana por abate de chefe | 0 | 0 | sem mudança (evita farm do chefe) |
| Mana por abate de elite (futuro) | — | 20 | alinha com o M5 (+25 de energia) |
Os valores da regeneração e do abate só entram **depois** do simulador (4.0b) e de um playtest: é a proposta de maior risco para a sensação aprovada.

### 4.2 Vida, cura e shuffle
| Parâmetro | Atual (M3) | Proposto | Justificativa |
|---|---|---|---|
| Vida inicial | 9 | **9** | aprovado |
| Vidinha: cura / mana / cooldown | 3 / 25 / 8 s | **3 / 25 / 8 s** | aprovado no playtest; o problema é a ausência de limite, não os números |
| Usos da Vidinha por partida | ilimitado | **5, +1 por Vidinha extra encontrada** (contador na carta) | corta o laço "esperar e curar" (D2/D3) sem mexer na sensação do uso |
| Vidinhas no mundo | 6 | **3** | com o limite, 6 coletas deixam de fazer sentido; abre espaço para outras cartas |
| Shuffle | −1 PV, bloqueado com 1 PV | **−1 PV, bloqueado com 1 PV** | com cura finita o shuffle fica naturalmente limitado |
| Tiragens gratuitas | 1 por partida | **1 por chave (5)** | cria ritmo de progressão: cada área concluída = nova tiragem |
Invariante testável (simulador): **qualquer sequência de abates, esperas e usos mantém `PV total curado ≤ 5 × 3 + extras × 3` e `shuffles ≤ PV disponíveis`.**

## 5. Progressão e recompensas
### 5.1 Aquisição (corrigindo a auditoria §9)
* **B1:** mapear o **Tiro Duplo → Rajada** (hoje perdido) e criar a coleta do **Pesado**. A Salsicha continua ignorada até o M5, mas a coleta passa a **avisar** ("carta de desbloqueio: será usada em breve") em vez de sumir calada.
* **B2:** com inventário cheio, a carta só some se o jogador confirmar descartá-la (hoje a coleta é consumida antes da decisão).

### 5.2 Distribuição por área: atual → proposta
| Área (ordem de dificuldade) | Coletas atuais | Coletas propostas | Chave / melhoria ao concluir |
|---|---|---|---|
| Dungeon 2 (18 PV) | Vidinha, Terra | **Rajada**, Vidinha | chave + escolha de melhoria |
| Dungeon 4 (45 PV) | Tiro Duplo (perdido), Vidinha, Água | **Pesado**, Água | chave + escolha de melhoria |
| Dungeon 1 (57 PV) | Fogo | Fogo, **Vento** | chave + escolha de melhoria |
| Dungeon 3 (84 PV) | Vidinha, Terra | **Terra**, Vidinha | chave + escolha de melhoria |
| `main` (318 PV + chefe) | Salsicha, Vento ×2, Terra, Fogo, Água, Vidinha ×3 | Salsicha (M5), **Explosão**, Fogo, Água, Vento, Terra, Vidinha | chave; recompensa do chefe |
Totais propostos: Vidinha 3, Fogo 2, Água 2, Vento 2, Terra 2, Rajada 1, Pesado 1, Explosão 1 = **14 cartas + Básico = 15 contra capacidade 12**: o jogador **precisa escolher** o que carregar (sem capacidade extra); com upgrades chega a 15. A rota natural 2 → 4 → 1 → 3 → `main` é a hipótese; confirmar com o seu playtest.

### 5.3 Melhorias e capacidade
Cada dungeon concluída oferece **uma escolha entre três** (sem árvore de talentos, usando `RunState.upgrades`):
| Opção | Efeito | Teto |
|---|---|---|
| Vigor | +1 vida máxima | 9 → 13 |
| Foco | +10 mana máxima | 100 → 140 |
| Bolsa | +1 de capacidade do deck | 12 → 16 (4 escolhas) |
Quatro dungeons = quatro escolhas: nenhuma build consegue todas as melhorias (diversidade por escolha).

## 6. Inimigos
### 6.1 TriEye: movimento duplicado
| Opção | Mudança | Efeito no jogo | Risco |
|---|---|---|---|
| **A (recomendada para começar)** | uma só chamada de `move_and_slide()` e `speed` da cena passa de 64 para **128** | **nenhuma diferença de jogo** (preserva a sensação aprovada); código passa a ser correto | mínimo; editar a propriedade `speed` de `enemyTriEye.tscn` via MCP |
| B | uma só chamada e `speed` fica em 64 | TriEye **2× mais lento** (40 % do jogador): afeta 65 dos 106 inimigos do `main` e 3 dungeons | rebalanceia a dificuldade sem medição |
| C | uma só chamada e velocidade-alvo de design (ex.: 96, 60 % do jogador) | meio-termo | precisa de playtest |
Recomendação: **A agora** (correção técnica sem mexer no desafio) e tratar a velocidade como variável de design só na fase 4.8, depois de **medir os px/s reais** em cenário dedicado.

### 6.2 Atributos e comportamentos (valores atuais → proposta)
| Inimigo | Hoje | Proposta |
|---|---|---|
| Eye | 3 PV, 32 px/s, projétil 1 de dano, ≈ 1,1 PV/s | **sem mudança** de números; ganha uma variante de comportamento (abaixo) |
| TriEye | 3 PV, 128 px/s efetivos, contato 1 | velocidade: opção A (sem mudança); comportamento novo (abaixo) |
| Chefe | 50 PV, 80 px/s, contato 2, 2 janelas de invulnerabilidade | sem mudança de números; remover o acoplamento por caminho fixo (B5) antes de mexer na cena |
| Elite (novo) | — | variante do Eye: 6 PV, +20 de mana (usa o gancho do M5) — só depois de aprovar o comportamento |
Variedade por **comportamento** (sem inflar atributos), reaproveitando animações existentes (`attack_*`, `walk_*`): 
1. **Eye sentinela:** não se move e dispara em leque de 3 (usa `Shooter` com mais de 1 projétil), alcance maior;
2. **TriEye investida:** telegrafa 0,4 s e dá um arranque em linha reta (reaproveita `attack_*`); passa a ser o inimigo que se **esquiva** com o dash;
3. **Eye guardião:** atira só quando o jogador está perto; cria zonas de pressão em corredores.
Arte nova é desnecessária: as variantes diferem por comportamento e por tonalidade (`modulate`), a aprovar.

### 6.3 Curva de dificuldade
Massa de PV comuns por área: 18 → 45 → 57 → 84 → 318 (+50 do chefe). O **salto para o `main` é 3,8×** o da maior dungeon: proposta de mover ≈ 20 % dos TriEyes do `main` para as dungeons 1 e 3 e substituir parte por variantes sentinela/guardião, **só depois** de medir a rota real (nenhuma posição será alterada sem a sua aprovação; edição só via MCP).

## 7. Diversidade de builds (arquétipos visados)
| Build | Mão exemplo | Forte contra | Fraca contra |
|---|---|---|---|
| Cadência | Rajada + Água + Vidinha | inimigos que se esquivam, TriEyes soltos | grupos densos, chefe (invulnerabilidades) |
| Marcador | Pesado + Fogo + Vidinha | Eyes, alvos únicos | enxames |
| Perfurante | Básico + Vento + Raio perfurante | fileiras e corredores | alvos isolados |
| Área | Básico + Terra + Explosão | grupos (65 TriEyes) | mana curta, alvos que fogem |
| Resistente | Básico + Escudo + Vidinha | chefe, exposição longa | dano contínuo alto |
Critério de aceite: **≥ 3 builds distintas completam a jornada** num playtest/simulação e **nenhuma carta aparece em todas as builds vencedoras**.

## 8. Matriz anti-dominância (propostas)
| Eixo | Melhor carta | Pior carta |
|---|---|---|
| Custo por abate em alvo único | Pesado/Rajada/Básico (0) → Água (16) → Terra (18) → Fogo/Vento (24) | — |
| Vários alvos na linha | Vento (perfurante) | Fogo/Água/Rajada |
| Vários alvos num ponto | Terra (área), Explosão | Vento |
| Cadência / alvos que se esquivam | Rajada, Água | Pesado, Terra |
| Explosão de dano (barra cheia) | Fogo (20) | Vento (12) |
Cada carta é a melhor em pelo menos um eixo e a pior ou intermediária em outro: **nenhuma domina em todos**. Será verificado automaticamente no simulador (fase 4.0b).

## 9. Fases propostas (revisadas; uma de cada vez, com teste e aprovação)
| Fase | Entrega | Tipo | Depende de |
|---|---|---|---|
| **4.0b** | Simulador de economia determinístico (mana, cura, shuffle, abates) + planilha com `balance_version` + medição de px/s do TriEye + teste de dominância | ferramenta/teste (não muda o jogo) | esta proposta |
| 4.1 | Corrigir perdas (B1/B2), mapear Rajada, coleta com aviso | dados + `Player` mínimo | 4.0b |
| 4.2 | Pesado e Rajada como disparos gratuitos + Vento perfurante + Terra em área | camada A | 4.1 |
| 4.3 | Estados (queimadura, lentidão) com duração e teto | camada B | 4.2 |
| 4.4 | Habilidades: Explosão → Escudo → Investida | camada A/B | 4.2 |
| 4.5 | Economia (regeneração, abate, Vidinha limitada, tiragem por chave) | dados + regra | 4.0b |
| 4.6 | Melhorias por dungeon (Vigor/Foco/Bolsa) | regra | 4.5 |
| 4.7 | TriEye (opção A) + variantes de comportamento | inimigos | medição 4.0b |
| 4.8 | Redistribuição de recursos e curva de dificuldade (via MCP) | conteúdo | 4.2–4.7 |
| 4.9 | Playtest completo, comparativos visuais e fechamento | validação | tudo |
Cada fase termina com testes, cenários afetados e **baselines só com sua aprovação**.

## 10. Decisões que preciso de você
1. **Direção geral** da proposta (arquétipos de disparo gratuito, papéis elementais, limite de Vidinha): aprovar, ajustar ou recusar partes.
2. **Rajada e Pesado:** aprovar os números iniciais (§2) e a reutilização de `basic_shoot_double`/`power_projectile` (confirmo o visual do `powershoot.png` antes).
3. **Terra e Vento:** aceitar a mudança de papel (Terra em área a 18 de mana, Vento perfurante a 12) ou manter como no M3.
4. **Economia:** limite de **5 usos** da Vidinha (+1 por extra), **6/s de regeneração** e **8 de mana por abate** (a mais sensível), e **1 tiragem grátis por chave**.
5. **TriEye:** opção A (recomendada), B ou C.
6. **Melhorias:** escolha de uma entre Vigor/Foco/Bolsa por dungeon.
7. **Habilidades** a começar: Explosão → Escudo → Investida; e se autoriza pedir **ícones novos** ou prefere o provisório com ícone elemental.
8. **Rota real do playtest** (ordem das áreas) para ancorar a distribuição.
