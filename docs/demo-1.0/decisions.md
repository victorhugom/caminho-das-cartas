# Registro de decisões — Demo 1.0

Autoridade: game design, narrativa e direção artística são **suas**. Cada item: opções, recomendação, status.
Status: `PENDENTE` · `APROVADA (data)` · `REJEITADA` · `PLAYTEST` (provisória até medir).

## Bloqueadoras do protótipo de combate (M1)

| ID | Decisão | Opções | Recomendação | Status |
|---|---|---|---|---|
| D-00 | Consolidar a base no Git antes da produção | (a) executar localmente os commits 1–5 de `docs/ai-dev-environment/git-consolidation.md` numa branch, sem push; (b) produzir em cima do estado não commitado | (a) — hoje **nada** da etapa anterior está commitado; sem isso não há ponto de recuperação por marco | PENDENTE |
| D-00b | Baselines visuais pendentes (7 cenários) | aprovar após revisão / manter pendentes | revisar e aprovar antes do M1; senão G5/G6 ficam vermelhos de propósito e mascaram regressões novas | PENDENTE |
| D-01 | Ataque básico × cartas especiais | **A** botão único: carta selecionada é a "munição"; básico infinito é sempre o slot 0 e é o retorno automático quando a especial acaba · **B** dois botões: esquerdo = básico sempre, direito = especial selecionada (esquiva vai para Shift/Espaço) · **C** básico com superaquecimento/mana · **D** sem básico (só cartas) + cartas comuns abundantes | **A** — é o que o código já faz parcialmente (`base_card`), mantém 1 botão no celular, deixa a escolha da carta significativa. **B** é a alternativa a testar se o jogo pedir mais combinação. C e D adicionam sistema/risco de travar o jogador | APROVADA (A) · implementada no M1 |
| D-02 | Mira no PC | mouse 360° (proposta) | aprovar | PENDENTE |
| D-03 | Animação ao atirar | A corpo vira para o quadrante da mira, sem pose de ataque · B pose curta sem bloqueio · C arte nova (braço/andar conjurando) | A no protótipo; C entra no backlog de arte se o playtest pedir | APROVADA (A, corpo segue a mira na horizontal) · implementada no M1 |
| D-04 | Segurar para atirar | sim (cadência automática) / não (1 clique = 1 disparo, como hoje) | sim | APROVADA (sim) · implementada no M1 |
| D-05 | Mobile no M1 | manter `AttackButton`; mira = direção contínua do movimento; joystick direito só preparado | aprovar | PENDENTE |
| D-06 | Disparo com o muzzle atrás da parede | impacto imediato (consome) / bloquear sem consumir | **REVISADA pelo usuário e implementada:** 3 raios paralelos medem a parede; parede perto → o projétil nasce recuado, na frente dela (o tiro sai e não desperdiça carta); só encostado (< 6 px) o tiro é bloqueado SEM consumir carta. Medido nos mapas reais (ver `m1-combat-2.0/evidence.md`) | APROVADA (revisada) · implementada no M1, aguarda validação manual |

## Card System 2.0 (M2) — podem ser decididas depois do protótipo de combate

| ID | Decisão | Recomendação | Status |
|---|---|---|---|
| D-07 | Capacidade 12 / mão 3 | manter como hipótese; medir no playtest | PLAYTEST |
| D-08 | Fim da compra aleatória e do custo de 1 vida no `Q` | remover ambos (a seleção manual substitui) | PENDENTE |
| D-09 | Básico fora da capacidade e fora dos slots | sim (consequência de D-01 A) | PENDENTE |
| D-10 | Devolver carta da mão para a reserva | só se intacta | PENDENTE |
| D-11 | Gerenciar inventário pausa o jogo | pausa (hipótese) × câmera lenta | PLAYTEST |
| D-12 | Consequência da derrota | recomeçar a sala com o inventário da entrada / recomeçar o mundo com a carga inicial / perder o loot da partida | sala + inventário da entrada | PENDENTE |
| D-13 | Progressão permanente na demo | só coleção + 1–2 upgrades de capacidade dentro do Vazio; sem árvore de upgrades | PENDENTE |
| D-14 | Preparação inicial | reaproveitar a escolha de cartas com a Lilia no lobby (já existe o `DeckBuilder`) como "preparação da partida" | PENDENTE |

## Arte (M3) e narrativa (M5)

| ID | Decisão | Status |
|---|---|---|
| D-20 | Entregar a prancha dos 5 mundos (v003 / v003r1) e as referências reais da animação — **não estão no repositório nem anexadas** | PENDENTE (bloqueia M3) |
| D-21 | Filtro de textura do projeto é `Nearest Mipmap` (`default_texture_filter=3`): nítido, mas mipmaps podem tremular com zoom < 1 | verificar visualmente no M3; provavelmente trocar para `Nearest` | PENDENTE |
| D-22 | Resolução-base e stretch (hoje `canvas_items` sem tamanho-base definido) | propor 640×360 ou 480×270 + escala inteira no M3/M4 | PENDENTE |
| D-30 | Conclusão narrativa do Vazio, transformações dos personagens e o que acontece após o chefe | ver perguntas em `m5-void-world/` (só fatos que você fornecer) | PENDENTE |

## Achados do M1 que pedem decisão do usuário

| # | Achado | Opções | Recomendação |
|---|--------|--------|--------------|
| D-31 | Cadência do quadrante direito era 0,6 s e dos demais 0,5 s (comprimento das animações `attack_*`) | uniformizar em 0,5 s / manter | **DECIDIDA pelo usuário (2026-12-04): 0,5 s em todas as direções.** Implementada: referência = `attack_down` / `shoot_speed` (`Player.fire_cooldown_for`) | FEITO · aguarda playtest |
| D-32 | Projéteis do jogador e do inimigo colidiam entre si (camadas 64↔512): duelo frontal na mesma altura anulava os dois tiros | manter / ignorar projéteis comuns / só especiais atravessam | **DECIDIDA pelo usuário (2026-12-04): projéteis comuns não colidem.** Implementada no `Shooter.projectile_mask()` (tira as camadas 64/512 da máscara de todo projétil comum, API de string e vetorial; Eye e Salsicha sem mudança). Porta aberta para cartas interceptadoras: `Shooter.intercepts_projectiles = true` mantém a camada na máscara (testado; nenhuma carta implementada) | FEITO · aguarda playtest |
| D-33 | Mira deriva com a suavização da câmera | manter / desligar suavização / compensar | **DECIDIDA pelo usuário (2026-12-04): investigar e corrigir sem tocar na suavização.** Resultado: o tiro usa o par câmera+personagem do último quadro renderizado (`CardAim.shown_direction`), não uma leitura mista; ver `m1-combat-2.0/refinement.md`. O ângulo ainda muda com o personagem andando (ele se desloca na tela), e isso é a posição real do cursor | FEITO · aguarda playtest |
| D-34 | Carta de órbita sempre em pé, orbitando a cabeça, pode sobrepor o corpo (desenho do usuário) | — | **DECIDIDA pelo usuário (2026-12-04): manter o placeholder até o M3**, preservando orientação vertical e órbita | MANTIDA |

