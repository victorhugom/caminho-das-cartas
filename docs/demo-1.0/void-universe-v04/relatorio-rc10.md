# RC10 — Integração do Universo V04 (relatório técnico)

Branch `feature/void-universe-v04` (base RC9 `090fd335`). **Sem push, sem merge, nenhum baseline alterado.** Aprovação artística final: Mateos.
APK: `O-Misterio-das-Cartas-Demo1.0-RC10-UniversoV04.apk` — SHA-256 `00D691262E061F23F89E38E3EFDEF2839951FD649B6B389D250EE56900F541E7`, 62,6 MB (65 640 252 B), assinatura debug v2+v3 verificada.
Pacote de origem: `OMDC_Universo_V04.zip`, SHA-256 `5da03a18…c4e2e3` (conferido).

## 1. O que foi feito

| Item | Resultado |
|---|---|
| Fundo | Nebulosas pré-renderizadas, estrelas distantes, estrelas intermediárias e poeira cósmica; 4 texturas L8 do pacote (idênticas byte a byte), 1 shader leve (`environment/shaders/void_universe.gdshader`, `unshaded`, sem blend, só amostragens de textura) |
| Parallax | 4 camadas com velocidades independentes (×0,04 / ×0,10 / ×0,18 / ×0,32); cintilação discreta (±8 %) só no perfil Alto |
| Progressão cromática | Tint por região (tabela do pacote) interpolado ao longo de cada ponte (`smoothstep`); azul → roxo → vinho; Santuário turquesa; Secreta âmbar |
| Instância | **Uma** `VoidUniverse` (CanvasLayer −90) filha da raiz, persistente: sobrevive às trocas de região e à tela de carregamento. Sem autoload novo |
| Céu antigo | Liberado (não só escondido) nas 9 regiões. Lobby, dungeons e menus mantêm o céu antigo, intactos |
| Névoa | `universe_fog_scale = 0,35` nas regiões (o véu 1,0 manchava a nebulosa; mantém vinheta) |
| Perfis | Econômico / Equilibrado / Alto em Configurações (pausa → "Universo"). Padrão: Equilibrado no Android, Alto no desktop. Persistência em `user://universe.cfg`. As 4 texturas ficam carregadas nos 3 perfis |
| Depuração | Só em build debug aparecem "Céu anterior" e "Desligado", para comparar no mesmo APK. **Este APK é exportado em modo debug (`--export-debug`), então as duas opções aparecem nele**; um build de release não as exporia |
| Preservado | Splash azul, Pontes V03, UI Polish, Lobby, dungeons, menus, navegação e colisões (nada mudou) |

### Achado importante: salto de câmera na costura
A região nova põe o Maguinho 2 tiles à frente na mesma ponte (`ARRIVAL_BACK`) e cria a câmera num ponto provisório; o centro da câmera salta ~90–156 px nos quadros seguintes à troca. Sem tratamento, o parallax daria um **salto de ~100 px** em toda costura. O universo agora detecta teleportes de câmera (> 24 px/quadro, janela de 90 quadros após a troca de região) e os absorve em um deslocamento (`_shift`); a cor segura a posição pré-costura até a câmera real chegar. Isso foi o que a primeira rodada de medições revelou (maxstep ≈ 100–125 px, 15 de 16 travessias com salto) e o que a versão final elimina.

## 2. Continuidade — as 8 pontes nos dois sentidos (16 travessias, Maguinho real, janela real)
Runner: `tools/perf/run_universe_seams.ps1` (4 px/quadro até a costura e 90 quadros depois; mede cada quadro). Critérios de aprovação por travessia: troca ocorreu 1×; universo visível em todos os quadros (inclusive os de carregamento); nenhum quadro sem universo; nenhum CanvasLayer negativo extra (céu antigo); 1 instância; sem salto de `travel` (> 48 px) nem de cor (> 0,02); salto absorvido ≈ 0.

**Resultado: 16/16 aprovadas** (Godot 4.7.2, 60 fps, RTX 3060): `swap_sky_delta = 0,0`, `hidden_frames = 0`, `travel_jump_frames = 0`, `tint_jump_frames = 0`, 2 quadros de carregamento (universo visível neles). Maior passo de parallax por quadro 14–24 px = o deslize da própria câmera do jogo após a chegada (não do fundo; 0 acima do limite).

| Ponte | A→B | B→A |
|---|---|---|
| 01_02 | ok (passo máx 20,0) | ok (23,9) |
| 02_03 | ok (24,0) | ok (24,0) |
| 03_04 | ok (23,9) | ok (23,8) |
| 04_05 | ok (19,3) | ok (14,2) |
| 05_06 | ok (23,7) | ok (23,0) |
| 04_d | ok (21,9) | ok (14,6) |
| 04_s | ok (21,9) | ok (14,6) |
| d_x | ok (16,1) | ok (14,5) |

(Antes do ajuste: 16/16 reprovavam em `travel_jump`; a primeira versão também piscava 3 quadros por tratar o quadro sem cena como "saiu do mundo".)

Testes unitários `tests/test_void_universe.gd`: **24 casos, 0 falhas, 0 órfãos** (tabela de tints, interpolação nas pontes, defaults por plataforma, persistência, saneamento, singleton, camada −90, texturas carregadas nos 3 perfis, céu antigo ausente nas regiões e presente no Lobby, névoa, visibilidade e carregamento, absorção do salto de câmera, quadro sem cena, orçamento de textura ≤ 12 MiB).

## 3. Suíte e regressões
* gdUnit4 completa: **1031 casos, 0 falhas, 0 erros** (1007 antes + 24 novos). Exit 101 = avisos de órfãos de 12 suítes anteriores (a nova tem 0).
* Cenários visuais: os 23 com baseline falham no RC9 **e** no RC10 com **SSIM idêntico** (ex.: `lobby_idle` 0,6452, `hud_pause` 0,6450, `combat_attack` 0,8635 nos dois) → falhas de baseline preexistentes (baselines antigos); o universo não alterou nenhuma tela preservada. Os 5 cenários de região (`01`, `04`, `06`, `s`, fortaleza) rodam sem erro novo, **sem baseline** (diferença visual esperada: o céu mudou; aguarda sua aprovação; nada foi aprovado).
* Único aviso do motor nos cenários: `enemyXama.tscn:7 invalid UID` (preexistente).
* `world_bridge_gate_01` (Sprint 09E) já não percorre a geometria V03 (ponte reta antiga): o Maguinho termina na região 01. Preexistente, não afetado; registrado.
* `coverage.json`: 3 regras novas (shader, script, texturas → cenários de região + `lobby_idle`).

## 4. Desempenho
**PC (RTX 3060, Godot 4.7.2, 1152×648, vsync desligado, 8 s por cena): NÃO representativo do Galaxy Tab S9 FE.** Média de GPU de render (ms) — `tools/perf/run_universe_perf.ps1`:

| Cena | Céu anterior | Desligado | Econômico | Equilibrado | Alto |
|---|---|---|---|---|---|
| r01 | 0,146 | 0,145 | 0,127 | 0,108 | 0,102 |
| r04 | 0,225 | 0,103 | 0,221 | 0,206 | 0,283 |
| s | 0,346 | 0,288 | 0,277 | 0,281 | 0,283 |
| r06 | 0,333 | 0,334 | 0,326 | 0,313 | 0,298 |

Chamadas de desenho: 53–62 (céu anterior: 56–93). O universo custa ≤ ~0,06–0,18 ms a mais que "desligado" no desktop, dentro do ruído entre cenas, e menos que o céu anterior na maioria. Protótipo do pacote isolado: 0,07–0,11 ms (4.7.2) / 0,09–0,14 ms (4.8).
**Memória de textura:** 4 texturas L8 = 512² + 1024² + 512² + 512² ≈ 1,75 MiB base (+ mipmaps ≈ 2,3 MiB); pior caso RGBA8 = 7 MiB (limite de 12 MiB verificado em teste). O delta por cena medido no PC (`texture_mb`) é dominado pelo conteúdo da cena e não isola o universo: **delta real pendente de medição em aparelho**.
**Metas (60 FPS desejado, 30 estável, ≤ 1,5 ms GPU, ≤ 12 MB) = objetivos de validação. Desempenho NÃO está aprovado no Android: nada foi medido no Tab S9 FE.**

## 5. Compatibilidade de versão
O protótipo do pacote foi aberto no Godot 4.8 (headless); o projeto/exportação usam **4.7.2**. O protótipo e a integração rodam sem erros em 4.7.2 e 4.8 (`gl_compatibility`). O editor Steam do PC passou para 4.8; as validações e o APK usam o 4.7.2 portátil (`OMDC_GODOT`). Shader: mesma matemática do pacote; coordenadas por `UV × rect_size` (pixels de design) em vez de `SCREEN_PIXEL_SIZE`, para independer do zoom e da resolução.

## 6. Build
`tools\android\export_apk.ps1` (mesmo procedimento do RC9). Verificado: `apksigner verify` OK (v2, v3); no pacote estão `void_universe.gdc`, `void_universe.gdshader`, os 4 `.ctex` e `settings_panel.gdc`; gdUnit4/godot_mcp/tests fora do pacote. Diferença vs RC9: −19,2 MB (splash roxo antigo) +1,5 MB (splash azul) +~0,2 MB (universo). RC9 preservado (`…RC9-PontesV03.apk`, SHA-256 `28659FD1…EC52`). Registro: `D:\Dev\Gamedev\_tools\omdc-export\RC10_BUILD_RECORD.txt`; cópia em `builds\android\`.

## 7. Evidências (`docs/demo-1.0/void-universe-v04/rc10-capturas/` + `_tools\omdc-universo-v04\out\rc10\`)
Despertar, Travessia, Santuário, Arena do Monstro, Fortaleza (`c_near_the_stairs`), sequência de travessia 01→02 e 04→S (antes/depois da costura), mapa completo (9 regiões afastadas), comparação dos 3 perfis sobre a ponte 04→S. Vídeo da travessia 01↔02 nos dois sentidos: `_tools\omdc-universo-v04\out\rc10\travessia_pontes_01_02_ambos_sentidos.mp4` (5 MB, fora do repositório).
Limitação visual: Econômico/Equilibrado/Alto diferem sutilmente (estrelas próximas e poeira); a diferença é mais clara em movimento e em tela cheia.

## 8. Pendências para o aparelho (Galaxy Tab S9 FE) — NÃO executadas
1. FPS mediano/p95, tempo de GPU, memória, picos nas costuras, nos 3 perfis, no mesmo APK (compare com "Céu anterior (depuração)" e "Desligado" do build debug).
2. Precisão do shader no renderizador real (mediump/highp), banding de L8 em telas OLED, cintilação.
3. Maguinho real atravessando as pontes com toque (nas simulações foi por posição).
4. Padrão Equilibrado no Android e persistência da escolha após reiniciar.
5. Aprovação artística (cor, densidade, névoa 0,35) e dos baselines de região.
6. Chave rclone usa client_id compartilhado que deixará de funcionar em 2026: configurar OAuth próprio.
