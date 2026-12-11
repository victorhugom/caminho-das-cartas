# Estabilização Técnica V0.4 — relatório

Branch `feature/stabilization-v04` (a partir de `feature/technical-consolidation-v03`). Sem push, sem merge. Alterações de terceiros no working tree
(`xama_sprite_frames.tres`, `levels/lobby.tscn`, `project.godot`) preservadas e não commitadas. Testes sempre isolados.
Histórico de commits: `evidence/commit_history.txt` (17 commits desde o início da V0.3).

## Achado crítico novo (não estava na lista): nenhuma região carregava em build exportada
`world/layouts/*.txt` (plantas das 9 regiões) não são recursos Godot; o preset `all_resources` não os exporta. Provas: o PCK do `check_export`
tinha 0 dos 9 layouts (`check_export_pck.mjs` agora lista `MISSING`) e o APK experimental logou `Region '01_despertar': sem entrada no WorldMap ou
sem planta` em todas as regiões. Em editor/testbed tudo funcionava, por isso passou despercebido. **Corrigido**: `include_filter = world/layouts/*.txt`
(`apply_export_filters.ps1` mescla includes obrigatórios; presets locais atualizados), o verificador do pacote falha se faltar dado de runtime, e
`check_export.ps1 -Boot` roda `world_smoke` (lê as 9 plantas de dentro do pacote: `WORLD_SMOKE_OK 9`). O APK V0.1 e qualquer build anterior à V0.4
**não** contêm as plantas. (A V0.1 provavelmente já era anterior às regiões; não verificado.)

## 2. Shaders no Android — ver `shader-diagnosis.md`
Causa identificada: limitação do SwiftShader/motor (renderer Compatibility 4.7.2), reproduzida num projeto vazio; GPU do host: 0 erros. Nenhum shader do jogo
(CRT/Stars incluídos) é responsável; nenhuma variante simplificada foi criada. **Hardware físico: não verificado** (sem aparelho).

## 3. Navegação (572 erros de aresta)
Origem: lobby, 153 células pintadas em `Grass` e `Floor`, ambas com navegação → 2 polígonos idênticos por célula. Regiões 01–06: nunca tiveram o aviso.
Correção: `TileNav.dedupe` (`world/tile_nav.gd`) desliga a camada de baixo e assa o resto num polígono único com vértices compartilhados (mesma técnica de
`Region._bake_navigation`). Resultado: **0 erros de aresta**, área andável idêntica. Validação (`tools/diag/nav_audit.gd`): lobby e regiões 01–06 com 41/41 caminhos
no maior componente conexo (região 03: 40/41, o alvo cai numa célula removida pela fachada de dungeon, por desenho); `off_mesh` em 02–05 = células sob fachadas.
Testes novos: `test_tile_nav.gd` (4). Contorno de obstáculos/pontes/combate: cobertos pela suíte (inalterados; as regiões não foram tocadas).

## 4. Decoração × corrupção
`EnvironmentProfile.natural_density` (≥0) separa a vegetação natural (`roots`, `plant`, `tree`) da corrupção; manifestações corrompidas seguem em
`decor_density × corruption`. `-1` = legado. Região 01 (`01_despertar`, `01_ilha`): `roots`+`plant`, 40 decorações (`evidence/region01_natural_decor_after.png`).
**Regiões 02–06 idênticas bit a bit** (contagem e assinatura de posições antes/depois: `evidence/decor_counts_*.txt`). Geração procedural intacta
(mesma semente, mesmo espaçamento). Pendência de design: definir `natural_density` para 02–06 (hoje legado) — decisão da direção.

## 5. Lobby — `evidence/lobby_zoom/` (11 comparativos zoom 2.0 atual × 2.5 commitado). Zoom NÃO alterado. A alteração do working tree (remover
`camera_zoom = 2.5`) continua de terceiros e não commitada; aguarda decisão da direção artística.

## 6. Candidatos órfãos — `orphan-classification.md/.csv`: produção 66 (1,8 MB), testes 7 (0,76 MB), reservado 3054 (kenney/Card Decks, 2,5 MB),
possivelmente obsoleto 12 (0,10 MB: 5 sprites `xama/tiers`, `gui/deck/BG.png`, 6 sprites antigos de projétil). **Nada excluído.**

## 7. Validação
| Item | Resultado |
|---|---|
| Suíte completa isolada | 853 casos, 0 falhas, 0 erros (88/88 suítes) |
| `check.ps1` | OK |
| Exportação (`check_export.ps1 -Boot`) | PASS: nada de desenvolvimento no pacote; boot sem erros; 6 cartas; 9 plantas de região (WORLD_SMOKE_OK 9) |
| Cenários visuais (113) | 22 FAIL (os mesmos 22 da V0.3, classificados em `docs/consolidation-v03/visual-classification.md`), 22 expectativas ok, 68 sem baseline, 1 PASS. Nenhuma falha nova; baselines intocados |
| Desktop (3 repetições, janela fora da tela) | quadro idle 0,73–0,88 ms (antes 0,79–0,97), combate 1,20 ms (1,32), p99 ≤ 3,35 ms, pico 726 MB (725). Sem regressão. 1ª repetição após editar o projeto tem carga de região ~2 s (cache de import frio); 2ª/3ª = 504 ms, igual ao antes |
| Android (emulador x86_64, **GPU do PC**, 3 vCPU) | jogo roda: menu, "Novo jogo", lobby com joystick/esquiva, 0 erros do motor (`evidence/android_v04_emulator_hostgpu_*.png`). Sonda: lobby/regiões ≈ 7,5–8 fps (≈130 ms/quadro; p99 ≤ 217 ms), 64–102 draw calls, 170–460 nós, memória estática 73–83 MB, vídeo 155 MB, física 0,5–1,1 ms, navegação ≤ 0,8 ms; carga de região ≈ 1,0–1,3 s; carga fria do lobby 34 s |

**Leitura honesta do Android:** os números são de EMULAÇÃO (GPU de PC via gfxstream, 3 vCPU), **não** representam celular. Uma cena vazia roda a ≈ 24 ms/quadro
no mesmo emulador, então a emulação já pesa muito; física e navegação (≤ 1,1 ms) não são o gargalo; o custo está no caminho de renderização/transferência do
emulador. Não há conclusão de FPS/p95/p99 em hardware físico — **medição em aparelho real é pendência bloqueante para declarar a estabilidade no Android**.
Em SwiftShader o jogo não desenha nada (limitação do emulador).

## APK de playtest
`O-Misterio-das-Cartas-Android-Playtest-v0.4.apk` (arm64, 82 MB; versão 0.4-playtest, code 2) gerado com o preset corrigido; variante x86_64 só para emulador.
**Não foi testado em aparelho físico** (arm64 não roda no emulador x86_64); a variante x86_64 equivalente foi verificada no emulador (GPU do host). Critérios atendidos:
suíte verde, exportação validada com planta das regiões, causa do erro de shader identificada, nav sem erros. Critério NÃO atendido: desempenho em hardware físico —
por isso o APK é entregue como **candidato a playtest, sem declarar a etapa aprovada**. O APK V0.1 foi preservado.

## Pendências e limitações
1. Medir FPS/p95/p99/memória em aparelho físico (e ler `GL_MAX_FRAGMENT_UNIFORM_VECTORS` dele).
2. A queda reportada no Android continua sem causa comprovada; o achado das plantas ausentes é uma causa plausível para "região não carrega" em builds antigos, mas não foi confirmado como a queda relatada.
3. Decisão da direção: zoom do lobby (2.0 × 2.5); `natural_density` das regiões 02–06; exclusão dos 12 candidatos "possivelmente obsoletos".
4. 22 cenários visuais seguem FAIL por mudanças intencionais/estado (HUD de mana, enquadramento do lobby) até aprovação de baselines.
5. Suíte completa e cenários rodados antes das últimas mudanças só de ferramentas/exportação (nenhum código de jogo mudou depois).

---
# Encerramento técnico V0.4 (adendo)

| Item da diretriz | Resultado |
|---|---|
| Smoke test da versão desktop exportada entrando nas regiões | **FEITO.** `world/region_smoke.tscn` roda dentro do PCK exportado: entra nas 9 regiões pela cena real, confirma planta carregada, terreno e jogador → `REGION_SMOKE_OK 9` (`evidence/region_smoke_positive.txt`). Teste negativo: sem o filtro de layouts, `check_export` falha (`MISSING 9`, `evidence/region_smoke_negative_without_layouts.txt`). `WORLD_SMOKE_OK 9` e `REGION_SMOKE_OK 9` são requisitos obrigatórios de `check_export.ps1 -Boot`. |
| Suíte isolada no estado final da branch | **NÃO EXECUTADA no estado final.** A última execução completa (853 casos, 0 falhas) foi antes do smoke de regiões, dos docs e das ferramentas; nesta rodada o sistema encerrou a execução por memória insuficiente. Nenhum código de jogo mudou depois dela (só `world/region_smoke.*`, `tools/*`, docs). Precisa ser reexecutada. |
| APK V0.4 | Preservada, hash `c76e775e…01b5`. **Upload ao Drive impossível** (conector recusa por tamanho, testado nesta rodada). Pasta local: `D:\Dev\Gamedev\_tools\omdc-delivery-v04\apk\` (APK + `SHA256SUMS.txt` + 2 APKs de diagnóstico ARM64). Sem recompilação da V0.4. |
| Roteiro Android físico | `android-device-diagnostics.md` + `tools/android/device_capture.ps1` (autoteste no emulador: 430 quadros, memória, erros) + sondas `-Device`. Causa da queda da V0.1: **indeterminada**. |
| Lobby | zoom inalterado; `evidence/lobby_zoom/` (2.0 × 2.5). |
| Ambientação | `natural_density` independente de `corruption`; demais regiões intocadas. |
| 12 recursos possivelmente obsoletos | `obsolete-candidates-manifest.md` (tabela individual). Achado: 6 deles (burst/heavy) são arte V2.2 aprovada ainda não integrada → recomendo "reservado". Nada excluído. |
| Áudio de boot | **Resolvido e verificado** (`audio-boot-verification.md`). |
| Baselines | não tocados; `visual-divergences/` com 22 comparativos baseline × atual × diff. |
| Outros achados | INSTALL da V0.1 trazia comando ADB que falha; corrigido. A medição Android da região 01 no emulador era inválida (documentado em `performance-results.md`). |

## Validação final (2026-12-11)
Suíte completa em 11 lotes isolados: **853 casos, 0 erros, 0 falhas** (`evidence/suite_final_batches.md`). `check_export -Boot`: `WORLD_SMOKE_OK 9` e `REGION_SMOKE_OK 9`. A APK V0.4 preservada contém as 9 plantas. Os 6 assets burst/heavy foram reclassificados como RESERVADOS; os outros 6 candidatos seguem sem exclusão. Zoom do lobby, densidade, baselines e balanceamento não foram tocados. Limitações inalteradas: sem aparelho Android físico (FPS/memória/GPU real não verificados), causa da queda da V0.1 indeterminada, 22 divergências visuais com baselines intactos. Etapa tecnicamente encerrada; aprovação depende do playtest.
