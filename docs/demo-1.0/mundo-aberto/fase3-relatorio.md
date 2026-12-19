# Fase 3 — o Vazio inteiro numa cena

Branch `feature/open-world-void`. Mesma chave da fase 2: `OMDC_OPEN_WORLD=1` (ou abrir `levels/world/world_void.tscn`).

## O que mudou
* `WorldStage` instancia as 9 regiões do `WorldMap` (01–06, d, s, x) nas coordenadas globais. Montagem medida no desktop (RTX 3060): ~810 ms
  para as 9 ilhas (sem montagem incremental; só vale a pena se a medição no tablet disser que passa de ~1 s).
* **Inimigos atravessam as pontes (D1):** cada ilha assa a sua malha; o estágio cria **uma malha por ponte** (`BridgeNavigation/Deck_*`, um
  quadrado por tile do piso, cantos compartilhados) que se junta às duas ilhas. Teste: existe caminho de navegação entre as duas pontas
  de cada uma das 8 pontes (sem a malha da ponte, 5 delas falham — verificado removendo a chamada).
* **Coleira:** não foi preciso código novo: `EnemyTriEye.tracking_distance` (250 px) já faz o inimigo parar de perseguir quando o jogador
  se afasta; ele fica onde está (não volta ao ponto de origem).
* **Travas físicas:** os portões das pontes (`RegionBridge.gate`, camada "wall") continuam sendo os mesmos; teste confirma o portão da
  01→02 fechado enquanto o perfil não tem a carta de mana obrigatória da ilha (a trava é essa, não o encontro). A trava das chaves do chefe (05→06) é a mesma de antes.
* **Ativação:** com 9 ilhas, só a ilha corrente e as vizinhas por ponte ficam vivas; as outras ficam desenhadas e congeladas (teste: na 04
  vivem 04, 03, 05, d, s; 01, 02, 06 e x dormem).
* **Volta de dungeon:** o estágio começa na região registrada no estado da run e põe o jogador diante da fachada (teste).
* Cenário `open_world_whole_void` + `evidence/fase3_vazio_inteiro.png`: o Vazio inteiro em uma cena, cada ilha com a sua paleta e a
  atmosfera mudando nas pontes. Evidência, não baseline.

## Verificação
278 casos (universo, ambiente, mundo, regiões, tela de carregamento, PerfProbe, mundo aberto, progressão, inimigos, chefe, dungeons,
encontros, pontes, props): 0 falhas. `tests/test_open_world_stage.gd` = 15 casos.

## Limites / pendências
* Rota completa a pé com o piloto (`WorldRouteCheck`) ainda usa troca de cena: adaptar na fase 4.
* Um inimigo que fica sobre a ponte quando a ilha dele dorme congela ali (só acontece com o jogador a duas ilhas de distância).
* Zonas de atmosfera dentro da ilha (opcional) não implementadas.
* Os avisos de UID inválido de `enemyXama.tscn` são anteriores a este trabalho.
* Sem medição em aparelho (D4): custo de 9 ilhas residentes (luzes, malhas, RAM/VRAM) só se sabe no Tab S9 FE.
