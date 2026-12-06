# M4 — Metaprogressão por cartas: arquitetura e regras (proposta M4.0b)

Status: **PROPOSTA DE ARQUITETURA E REGRAS — nada implementado.** Direção conceitual aprovada pelo usuário em 2026-12-06 (D-98); números são hipóteses validadas só em simulação ([simulation-m4-0b.md](simulation-m4-0b.md), análise em [report-m4-0b.md](report-m4-0b.md)).
Base lida do código no commit `73dba16` (branch `demo/m4-balance-progression`). Toda afirmação sobre o código atual traz o arquivo.

## 1. O que existe hoje (lido do código)

| Peça | Onde | O que faz | Problema para a metaprogressão |
|---|---|---|---|
| `RunState` | `player/abilities/run_state.gd` | estado da run **só em memória** (cartas, mana, cooldowns, vida, upgrades da run); nova run ao carregar o lobby (`player.gd:_ready`), fim na morte | correto para o estado temporário; não há nada permanente |
| `SavedGame` | `player/saved_game.gd`, `user://user_data.tres` | `max_health` (9) + `deck_cards`/`cards_owned` do **sistema legado** (cartas consumíveis) | **não existe `save_version`** (a menção na M5 §7.2.5 estava errada e foi corrigida); a coleta de carta ainda grava `cards_owned` (`player.gd:_on_inventory_item_added`) e incrementa quantidades sem uso; `SafeResourceLoader.load` devolve `null` com arquivo corrompido e `player.gd:246` acessaria `user_data.max_health` em `null` (sem recuperação) |
| `InventoryData` | `inventory/inventory.gd`, `user://inventory_data.tres` | guarda **para sempre** todo item coletado (cartas **e chaves**); nada apaga o arquivo | uma coleta some em **todas** as runs seguintes (`pickable_item.gd:_ready` faz `queue_free` se o `item_id` já está salvo), mas a carta coletada vai só para o `RunState` e **é perdida na morte**: da 2ª run em diante o mundo fica sem as cartas e as chaves já pegas continuam no inventário. **Lido do código, não reproduzido em jogo** (os cenários usam um `user://` isolado) |
| `item_id` das coletas | cenas | identificador de lugar | **duplicados**: `DUENGON_02_CARD_01` (Vidinha **e** Terra, dungeon 2), `maindoubleshoot2` (Fogo **e** Água, `main`); a chave do `main` tem `item_id` **vazio**. Coletar uma faz a gêmea sumir na próxima carga da cena |
| `AbilityDef.Kind.UNLOCK` | `ability_def.gd` | reservado (D-89) | base para "uso único" |
| `HealthBar` | `gui/healthBar/health_bar.gd` | **1 coração = 3 PV** (terços; `ceili(max/3)`), reconstrói os corações em `set_max_hearts` | "3 corações" no HUD atual **já são 9 PV**: ver §8 e a decisão aberta O-1 do relatório |

## 2. Três níveis de estado

| Nível | Vive em | Dura | Exemplos |
|---|---|---|---|
| **Perfil** (permanente) | `PlayerProfile` → `user://profile.json` | até o jogador reiniciar o progresso | coleção, cópias, cartas de uso único encontradas/consumidas, níveis de upgrade (derivados), desbloqueios (Monstro), lugares únicos já resgatados, estatísticas locais |
| **Run** (temporário) | `RunState` (memória) | do lobby à morte/vitória | vida/mana atuais, deck da jornada (≤ 12), mão, cooldowns, tiragem, chaves, coletas já pegas **nesta** run, energia da ultimate (M5), pontuação (M6) |
| **Cena** | nós da cena | a cena | inimigos vivos, projéteis |

Regra: o `RunState` **lê** o perfil no `new_run` (atributos efetivos, deck escolhido) e **pede** ao perfil para gravar conquistas; nunca guarda dados permanentes. O perfil nunca guarda estado temporário.

## 3. Perfil permanente: proposta

### 3.1 Formato e classes
* **JSON** em `user://profile.json` via `FileAccess` (não `Resource`): não executa script embutido, valida campo a campo, migra fácil e serializa igual para o futuro M7. Os arquivos legados (`user_data.tres`, `inventory_data.tres`) ficam **intactos e ignorados** pelo novo fluxo (sem migração do legado: as quantidades de `cards_owned` não têm significado no sistema do M3).
* `PlayerProfile` (`RefCounted`, lógica pura, testável em gdUnit) + `ProfileStore` (E/S: carregar, validar, migrar, salvar, recuperar; caminho injetável para testes). Mantido por `Globals.profile` (**sem autoload novo**, como `Globals.run`).

### 3.2 Esquema v1
```json
{
  "profile_version": 1,
  "profile_id": "<aleatório, gerado uma vez; usado só no M7>",
  "balance_version": "m4.x",
  "collection": { "basic": 1, "fire": 2 },
  "found": ["upg_vitalidade_1"],
  "consumed": ["upg_expansao_1", "unlock_monster"],
  "claimed_spots": ["DUENGON_02_UPG_01"],
  "seen": ["fire", "earth"],
  "stats": { "runs": 0, "victories": 0 }
}
```
* `collection`: id da carta → cópias desbloqueadas (§4.1). Fonte única da coleção.
* `found`: cartas de **uso único** (upgrade/desbloqueio) já encontradas e **ainda não usadas**. Gravadas **na coleta**: morrer depois não as perde.
* `consumed`: cartas de uso único **já usadas**. Os níveis de upgrade e os desbloqueios são **derivados** deste conjunto pelo catálogo (`statsFromUpgrades` no simulador é o protótipo): não há contador separado que possa divergir.
* `claimed_spots`: lugares do mundo cuja recompensa **única** já foi resgatada (id do lugar ≠ id da carta). Depois de resgatado, o lugar entrega a **recompensa alternativa** (§6.3).
* `seen`: cartas já vistas (para a silhueta na coleção, §7).

### 3.3 Operações idempotentes
Toda conquista passa por uma operação que **retorna "já tinha" sem efeito** quando repetida:

| Operação | Efeito | Repetida |
|---|---|---|
| `unlock_card(card, spot)` | `collection[card] = max(atual, cópias permitidas pelos lugares resgatados)`; `claimed_spots += spot` | sem efeito (o lugar já está em `claimed_spots`) |
| `find_single_use(card, spot)` | `found += card`; `claimed_spots += spot` | sem efeito |
| `consume(card)` | só se `card ∈ found` e `∉ consumed`: move para `consumed` e **salva antes** da animação | sem efeito: devolve `ALREADY` |

Casos do pedido: **recarregar a cena / reiniciar o jogo** (o lugar já está em `claimed_spots`; o pickup não é recriado como recompensa única) · **morrer** (o que foi obtido já estava salvo) · **interromper a animação** (o `consume` gravou antes; a animação é só apresentação; se o jogo fechar **antes** da gravação, a carta continua em `found`: nem perdida, nem duplicada) · **restaurar um arquivo** (o arquivo é a verdade local; restaurar um backup antigo pode "devolver" cartas, aceitável offline; o M7 não confia no perfil local) · **coletar de novo** (`claimed_spots`).

### 3.4 Salvamento seguro, validação, migração, corrupção, reinício
* **Quando:** imediatamente em `unlock_card`, `find_single_use`, `consume` e no fim da run (estatísticas). Nunca só no fim da partida.
* **Atômico:** escreve `profile.json.tmp`, fecha, renomeia o atual para `profile.json.bak` e o `.tmp` para `profile.json` (`DirAccess.rename_absolute`).
* **Validação ao carregar:** tipos; ids desconhecidos **descartados** com aviso no log (uma carta removida do jogo não quebra o perfil); cópias limitadas pelo máximo do catálogo; `consumed` ⊆ catálogo; `found` sem itens já em `consumed`; níveis derivados limitados pelo teto.
* **Migração:** `migrate(data)` encadeado por `profile_version` (v1 → v2 → …), com teste por degrau; versão **maior** que a do jogo ⇒ não sobrescreve, abre em modo só leitura e avisa.
* **Corrupção:** JSON inválido → tenta `.bak` → se também falhar, renomeia o arquivo para `profile.corrupt-<data>.json` (**nunca apaga**), começa um perfil novo e mostra um aviso.
* **Reiniciar o progresso:** opção nas configurações com confirmação dupla; guarda uma cópia `profile.reset-<data>.json` antes.
* **Testes previstos:** grava/lê, idempotência (cada operação 2×), corrupção (arquivo truncado, `.bak` válido / inválido), migração, versão futura, morte após obter, animação interrompida (consumo salvo antes).

### 3.5 Coletas do mundo: separar "lugar" de "recompensa" (corrige o achado do `inventory_data.tres`)
* Coletas **repetíveis por run** (cartas comuns, chaves): o estado "já peguei" passa para o `RunState` (`collected_spots`), **zerado a cada run**. Cada run volta a ter as cartas e as chaves.
* Recompensas **únicas** (cartas de upgrade, desbloqueios, 1ª cópia de uma carta): o lugar consulta `profile.claimed_spots`.
* Pré-requisito: `item_id` **únicos e não vazios** (corrigir os três casos da §1 via MCP, com teste que varre as cenas: o extrator `tools/balance/extract_levels.mjs` já os detecta).

### 3.6 Ranking futuro (M7)
Cada run registra um **resumo de metaprogressão** (`meta_tier` = soma dos níveis de upgrade, `monster_unlocked`, `balance_version`). O M7 decide categorias; recomendação inicial: comparar só runs do **mesmo patamar** (ex.: 0–5, 6–11, 12–17 upgrades) e nunca confiar no perfil local como prova (validação no servidor). Nada disso é implementado no M4.

## 4. Coleção, deck e mão

| Conceito | Definição | Limite |
|---|---|---|
| **Coleção** | todas as cartas desbloqueadas permanentemente | **sem limite** de tipos |
| **Deck da jornada** | as cartas escolhidas no lobby para a run (inclui a mão) | **12** (capacidade atual, `INVENTORY_CAPACITY`) |
| **Mão** | as 3 cartas equipadas (teclas 1, 2, 3) | 3 |

### 4.1 Regras propostas
1. **Primeira jornada:** coleção = { Básico }; deck = Básico; mão = Básico + 2 vazios (como `PRODUCTION_LOADOUT`).
2. **Descobrir ≠ levar:** achar uma carta na run a coloca **na reserva da run** (como hoje) **e** a desbloqueia na coleção **na hora** (salvo). Nas próximas runs ela pode ser escolhida no lobby.
3. **Deck cheio ao achar uma carta:** a coleção recebe a carta **mesmo assim**; só o deck da run oferece trocar/recusar. **Recusar nunca perde o desbloqueio** (corrige o B2 da auditoria).
4. **Cópias:** cada carta repetível tem **cópias desbloqueadas = número de lugares diferentes do mundo em que ela já foi resgatada**, até o teto por carta. Como os lugares são finitos, não há farm. Teto por deck: **2** para disparos (gratuitos e elementais), **1** para skills (Vidinha, Explosão, Escudo, Investida). Cartas de uso único não têm cópias.
5. **Básico não obrigatório:** vale a D-88 (qualquer disparo serve). Nova regra contra build sem saída: **o deck da jornada precisa de ao menos um disparo gratuito** (Básico, Rajada ou Pesado), porque com 30 MP e pouca regeneração um deck só de disparos pagos trava (§6 do relatório). A mão continua precisando de um disparo (D-88).
6. **Durante a run:** só o deck escolhido existe; a tiragem e o shuffle do M3 continuam iguais; a coleção inteira **nunca** fica disponível em combate.

### 4.2 Cartas de uso único (upgrade e desbloqueio): arquitetura compartilhada
Uma só família, `AbilityDef.Kind.UNLOCK` (já existe), com um `SingleUseEffect` (subclasse de `AbilityEffect`) que tem `card_id`, `apply(profile, run)` e `describe()`. Upgrades e o Monstro diferem só no efeito:

| Passo (pedido §9) | Onde |
|---|---|
| 1. animação de ativação | apresentação (`CombatFx` + partículas do ritual; Monstro: animação própria no M5) |
| 2. melhoria permanente | `profile.consume(card)` (**salva aqui, antes da animação terminar**) |
| 3–5. consumida, sai do deck, libera o espaço | `RunCardState.remove_unit(unit)` (novo, mesma regra de permutação: nada duplica) |
| 6–7. atributos e HUD | `RunState.apply_profile_stats()` emite `changed`; HUD reage (§8) |
| 8. conquista no perfil | já gravada no passo 2 |

Onde usar: pela tecla da mão (como uma instantânea) **ou** no lobby, na tela de preparação (cartas em `found` aparecem num espaço "a ativar"). Achada e não usada antes da morte ⇒ continua em `found` e aparece no lobby.

## 5. Catálogo inicial de cartas de upgrade (hipótese simulada)

Cada **nível** é uma carta única com id próprio (`upg_<família>_<n>`): consumida uma vez, nunca concedida de novo. Acumulação **sempre aditiva sobre a base** (nunca multiplicativa), com teto.

| Carta | Efeito por nível | Níveis | Base → teto | Ao consumir | Observação |
|---|---|---|---|---|---|
| **Vitalidade** | +1 coração | 4 | 3 → 7 corações | **enche o coração novo** (a simulação mostra que não encher derruba a vitória do iniciante de 30 % para 17 %, §11) | o valor do coração depende da decisão O-1 |
| **Expansão Arcana** | +10 MP (+1 esfera) | 5 | 30 → 80 MP | **enche a esfera nova** | a esfera nova "materializa" no HUD |
| **Agilidade** | +5 % da velocidade base | 2 | 160 → 176 px/s | — | teto baixo: velocidade mexe na esquiva de tudo |
| **Concentração** | +0,5 MP/s | 2 | 1 → 2 MP/s | — | teto mantém a mana vinda de abates em ≥ 80 % (grade §6) |
| **Precisão** | +10 % da velocidade dos projéteis | 2 | → +20 % | — | não muda cadência |
| **Domínio** | −5 % dos cooldowns (base) | 2 | → −10 % | — | aditivo: dois níveis = −10 %, nunca 0,95² |
| **Bolsa** | — | — | — | — | **adiada**: o deck de 12 já inclui a mão e a simulação não mostrou falta de espaço; reabrir se o playtest pedir |

Total: **17 cartas únicas**. Sem retornos decrescentes além dos tetos (com poucos níveis, o teto é mais legível). Sinergias: Expansão + Concentração aumentam o uso de elementais; Agilidade + Precisão ajudam builds de projétil lento (Pesado/Terra).

## 6. Distribuição de recompensas (proposta)

### 6.1 Princípios
* **Garantido na primeira visita, nunca repetido:** cada upgrade mora num lugar fixo e único.
* **Uma recompensa permanente por ponto por run** (cota 1): a simulação mostra que entregar todos os upgrades de uma área na primeira vez esgota os 17 em 2 runs; com cota 1 a coleção completa sai entre as runs 6 e 10, conforme o pacote (§8 da simulação; pacote recomendado P6: runs 9–10).
* **Mais forte mais fundo:** níveis altos de Vitalidade/Expansão ficam no `main` e no chefe.
* **Cartas comuns em toda run** (lugares repetíveis); a 1ª coleta de cada tipo desbloqueia na coleção.

### 6.2 Tabela proposta (usada pelo simulador, `tools/balance/data/m4_hypotheses.mjs`)
| Área | Cartas (toda run) | Upgrades únicos (1 por run, na ordem) |
|---|---|---|
| dungeon 2 | Vidinha, **Pesado** (novo `CardConfig`, no lugar da Terra; corrige o `item_id` duplicado) | Vitalidade I, Expansão I |
| dungeon 4 | **Tiro Duplo → Rajada** (mapear a coleta existente), Água, Vidinha | Expansão II, Agilidade I |
| dungeon 1 | Fogo | Vitalidade II, Concentração I |
| dungeon 3 | Terra, Vidinha | Expansão III, Precisão I, Domínio I |
| `main` | Vento, Fogo, Água, Terra, **Explosão**, Vidinha, Salsicha (M5) | Vitalidade III, Expansão IV, Agilidade II |
| chefe | — | Vitalidade IV, Concentração II, Expansão V, Precisão II, Domínio II |

### 6.3 Depois de resgatado
O lugar de um upgrade já consumido entrega uma **recompensa alternativa só da run** (encher a mana ou recuperar vida), nunca permanente: incentiva passar por lá sem criar farm.
Rotas diferentes: as quatro dungeons dão upgrades de famílias diferentes; quem prefere outra ordem ainda progride (cada área tem os seus). **A rota real do playtest não é conhecida** e não foi inventada: a simulação usa a ordem por massa de inimigos (d2 → d4 → d1 → d3 → `main`) como hipótese.

## 7. Interface: coleção e preparação da jornada (proposta)
Fluxo no lobby: **Preparar jornada** →
1. **Coleção** (esquerda): grade paginada por categoria (Disparo · Skill instantânea · Skill direcionável · Uso único a ativar), 8 cartas por página; filtro por elemento. Tooltip existente (`deck_manager.gd`). Cartas não descobertas: **silhueta + "?"** só para as que existem na demo (contador "7/12"), sem revelar arte nem efeito.
2. **Deck** (direita): o **leque** aprovado no M3, até 12, arrastar e soltar da coleção para o leque e de volta; contador de cópias por carta.
3. **Mão**: os 3 slots do M3; arrastar do leque.
4. **Validação ao confirmar:** ≥ 1 disparo gratuito no deck, ≥ 1 disparo na mão (D-88); mensagens curtas.
5. **Cartas de uso único encontradas** aparecem num espaço separado "Ativar" com o botão de ativação (passa pelo mesmo `consume`).
Reaproveita `deck_manager.gd` (leque, arrastar e soltar, tooltip) e `card_view.gd`; a grade da coleção é o único componente novo.

## 8. HUD: esferas de mana e corações dinâmicos (plano; implementação na fase 4.10)
* **`ManaOrbs`** (`Control`, em `gui/`): `ceil(máx ÷ 10)` esferas; a esfera *i* mostra `clamp((atual − 10i) ÷ 10, 0, 1)`; custos fora de múltiplos de 10 funcionam sem mudar a lógica (`ManaPool` continua contínuo).
* **Preenchimento radial do centro para fora** por *shader* com raio **quantizado em passos de pixel** (pixel art): vazio = contorno azul-escuro; parcial = núcleo luminoso crescente; cheio = disco completo + brilho discreto.
* **Origem do ganho:** `ManaPool.add(amount, source)` passa a emitir `gained(amount, source)` (regen / abate / upgrade) para o HUD animar diferente: regen = expansão lenta; abate = expansão rápida + pulso; gasto = contração rápida exata; upgrade = esfera nova "materializa".
* **Corações:** `HealthBar.set_max_hearts` já reconstrói; falta reagir a mudança de máximo durante a run (sinal `max_changed`) com animação de surgimento do coração novo.
* **Reuso:** o mesmo componente parametrizado por cor/unidade serve à energia da ultimate (M5). Polimento final no M8.

## 9. Recursos artísticos
### 9.1 Existentes, reaproveitáveis (sem criar nada)
| Recurso | Arquivo | Uso proposto |
|---|---|---|
| Fundos de carta por elemento + especial | `assets/cards/{neutral,fire,water,air,earth,especial}/*cardbg.png` | todas as cartas novas (upgrade = `especial` ou `neutral`) |
| Ícones de disparo + vida + transformação | `assets/cards/*/…shooticon.png`, `neutral/hpicon.png`, `especial/transformationicon.png` | provisórios de Rajada/Pesado (`neutralshooticon`), Vitalidade (`hpicon`), Salsicha |
| Faces/verso de carta | `assets/cards/*/…face.png` | silhueta "?" da coleção |
| Coração em terços (4 quadros) | `assets/gui/heart.png`, `assets/heart_transformation.png` | corações dinâmicos |
| Barras de estamina e do chefe | `assets/gui/staminabar*.png`, `Bosshealthbar-Sheet.png` | candidata à energia da ultimate (M5) |
| Projétil "power" (sem uso hoje) | `assets/props/projectile/powershoot.png` + `power_projectile.tres` | aparência do **Pesado** (confirmar visualmente) |
| Projétil básico | `basic_projectile-Sheet.png` | **Rajada** (2 projéteis, como o Tiro Duplo original) |
| Fundo do deck | `assets/deck_background.png`, `assets/gui/deck/BG.png` | tela de coleção/preparação |
| Efeitos e sons | `CombatFx`, partículas e sons do ritual | animação de ativação das cartas de uso único |

### 9.2 Novas artes realmente necessárias (só com a sua aprovação)
| # | Arte | Por quê não dá para reaproveitar | Prioridade |
|---|---|---|---|
| 1 | **Esfera de mana** (contorno + preenchimento radial em pixel art, ~16×16) | não existe arte de mana; a barra atual é um `ColorRect` | P0 (fase 4.10) |
| 2 | **Ícones de upgrade**: Expansão, Agilidade, Concentração, Precisão, Domínio (Vitalidade pode usar `hpicon`) | não há ícone equivalente | P1 (provisório: ícone neutro + texto) |
| 3 | Ícones de **Rajada**, **Pesado** e **Explosão** | os existentes são de elemento | P2 (provisório: `neutralshooticon` / ícone de elemento) |
| 4 | Moldura/estado "a ativar" da carta de uso único | distinguir de cartas repetíveis | P2 |
Animação do despertar do Monstro: **M5**, fora deste lote.
