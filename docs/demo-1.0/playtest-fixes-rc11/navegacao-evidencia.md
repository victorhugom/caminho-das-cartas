# RC11.1 — Evidência de navegação, recuperação de travamento e atirador

Todos os números vêm de execuções headless no PC (Godot 4.7.2 portátil, 60 fps fixos, `user://` isolado). Nada aqui prova desempenho ou comportamento no Android.
Registros brutos (fora do repositório): `D:\Dev\Gamedev\_tools\omdc-runs\enemy_stuck\*.json|log` e `...\nav_reach\*.log`.
Scripts: `tools/diag/enemy_stuck.gd`, `tools/diag/nav_reach.gd` (+ `run_enemy_stuck.ps1`, `run_nav_reach.ps1`).

## 1. As 168 posições candidatas: o que são e por que 121 → 94

- Identificador do caso: `(região, prop, eixo h|v, folga 70|90|120 px)`. Para cada prop bloqueante da composição de 8 regiões (01–06, `d_desafio`, `s_santuario`), o início fica de um lado do prop e o destino (jogador parado) do outro. **São posições sintéticas relativas aos props, não spawns do jogo.**
- Critério de elegibilidade: início **e** destino a < 2 px da malha de navegação da versão medida. Fora disso o caso é "fora da malha" e não roda.
- A elegibilidade depende da malha, então a população muda quando a malha muda. Comparação caso a caso (mesmos 168 ids nas duas versões; antes = `0e765156`, depois = RC11):

| | ids |
|---|---|
| elegível nas duas | 91 |
| elegível só antes | 30 |
| elegível só depois | 3 |
| inelegível nas duas | 44 |

- **Subconjunto comum (91), mesmos ids:** chegam ao jogador 27 → 91; caminho da malha atravessando o prop 86 → 0; casos com janela "preso" 64 → 0. Esse é o comparativo válido; 38 → 94 mistura populações e não deve ser citado sozinho.
- **Os 30 que saíram.** Classificação geométrica do ponto que ficou fora da malha nova (`skip_detail`):
  - 17 dentro da margem de 14 px de um colisor de tile/barreira (16) ou dessa margem + margem de outro prop (1);
  - 8 **dentro** de um colisor de tile/barreira (a malha antiga declarava caminhável um ponto fisicamente bloqueado);
  - 3 na margem de outro prop;
  - 2 sem chão (borda da ilha, a ±2 px).
  - Antes, os 30 tinham caminho atravessando o prop; 11 "chegavam" (atravessando), 19 tinham janela "preso"; 2 nasciam sobre colisão (`spawn_overlap`). Nenhum é fechamento de passagem: são pontos inválidos ou encostados em parede.
- **Os 3 que entraram:** `04_travessia ArvoreCopa1 h120`, `05_corrupcao ArvoreSeca0 h70`, `05_corrupcao ArvoreSeca1 h70`; todos chegam. Estavam fora da malha antiga; a causa não foi investigada além disso (a malha nova é gerada por recorte + decomposição, a antiga por tile).
- **44 inelegíveis nas duas:** 27 sem chão (a folga cai no Vazio), 8 dentro de colisor, 4 colisor + margem, 2 colisor + sem chão, 2 margem de colisor, 1 margem + sem chão. São posições que a geometria do mapa não permite, não rejeições novas.
- Por causa, os 74 inelegíveis depois somam: sem chão 29+2+1 (incluindo combinações), dentro de colisor de tile/barreira 16+2+4 (incluindo combinações), margem de colisor/prop 18+3+1+4+1 (incluindo combinações). A classificação ponto a ponto está em `rc11b_after_detail.json` (`skip_detail`, por extremo: início/destino).

## 2. Spawns reais do jogo (não os candidatos acima)

`Region.spawn_positions` (layout + arte), avaliados como o `EncounterController._is_clear` faz (fora de parede `28|4096` e a < 24 px da malha):

| região | spawns | aceitos antes | aceitos depois |
|---|---|---|---|
| 01 | 56 | 54 | 53 |
| 02 | 96 | 88 | 88 |
| 03 | 91 | 90 | 90 |
| 04 | 119 | 111 | 110 |
| 05 | 139 | 129 | 129 |
| 06 | 177 | 171 | 170 |
| total | 678 | 643 | 640 |

- 35 rejeitados antes e depois: já estavam **dentro de parede** (spawn autoral sobre colisão): pré-existente, o controlador os descarta.
- **3 spawns passam a ser rejeitados** (não estão em parede; ficam a ≥ 24 px da malha, encostados na margem): `01 (1200,2032)` 28,7 px; `04 (1136,1456)` 25,3 px; `06 (1808,400)` 27,9 px. O controlador escolhe outro ponto do pool (0,4 % do pool); nenhum encontro perde todos os pontos.
- Spawns 04 `(1072,1072)` e `(1008,1072)` aparecem "inalcançáveis" em ambos (50 px da malha): pré-existente, também rejeitados pelo controlador.

## 3. Margem de 14 px × arquétipos

Corpo físico (`HitBox` direto do corpo; meia-extensão em px) lido das cenas reais (`ARCH` em `nav_reach`):

| arquétipo | máscara | meia-extensão |
|---|---|---|
| melee_t1..t3 | 6159 | 9 × 3,5 |
| eye_t1..t3 | 6175 | 7 × 2 |
| xama_t1 | 6175 | 6 × 5 |

A margem (14) cobre a maior meia-extensão (9) com folga de 5 px; é conservadora: passagens entre ~18 e 28 px de largura ficam fechadas para a malha mesmo cabendo fisicamente. A medição mostra **0 ilhas** em todas as regiões e **todas as cabeceiras de ponte alcançáveis** (ver §4), então nenhuma rota necessária foi fechada; passagens estreitas entre props que só o corpo físico atravessaria (como no caso `Braseiro2` do §5) continuam possíveis de ficar sem rota para o agente.
Limites: o chefe (`VoidBoss`) e inimigos fora do catálogo não foram avaliados; o olho e o xamã também colidem na camada 16 (portas/interruptores de dungeon), que a malha das regiões não recorta (não há objetos 16 nas regiões medidas).

## 4. Rotas e pontes

`nav_reach` (todas as células caminháveis da malha alcançáveis a partir do spawn inicial; pontos nomeados):

| | antes | depois |
|---|---|---|
| ilhas (células caminháveis inalcançáveis) | 0 | 0 |
| cabeceiras de ponte (9) alcançáveis, ≤ 48 px da malha | 9/9 | 9/9 |
| `UNREACHABLE` | 14 | 2 |

- Os 14 "pontos ruins" da primeira medição eram **os 12 nós de ponte em (0,0)** (o `RegionBridge` não tem posição própria: a geometria está em `path`, em px do mundo) mais 2 spawns. Demonstração nos dados: `nodes@(0,0) = N/N` em todas as regiões (1/1, 2/2, 2/2, 4/4, 2/2, 1/1) e, medindo a cabeceira real (`axis_point(0)`), 9/9 alcançáveis. Isso é artefato do diagnóstico, não de navegação.
- Restam 2 pontos: spawns `04 (1072,1072)` e `(1008,1072)`, idênticos antes e depois (pré-existentes, rejeitados pelo controlador).
- Travessias reais entre regiões: `UNIVERSE_SEAMS_DONE crossings=16 failed=0` (execução da RC11, sem mudança de geometria depois).
- Custo de montagem de região (PC, ms): r01 418 / r02 102 / r03 132 / r04 127 / r05 169 / r06 117 (antes: 420 / 99 / 127 / 124 / 164 / 111). Só PC.

## 5. Os seis casos restantes da parede desconhecida (1/42 → 36/42)

Cenário: uma parede dinâmica de 90 × 12 px a 45 px do inimigo, na reta até o jogador, que a malha não conhece (`-Wall 1`), com `EnemyUnstick` ligado. Os 6 que não chegaram em 10 s foram reexecutados com 20 s e com um **BFS físico** (grade de 8 px, a forma real do corpo, máscara 6159 + a parede, independente da malha e da IA) e métricas de trajetória (deslocamento e ganho de distância nos últimos 2 s, recuperações acionadas). Registro: `rc11b_wall_classify.json`.

| caso | caminho físico (BFS) | resultado em 20 s | classe |
|---|---|---|---|
| 01 ArvoreCopa2 v70 | sim (136 px) | chega aos ~11,1 s (4 recuperações) | tempo de teste insuficiente |
| 01 ArvoreCopa2 v90 | sim (176 px) | chega aos ~11,1 s | tempo de teste insuficiente |
| 01 ArvoreCopa2 v120 | sim (232 px) | chega aos ~11,4 s | tempo de teste insuficiente |
| 04 Braseiro4 h90 | sim (168 px) | chega aos ~10,8 s | tempo de teste insuficiente |
| 04 ArvoreCopa1 h120 | sim (232 px) | não chega; termina a 397 px | **travamento persistente** apesar de haver passagem |
| 04 Braseiro2 v70 | sim (144 px) | não chega; termina a 132 px | **travamento persistente** apesar de haver passagem |

- Nenhum dos seis é spawn inválido (`spawn_overlap` vazio) nem destino sem caminho físico (BFS acha rota nos 32 casos rodados).
- **Causa dos 2 persistentes** (trace de `Braseiro2:v`): o inimigo bate na parede (o próximo ponto da malha, `(928,1040)`, fica dentro da parede), o desvio lateral o leva para o lado livre, mas a malha — que não conhece a parede e que fechou o vão estreito entre a parede e o prop pela margem de 14 px — o puxa de volta para a única rota que ela enxerga, de novo contra a parede. O ciclo dura mais que a janela de encadeamento (3 s), então o lado do desvio nunca alterna. É o limite do desvio lateral: passa pela parede só se a malha oferecer rota depois dele.
- **Não corrigi.** Uma correção real exige o agente ignorar a malha por um trecho (direção direta ao alvo) ou lembrar o ponto de travamento, o que muda a IA além do pedido ("sem reescrever toda a IA"); o cenário é pior-caso sintético (um obstáculo invisível exatamente sobre a única rota). Fica registrado como risco para o playtest em aparelho; se aparecer inimigo parado ao lado de obstáculo dinâmico (outro inimigo, projétil sólido), este é o ponto.

## 6. Atirador (eye)

Critério adequado ao atirador (`enemy=eye_t1`, 10 s, mesmos 168 candidatos; antes = `0e765156` + sem `EnemyUnstick`; depois = RC11):

| | antes | depois |
|---|---|---|
| casos elegíveis | 121 | 94 |
| viram o jogador (posição de tiro) | 121 | 94 (91 dos 91 comuns, mediana no 4º quadro) |
| atacaram | 121 | 94 (95 ataques) |
| quadros movendo-se **durante** o ataque | 0 | 0 |
| retomada 1,5 s após o ataque | — | 1 de 1 medida (não parou) |
| casos com janela "preso" | 0 | 0 |
| caminho da malha atravessando prop | 116 | 0 |

- A pausa de mira/ataque é preservada (0 quadros de deslocamento em ataque) e o detector não age durante ataque/dano (o `unstick.step` só roda no ramo "andando").
- **Limite honesto:** todos os candidatos já têm linha de visão do ponto inicial (visto no 4º quadro), então este teste **não** exercita "contornar prop para ganhar visão"; o eye pára e atira de onde está. A navegação dele é a mesma malha e o mesmo agente do melee (já cobertos). Retomada após o ataque foi medida em 1 caso porque os demais atacaram de novo antes de 1,5 s.

## 7. Destino do `user://` e execuções iniciais

- Todas as execuções desta continuação gravaram em `D:\Dev\Gamedev\_tools\omdc-userdata\<nome>\OMdC_testbed\` (confirmado na linha `[profile] ... file=D:/Dev/Gamedev/_tools/omdc-userdata/enemy_stuck/OMdC_testbed/profile.json` do log de cada execução). O perfil real fica em `%APPDATA%\Godot\app_userdata\O Misterio das Cartas\`.
- Execuções iniciais no `user://` real (`nav_audit.gd` e a 1ª versão de `nav_reach.gd`), **evidência por metadados de arquivo (somente leitura, sem reexecutar nada)**: nessa pasta, os únicos arquivos **criados** em 16/12/2026 são 4 logs do motor (`logs/godot2026-12-16T17.11.35`, `17.12.23`, `17.12.54`, `17.13.01`) e o `godot.log` rotacionado (modificado às 17:13). `profile.json`, `profile.json.bak` e `profile.reset-2026-12-15T19-13-41.json` têm última gravação em 15/12/2026 19:13 (anterior ao trabalho da RC11), e nenhum arquivo `profiles/*` ou de backup legado foi criado ou alterado em 16/12. Não houve restauração nem limpeza. Limite: a atribuição dos logs às duas execuções é por horário; o conteúdo do perfil não foi comparado (não há cópia anterior).

# RC11.2 — fechamento das pendências

## 8. Os 2 travamentos persistentes: causa e correção

**Quem decidia a direção.** Em `EnemyEye`/`EnemyTriEye` a velocidade pedida vem sempre de `NavigationAgent2D.get_next_path_position()` (recalculado a cada quadro; o alvo é reposto a cada 0,1 s). `EnemyUnstick` só sobrescrevia a velocidade durante um desvio lateral de 0,6–1,8 s e, ao acabar, devolvia o controle à malha, que não conhece o obstáculo e (pela margem de 14 px) também não oferece o vão estreito por onde o corpo passa. Trace de `Braseiro2:v70`: bate na parede em `(928,1027)` → desvio para a direita até `x≈1073` → a malha manda voltar pelo mesmo lado → bate de novo; ciclo de ~5 s, maior que a janela de encadeamento (3 s), então o lado do desvio nunca alternava.

**Correção localizada (`enemies/components/enemy_unstick.gd`).** Ao detectar travamento (mesmo critério de antes: intenção de andar sem deslocamento, só em passos de caminhada, nunca em ataque/dano), e se o chamador informa o alvo:
1. **Planeja** uma rota física local: busca em largura em grade de 8 px, com o **corpo real** (`HitBox`) e a **máscara real** de colisão do inimigo, 120 consultas de forma por quadro (≤ 2400 no total, raio 128 px que cresce até 256 se o travamento se repete a ≤ 48 px em 20 s). Só entram células a ≤ 14 px da malha (piso; a malha já está a 14 px de parede/borda) e onde o corpo cabe. Durante o planejamento (poucos quadros) o inimigo fica parado.
2. **Segue** a rota (pontos a cada 3 células, raio 10 px) até o fim. Condições de saída: rota concluída, tempo estimado ×2,5 + 0,6 s, empurrado a > 64 px do ponto, ou sem deslocamento mínimo por 0,5 s (corpo dinâmico no caminho) → cai no desvio lateral de antes. **Só depois** a malha volta a decidir; nenhuma outra decisão de movimento anula a rota no meio.
3. Sem rota útil (ganho < 16 px) → desvio lateral de antes (`plan_failures`).
Sem teleporte, sem desligar colisão, sem aumentar velocidade (a rota usa a mesma velocidade pedida). Consultas só ocorrem em travamento real: custo zero no caminho normal.

**Medição (melee_t1, parede dinâmica de 90×12 px a 45 px, 20 s, 60 fps fixos, PC; `rc12_wall_*.json`):**

| caso | antes (RC11.1) | depois |
|---|---|---|
| `04 ArvoreCopa1 h120` | não chegava; terminava a 397 px do alvo | chega em **4,0 s** (242 quadros), 1 rota, 0 falhas |
| `04 Braseiro2 v70` | não chegava; terminava a 132 px | chega em **3,1 s** (185 quadros), 1 rota, 0 falhas |
| os 4 de ~11 s | 10,8–11,4 s | 2,8–4,0 s |
| conjunto completo (94 elegíveis) | 36/42 no conjunto reduzido | **94/94**, mediana 3,4 s, máximo 5,7 s; 94 rotas, 2 sem rota útil (caíram no desvio e chegaram) |
| mesmos 94 **sem parede** (regressão) | 94/94, 0 janelas | **94/94, 0 rotas, 0 janelas "preso"**, mediana 1,4 s |

Dois casos do conjunto completo ainda registram 2 janelas "preso" (04 ArvoreSeca0 v90; s_santuario ArvoreCopa2 v70) e chegam. Testes: `test_enemy_unstick_route` (parede à frente contornada em < 8 s sem atravessá-la; sem alvo = desvio antigo; sem rota = não atravessa; orçamento), `test_enemy_navigation` 7/7.

## 9. Atirador (eye) com obstáculo relevante

**Achado sobre a percepção atual (não alterada):** `EnemyEye.is_seeing_player()` conta como "vê" qualquer colisor atingido pelo raio de 300 px (máscara 8|32) cujo nome **não** seja `Wall`. Nos 35 casos laterais medidos em regiões reais o eye "vê" o próprio prop (colisores `@StaticBody2D@…`, `Base`, `SideWalls`) no 1º–4º quadro e ataca parado, sem precisar contornar nada. Por isso o cenário que exige contorno é uma parede que bloqueia a visão de fato (nome `Wall`, regra atual). Registro em `docs/ai-dev-environment/technical-backlog.md`.

**Cenário direcionado (`tests/test_eye_obstacle.gd`, física e navegação reais, `EnemyCatalog.spawn(eye_t1)`):** arena com parede `Wall` de 12×80 px; o jogador (corpo na camada do jogador) a ~130 px, dentro de `tracking_distance`, atrás da parede; passagem pelas pontas.
- Sem percepção atravessando a parede: `is_seeing_player()` falso no início.
- O eye **contorna** a parede (desloca > 50 px, nunca sobrepõe o corpo da parede), **vê**, **pára para mirar** (0 quadros em movimento durante o ataque) e ataca.
- O jogador "se esconde" de novo (fixture): o eye **retoma o movimento** (> 40 px) e ataca outra vez da nova posição, de novo sem se mover durante o ataque.
Não houve falha a corrigir no eye; o padrão do atirador foi preservado.

**Chefe.** `VoidBoss` e `EnemyXama` **não** usam `EnemyUnstick` nem os scripts alterados (movimento próprio com `move_and_slide`/`NavigationAgent2D`); a malha das regiões não mudou nesta rodada. Delimitação registrada; nenhuma mudança no chefe.

## 10. Os 3 spawns rejeitados e os encontros

- Pertencem a: `01 (1200,2032)` → encontro `r01_despertar`; `04 (1136,1456)` → `r04_travessia`; `06 (1808,400)` → a **prova** `r06_prova` iniciada por `BossEncounter.start_trial` (a região 06 não tem encontro ambiente).
- **Tratamento da rejeição (código):** `_pick_spawn_point()` descarta o ponto por `_is_clear()` **antes** de `plan.reserve()`; sem ponto válido devolve `Vector2.INF` e nada é gasto (sem pendente, sem vivo, orçamento intacto; tenta de novo no tick seguinte).
- **Prova (`tests/test_rejected_spawns.gd`, regiões reais, passos manuais do controlador):** (1) com o ponto rejeitado como único candidato: `_is_clear` falso, `_pick_spawn_point` = INF, `_reserve_one` falso, `pending = alive = spawned = 0`, orçamento inteiro, 0 reservas; (2) com o pool real, cada encontro nasce de pontos válidos, **limpa** (`killed = total`, `alive = pending = 0`, 0 reservas, `alive == enemies.size()` e `pending == reservas` a cada passo), ninguém nasce a ≤ 8 px do ponto rejeitado, e as pontes de saída de 01/04 não ficam travadas. Nenhum problema concreto encontrado; nada corrigido.

## 11. Falha intermitente de velocidade e órfãos

**`test_dungeon_enemy_speeds` (TriEye `dungeon_4` 153,1 vs 140,8): INCONCLUSIVO.** O log da execução falha foi sobrescrito; resta a linha reportada. Observações: 153,1 ≈ 1,196 × 128 (velocidade declarada ×2 do `LEGACY_SPEED_FACTOR`), muito próximo do multiplicador +20 % de um encantamento do Xamã (`EnemyBuffSpec.speed_multiplier = 1.2`), o que **sugere** buff ativo, mas não há Xamã nas cenas de dungeon e isso não foi demonstrado. `Engine.time_scale` só diminui a velocidade no código/testes (descartado como causa de +20 %). O recurso de recuperação não explica o excesso (desvio e rota usam o mesmo módulo de velocidade pedida). Reexecuções: 3/3 isolado e 1 execução com as 29 suítes anteriores na ordem (instrumentada) passaram; 3 suítes completas seguintes passaram (1 falha em 5 suítes completas observadas desta continuação, 0 em todas as anteriores). **Mudança feita:** a linha `SPEED` do teste agora registra buff, `time_scale`, ticks/s e recuperações por inimigo, para que uma nova ocorrência seja explicável; limite e asserção intocados. Não aumentei o limite nem repeti até ficar verde.

**Órfãos.** Comparação por suíte (relatórios gdUnit): RC11 = 224; a execução com 227 tinha `test_permanent_keys` +4 e `test_suspended_bridges` −1. Os +4 eram do meu teste do portão do chefe: ele instanciava **2** regiões, e cada `Region` instanciada em teste deixa 2 `AudioStreamPlayer2D` órfãos (mesmo padrão de `test_world_bridges` 59, `test_suspended_bridges` 33, `test_world_encounters` 2); uma região sozinha sem esses áudios não vaza (sonda: 0 órfãos). Corrigi reduzindo o teste a **1** região. A suíte final tem **224** órfãos (igual à RC11): `test_permanent_keys` ficou com 1 (+1) e `test_suspended_bridges` com 33 (−1, ruído pré-existente). Não é vazamento de produção comprovado nem foi tratado como tarefa nova.

## 12. Segunda carta de mana
`upg_arcane_2` existe no catálogo e foi exercitada em teste (4→5, sem duplicar, preservada ao reabrir); **não está colocada no mundo**: nenhuma recompensa nem pickup a concede, então o jogador ainda não obtém a 2ª coleta no mapa atual. O planejamento vigente (`upgrades-batch1-distribution.md`) define só **um** ponto de Expansão Arcana (`dungeon_2`, 1181/1163, `upg_arcane_1`; hoje a 1ª coleta é a recompensa de `r01_despertar`) e nenhuma recompensa posterior inequívoca; por isso a localização da 2ª carta fica como pendência de conteúdo. Não foram inventadas coordenadas nem novas cartas.
