# M4.0b — Relatório: simulação, comparativos e recomendações

Status: **ENTREGUE PARA LEITURA (D-100). Nada de gameplay foi alterado.** Base: branch `demo/m4-balance-progression` (HEAD `73dba16`), direção aprovada D-98/D-99.
Números: [simulation-m4-0b.md](simulation-m4-0b.md) (gerado, 300 sementes, `balance_version` `m4.0b-sim-1`). Arquitetura e regras: [metaprogression.md](metaprogression.md). Plano: [plan.md §0](plan.md).

**Como ler os números.** **[CÓDIGO]** = lido do repositório pela ferramenta · **[ANALÍTICO]** = fórmula exata · **[SIMULADO]** = Monte Carlo com premissas explícitas (`tools/balance/lib/sim.mjs`, `ASSUMPTIONS`) · **medição de gameplay real: nenhuma nesta entrega.** O dano que o jogador recebe por área nunca foi medido; por isso cada resultado de partida aparece com **perigo 1,0 (jogador médio)** e **perigo 0,5 (jogador cauteloso)**. A âncora de calibração é fraca (a configuração do M3 vence quase sempre, §5 da simulação).

## 1. Resumo executivo
1. **O que mais decide a dificuldade é quanto vale um coração (O-1).** O HUD atual desenha **1 coração = 3 PV** (`gui/healthBar/health_bar.gd`): os 9 PV de hoje **já são 3 corações**. Com a hipótese literal "3 PV" (1 coração = 1 PV, cada golpe custa um coração inteiro), o jogador médio só chega a vencer com a Vidinha ilimitada (P4, que tem o exploit de espera) ou cortando 30 % do hub (P5, que ainda deixa 55 % dos jogadores sem vitória em 12 runs); com 1 coração = 3 PV, a hipótese pura já produz uma curva (1ª vitória na run 11, lenta).
2. **Com 3 corações e sem fonte de cura, o iniciante não passa do hub**: uma jornada do M3 perde **≈ 35 PV** no modelo (perigo 1,0) e o mundo tem ≈ 175 inimigos comuns. É preciso **cura ligada à progressão** e **um caminho curto até a 1ª dungeon**.
3. **Pacote robusto recomendado (P6):** pegar a chave **restaura 1 coração**; a dungeon 2 é alcançável **antes** do grosso do hub; **1 upgrade permanente por ponto de recompensa por run**; Vidinha limitada. É o único pacote que fica na faixa-alvo nos dois mundos que cercam a incerteza: (1 ♥ = 1 PV, cauteloso) e (1 ♥ = 3 PV, médio): **run 1 vence 2–5 %, 1ª vitória na mediana da run 3, p90 na run 6, coleção completa na run 9–10.**
4. **Economia de mana da hipótese confirmada:** 30 MP, 1 MP/s, 20 por abate ⇒ **91 % da mana vem de abates**, 17 % de desperdício, 54 % dos disparos usam carta paga. 20 MP é pequeno demais (desperdício 27–45 %, não comporta a Vidinha de 25); 10 MP por abate deixa a mana sem papel.
5. **Exploit novo: trocar de disparo gratuito durante os cooldowns independentes dobra o DPS** (Básico + Rajada + Pesado: 2,23 → 4,42). Proposta: **trava global de cadência** (todo disparo bloqueia os outros disparos pela própria cadência); cooldowns individuais continuam.
6. **Vidinha:** o modelo A (ilimitada) é o único que salva o jogador médio, mas cura **7,2 PV por minuto parado** (exploit de espera). **Recomendado: C (cargas recarregadas por chave, sem mana)**: 57 % de vitória contra 23 % do B no cenário cauteloso, sem cura passiva e sem conflito com a mana de 30.
7. **Metaprogressão rápida demais se cada área der todos os seus upgrades**: os 17 saem em 2 runs. **Cota de 1 por ponto por run** leva a coleção completa para a run 6–10.
8. **Nenhuma carta é dominante** com a trava global: nas 46 mãos × 4 cenários, Fogo aparece em 24 de 40 vagas do top 10, Explosão 22, Rajada 20, Básico 18; Terra 15 MP só 1 (ver O-5).
9. **Achados técnicos novos (lidos do código):** coletas e chaves **permanentes entre runs por acidente** (`inventory_data.tres`), `item_id` duplicados (dungeon 2, `main`) e vazio (chave do `main`), recarga do dash decrementada 2× por quadro, `SavedGame` sem versão nem recuperação. Registrados no backlog técnico; entram no 1º lote.

## 2. Comparativos de balanceamento (leitura da simulação)

### 2.1 Disparos gratuitos (§3, §4, §11 da simulação)
| Carta | Dano / cd | DPS teórico | Contra 3 PV | Contra 6 PV (elite) / 50 PV (chefe) | Run (iniciante, cauteloso) |
|---|---|---|---|---|---|
| Básico | 1 / 0,45 s | 2,22 | 3 tiros, 0,90 s | 6 / 50 tiros | 30 % |
| **Rajada** (Tiro Duplo: 2 projéteis × 0,25) | 0,5 / 0,22 s | 2,27 | 6 tiros, 1,10 s | 12 / 100 | 29 % |
| **Pesado 2 / 0,90** | 2 / 0,90 s | 2,22 | 2 tiros, 0,90 s, **1 de dano desperdiçado** | 3 tiros (1,8 s, melhor que o Básico) / 25 | 25 % |
| Pesado 3 / 1,35 (variante) | 3 / 1,35 s | 2,22 | **1 tiro** | 2 / 17 | 40 % |
Os três empatam em DPS teórico (pedido atendido); a Rajada acerta mais alvos em movimento, o Pesado erra mais (projétil lento). **Contra os inimigos de 3 PV da demo, o Pesado 2 é um Básico com mais variância** (mesmo tempo para matar, erro custa o dobro): ele só ganha papel contra elites/chefe. Ver O-5.
Dano total da salva: o Tiro Duplo original tem 2 projéteis (`DPS = 2` = número de projéteis no `card.gd` legado); o `AbilityDef` divide o dano do disparo entre os projéteis, então "0,5" é o total da salva.

### 2.2 Elementais (§3.2, §10, §11.1)
| Carta | Mana p/ abate (3 PV) | Precisão p/ se pagar só com abates (20 MP) | Papel observado |
|---|---|---|---|
| Fogo 2,5 / 12 / 0,50 | 24 | 120 % (nunca se paga sozinho) | explosão de dano; mais presente nas melhores mãos (24/40) |
| Água 1,5 / 8 / 0,35 | 16 | 80 % | cadência; lentidão reduz pressão de TriEyes |
| Vento 2 / 15 / 0,75 perfurante | 30 | 150 % | depende de fileiras; 7/40 |
| Terra 3 / 10 | 10 | **50 %** (com 20 por abate, gera lucro a partir de 50 % de acerto) | risco de "farm" de mana em grupos |
| Terra 3 / 15 | 15 | **75 %** | quem acerta lucra, quem erra paga (recompensa a precisão) |
| Terra 3 / 20 | 20 | 100 % | só com regeneração |
| Explosão 3 área / 25 / 6 s | 25 | 125 % | forte em grupos (22/40), limitada pelo cooldown |
Contra o **chefe** nenhum elemental se sustenta: o chefe não paga mana e a regeneração é 1 MP/s (Fogo a cada 12 s). Ver O-6.

### 2.3 Economia de mana (§6)
| Capacidade | 1 MP/s, 15 por abate | 1 MP/s, 20 por abate | 1 MP/s, 25 por abate | 2 MP/s, 20 por abate |
|---|---|---|---|---|
| 20 MP | 89 % dos abates · 15 % desperdício | 95 % · 27 % | 95 % · 40 % | 90 % · 35 % |
| **30 MP** | 84 % · 4 % | **91 % · 17 %** | 95 % · 29 % | 87 % · 24 % |
| 40 MP | 83 % · 1 % | 90 % · 11 % | 93 % · 24 % | 84 % · 18 % |
* Regeneração 0,5 a 1,5 MP/s mantém ≥ 79 % da mana vinda de abates com 20 por abate; 2 MP/s cai para 84–90 % e enche a barra parado em 15 s. **Recomendação: 1 MP/s**, Concentração com teto 2 MP/s.
* **Abate 20** é o ponto em que um abate paga 1,67 Fogos: precisão recompensada, erro punido. Com a Expansão (até 80 MP) o desperdício cai sozinho.
* **Conflito Vidinha × 30 MP** (§6.1): reservando 25 para a Vidinha sobram 5 MP: nenhum Fogo. Resolve-se com a Vidinha **sem mana** (modelo C) ou custando ≤ 15.

### 2.4 Vida, cura e shuffle (§7, §9)
* Modelos de Vidinha (iniciante 3 PV, alavancas da §3): A ilimitada 39 % / 92 % (médio / cauteloso) **com 7,2 PV/min parado**; B (3 usos) 0 % / 23 %; **C (cargas por chave, 0 MP) 2 % / 57 %**, sem cura passiva.
* **Shuffle:** com 1 coração = 1 PV um shuffle custa um coração inteiro (de 3) e fica recusado já no 1º coração: o ritual vira proibitivo. Com 1 coração = 3 PV custa ⅓ de coração (como hoje). Tetos de shuffles pagos por run na §9 (B ≤ 11, C ≤ 14, A ilimitado). Recomendação: **1 tiragem gratuita por chave** (5 por run) + shuffle pago como hoje.
* **Upgrade de Vitalidade deve encher o coração novo** (30 % → 17 % de vitória sem encher); encher a esfera nova de mana não muda o resultado (escolha de sensação; recomendado encher).

### 2.5 Inimigos (§11)
* **TriEye a 64 px/s** (remover a 2ª chamada sem compensar a velocidade) leva o iniciante de **30 % para 72 %** de vitória: confirma que a correção técnica **precisa preservar os 128 px/s** (opção A) e que velocidade é decisão de design separada, depois da medição.
* **Contato do chefe 2 → 1:** 30 % → 56 %. Com 1 coração = 1 PV, um contato tira 2 dos 3 corações.
* Sem a categoria "elite" no jogo, a recompensa de 35 MP por elite e o Pesado 2 ficam sem uso.

### 2.6 Progressão entre runs (§7, §8)
| Pacote | 1 ♥ = 1 PV, cauteloso | 1 ♥ = 3 PV, médio | Leitura |
|---|---|---|---|
| P0 hipótese pura | 1ª vitória run 6, 14 % sem vitória em 12 | run 11, 42 % sem vitória | lento demais no mundo médio |
| P2 chave restaura tudo, Vidinha B, cota 1 | run 3 | run 2 (37 % na run 1) | rápido |
| P3 (= P2 com Vidinha C) | run 2 (35 % na run 1) | run 1 (64 %) | fácil demais com 1 ♥ = 3 PV |
| **P6 chave restaura 1 ♥, d2 antes, Vidinha B, cota 1** | **run 3 (5 % na run 1), p90 6, coleção na run 10** | **run 3 (2 % na run 1), p90 6, coleção na run 9** | **na faixa-alvo nos dois mundos** |
Faixa-alvo proposta: run 1 ≤ 10 % de vitória (mas ≥ 2 áreas vencidas, para já ganhar upgrades); 1ª vitória na mediana entre as runs 3 e 5; p90 ≤ 8; coleção completa entre as runs 8 e 10; perfil avançado com 80–95 % (o desafio não some).

## 3. Estratégias dominantes e exploits
| # | Situação | Evidência | Proposta |
|---|---|---|---|
| X1 | Trocar de disparo gratuito durante cooldowns independentes | 2,23 → 4,42 DPS (§4) | trava global de cadência (O-4) |
| X2 | Esperar parado para curar (Vidinha ilimitada) | 7,2 PV/min com 1 MP/s (§9) | Vidinha C (O-3) |
| X3 | Terra barata + 20 por abate = mana infinita em grupos | equilíbrio a 50 % de acerto com 10 MP | Terra 15 MP (O-5) |
| X4 | Upgrades todos na 1ª vitória de cada área | 17 upgrades na run 2 (P1) | cota 1 por ponto por run |
| X5 | Reabrir cena/morrer para recoletar | coletas hoje somem para sempre por acidente; com a correção, reaparecem por run | recompensas únicas por `claimed_spots`, idempotentes (`metaprogression.md §3.3`) |

## 4. Proposta de valores para o próximo passo (todos **experimentais**)
| Parâmetro | Valor proposto | Origem |
|---|---|---|
| Vida inicial | 3 corações (valor do coração: O-1) | D-98 |
| Mana | 30 MP, 1 MP/s, abate comum 20, elite 35, chefe 0 | hipótese confirmada na §2.3 |
| Disparos gratuitos | Básico 1 / 0,45 · Rajada 0,5 (2 × 0,25) / 0,22 · Pesado: O-5 | pedido + §2.1 |
| Elementais | Fogo 2,5 / 12 / 0,5 + queimadura (0,5/s por 2 s, renova, não acumula) · Água 1,5 / 8 / 0,35 + lentidão 40 % por 1,5 s · Vento 2 / 15 / 0,75 perfurante · Terra 3 / 15 / 1,1 alvo único | D-98 + §2.2 |
| Trava global de cadência | sim | X1 |
| Vidinha | modelo C: 1 carga + 1 por chave (máx. 3), 0 MP, 8 s | §2.4 |
| Chave | restaura 1 coração + 1 tiragem gratuita | P6 |
| Upgrades | catálogo de 17 (`metaprogression.md §5`), cota 1 por ponto por run, Vitalidade enche o coração | §2.6 |
Nenhum destes valores entra no jogo antes das fases correspondentes do plano e da telemetria (1º lote).

## 5. Limitações desta entrega
* **Simulação não é jogo:** mira, colisão, navegação, corredores, linha de visão e a sensação de controle são aproximados por probabilidades (premissas na §2 da simulação). Valores absolutos de vitória **não** são previsão; as **comparações** entre configurações são o uso pretendido.
* A rota real do playtest **não é conhecida**; usei a ordem por massa de inimigos e a distância de cada grupo ao ponto de entrada da cena. O hub foi dividido em 5 trechos.
* O desenho do deck/tiragem durante a run é simplificado (mão escolhida por prioridade; a tiragem conta só como "re-escolha na chave").
* O perfil "intermediário" e o "avançado" são estados fixos para comparação; a curva real vem da §8 (carreiras).
* A âncora de calibração (playtest do M3) é fraca; a telemetria do 1º lote substitui as premissas de dano.
* Não executei o jogo nem o gate nesta entrega (só documentos e ferramenta Node fora da build; nenhum `.gd`, `.tscn` ou `.tres` foi alterado).

## 6. Decisões abertas (só as que mudam o balanceamento)
| # | Decisão | Opções | Recomendação e motivo |
|---|---|---|---|
| **O-1** | **Quanto vale um coração** | (a) **1 ♥ = 3 PV** (HUD e arte de terços atuais; início 9 PV; Vitalidade +3 PV; golpe comum = ⅓ ♥) · (b) **1 ♥ = 1 PV** (hipótese literal; golpe = 1 ♥; exige arte só de coração inteiro, rever dano do chefe e custo do shuffle) | **(a)**: preserva a arte, a granularidade de dano e o shuffle do M3; em (b) o jogador médio só vence com cura ilimitada (P4) ou com 30 % a menos de hub (P5, 55 % sem vitória em 12 runs). Com (a), o "começo frágil" vem da mana reduzida, de poucas cartas e da Vidinha limitada |
| **O-2** | Cura ligada à progressão | chave restaura 1 ♥ (P6) · restaura tudo (P2/P3) · nenhuma (P0) | **1 ♥ por chave**: única opção na faixa-alvo nos dois mundos |
| **O-3** | Modelo da Vidinha | A ilimitada · B 3 usos · C cargas por chave | **C**: sem cura passiva, sem conflito com 30 MP |
| **O-4** | Trava global de cadência | sim / não | **sim**: remove X1 sem tocar nos cooldowns individuais aprovados no M3 |
| **O-5** | Pesado e Terra | Pesado 2 / 0,90 (anti-elite/chefe; igual ao Básico contra 3 PV) ou 3 / 1,35 (mata comum com 1 tiro, sobrepõe a Terra); Terra 10 / 15 / 20 MP | **Pesado 2 / 0,90 só se houver elites (fase 4.11)**; sem elites, 3 / 1,35 e Terra diferenciada pelo efeito (impacto/atordoamento) na fase 4.5. **Terra 15 MP** (X3) |
| **O-6** | Mana no chefe (o chefe não paga) | manter 0 · tentáculos pagam mana · acerto no chefe gera 1–2 MP | decidir com a telemetria da luta (fase 4.11); hoje elementais ficam quase sem uso contra o chefe |
Decisões **já tomadas** que não reabro: direção D-98, desbloqueio permanente do Monstro D-99, 12 cartas no deck, 3 slots, categorias, esferas de 10 MP.

## 7. Proposta concreta do primeiro lote de implementação (fases 4.1 + 4.2) — **sem mudar valores de balanceamento**
| # | Item | Risco (CLAUDE.md) | Prova |
|---|---|---|---|
| 1 | **Telemetria de playtest** (só build de debug): por área, PV perdidos, cura, mana por fonte (regen/abate), abates, tempo, cartas usadas; grava em `user://telemetry/` | padrão | gdUnit do agregador + cenário curto |
| 2 | **`item_id` únicos** (3 correções via MCP) + teste que varre todas as cenas | padrão | teste falha antes |
| 3 | **Coletas e chaves por run** (`RunState.collected_spots`); o `inventory_data.tres` deixa de esconder coletas em runs futuras | alto (inventário, portas) | cenário "morrer e voltar: carta e chave reaparecem"; gate completo |
| 4 | **Coleta sem mapeamento não se perde**: avisa e fica no lugar (Tiro Duplo até a fase 4.4; Salsicha até o perfil a guardar em `found`) | padrão | cenário de coleta |
| 5 | **TriEye: medir e corrigir sem mudar a sensação** (cenário com sonda de px/s; depois 1 `move_and_slide()` e `speed` 128 via MCP; a medição deve bater antes e depois) | alto (inimigos) | cenário novo + baseline com sua aprovação |
| 6 | **Dash:** só medir a recarga efetiva (cenário); correção fica para decisão sua | padrão | cenário |
| 7 | **`PlayerProfile` + `ProfileStore`** (JSON v1, gravação atômica, `.bak`, corrupção, migração, reinício) **ainda sem efeito no jogo** (perfil vazio = comportamento atual) | padrão | gdUnit: idempotência, morte após obter, animação interrompida, corrupção, versão futura |
| 8 | **Infra:** investigar o import headless que não encerra (sem alterar critérios do gate; proposta só com sua autorização) | ferramenta | reprodução documentada |
Depois do 1º lote: rodar 1–2 playtests com telemetria, recalibrar o simulador (substituir o perigo 1,0/0,5 por valores medidos) e então decidir O-1..O-6 com números reais antes da fase 4.3.
