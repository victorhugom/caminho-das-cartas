# M3 — Estado persistente da run

`player/abilities/run_state.gd` (`RunState`), guardado em `Globals.run`. O `Player` só **empresta** os objetos (mesmas referências): um novo `Player`
na dungeon seguinte continua exatamente de onde o anterior parou. Somente em memória (sem salvar em disco nesta etapa).

| Dado | Dono | Sobrevive à troca de cena |
|---|---|---|
| Vida atual e máxima | `RunState.health_current/max` (sincronizadas por `Health.health_changed`; `bind_health` aplica no Player novo) | sim (antes: curava ao trocar de cena) |
| Mana atual e máxima | `RunState.mana` (`ManaPool`) | sim |
| Cooldowns restantes | `RunState.cooldowns` (por id de habilidade; só avançam com o relógio do jogo) | sim |
| Deck, equipadas, reserva | `RunState.cards` (`RunCardState`) | sim |
| Opções da tiragem, 1ª tiragem grátis, semente | `RunCardState.draw` (`DrawState`) | sim |
| Upgrades | `RunState.upgrades` (`add_upgrade`; ids conhecidos: `capacity` +cartas, `max_health` +HP) | sim |
| Build inicial confirmada | `RunState.build_confirmed` | sim |
| Energia de transformação (M5), pontuação (M6) | **reservado** em `RunState.extensions` — nada lê/escreve ainda | — |

## Ciclo de vida
* **Nova run**: ao carregar o **lobby** (landing, tela de morte e "reiniciar" do menu de pausa passam todos por ele). Recursos, cartas, upgrades e tiragem reiniciam.
* **Transição entre dungeons / mapa**: não toca na run.
* **Fim**: a morte chama `Globals.end_run()`; uma run encerrada nunca é reaproveitada (`Globals.current_run()` cria outra, p.ex. uma dungeon aberta direto).
* O menu de tiragem fecha (e devolve a escala de tempo) ao morrer, ao trocar de cena e quando um diálogo começa.

## Seleção inicial da build
Ao tentar sair do lobby pela primeira vez na run (`Door` → `Player.needs_build_selection`) abre `BuildSelect`: 3 posições (teclas 1/2/3), cada uma escolhida entre as habilidades
**existentes** (Fogo, Água, Vento); só então a porta abre (`RunState.confirm_build`: exatamente 3 cartas válidas, uma vez por run). Nenhuma habilidade nova foi criada.
Escolhido neste ponto (e não ao entrar no lobby) para **não alterar os baselines aprovados do lobby** (M2). O jogo fica pausado enquanto a tela está aberta e o estado de pausa anterior é restaurado.

## Reserva de teste × produção
`AbilityTuning.STARTING_RESERVE` é **vazia** (produção: as cartas vêm da exploração). `PLAYTEST_RESERVE` (1 extra de cada habilidade) só é usada quando
`Globals.playtest_reserve` é verdadeiro — hoje `OS.is_debug_build()`: editor e exportações de depuração (playtest) têm reserva; exportações *release* não.

## Diálogos e menus
* Diálogo ativo (`ChatBox` no grupo `dialog`): ataque básico, habilidades e esquiva **recusados**; a tiragem não abre; se um diálogo começa com a tiragem aberta, ela fecha. O tempo dos diálogos **não** foi alterado.
* Fechar a tiragem devolve exatamente a escala de tempo encontrada na abertura, **e só se ninguém a alterou enquanto isso**. Pausa (menu) congela a tiragem sem tocar a escala.
