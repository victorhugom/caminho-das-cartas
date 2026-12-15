# Controles mobile — Twin-Stick (RC3)

Origem: o playtest Android da RC2 mostrou que mirar **a partir da carta** (pressionar a carta, arrastar, soltar) misturava três
sistemas. Agora **seleção de carta, movimento e mira/disparo são independentes**. A RC2 original (`O-Misterio-das-Cartas-Demo1.0-RC2.apk`,
commit `1c7f5b40`) foi preservada como referência; o APK novo tem outro nome.

## Como joga

| Controle | Efeito |
|---|---|
| Analógico esquerdo (flutuante, 360°) | movimenta o Maguinho |
| Analógico direito (flutuante, 360°) | mira; **além da zona morta (22 %) segura o disparo básico** na cadência/mana/cargas existentes |
| Toque numa carta do leque | **só seleciona** (destaque dourado + carta sobe + munição da carta abaixo do leque). Não dispara, não move, não mexe na mira |
| Botão de ação (esquerda do analógico direito) | usa a **habilidade da carta selecionada**, uma vez, na direção da mira (a última mira vale por 1,5 s depois de soltar). Escondido enquanto a carta selecionada é a básica (a básica pertence ao analógico) |
| Botão Ultimate (acima) | tecla Q; mostra a carga em arco; cadeado antes do desbloqueio |
| Esquiva / Agir (contextual) / Inventário (canto superior direito) | as mesmas ações do teclado; o inventário abre a mesa (shuffle e inventário preservados) |

HUD = **o leque aprovado do desktop** (cartas centralizadas embaixo, mana à esquerda, munição embaixo do leque, retrato+vida no canto
superior esquerdo). O quadro dourado da Ultimate do leque some no toque porque o botão redondo carrega a mesma informação.

## Pipeline de combate (nada duplicado)

* O analógico chama `Player._cast(BASIC, silent)` a cada passo de física = o mesmo caminho do botão do mouse segurado
  (`TouchCombat.fire_tick`). Mana, cadência, cargas, paredes, som e efeitos vêm do Player.
* O botão de ação: carta `SHOT` → `Player._cast(id)`; `INSTANT` → `press_slot`; `TARGETED` → `begin_preparation` + `confirm_preparation`;
  `UNLOCK` → `press_slot` (segurar o botão = segurar a tecla).
* A direção entra por `CardAim.aim_override`; a distância de cartas de ponto no chão, pela força do analógico (`aim_distance_override`).
* **Origem dos projéteis** = o cartão orbital do Maguinho (`CardAim.solve_shot`: centro da órbita + extensão da boca). A posição de uma
  carta da interface **nunca** é origem nem referência de mira (teste `test_the_shot_is_born_at_the_orbiting_card...`).
* Nenhuma linha de `player.gd` mudou (o arquivo já está no limite do lint). Desktop: `touch_layout` é falso, os caminhos antigos são os mesmos.

## Multitouch

`TouchAimRouter` (puro, testado): cada dedo (índice do toque) é capturado pelo controle em que pousou até levantar; um controle
só aceita um dedo; um dedo só pertence a um controle. Ordem de captura ao pousar: botões → carta (`AbilityHud.card_at`: parte
visível do leque + 14 px de folga) → zona esquerda → zona direita. Carta = toque que fica a ≤ 28 unidades do ponto de pouso.
Perda de foco, pausa, menu, morte, `canceled` do SO: todos os dedos caem, nada dispara, nada fica pressionado.

## Monstro (Ultimate)

O Maguinho (e seus controles) saem da árvore enquanto o Monstro vive, e o Monstro só lê as ações do teclado. `MonsterTouchControls`
(filho do Monstro) dá os mesmos dois analógicos: esquerdo anda (`Input.action_press ui_*` com força analógica), direito soca na
direção (4 facings) enquanto segurado, botão redondo = ataque especial (Q). Ao voltar o Maguinho, nada fica preso.
**Limite:** um dedo que já estava no analógico durante a transformação precisa levantar e pousar de novo.

## Layout e áreas seguras

`TouchLayout.compute(view, insets)` é puro (testado em 16:9, 20:9, 19,5:9, 16:10, 4:3, 21:9, com entalhe). Zonas de analógicos nas
laterais, faixa central livre para o leque, botões em arco ao lado do polegar direito, tudo dentro da área segura.

## Validação

`tests/test_touch_layout.gd`, `test_touch_aim_router.gd`, `test_touch_combat.gd`, `test_touch_controls.gd`, `test_monster_touch.gd`,
cenários visuais `touch_hud_16x9|20x9|16x10` (dedos **simulados**). **Não substituem teste em aparelho físico.**

## Achado fora do escopo (não corrigido)

Ao voltar do Monstro, `Globals.player` continua apontando para o Monstro: `SausageMonster._on_animation_player_animation_finished("transform")`
recoloca o Maguinho na cena mas não restaura `Globals.player`, e o `_ready` do Player não roda de novo. Os inimigos copiam `Globals.player`
em `update_target()`, então depois do retorno passam a mirar um nó fora da árvore. Existe no desktop também. Correção provável: uma linha
(`Globals.player = previous_char`) antes do `call_group("enemies", "update_target")`. Aguarda decisão.

## RC4 / P1 — ajustes finos (branch `feature/mobile-refine-p1`)

* **Mira por soltura (só toque):** arrastar o stick direito só mostra a linha de mira (para na primeira parede; vermelha e curta se o tiro seria bloqueado à queima-roupa). **Soltar além da zona morta (0,22) dispara UM tiro básico** pelo mesmo `Player._cast` do mouse. Soltar dentro da zona morta, tocar de leve ou toque cancelado pelo sistema não dispara. Se a cadência do básico ainda está em recarga, o tiro espera até 0,3 s (`FIRE_BUFFER`). Parede colada: um único "fizzle", sem repetição. A carta selecionada continua independente da mira. Desktop inalterado.
* **Lobby:** com o `AbilityHud` desligado, a barra desenha a própria peça central (`HudBase.fill_center`).
* **Pausa (`TarotRitual`):** título "PAUSA · TIRAGEM DE TARÔ", mão de combate e opções sobre molduras `PauseFrame` (mesma moldura do HUD, `HudBase.draw_frame`), botões maiores no toque.
* **HUD:** mana dentro da faixa da barra; centro 176→152 px (colunas planas cortadas, arco e ornamento intactos; munição limitada a 120 un.); vida com moldura da mesma paleta. Tudo desenhado em código, nenhum asset alterado.
* Validação: 1063 casos gdUnit sem falhas (+ `test_ysort_audit`, 2 casos, com timeout maior), `check.ps1` OK, cenários `touch_hud_*` passam. Baselines visuais de `hud_pause`, `lobby_idle`, `ritual_draw_flow` etc. mudam de propósito e **aguardam aprovação humana**. Não testado em aparelho físico.

## RC4-fix (branch `fix/rc4-monster-return-restart`, build RC4.1 — a RC4 não foi alterada)

* **Retorno do Monstro:** `SausageMonster` agora faz `Globals.player = previous_char` ao devolver o Maguinho e libera a si mesmo (`queue_free`; antes vazava um nó por ciclo). Verificado em 4 ciclos seguidos: alvo dos inimigos, vida no HUD, câmera atual, camadas de colisão, combate e controles de toque (`tests/test_monster_cycles.gd`, `tests/test_monster_touch.gd`).
* **Pausa:** botão **Reiniciar** com confirmação modal (`RestartConfirm`; Esc/Tab ou Cancelar = não; o foco inicia em Cancelar). Confirmar = partida nova (vida, mana, cartas e encontros do zero) e a cena atual recomeça pela tela de carregamento. "Voltar ao Lobby" continua igual. Testes: `tests/test_pause_restart.gd`.
* HUD e controles mobile: sem alteração. Baselines visuais: não atualizadas.
