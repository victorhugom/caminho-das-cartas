>**SUPERADO (2026-12-11):** o passo 1 abaixo ("Escolha suas 3 cartas iniciais") descreve o fluxo do M3, anterior ao perfil permanente. Pela decisão D-105 uma campanha nova começa **somente com a carta Básica**; a mão tem 3 slots, mas isso não significa 3 cartas disponíveis. Ver `docs/save-v05/OMDC_Save_System_V05.md`.

# Playtest integrado do M3 — roteiro

Branch `demo/m3-cards-mana-inventory` (commit integrado `2bcb447` + trabalho posterior). Abra o projeto no editor (build de depuração: a reserva de teste fica ativa).

## Fluxo sugerido
1. **Lobby → portal**: ao interagir com a porta aparece **"Escolha suas 3 cartas iniciais"** (clique uma carta por posição; "Começar a jornada" só habilita com as 3). A partida começa.
2. **Combate**: botão esquerdo = ataque básico (grátis); **1/2/3** = habilidades; observe **mana** (barra), **custo**, **cooldown** (cortina sobre a carta), **feedback vermelho** (sem mana) e **pulso verde** (carta disponível de novo); abates comuns devolvem 5 MP.
3. **Inventário**: o HUD mostra **Cartas n/12** (com a reserva de teste: 6/12).
4. **Ritual**: **Q** abre a tiragem (1ª grátis, o mundo fica a 20 %). Clique uma carta revelada e depois a posição da mão (1–3) que ela substitui. **Embaralhar** custa 1 vida (bloqueado com 1). Feche com **Q** ou "Fechar"; reabra: as opções são as mesmas.
5. **Transições**: entre dungeons, vida/mana/cooldowns/cartas **continuam**; voltar ao lobby (ou morrer e reiniciar) começa uma run nova.
6. **Diálogos**: durante uma conversa não se ataca, não se lança habilidade e não se esquiva.

## O que avaliar (você decide)
* Sensação do ritual (tempos, partículas, **sons existentes reaproveitados** — vanishing, pulling-a-lever, powerupupgrade, hit), 20 % de câmera lenta (configurável em `AbilityTuning.RITUAL_SLOW_MOTION`; 1.0 desliga).
* HUD (não é definitivo) e os cinco comparativos: `D:\Dev\Gamedev\_tools\omdc-m3\hud-board.png`; ritual: `ritual-board.png`.
* Balanceamento é do M4: os números atuais são os experimentais da especificação.

## Fora do escopo desta entrega
Catálogo maior de habilidades (M4), energia de transformação (M5), pontuação (M6), salvamento em disco.


## Revisão (controles novos) — o que avaliar

- **1/2/3 em carta de tiro (Fogo, Água, Vento, Terra):** só seleciona; a carta orbital troca (arte original) e o HUD marca SELECIONADA. **Botão esquerdo** dispara a selecionada (gasta mana por tiro).
- ~~Tecla 0~~ (removida em D-88): o ataque básico é uma carta do deck; sem mana a carta selecionada recusa (vermelho) e a mana regenera (8/s).
- **Vidinha (se equipada pela seleção inicial/ritual):** a tecla cura na hora (25 MP, 8 s, recusa com vida cheia).
- Cartas direcionais ainda não existem no jogo (só a infraestrutura de preparar/confirmar/cancelar, testada).
- Avalie: leitura da carta orbital (12×18 px) e da troca animada; clareza seleção × ativação no HUD; se a Terra e a Vidinha devem estar na seleção inicial.


## Refinamento final — o que avaliar no último playtest

- **Lobby → portal:** abre a tela **"Seu baralho"** (leque em cima, slots 1/2/3 embaixo, "Deck n/12"). Passe o mouse (carta sobe, endireita, cresce, tooltip), **arraste** para um slot (substitui; a trocada volta ao leque), entre slots (troca), de volta ao leque (devolve), solte fora (cancela). Alternativa: clique a carta e depois o slot/leque. **Esc** fecha sem começar. A carta básica não sai da mão.
- Com o **deck de playtest** (build de depuração): mão Básico/Fogo/Água, reserva Vento/Terra/Vidinha + Fogo/Água extras. Em produção: só a básica e dois slots vazios.
- **Combate:** Terra (3 de dano, lenta e pesada) derruba um Eye com um golpe; tiros ~15 % mais rápidos; dois inimigos sobrepostos: só um é ferido por tiro; Vidinha cura 3 HP.
- Avalie: legibilidade do leque com 12 cartas, tamanho das cartas, sons reaproveitados (pulling-a-lever, powerupupgrade, vanishing, hit) e se Vidinha/Terra devem existir na produção desde o início.

