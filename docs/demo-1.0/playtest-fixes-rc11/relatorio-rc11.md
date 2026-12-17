# RC11 — Correções do playtest Android (IA, chaves, mana)

Handoff: `OMDC_Correcoes_Playtest_Android_IA_Chaves_Mana_V01_1.md` (16/12/2026). Sem push, sem merge. Baselines intactos.

## 1. Base usada
- Checkout local `D:\Dev\Gamedev\O Mistério das Cartas\O Mistério das Cartas (GIT)\aprendendoGodot`, Godot 4.7.2 (portátil; mesmo do export).
- Branch `feature/playtest-fixes-rc11`, criada de `feature/void-universe-v04` @ `0e765156` (RC10, commits locais não publicados).
- Commits RC11 (locais): `11de3f08` IA · `57c36d96` chaves · `882c477b` mana/carta · `8c451406` HUD · `e8fdc4f3` diagnóstico + contrato.
- Árvore limpa ao final. Trabalho de outras frentes preservado (nada de rebase/reset).

## 2. Causas, arquivos e comportamento por item

### 2.1 Inimigos presos em props
- **Causa (medida):** `Region._bake_navigation` montava a malha só do chão (menos as bases das entradas de dungeon). Props com colisão (`world_art.json` → `StaticBody2D` layer 8), barreiras da arte e os colisores de tile (o TileSet `Ground` tem 3 camadas físicas; só a 0 era lida) ficavam DENTRO da malha. O caminho atravessava o prop, o inimigo encostava de frente, o deslize numa face plana dá velocidade ~0 e ele ficava parado "tentando andar".
- **Correção (`world/region.gd`):** a malha agora desconta, por tile de 32 px (recorte + decomposição convexa, sem fechar passagens estreitas), todos os corpos que o inimigo de verdade colide (máscara `6159`), crescidos de `NAV_BODY_MARGIN = 14` px (meia largura do corpo ≈ 9 + folga). Índice espacial por célula.
- **Último recurso (`enemies/components/enemy_unstick.gd`, ligado em `EnemyEye`/`EnemyTriEye`):** compara o movimento pedido com o deslocamento real numa janela de 0,8 s; se não anda, faz um desvio lateral de duração crescente (0,6→1,8 s), lado estável (só troca depois de 3 falhas encadeadas). Não age em pausa intencional (ataque, stun: não chama `step`), não teleporta, não desliga colisão, não aumenta velocidade.
- Velocidades, ataques, percepção, padrões, spawn e regras de término: inalterados. A consulta de caminho continua a 10 Hz por inimigo (TrackingTimer, ≤ `max_alive`); nenhum recálculo por quadro foi adicionado.
- **Antes/depois (`tools/diag/run_enemy_stuck.ps1`, `melee_t1`, mesmas 168 posições: cada prop bloqueante × eixo × 3 distâncias, headless 60 fps):**

| | casos testáveis | chegam ao jogador | caminhos atravessando o prop | com janela "preso" |
|---|---|---|---|---|
| antes (RC10) | 121 | 38 | 116 | 83 |
| depois | 94 | 94 | 0 | 0 |

  (74 posições do conjunto original ficaram fora da malha porque estavam dentro de paredes/margens: corretamente não caminháveis.)
- **Obstáculo que a malha NÃO conhece** (parede dinâmica de 90 px na reta): sem `EnemyUnstick` 1/42 chega, 41 presos; com ele 36/42 chegam, 8 com janela de travamento (recuperação em andamento).
- **Conectividade (`tools/diag/run_nav_reach.ps1`):** 0 ilhas e os mesmos 14 pontos "fora" antes e depois (nós de ponte ainda em (0,0) no instante da medição: artefato do teste, idêntico ao RC10). 16/16 travessias de ponte OK.
- **Custo de montagem de região (desktop, 2 execuções):** +2 a +10 ms por região (r01 423→431 ms, r02 100→104, r03 130→135, r04 125→130, r05 166→171, r06 112→120 ms), uma vez por carregamento.
- **Limite:** o `eye` (atirador) para para mirar quando vê o jogador por projeto; "chegar" não é a métrica dele. Medido no `melee_t1` (TriEye), que usa o mesmo caminho de navegação.

### 2.2 Chaves permanentes
- **Causa:** a chave era escopo de run (`RunState.items` + `is_spot_collected`), apagada a cada nova run (decisão do M4.0b).
- **Correção:** `PlayerProfile.keys` (id estável = `item_id` do spot, ex.: `maingoldkey1`), gravado na hora pelo `ProfileStore` atômico (tmp → verifica → .bak → troca). `Globals.start_new_run()` reconstrói o inventário da run a partir do perfil ANTES de portas/HUD (`restore_keys`, idempotente). `PickupResolver`: chave já adquirida → `ALREADY_UNLOCKED` (some do mundo, sem recompensa duplicada). Usar a chave numa porta não remove a aquisição. Cada porta continua exigindo `required_quantity` chaves DISTINTAS (uma chave nunca substitui outra, a mesma chave coletada duas vezes não soma). Só nova campanha (`reset_campaign_state`) zera. `PickableGoldKey.spot_id()` cai no `run_key()` se o designer não pôs `item_id`.
- Falha de disco ao gravar: a chave vale na run e no perfil em memória; o próximo save bem-sucedido a persiste (aviso no log).
- **Migração:** campo opcional `keys` (versão do perfil continua 1). Saves antigos carregam sem chaves e preservam todo o resto. **Limite documentado:** nenhum save anterior registrava chaves em disco (o `inventory_data.tres` legado nunca é lido; só é copiado para `legacy_backup`), então não há evidência segura para recuperar posse antiga; nada foi inventado. Quem já tinha chaves em uma run em andamento as recoleta uma vez.
- Impacto no portão do chefe (`05_06`, 5 chaves = 1 inicial + 1 por dungeon): passa a refletir as chaves permanentes; as demais condições (encontro limpo etc.) continuam valendo.

### 2.3 Mana 3→4
- **Causa:** a recompensa da região 01 (`r01_despertar`) era um ORBE (`MANA_ORB`: +3 de saldo, nunca capacidade); a Expansão Arcana (`upg_arcane_1`) estava na região 02 como carta de reserva que só aplicava depois de segurar a tecla por 0,5 s. Por isso a primeira "melhoria" deixava 3 unidades.
- **Correção:** `UpgradeCatalog.applies_on_collect(ARCANE)` + `UpgradeActivation.collect` (encontrar + ativar numa transação; save falhou ⇒ nada concedido). Usado por `EncounterRewards._grant_upgrade` e por `Player.collect_pickup`. Dados via `tools\edit-encounter.ps1` (nunca texto): `r01_despertar` → `UPGRADE upg_arcane_1`; `r02_primeiro_contato` → `MANA_ORB` (orbe alternativo; a linha do tempo final de capacidade não muda).
- Comportamento: capacidade 3→4 na hora, 4ª esfera vazia na HUD (regenera 0,5/s), saldo preservado (cheio não recusa, não restaura), teto 10 (9→10 ganha 1; em 10 não ganha nem mostra esfera inexistente), uma concessão por coleta (reentrada/callback repetido não duplica), não ocupa slot nem entra na reserva de combate. Mensagem "Capacidade de mana +1".
- **Decisão do Mateos (16/12/2026, supera o handoff original de "capacidade só por run" e qualquer instrução de reset por run):** a capacidade de mana é **permanente por perfil** e representa evolução do personagem. Perfil novo = 3; cada carta de Expansão Arcana válida = +1 até 10; morte, nova run, menu, troca de área e fechar/reabrir preservam; só perfil novo/apagamento explícito volta a 3. É exatamente o que a RC11 já implementava (derivado de `profile.consumed` por `PlayerStats.derive`); nenhuma reversão foi necessária. Ver §8.

### 2.4 Carta de mana
- `CardDropView.attach(parent, pos, mana_symbol)`: o drop mostra o verso aprovado (mesma moldura/escala/efeitos) com o símbolo de mana (o orbe aprovado `mana_estatico.png`, reduzido) sobre a carta; só a recompensa que aplica capacidade o usa (`RegionPedestal._is_mana_upgrade_reward`). Ao coletar, o fluxo existente de descoberta (`CardDiscoveryOverlay`) anuncia a carta e o pedestal mostra "Capacidade de mana +1". As esferas continuam sendo a representação na HUD. Nenhum asset novo ou alterado.
- Não verifiquei visualmente o drop da carta na cena (só o teste de estrutura): pendente de olho humano.
- Outros pontos que concedem o mesmo upgrade: `PickableCard` com `single_use_id=ARCANE` (mesmo caminho, coberto por teste) e `EncounterRewards` (coberto).

### 2.5 Contador de chaves
- Saiu da barra inferior; fica no canto superior esquerdo, logo abaixo da vida (acompanha a 2ª linha de corações). Instância única (`KeyBox`), ancorada como a vida (a área segura do celular move os dois). Layout aprovado de mão/mana/munição/controles intocado. Evidência: `evidence/hud_phone_20x9.png`, `evidence/hud_tablet_16x10.png`. O contador deriva do inventário da run, que vem do perfil.
- Texto/ícone um pouco pequenos (20 unidades de desenho de altura, a mesma escala do contador antigo); ajuste fino é decisão visual do Mateos.

## 3. Testes
- Novos: `test_enemy_navigation` (7), `test_permanent_keys` (14), `test_mana_capacity_card` (10, inclui o fluxo integrado: 1ª carta → 4 esferas → chave → morte → nova run → chave e acesso → reabrir o app), `test_key_counter_hud` (3: phone 16:9/20:9/pequeno e tablet 16:10/4:3, 1–6 grupos de vida, HUD real única).
- Atualizados por mudança de contrato intencional: `test_pickups` e `test_collection` (chave agora permanente), `test_upgrade_player` (Arcana aplica na coleta; o fluxo de segurar a tecla passou a ser exercitado com Vitalidade), `test_hud_refine_p1` (posição da chave).
- **Suíte completa: 1064 casos, 0 falhas, 0 erros** (saída 101 = 224 órfãos, mesmo padrão de antes; a linha de base do RC10 era 1031).
- Cenários visuais mapeados (13: regiões 01–06, nav fachada, framing Fortaleza, encontros r01/r04, corrida melee, ponte, chefe): todos rodam sem erro de motor, estado esperado OK; `NO-BASELINE` é a situação pré-existente (não aprovei nem alterei baseline). `touch_hud_20x9/16x10` e `hud_leque_states` rodaram sem erro.
- Travessias: `UNIVERSE_SEAMS_DONE crossings=16 failed=0`.

## 4. Navegação/perf — dispositivo e método
- Método: headless 60 fps no PC (RTX 3060), região real instanciada, medição por script, antes (`0e765156`) × depois. **Nenhuma medição de frame time em Android: não havia aparelho conectado (`adb devices` vazio).** Frame time/picos dos inimigos no Tab S9 FE e playtest físico ficam PENDENTES. Custo esperado: `EnemyUnstick.step` é O(1) por quadro por inimigo; a malha tem menos polígonos que antes em regiões com muitos props (menos área caminhável), a consulta de caminho não mudou de frequência.
- Não distribuí/escalonei o TrackingTimer: inimigos nascem espaçados e `max_alive` é pequeno; fazê-lo mudaria o determinismo dos cenários. Registrado como possível melhoria se a medição em aparelho mostrar picos.

## 5. APK
- `O-Misterio-das-Cartas-Demo1.0-RC11-CorrecoesPlaytest.apk` — 65.648.627 bytes (62,6 MB) — SHA-256 `4B777D098981E58101B8C7D2CECE7A49B46D4AEDBAE1093E3DA9EC6547BA7A35`.
- `D:\Dev\Gamedev\_tools\omdc-export\` e cópia em `D:\Dev\Gamedev\O Mistério das Cartas\builds\android\`.
- Mesmo pacote/identidade e mesmo certificado (SHA-256 e6dced4e…4839, igual ao RC10) ⇒ instala por cima sem apagar o save. `apksigner verify` OK. Scripts novos presentes; sem gdUnit4/godot_mcp/tests no pacote. Exportado com o Godot 4.7.2 portátil.
- RC10 e RC9 preservados. Não enviado ao Drive.

## 6. Pendências reais
1. Playtest físico no Tab S9 FE: IA (inimigos contornando troncos/pedras/ruínas/cantos), chaves entre runs e fechar/reabrir o app, 4ª esfera, HUD.
2. Medição de frame time/picos em Android antes × depois.
3. Olhar o drop da carta de mana no jogo (símbolo, escala) e o tamanho do contador de chaves.
4. ~~Decisão de design da mana~~ — resolvida: permanente por perfil (§8).
5. Verificar o gate/portão do chefe com chaves permanentes numa jogada real.
6. Efeito colateral de ferramenta: duas execuções headless de diagnóstico (`nav_audit.gd`, primeira versão de `nav_reach.gd`) rodaram com `user://` real do jogo (só leitura/cópia idempotente do backup legado; nada salvo). Os scripts finais usam o user:// isolado.

## 8. Continuação RC11.1 (mana permanente, evidências de IA, APK sucessora)

- **O que já estava correto:** capacidade permanente, carta aplicada na coleta, chaves permanentes, HUD, malha e `EnemyUnstick`. Nenhuma reversão.
- **O que mudou:** (a) `UpgradeCatalog.ARCANE_2` (`upg_arcane_2`, "Expansão Arcana II", +1 mana) e registro em `ProfileCatalog.SINGLE_USE_IDS`: não existia segunda carta de capacidade, então 4→5 era impossível por um caminho real; cada id concede uma vez e ids distintos somam (teto 10 = `BONUS_CAP`). Ainda **não colocada no mundo** (nenhum encontro/pickup a concede). Testes de catálogo (`test_upgrades`, `test_upgrade_activation`) atualizados de 3 para 4 cartas (+2 de mana ao consumir todas). (b) testes novos: 4→5 com cartas distintas sem duplicar e sobrevivendo a reabrir; save RC11 com capacidade 4 carrega com 4 (sem zerar nem dobrar; o save RC11 já tinha `consumed=[upg_arcane_1]`, então não houve migração); portão do chefe `05_06` abre com 5 chaves vindas do perfil numa nova run após morte e 4 chaves não abrem. (c) diagnósticos e evidências: `navegacao-evidencia.md`.
- **Fluxo integrado de aceitação (cobertura):** 1 perfil novo=3 (`test_a_new_run_starts_with_three_spheres`) · 2 1ª carta→4, saldo mantido, HUD 4 esferas · 3–5 chave+morte+nova run+reabrir (`test_integrated_flow_...`) · 6 mesma aquisição não duplica (`test_the_same_collection_never_grants_twice`, `test_the_encounter_reward_...`) · 7 outra carta→5 e teto 10 · 8 save RC11 com 4 · 9 porta com 2 chaves + portão do chefe. Execução real do portão do chefe com a cena/jogada completa continua para o playtest.
- **APK:** o código de jogo mudou (catálogo), então foi exportada APK sucessora (§9); a RC11 foi preservada.

## 9. Testes da continuação e APK para o playtest

- Suíte completa após as mudanças: **1067 casos, 0 erros, 0 falhas, 227 órfãos, saída 101** (101 = órfãos de teste, mesmo padrão da linha de base; +3 órfãos vs. 224 vêm dos testes novos de região/jogador e não afetam o jogo). Uma execução intermediária teve 1 falha em `test_dungeon_enemy_speeds` (TriEye de `dungeon_4`, pico sustentado 153,1 vs 140,8 permitido); o teste mede passos por quadro em física real e passou 3/3 isoladamente e na suíte completa seguinte — tratado como oscilação sensível a carga, **não** explicado por mudança de código (velocidade do desvio = velocidade pedida), mas registrado.
- Suítes afetadas isoladas: `test_mana_capacity_card` 12/12, `test_permanent_keys` 14/14 (inclui o do portão), `test_upgrade_player` 12/12, `test_upgrades` + `test_upgrade_activation` 23/23.
- Cenários visuais/HUD: não reexecutados (a RC11.1 não toca layout, HUD nem região; só catálogo de dados + testes + ferramentas de diagnóstico). Baselines intactos.
- **APK escolhida para o playtest:** `O-Misterio-das-Cartas-Demo1.0-RC11.1-ManaPermanente.apk`, 65.648.627 bytes (62,6 MB), SHA-256 `12442E9BD0B88D72C1634C5FC79DA54E2244D34C4FE2978CBF264A72A7A68603`, em `D:\Dev\Gamedev\_tools\omdc-export\` e cópia em `D:\Dev\Gamedev\O Mistério das Cartas\builds\android\`. Mesmo pacote, version code e certificado (e6dced4e…4839) ⇒ instala por cima e mantém o save. O conteúdo difere da RC11 (`upgrade_catalog.gdc` e cenas exportadas); sem gdUnit/tests/godot_mcp no pacote. A RC11 continua disponível.
- **Disponibilização:** apenas local; **não** foi enviada ao Drive nem a qualquer download.

## 10. Roteiro curto de playtest no Android (Tab S9 FE)
1. **Props:** em cada região, afastar-se e deixar melee/eye vir por trás de troncos, pedras, braseiros e ruínas; nenhum inimigo deve ficar parado batendo no prop. Anotar região e prop se acontecer.
2. **Chaves:** pegar a chave inicial, morrer, iniciar nova run: a chave volta e não reaparece no mundo; fechar e reabrir o app: continua. Contador no canto superior esquerdo, abaixo da vida, legível.
3. **Portão do chefe (05→06):** com as 5 chaves (1 inicial + 1 por dungeon) abrir o portão numa run nova, sem recolher de novo; com 4 não abre.
4. **Mana:** perfil novo = 3 esferas; carta da região 01 = 4ª esfera (vazia), sem segurar tecla, sem ocupar a mão; morrer, nova run e reabrir o app mantêm 4. Conferir o drop com o símbolo de mana.
5. **Desempenho:** combate numa região cheia e travessia de ponte; anotar travadas (medição de frame time em aparelho continua pendente).

## 11. RC11.2 (16/12/2026): travamentos restantes, eye, spawns, falha intermitente
Detalhes e números em `navegacao-evidencia.md` §8–12. Resumo:
- `EnemyUnstick` agora planeja e segue uma **rota física local** (corpo/máscara reais, orçamento por quadro) ao travar; os 2 casos persistentes passaram a chegar em 4,0 s e 3,1 s; conjunto com parede 94/94; sem parede 94/94 com 0 rotas e 0 janelas "preso".
- Eye com parede que bloqueia a visão: contorna, pára para mirar (0 movimento em ataque), retoma. Chefe/Xamã não usam o componente.
- 3 spawns rejeitados: não reservam vaga; encontros r01/r04/r06_prova terminam com contabilidade fechada.
- Falha de velocidade: inconclusiva (diagnóstico acrescentado). Órfãos: 224 (igual à RC11); o +3 anterior era do meu teste com 2 regiões.
- Mana: 2ª carta (`upg_arcane_2`) só em catálogo/testes; sem ponto definido no planejamento.
- Suíte: **1074 casos, 0 erros, 0 falhas, 224 órfãos, saída 101** (só órfãos). Cenários `enemy_melee_race`, `world_encounter_r01`, `world_encounter_r04_waves`, `boss_fight_region_06`, `world_region_05_corrupcao`: rodam sem erro de motor; `NO-BASELINE` pré-existente (nenhum baseline alterado).
- **APK:** `O-Misterio-das-Cartas-Demo1.0-RC11.2-RotaLocal.apk`, 65.652.723 bytes, SHA-256 `9ECC969516EE68E98217A7A5C03BB203AE6D36935E60B2356CCFBC393464BB97`; `D:\Dev\Gamedev\_tools\omdc-export\` (cópia em `builds\android\`); mesmo pacote/versionCode/certificado; enviada ao Drive do usuário (pasta raiz das APKs, rclone) e conferida por download (tamanho e SHA-256 idênticos). Sem link público criado.
- Pendente: playtest e frame time no Tab S9 FE; coordenada/conteúdo da 2ª carta de mana; decisão sobre props bloquearem a visão do eye (backlog).
