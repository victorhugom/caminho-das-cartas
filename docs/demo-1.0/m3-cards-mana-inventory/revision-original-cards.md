> **Atualização (encerramento, D-88):** não há mais tecla 0 nem ataque básico fora do deck; a carta básica é uma carta comum (ver [closeout.md](closeout.md)).
>
> **Atualização (refinamento final, D-84..D-87):** valores de dano/mana/cooldown, cura da Vidinha (3 HP) e o ataque básico como carta fixa do deck estão em [final-refinement.md](final-refinement.md); onde diferirem, vale aquele documento.

# M3 — Revisão após playtest: cartas originais, seleção × ativação

> Origem: playtest do usuário (2026-12-05). A 1ª entrega do M3 trocou as cartas por um sistema genérico de
> habilidades. **Não era a intenção:** o sistema de cartas existente evolui; as cartas, ilustrações, projéteis e
> identidades mecânicas originais são reaproveitados. Esta página registra o inventário, a nova classificação,
> as regras de teclas, os conflitos e o que ficou fora. Decisões: D-80 a D-83 em `../decisions.md`.

## 1. Inventário das cartas originais

Fonte: `cards/configs/*.tres` (`CardConfig` + `CardData*`), `cards/card.gd`, `assets/cards/*`.

| Carta original | Tipo original | Estado na 1ª entrega | Agora |
|---|---|---|---|
| Tiro Básico (`basic_shoot`) | Projétil, 9 999 999 usos | ataque básico (ok) | **igual**; arte neutra na carta orbital; tecla 0 |
| Tiro de Fogo | Projétil, 7 usos | habilidade genérica (só números) | **tiro selecionável**, projétil/velocidade/escala originais |
| Tiro de Água | Projétil, 7 usos | idem | idem |
| Tiro de Ar → "Vento" | Projétil, 7 usos | idem | idem |
| **Tiro de Terra** | Projétil, 10 usos | **ignorado** (não mapeado) | **reintegrado** como tiro selecionável |
| **Vidinha** (`health_potion`) | Vida, 3 usos, +1 de vida | **ignorada** | **reintegrada** como habilidade instantânea |
| Salsicha (`transform_sausage`) | Transformação | ignorada | **continua fora: é do M5** (energia de transformação) |

Arte reaproveitada (nenhum arquivo novo, nenhum original alterado): `assets/cards/<elemento>/*cardbg.png` +
`*shooticon.png` / `hpicon.png` — exatamente o que o `Card` legado mostra na mão. As `*cardface.png` só existem na
tela de compra do legado e não são usadas na mão; ficaram fora.

### O que havia sido substituído indevidamente (e agora foi corrigido)
1. **Carta orbital**: era um glifo desenhado em código (`_CardGlyph`, retângulo dourado). Agora desenha a arte original
   da carta ativa (fundo + ícone). Órbita, profundidade, orientação em pé, origem do projétil e proteção contra
   paredes: **intactas** (testes `test_card_aim`, `test_card_depth`, `test_wall_births_and_impacts` seguem verdes).
2. **Widgets de carta** (HUD, inventário, ritual, seleção inicial): eram cartões desenhados com gema colorida. Agora
   `CardView` e o HUD usam a arte original.
3. **Teclas 1/2/3 disparavam direto**: agora respeitam o tipo da carta (§2).
4. **Vida e Terra ignoradas**: reintegradas (§3).

## 2. Classificação e regras de teclas

`AbilityDef.kind` (`player/abilities/ability_def.gd`):

| Tipo | Tecla 1/2/3 | Botão esquerdo | Recursos |
|---|---|---|---|
| `SHOT` (Fogo, Água, Vento, Terra, Básico) | **seleciona** (sem tiro, sem mana, sem cooldown) | **dispara** a carta selecionada; segurar repete na cadência da carta | mana **por tiro** + cooldown próprio da carta |
| `INSTANT` (Vidinha) | **executa na hora** | — | mana, cooldown e condição própria (`AbilityEffect.can_use`); nada gasto se recusada |
| `TARGETED` (nenhuma carta ainda) | abre **modo de preparação** com pré-visualização (linha + área) | **confirma** | recursos só na confirmação válida; cancelar = mesma tecla, **Esc** ou **botão direito** (não esquiva), nada gasto |

* **Tecla 0** (também 0 do numérico): volta ao **ataque básico** (grátis, infinito, fora das 3 posições). Conflito
  verificado: o laço `KEY_0..KEY_9` do `select_card` legado só roda sobre a mão antiga, que está oculta/inativa; nada mais
  usa a tecla 0. O jogador nunca fica indefeso: sem mana, a carta selecionada recusa (feedback vermelho) e o 0 dispara.
* Depois de executar ou cancelar uma preparação, volta-se à carta de tiro selecionada antes.
* O clique que **confirma** uma habilidade **não** dispara também a carta selecionada (teste dedicado).
* A carta selecionada vive em `RunState.selected_shot` (sobrevive a trocas de cena). Se a carta sai da mão (troca no
  ritual), volta ao básico; uma preparação em curso é cancelada.
* Segurar o botão com a carta recusada (cooldown/mana) é **silencioso**: só o clique conta como recusa; após um tiro
  bloqueado por parede colada, a repetição espera 0,12 s (sem tremor a cada quadro).
* Extensível: carta nova = uma linha em `AbilityTuning` (ou `AbilityTuning.register(def)`) + uma subclasse de
  `AbilityEffect`. O `Player` não é editado (provado com uma carta direcional de teste registrada de fora).

## 3. Conflitos com a economia nova (para decisão no M4)

* **Vidinha:** original = 3 usos consumíveis, +1 vida. Sob mana: custo 25, cooldown 8 s, +1 vida limitado ao máximo,
  **recusada (nada gasto) com vida cheia** (a carta original também não era consumida se não curasse). Valores
  **experimentais** (M4). Suporte não segue a mesma regra de consumo dos tiros: não depende de seleção nem de clique.
* **Terra:** parâmetros novos experimentais (dano 2×, 10 MP, 0,70 s) na tabela; o projétil/arte são os originais.
* **Salsicha/Transformação:** fora de escopo (M5). Não mapeada; `acquire_card` a ignora como antes.
* Dano e custos dos tiros não mudaram. Nenhum balanceamento de inimigos foi tocado.
* `CARD_IDS` agora tem 5 cartas; a seleção inicial mostra as 5 (padrão equipado: Fogo/Água/Vento).

## 4. Carta orbital e HUD

* Troca de carta: gira de lado (0,05 s), troca a arte, volta com leve "pop" (≈0,18 s em tempo real, também em câmera lenta)
  e faíscas na cor do elemento. Tiro faz o recuo/flash de sempre.
* Em preparação, a carta orbital mostra a carta da habilidade e há linha tracejada + círculo de área (verde válido,
  vermelho inválido).
* HUD: arte original, tecla, custo em MP, varredura de cooldown, escurecimento por mana/cooldown, anel dourado na carta
  **SELECIONADA**, anel vermelho em **PREPARANDO**, rótulo "tiro" × "ativa" e "0 · Básico ●" ao lado da mana.
  Ritual/inventário e seleção inicial usam o mesmo `CardView` (legenda "tiro · seleciona" / "habilidade · ativa").

## 5. Testes

* `tests/test_card_types.gd` (24): selecionar sem gastar; disparar com o botão (mana + cooldown próprios); cadência ao
  segurar; alternar tiros; arte da carta orbital acompanha a ativa; arte sempre de `res://assets/cards/`; cooldowns
  preservados nas trocas; instantâneas (mana, cooldown, condição, não mexe na seleção, sem mana); preparar/confirmar/
  cancelar (tecla, Esc, botão direito sem esquiva); alvo inválido; sem mana/em cooldown; clique de confirmação não
  dispara; volta à carta anterior; ataque básico sem mana; seleção sobrevive à troca de cena; menus/diálogo/pausa bloqueiam;
  esquiva intacta.
* Atualizados mantendo cobertura: `test_ability_player` (cast_slot = seleciona+dispara; básico via tecla 0),
  `test_run_card_state`/`test_tarot_ritual` (carta "não mapeada" agora é a Transformação, pois Terra foi mapeada).
* Cenários: `ability_mana_cooldown`, `ability_blocked_by_wall`, `ritual_draw_flow` agora usam tecla + clique (e tecla 0
  para o básico); novo `card_select_fire` (seleção, disparo, básico, Vidinha, Terra; baseline adiado ao playtest).

## 6. Pendente / não feito

* Nenhuma carta direcional real existe (só a infraestrutura + dublê de teste): criar o catálogo é decisão do usuário.
* Baselines: nenhum aprovado. Cinco comparativos G5 e os novos adiados seguem para a aprovação humana.
* M3 **não** está fechado: depende de novo playtest.
