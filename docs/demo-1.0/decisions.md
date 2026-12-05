# Registro de decisões — Demo 1.0

Autoridade: game design, narrativa e direção artística são **suas**. Cada item: opções, recomendação, status.

> **Numeração de marcos (V2.2, 2026-12-04):** os títulos de seção e menções a "M2…M6" abaixo, escritos na V2.1, seguem o roadmap antigo (arquivado). Correspondência: V2.1 M2 (cartas) → **M3**; V2.1 M3 (arte) → **M2 (adequação cromática)**; V2.1 M4 (UI/UX) → **M3/M8**; V2.1 M5 (Vazio) → **M6**; V2.1 M6 (demo) → **M8**. Decisões antigas **não são apagadas**: as superadas recebem a marca `SUPERADA pela V2.2` com o ID que as substitui. Decisões novas: D-41 em diante (seção final).
Status: `PENDENTE` · `APROVADA (data)` · `REJEITADA` · `PLAYTEST` (provisória até medir).

## Bloqueadoras do protótipo de combate (M1)

| ID | Decisão | Opções | Recomendação | Status |
|---|---|---|---|---|
| D-00 | Consolidar a base no Git antes da produção | (a) executar localmente os commits 1–5 de `docs/ai-dev-environment/git-consolidation.md` numa branch, sem push; (b) produzir em cima do estado não commitado | (a) — hoje **nada** da etapa anterior está commitado; sem isso não há ponto de recuperação por marco | PENDENTE |
| D-00b | Baselines visuais pendentes (7 cenários) | aprovar após revisão / manter pendentes | revisar e aprovar antes do M1; senão G5/G6 ficam vermelhos de propósito e mascaram regressões novas | PENDENTE |
| D-01 | Ataque básico × cartas especiais | **A** botão único: carta selecionada é a "munição"; básico infinito é sempre o slot 0 e é o retorno automático quando a especial acaba · **B** dois botões: esquerdo = básico sempre, direito = especial selecionada (esquiva vai para Shift/Espaço) · **C** básico com superaquecimento/mana · **D** sem básico (só cartas) + cartas comuns abundantes | **A** — é o que o código já faz parcialmente (`base_card`), mantém 1 botão no celular, deixa a escolha da carta significativa. **B** é a alternativa a testar se o jogo pedir mais combinação. C e D adicionam sistema/risco de travar o jogador | APROVADA (A) · implementada no M1 · **REVISADA pela V2.2**: o básico fica independente das cartas (D-44) |
| D-02 | Mira no PC | mouse 360° (proposta) | aprovar | PENDENTE |
| D-03 | Animação ao atirar | A corpo vira para o quadrante da mira, sem pose de ataque · B pose curta sem bloqueio · C arte nova (braço/andar conjurando) | A no protótipo; C entra no backlog de arte se o playtest pedir | APROVADA (A, corpo segue a mira na horizontal) · implementada no M1 |
| D-04 | Segurar para atirar | sim (cadência automática) / não (1 clique = 1 disparo, como hoje) | sim | APROVADA (sim) · implementada no M1 |
| D-05 | Mobile no M1 | manter `AttackButton`; mira = direção contínua do movimento; joystick direito só preparado | aprovar | PENDENTE |
| D-06 | Disparo com o muzzle atrás da parede | impacto imediato (consome) / bloquear sem consumir | **REVISADA pelo usuário e implementada:** 3 raios paralelos medem a parede; parede perto → o projétil nasce recuado, na frente dela (o tiro sai e não desperdiça carta); só encostado (< 6 px) o tiro é bloqueado SEM consumir carta. Medido nos mapas reais (ver `m1-combat-2.0/evidence.md`) | APROVADA (revisada) · implementada no M1, aguarda validação manual |

## Sistema de cartas (V2.1 "M2" → V2.2 **M3**) — marcas V2.2 em cada linha

| ID | Decisão | Recomendação | Status |
|---|---|---|---|
| D-07 | Capacidade 12 / mão 3 | manter como hipótese; medir no playtest | PLAYTEST · **reafirmada pela V2.2** (12 no inventário, 3 equipadas, upgrade +3) |
| D-08 | Fim da compra aleatória e do custo de 1 vida no `Q` | remover ambos (a seleção manual substitui) | **SUPERADA pela V2.2**: a compra é substituída pela tiragem de tarô; o custo de 1 HP passa a ser do *shuffle* (D-41/M3) |
| D-09 | Básico fora da capacidade e fora dos slots | sim (consequência de D-01 A) | **CONFIRMADA pela V2.2** (básico infinito, gratuito, independente) |
| D-10 | Devolver carta da mão para a reserva | só se intacta | **SUPERADA pela V2.2**: cartas não esgotam nem têm usos; a troca é gratuita (M3) |
| D-11 | Gerenciar inventário pausa o jogo | pausa (hipótese) × câmera lenta | PLAYTEST · para a tiragem ver D-52 |
| D-12 | Consequência da derrota | recomeçar a sala com o inventário da entrada / recomeçar o mundo com a carga inicial / perder o loot da partida | sala + inventário da entrada | PENDENTE |
| D-13 | Progressão permanente na demo | só coleção + 1–2 upgrades de capacidade dentro do Vazio; sem árvore de upgrades | PENDENTE · desenvolvida no M4 (loot, upgrades, sinergias, builds) |
| D-14 | Preparação inicial | reaproveitar a escolha de cartas com a Lilia no lobby (já existe o `DeckBuilder`) como "preparação da partida" | PENDENTE · compatível com a V2.2 ("configuração inicial escolhida pelo jogador") |

## Arte (V2.1 "M3" → V2.2 **M2**) e narrativa (V2.2 **M6**)

| ID | Decisão | Status |
|---|---|---|
| D-20 | Entregar a prancha dos 5 mundos (v003 / v003r1) e as referências reais da animação — **não estão no repositório nem anexadas** | **SUPERADA pela V2.2 (D-42)**: a paleta oficial da animação já existe; o que falta entregar é **ela** (X-1). A reformulação de arte foi descartada |
| D-21 | Filtro de textura do projeto é `Nearest Mipmap` (`default_texture_filter=3`): nítido, mas mipmaps podem tremular com zoom < 1 | verificar visualmente (agora no M8); provavelmente trocar para `Nearest` | PENDENTE |
| D-22 | Resolução-base e stretch (hoje `canvas_items` sem tamanho-base definido) | propor 640×360 ou 480×270 + escala inteira (agora no M8) | PENDENTE |
| D-30 | Conclusão narrativa do Vazio, transformações dos personagens e o que acontece após o chefe | ver perguntas em `m6-level-design-narrative/` e `m5-monster-transformation/` (só fatos que você fornecer) | PENDENTE |

## Achados do M1 que pedem decisão do usuário

| # | Achado | Opções | Recomendação |
|---|--------|--------|--------------|
| D-31 | Cadência do quadrante direito era 0,6 s e dos demais 0,5 s (comprimento das animações `attack_*`) | uniformizar em 0,5 s / manter | **DECIDIDA pelo usuário (2026-12-04): 0,5 s em todas as direções.** Implementada: referência = `attack_down` / `shoot_speed` (`Player.fire_cooldown_for`) | FEITO · aguarda playtest |
| D-32 | Projéteis do jogador e do inimigo colidiam entre si (camadas 64↔512): duelo frontal na mesma altura anulava os dois tiros | manter / ignorar projéteis comuns / só especiais atravessam | **DECIDIDA pelo usuário (2026-12-04): projéteis comuns não colidem.** Implementada no `Shooter.projectile_mask()` (tira as camadas 64/512 da máscara de todo projétil comum, API de string e vetorial; Eye e Salsicha sem mudança). Porta aberta para cartas interceptadoras: `Shooter.intercepts_projectiles = true` mantém a camada na máscara (testado; nenhuma carta implementada) | FEITO · aguarda playtest |
| D-33 | Mira deriva com a suavização da câmera | manter / desligar suavização / compensar | **DECIDIDA pelo usuário (2026-12-04): investigar e corrigir sem tocar na suavização.** Resultado: o tiro usa o par câmera+personagem do último quadro renderizado (`CardAim.shown_direction`), não uma leitura mista; ver `m1-combat-2.0/refinement.md`. O ângulo ainda muda com o personagem andando (ele se desloca na tela), e isso é a posição real do cursor | FEITO · aguarda playtest |
| D-34 | Carta de órbita sempre em pé, orbitando a cabeça, pode sobrepor o corpo (desenho do usuário) | — | **DECIDIDA pelo usuário (2026-12-04): manter o placeholder até o M3**, preservando orientação vertical e órbita | MANTIDA |


## M1 — Polimento final (2026-12-04, após o playtest do usuário)

O usuário aprovou o núcleo mecânico (disparo, cadência 0,5 s, projéteis, movimento, mira em movimento, câmera, Eye, carta em pé, bloqueio em pausa/diálogo) e pediu os ajustes abaixo. Nada foi alterado nas funcionalidades aprovadas.

| ID | Decisão | Status |
|---|---|---|
| D-35 | Crosshair próprio (cruz branca com contorno escuro, 1 px, desenhada em espaço de tela no ponto real do mouse), independente da carta. Único sistema de cursor: o cursor customizado do SO foi removido. Aparece só com o jogador no controle; pausa, diálogo, tela de morte, UI interativa, fora da janela e toque usam o cursor convencional | FEITO · aguarda playtest |
| D-36 | Profundidade da carta: cima = atrás do corpo, baixo = à frente. Feita pela chave de y-sort local (o `Player` é y-sort e ignora a ordem na árvore), sem `z_index` e sem mudar a posição do Player entre inimigos/paredes/objetos. Órbita elíptica com parâmetros no Inspector (raio X, raio Y, deslocamento do centro); padrão = raio X atual (14) e raio Y 10 | FEITO · aguarda playtest |
| D-37 | O Muzzle (onde o projétil nasce) **não** acompanha o achatamento da órbita: continua a 18 px em todas as direções (a origem aprovada). Encurtá-lo faria o tiro nascer dentro da parede quando o jogador está encostado nela | FEITO |
| D-38 | Som de tiro restaurado com o asset original (`assets/sounds/magicshoot.mp3`), tocado pelo tiro que realmente sai (não mais por animação). Mesmo bus/volume do `AudioStreamPlayer2D` do personagem. Nenhum asset foi trocado | FEITO · audibilidade depende do usuário |
| D-39 | Nascimento do projétil junto a paredes: o teste agora usa o casco real do projétil e o caminho (não 3 raios). Tiro que ficaria sobreposto a parede passa a ser recuado ou bloqueado (sem consumir carta) | FEITO · aguarda playtest |
| D-40 | Impactos: faíscas diferentes para inimigo (cor do elemento + brancas) e parede (poeira cinza menor); sem faíscas ao expirar; flash branco curto no Eye/TriEye. **Sem som de impacto novo**: nenhum asset existente pode ser julgado adequado sem audição (candidatos em `final-polish.md`) | FEITO · decisão de som PENDENTE |


## Roadmap V2.2 (2026-12-04) — decisões e hipóteses oficializadas pelo usuário

Status: `APROVADA` = diretriz sua · `HIPÓTESE` = valor experimental · `PENDENTE` = falta decisão sua · `PLAYTEST`.

| ID | Decisão | Status |
|---|---|---|
| D-41 | Roadmap V2.2 oficial: M1 combate · M2 adequação cromática · M3 cartas/mana/inventário · M4 balanceamento/progressão · M5 transformação do Monstro · M6 level design/narrativa · M7 pontuação/ranking · M8 polimento/publicação. Cartas = habilidades reutilizáveis com mana + cooldown individual; fim da munição limitada como mecânica central | APROVADA (usuário, 2026-12-04) |
| D-42 | M2 = **palette swap automatizado** com a paleta oficial da animação; preservar desenhos, silhuetas, proporções, sprites e animações; originais preservados; **não inventar paleta**. Reformulação de arte (V2.1 M3) **descartada**. Bloqueado até a paleta oficial estar disponível (X-1) | APROVADA · aguarda a paleta |
| D-43 | Cooldown do ataque básico: **0,5 s aprovado e em vigor (D-31)** × **0,40 s** da tabela V2.2. O M1 mantém 0,5 s; 0,40 s fica como hipótese do M4 | **DECIDIDA pelo usuário (2026-12-04): preservar 0,5 s e os 9 HP atuais; reconsiderar ambos no M4** |
| D-44 | Como disparar as 3 habilidades equipadas, já que o básico é independente (hoje 1/2/3 só seleciona e o clique atira a selecionada; botão direito = esquiva). Opções: teclas 1/2/3 lançam na direção do mouse · botão direito/Q/E para a selecionada · outro esquema. Recomendação: teclas 1/2/3 lançam (clique fica só para o básico) | **PROPOSTA do usuário registrada (2026-12-04), implementação futura (M3):** ataque básico no botão esquerdo, esquiva no botão direito, habilidades equipadas nas teclas 1, 2 e 3 lançando na direção da mira. Hoje (M1) 1/2/3 só seleciona e o clique atira a carta selecionada: **não alterado** |
| D-45 | Valores experimentais de balanceamento (6 HP, 100 MP, 8 MP/s, 5 MP/abate, +3 de capacidade; tabela Básico/Fogo/Água/Vento/Cura). Hoje o jogador tem 9 HP e nada disso existe | HIPÓTESE (não implementada) |
| D-46 | Proteção contra economia infinita (mana regenerável + cura + shuffle): shuffle só em evento de tiragem, teto de shuffles por evento, sem cura no menu, cooldown preservado na troca [V2.2], simulador de invariantes. Ciclo cura→shuffle: +2 HP/30 s paga 2 shuffles/30 s | PROPOSTA (ver `m4-balance-progression/spec.md`) |
| D-47 | Transformação **removida das cartas** e transformada em **ultimate independente**, desbloqueada após derrotar o Monstro; parâmetros 100 / +10 / +25 / 8 s / sem custo de mana; sem ciclo infinito; experimentável na demo. Quem é "o Monstro" e o que a transformação faz: não definido | APROVADA (diretriz) · detalhes PENDENTES (D-30) |
| D-48 | Pontuação e ranking global online (100 / 250 / 500 / 2000 / 200 por HP; concluída > interrompida; tempo desempata; por versão de balanceamento; antifraude; validação no backend; idempotência; offline; sem credenciais privilegiadas no cliente). Backend: avaliar alternativas de baixo custo | APROVADA (diretriz) · pontuação HIPÓTESE · backend PENDENTE |
| D-49 | Inventário (12) cheio ao adquirir uma carta: recusar / trocar por uma existente / descartar | **PROPOSTA do usuário registrada (2026-12-04):** inventário cheio permite **substituir uma carta existente ou recusar a nova** |
| D-50 | Estrutura da jornada: 4 dungeons + 1 chefe final, partida de ≈ 20–30 min (referência inicial) | HIPÓTESE (a medir no M6) |
| D-51 | "Primeira tiragem gratuita": por evento de tiragem (recomendado) ou só a primeira da partida | **PROPOSTA do usuário registrada (2026-12-04):** primeira tiragem gratuita **apenas uma vez por partida** (as seguintes custam: shuffle = 1 HP, bloqueado em 1 HP). Reabrir/fechar o inventário não altera as opções; trocas grátis não dão acesso ilimitado à reserva |
| D-52 | Câmera lenta na tiragem: pausa × lenta global × só visual; se houver lenta, todos os relógios (mana, cooldown, invulnerabilidade, pontuação/tempo) escalam juntos e a tiragem não dá invulnerabilidade | **PROPOSTA do usuário registrada (2026-12-04):** câmera lenta **experimental de 20 %** durante a tiragem; interface animada em **tempo real** (não escalado); mana e cooldowns seguem o **tempo de gameplay** (escalado, portanto avançam a 20 % durante a tiragem). Nada implementado; testes anti-abuso previstos no M3 |
| D-53 | G6 **não aplicável** ao M1 (sem alteração de arquivos gráficos); critério do gate inalterado; a revisão humana vem pelo G5 + aprovação dos baselines. Detalhe: `m1-combat-2.0/closure.md` §2 | REGISTRADA |
| D-54 | Carta de **Cura** com quantidade limitada de ativações por partida, como **exceção** ao sistema de habilidades reutilizáveis | **AVALIAR** (proposta do usuário, 2026-12-04; mitiga o ciclo cura→shuffle de D-46). Opções a medir no M4: limite fixo por partida · limite recarregável só por upgrade/loot · sem limite (só cooldown 30 s + mana) |
| D-55 | Momento narrativo mais adequado para desbloquear a transformação do Monstro | **AVALIAR** (proposta do usuário, 2026-12-04), junto de D-30 e do posicionamento do Monstro na jornada (M5/M6) |
| D-56 | Tiros paralelos à parede: o usuário prefere que sejam **permitidos quando existir trajetória livre**, sem atravessar paredes. Investigação do comportamento atual feita (read-only; `m1-combat-2.0/closure.md` §8). **Nada alterado** antes do feedback do playtest | AGUARDA FEEDBACK |
| D-57 | Baselines visuais **sem Git LFS por enquanto** (8,1 MB não justifica); estimativa de crescimento em `closure.md` §9; reavaliar antes do M2. **Nenhuma aprovação de baseline sem autorização explícita por cenário**; `combat_attack` separado (D-32) | REGISTRADA (usuário, 2026-12-04) |
| D-58 | Paleta oficial: existe no **projeto paralelo da animação** (não encontrado localmente em 2026-12-04). Arquivos antigos **não** são oficiais sem confirmação; candidatos listados em `m2-chromatic-adaptation/strategy.md` §6 | PENDENTE (localização/confirmação) |
| D-59 | Som `hit.mp3` como candidato para impactos comuns (D-40); **precisa de avaliação auditiva do usuário**. Nada adicionado | AGUARDA AUDIÇÃO |
| D-60 | **Prompt "E - Entrar" engolia cliques** (achado do 1º playtest sobre o portal): o `RichTextLabel` do prompt tinha filtro STOP. Problema **legítimo, mas NÃO era a causa do bug do portal** (ver D-62). Correção em `interaction_ui.gd` (IGNORE em código, `.tscn` intocado), mantida. Prova: `combat_click_over_prompt` + `test_interaction_prompt_clicks.gd` | CORRIGIDO (2026-12-04) |
| D-62 | **Bug M1 do portal (causa real): o projétil morria no 1º quadro.** A `CheckDeckArea` do lobby (gatilho `Area2D` 222×97 px na camada 4 "furniture", em volta do portal) está na máscara do projétil, e `Projectile._on_area_entered` destruía o tiro para QUALQUER área ("other", faíscas junto à carta). `solve_shot` só consulta corpos e não via a área. Correção em `projectile.gd`: só `HurtBox`, `MeleeCollisionBox` e `Projectile` (porta do interceptor) param um projétil. Provas: `test_projectile_trigger_areas.gd` e o cenário `combat_shot_in_deck_area` (ambos falham antes, passam depois) | CORRIGIDO (2026-12-04), **aguarda confirmação no seu playtest** |
| D-61 | **M2: a paleta também tem finalidade funcional de game design.** Os tons avermelhados do chão competem com os inimigos vermelhos do Mundo do Vazio; a paleta oficial da animação (azuis profundos) deve favorecer: contraste inimigo × cenário, destaque do Maguinho (casaco amarelo), legibilidade dos projéteis, identificação imediata de ameaças e hierarquia visual no combate. Desenhos, sprites e estilo preservados. Detalhe: `m2-chromatic-adaptation/strategy.md` §0 | REGISTRADA (nada recolorido; M2 não iniciado) |
| D-63 | **Último ajuste de gameplay do M1:** o TriEye (`speed = 64` + dois `move_and_slide()` por quadro ≈ 128 px/s, 4× o Eye) foi **removido da dungeon 2** (12 instâncias; 6 Eyes ficam). Cena, script, sprites e recursos preservados; permanece nas demais dungeons. Chaves, saída, interruptor e progressão não dependem de inimigos (sem contagem, sem drop). Revisão de balanceamento no backlog do M4 (`m4-balance-progression/spec.md` §6, M4-1). Prova: `tests/test_dungeon2_enemies.gd` | FEITO (2026-12-04) |
| D-64 | **Aprovação manual do combate pelo usuário (2026-12-04):** a mecânica de combate atual (disparo, mira, órbita, impactos, paredes, tiros paralelos) está aprovada; o bug do portal não ocorre mais. **Sem novos refinamentos de combate.** Isso **não** aprova baselines automaticamente (D-57: um a um) | REGISTRADA |

> Nota sobre D-52: "tempo de gameplay" foi interpretado como o relógio **escalado** pelo slow motion (a 20 %, mana/cooldown/inimigos andam a 20 %); a interface usa o relógio **não escalado**. Confirme se era isso.
| D-65 | **Política de cenários nos gates (usuário, 2026-12-05):** `baseline obrigatório` (padrão) / `expectations_only` / `baseline_deferred`, em `coverage.json` → `scenario_policy`, cada exceção com justificativa; baseline existente nunca é dispensado; expectativa não atendida e erro de log inesperado continuam reprovando; G6 com critérios próprios. 19 cenários classificados (16 + 3). Testes: `test_policy.mjs` e `test_visual_policy.gd` | REGISTRADA (usuário) |
| D-66 | **Pendência obrigatória do M2:** baselines de `combat_crosshair`, `combat_shot_in_deck_area` e `combat_click_over_prompt` após a recoloração aprovada do lobby (D-57 adaptada); `tests/visual/baselines/.gdignore` versionado | REGISTRADA (usuário) |
| D-67 | **M2 — prova de conceito do lobby (2026-12-05):** recoloração por tabela explícita por categoria (só tons de ambiente; personagens, inimigos, projéteis, UI e vegetação azul intactos), gerada por `tools/m2_chromatic/recolor.py` a partir do pacote oficial, **troca em memória e reversível** (versão A inerte; F1–F4 alternam A/B/C/D no playtest), sem tocar nenhum `.tscn`/PNG original. Resultado e achados em `m2-chromatic-adaptation/poc-lobby.md`. **Aguarda avaliação visual do usuário**; dungeons não expandidas | PROPOSTA |
| D-68 | **Vegetação e rim light no M2:** vegetação azul preservada (V0); alternativas V1–V3 só como comparativo; sem paleta oficial de vegetação do Vazio no pacote; rim light #ABAACB × #C9A24A segue sem decisão | EM ABERTO |
