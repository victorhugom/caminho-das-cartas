# RC12 — Avaliação do Mundo do Vazio contínuo (seção 11)

Escopo: avaliação técnica + proposta de protótipo de 2 ilhas. **Nada foi migrado nesta rodada** e **nenhum número de FPS é prometido**: não há medição comparativa em aparelho (Tab S9 FE) para sustentá-lo.

## 1. Como é hoje (lido no código)

* `WorldMap.cross()` (`world/world_map.gd`): grava `world.arrival = "bridge:<id>"`, tira o jogador da árvore e troca a cena pela
  `loading_screen`, que faz `ResourceLoader.load_threaded_request` e depois `change_scene_to_packed`. Uma região = uma cena. Há corte (tela de carga) em cada ponte.
* `Region._ready()` mistura **construção** (terreno, arte, composição, navegação baked, pedestais, encontro, chefe), **ativação** (travas, câmera, perfil ambiental) e **entrada** (`_place_player`, telemetria, contador de visitas). Não existe um "construir sem ativar".
* Estado que já sobrevive à troca de cena: `RunState.world` (encontros, `claimed`, `visits`, `arrival`) e `PlayerProfile`. Ou seja, **a persistência não depende de a região estar viva** — bom ponto de partida.
* `loading_screen.gd` só trata `IN_PROGRESS`, `LOADED` e `FAILED`. `THREAD_LOAD_INVALID_RESOURCE` cai fora do `match` e fica em silêncio para sempre (tela de carga travada). Qualquer carga em segundo plano nova deve checar o status **antes** de `load_threaded_get()` e tratar INVALID/FAILED com recuo (ficar na ilha atual, não abrir a ponte).

## 2. Duas arquiteturas comparadas

| | A. Geometria residente estática + ativação seletiva | B. Carga/descarga por proximidade |
|---|---|---|
| Ideia | todas as ilhas existem na cena; só colisão/IA/projéteis/encontros das ilhas próximas ficam ativos | só a ilha atual + vizinhas existem; as outras são liberadas |
| Memória | custo fixo de todo o mundo (texturas, nós, malhas de navegação) | proporcional ao vizinho; pico na carga |
| Risco de engasgo | baixo em runtime (nada carrega) | pico ao instanciar uma região de ~centenas de nós; mitigável com carga em fatias |
| Complexidade | menor: precisa de `process_mode`/desligar colisão, `set_physics_process`, pausar `PropAnimator` e encontros | maior: ciclo de vida, ordem de _ready, estado de região descarregada, falha de carga |
| Estado | nós vivos guardam estado | **todo** estado precisa viver em `RunState`/perfil (já é majoritariamente assim) |
| Mobile | 8 regiões inteiras na VRAM/RAM: **precisa de medição** | menor pegada, mas pior caso é o hitch |
| Risco para esta base | `Region._ready` assume "eu sou a cena atual" (`current_region`, `_place_player`, câmera) | idem + `load_threaded_get` + liberar nós com projéteis/inimigos vivos |

Recomendação: **protótipo da opção A** com 2 ilhas, porque reaproveita o que existe (o estado já é externo) e isolaria a medição de memória. B só se A estourar memória no aparelho.

## 3. Proposta do protótipo de 2 ilhas (01 + 02)

1. Separar `Region._ready` em `build()` (terreno, arte, composição, navegação, pedestais, pontes), `activate()` (encontro, inimigos, travas, `PropAnimator`, luz ambiente) e `enter(player)` (posicionar jogador, contar visita, telemetria, câmera).
2. Cena do protótipo `WorldStage`: instancia as duas regiões em offsets do mundo (as coordenadas globais do `WorldMap` já são contínuas: ver origem de cada layout), chama `build()` nas duas, `activate()` só na ilha do jogador.
3. A ponte 01→02 deixa de chamar `cross()`: o jogador a atravessa a pé; um `Area2D` na costura dispara `activate()` da ilha seguinte e `deactivate()` da anterior (histerese: só desativa a anterior quando o jogador passa de uma margem na outra ilha, para não oscilar na costura).
4. `deactivate()` = pausar IA/encontro/projéteis/`PropAnimator` e desligar colisões e agentes de navegação. **Margem de ativação** maior que o alcance de tiro e de perseguição (projétil não pode entrar numa ilha desativada; inimigo perseguidor não pode ficar preso na costura).
5. Câmera/perfil ambiental: um `EnvironmentController` por ilha hoje; o protótipo precisa de transição (fade de 0,5 s) entre perfis, não duas camadas simultâneas.
6. Fora de escopo no protótipo: chefe (região 06), dungeons, salvamento no meio da travessia.

## 4. O que medir antes de decidir (nada disso foi medido nesta rodada)

* Memória (RAM/VRAM) com 2 ilhas residentes vs. 1, no Tab S9 FE e num aparelho fraco.
* Tempo de `build()` por região (tem custo conhecido apenas no headless do desktop).
* Frame time ao cruzar a costura (pico de `activate()`).
* Custo de `NavigationServer` com duas malhas ativas.
* Comportamento de perseguição/projétil atravessando a costura.

## 5. Riscos conhecidos

* Testes atuais (`test_world_bridges`, `suspended_bridges`, `world_entrances`) assumem uma região por cena; precisariam de fixture de 2 ilhas.
* `Globals.player` já teve bug no retorno de cena (RC3); no mundo contínuo o jogador não muda de pai, o que **reduz** esse risco.
* Corrigir o `match` da `loading_screen` (INVALID_RESOURCE) é independente do protótipo e barato; **não foi alterado** nesta rodada (fora do escopo pedido) — registrado aqui.
