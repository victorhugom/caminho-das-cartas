# Fase 2 — protótipo de 2 ilhas (01 + 02)

Branch `feature/open-world-void`. Ligar: variável de ambiente `OMDC_OPEN_WORLD=1` (a porta do lobby entra no `WorldStage`) ou abrir
`res://levels/world/world_void.tscn` direto. Sem a variável, o jogo é o de antes.

## O que existe
* `world/world_stage.gd` (cena `levels/world/world_void.tscn`): instancia as regiões 01 e 02 em modo embutido nas coordenadas
  globais, um jogador só (reparentado para a ilha dona, mantendo o y-sort), um `CanvasModulate`, um `EnvironmentController` conduzido.
* `world/island_activator.gd`: ilha corrente + vizinhas por ponte ficam vivas; o dono só muda quando o jogador está claramente mais
  perto de outra ilha (margem 24 px).
* `environment/atmosphere_field.gd`: atmosfera só por posição. Na ilha = perfil dela; na ponte = mistura por t = dA/(dA+dB) (distância
  aos retângulos das ilhas) com smoothstep. Sem estado de progresso.
* `EnvironmentController.drive(a, b, t)`: mistura por quadro (sem transição por tempo). `universe_override` para a cena do mundo.
* `Region`: `island_rect()`, `place_player_embedded()`, **um TileSet por ilha** (o recolor troca texturas do recurso compartilhado; duas
  paletas exigem duas cópias) e as camadas de arte seguem a cópia da ilha. A costura da ponte embutida não troca cena (`seam_crosses`).
* `VoidUniverse`: no mundo aberto a "região" do fundo segue a ilha corrente (o tint por ponte já existia).
* Testes: `tests/test_open_world_stage.gd` (10). Cenário: `open_world_bridge_01_02` (evidência em `evidence/fase2_travessia_01_02.png`; sem baseline).

## Verificação
* 126 casos (universo, ambiente, mundo, regiões, tela de carregamento, PerfProbe, mundo aberto): 0 falhas.
* Cenário: 0 erros do motor; a região muda de 01 para 02 no meio da ponte, na mesma cena.

## Limites conhecidos (não resolvidos nesta fase)
* **Inimigos atravessando a ponte (D1):** cada ilha tem a sua malha de navegação; a ponte ainda não liga as duas. Falta ligar (borda
  compartilhada ou `NavigationLink2D`) e a coleira de perseguição. Fica para a fase 3.
* Ilhas distantes só passam a ser congeladas quando houver mais de duas (com 01+02 as duas são vizinhas e ficam vivas).
* Retorno de dungeon e chegada por ponte (`arrival = "bridge:*"`) não tratados no estágio.
* A cena `world_void.tscn` foi escrita à mão (3 linhas, sem uid): o motor headless não compila scripts que usam autoloads, e o editor
  (MCP) estava desconectado. O editor grava o uid no primeiro save.
* Sem medição em aparelho (D4). `PerfProbe` marca um snapshot a cada troca de ilha (`OMDC_PERF=1`).
