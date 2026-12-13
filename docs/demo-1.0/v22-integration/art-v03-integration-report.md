# Integração artística V03 + props V02/V03 — relatório (atualizado 2026-12-12)

Branch `feature/art-v03-integration` (base `a41d754f`). Commits locais: `37b2af01`, `5aa8d8aa`, `46ac9121` (props V02/V03 +
etapa 3), `3d43a02d` (portal, tela final, consolidação de testes) e o commit de documentação deste relatório.
Nada foi enviado (`push`) nem mesclado. **Baselines e goldens: nenhum alterado**, exceto a linha autorizada
`life.orbit_key = "vida"` no golden das cartas originais.
**Este material é uma CANDIDATA DE PLAYTEST, não uma release aprovada.**

## 1. Estado inicial e preservação
Worktree com ~380 entradas de outras frentes (áudio, menu, `project.godot`, `levels/lobby.tscn`, `.import`, `.uid`).
Todas preservadas: os commits usam só caminhos explícitos.

## 2. Pacotes aplicados
| Pacote | SHA-256 | Pendentes | Trocados | Reaplicação |
|---|---|---|---|---|
| Artes complementares V03 (cartas/VFX/UI) | conferido | 125 arquivos importados sem sobrescrever | — | — |
| Props V02 (corrupção + pedestal) | `402a9b0d…170f` | 104 | 104 | 104 já aplicados, 0 pendentes |
| Props antigos V03 | `91898080…247a` | 70 (40 dependências OK) | 70 | 70 já aplicados, 0 pendentes |

Backups/recibos: `D:\Dev\Gamedev\_tools\omdc-v03-props\backups\`. Sem conflitos. As 36 cópias regionais das árvores seguem a V03.

## 3. Estado por item (implementado / testado / pendente)
| Item | Implementado | Testado | Pendente |
|---|---|---|---|
| Props V02 + V03 (174 caminhos) | sim | aplicador (hash), cenários em janela real, sem erro de motor | aprovação artística |
| Corrupção V02 | sim (provisória) | capturas das 6 regiões | aprovação artística |
| **Pedestais V03** | **sim — via `world/region_pedestal.gd` da V02, que já usa `assets/world/pedestais/*` e `pickups_v03/mana_estatico`** (correção: relatórios anteriores diziam "não ligados") | `test_card_drops`, `polish_card_drops` | aprovação artística; `mana_idle` animado não ligado ao pedestal |
| Cura (aura) | sim (`anim_fx.gd`, `heal_effect.gd`) | `test_art_v03`, cenário `art_heal_aura` (aura visível, vida 3→6) | aprovação artística |
| Telegrafia do meteoro | sim (só raio 32; Brasa mantém anel procedural) | `test_art_v03`, `ability_fire_meteor` | aprovação artística |
| Portal V03 (saída da demo) | sim (`boss_encounter.gd`; nunca liga regiões, que seguem por pontes) | `test_art_v03`, cenário `art_portal_end` | aprovação artística |
| Tela final | sim (`gui/demo_end.gd`, arte 3× exata) | cenário `art_portal_end` | aprovação artística |
| Ultimate | atual mantida; candidata importada, **não ligada** | comparação visual em `ultimate_comparacao.png` | **decisão da direção** |
| Faces/orbitais Vidinha, Brasa, Lança d'Água, upgrades | sim | testes de catálogo/arte | aprovação artística |
| Pickups animados vida/mana, desbloqueio da esfera de mana | **não** (sem ponto de ligação encontrado) | — | **pendente de correção/decisão** |
| Toast de upgrade (ícone legado) | não | — | pendente de correção |

## 4. Testes
* gdUnit completo: **904 casos, 0 erros, 0 falhas** (exit 101 = avisos de nós órfãos, igual ao checkout base).
* `material null` em `void_chromatic.gd:186`: **preexistente** (318 ocorrências também em `5aa8d8aa`, antes da V02/V03).
* `test_audio_hooks:58`: falha intermitente na suíte completa causada pelo meu teste de cura (som de dano real deixava a voz
  ocupada). Reproduzida em par, corrigida (vida por atribuição direta), revalidada em par e na suíte completa.
* **M2 `test_recolor.py`: 2 falhas, ambas `vegetation.png`** (`stale committed output` e `stale installed atlas`). Divergência
  esperada: a V03 redesenhou a vegetação e o M2 compara com os hashes do fluxo antigo. **Goldens do M2 intactos; pendente de
  aprovação específica.**
* `-Mode Full`/gate G5–G6: **NÃO EXECUTADO** (cenários sem baseline aprovado: `NO-BASELINE`).
* Lobby: `lobby_idle` e `lobby_walk` divergem do baseline (SSIM ≈ 0,27; estado igual, sem erro novo). Causa: props V03
  redesenhados + `camera_zoom` removido em `levels/lobby.tscn` por outra frente. **Baseline não atualizado.**

## 5. Validação em janela real (capturas, não aprovação artística)
Rodaram sem erro de motor: regiões 01–06, pedestais, ponte, meteoro, encontro, 4 dungeons (decoração), 3 entradas, ida e volta,
lobby, cura, portal, tela final. Evidências no Drive (pasta "OMDC - Evidências Arte V03") e em
`D:\Dev\Gamedev\_tools\omdc-v03-props\capturas\`.
**Desempenho** (janela real, vsync off, `perf-game.ps1`, 1 repetição): ocioso 0,77–0,87 ms médios; combate intenso (região 04,
8 inimigos) 0,92 ms médio, p99 2,6 ms, 0 picos > 20 ms; textura 154 MB (era 150), sem piora frente às rodadas anteriores.
**Não observado:** baús/alavancas/portões em todos os estados (não há cenário dedicado; grade e portas aparecem nas dungeons),
contraste sob neblina medido, teste em aparelho Android.

## 6. Builds (candidatas de playtest)
* Desktop: `D:\Dev\Gamedev\_tools\omdc-playtest-art-v03\` (PCK + `Jogar.bat`; `check_export -Boot` passou: nenhum arquivo de
  desenvolvimento, boot sem erro, 6 cartas, 9 regiões). Não há templates do Windows: o pacote roda com o Godot 4.7.2 instalado.
* Android: `D:\Dev\Gamedev\_tools\omdc-export\O-Misterio-das-Cartas-Android-Playtest-art-v03.apk` (78,9 MB, debug assinado,
  assinatura v2/v3 verificada). **Não instalado/testado em aparelho nem emulador.**
* As builds vêm da árvore de trabalho e incluem alterações locais de outras frentes (áudio, lobby).

## 7. Decisões pendentes da direção
1. Ultimate: manter a atual (88×132) ou adotar a candidata (40×60).
2. Corrupção V02 (provisória) e demais artes: aprovação artística.
3. Divergência M2 da vegetação; baselines do lobby e dos cenários novos.
4. Pickups animados / desbloqueio da esfera de mana: onde ligar.

Inventário: `art-pendencias.csv`.
