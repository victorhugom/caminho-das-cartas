# Fase 4 — mapa contínuo como rota padrão

## O que mudou
* **Rota:** a porta do Lobby (`Door._leave_scene` → `WorldMap.redirect`) agora entra no `WorldStage` (uma tela de carregamento, D3).
  Cenário `open_world_from_lobby`: lobby → tela de carregamento → mapa contínuo, ilha 01, 0 erros do motor.
* **Opção:** Configurações → "Mapa contínuo do Vazio" (`MenuSettings.open_world`, padrão ligado, gravada em `settings.cfg`). Desligada,
  volta a rota antiga (uma cena por região). `OMDC_OPEN_WORLD=0/1` força (testes/ferramentas). Serve para comparar no tablet.
* **Dungeons:** a porta de volta (`Door`) devolve ao estágio (`WorldMap.scene_for_region`) e o jogador cai diante da fachada.
* **Ferramentas:** o piloto da rota (`WorldRouteCheck`) e o playtest do mundo (`WorldPlaytest`) enxergam a ilha atual do estágio
  (`WorldStage.region_in`); as travessias de ponte são a pé (`_walk_across`); o salto de depuração entra no estágio (`arrival = "jump"`).
  **O piloto completo NÃO foi executado:** `playtest.ps1` usa o perfil real do usuário (`%APPDATA%`), que não toco; a rota foi coberta por
  teste (abaixo).
* **Testes** (`test_open_world_stage.gd`, 16 casos): rota principal 01→06 a pé numa só cena, 8 pontes conectadas na navegação (malha
  isolada), ativação por proximidade, portões físicos, volta de dungeon, opção salva. `test_world_encounters.gd` atualizado: a porta
  do Lobby entra no mapa contínuo (ou na região 01 com a opção desligada).

## Verificação
310 casos (configurações, menu, porta, pausa, perf, mundo, regiões, mundo aberto, dungeons, universo, ambiente, progressão, touch): 0 falhas.

## Limites
* Sem medição em aparelho (D4). A opção de desligar existe justamente para comparar no Tab S9 FE.
* A suíte completa e o piloto da rota não foram executados nesta fase.
* Portão da ponte: fecha pela carta de mana obrigatória da ilha (e pelas 5 chaves no caso do chefe), não pelo encontro — como já era.
