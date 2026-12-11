# Polish V0.3 — relatório consolidado de encerramento

## Estado da branch
- Branch `feature/polish-v03`, 9 commits à frente de `feature/android-playtest` (1a822cff). Sem push, sem merge.
- Último commit de código/testes: `0fce5b3c`; docs: `42a4b41a` (+ commit deste relatório).
- Working tree: `assets/enemies/xama/xama_sprite_frames.tres`, `levels/lobby.tscn`, `project.godot` modificados por terceiros/ferramentas do usuário (não tocados); ~275 `.import` não rastreados de assets (não tocados).
- APK V0.1 intacto; nenhuma APK nova gerada.

## Suíte visual (113 cenários, `run_suite.ps1`, saída em `D:\Dev\Gamedev\_tools\omdc-runs\_polish_suite`)
Todos os 113 cenários **executaram** (sem erro novo do motor: `newErrors=0` em todos).
| Resultado | Qtde |
|---|---|
| PASS (baseline idêntico) | 1 |
| EXPECT-ONLY (estado/expectativas ok, sem baseline por política) | 22 |
| NO-BASELINE (nunca tiveram baseline aprovado; pré-existente) | 68 |
| FAIL (baseline existe e a imagem difere) | 22 |

Veredito geral da suíte: FAILED, como já era antes (baselines divergentes/ausentes). **Nenhum baseline foi aprovado ou sobrescrito.**

### As 22 divergências
Cenário e se o *estado* (sondas) também difere:
| Cenário | Estado vs baseline |
|---|---|
| ability_earth_arena | same |
| ability_earth_directions | same |
| ability_earth_spikes | same |
| ability_earth_wall | DIFF |
| ability_mana_cooldown | DIFF |
| card_select_fire | DIFF |
| combat_attack | DIFF |
| combat_click_over_prompt | same |
| combat_crosshair | same |
| combat_impacts | same |
| combat_orbit_depth | same |
| combat_shot_in_deck_area | same |
| combat_walls_corners | DIFF |
| damage_taken | same |
| deck_fan_screen | same |
| drag_real_mouse | same |
| hud_pause | same |
| joystick_touch | same |
| landing_to_lobby | same |
| lobby_idle | same |
| lobby_walk | same |
| ritual_draw_flow | DIFF |
Análise:
- **Estado diferente em 6 cenários** (`ability_earth_wall`, `ability_mana_cooldown`, `card_select_fire`, `combat_attack`, `combat_walls_corners`, `ritual_draw_flow`): as diferenças são de `mana` (baseline 30/100 → hoje 10), `cooldown`, contagem de tiros/`denied`. O baseline foi gravado na economia de mana anterior (Sprint 05, mana 3–10); **pré-existentes, não causados pelo polimento**. Não investiguei cada sonda individualmente: `combat_attack` aparece como diferença de "trilha de estado" sem chave isolada.
- **Estado igual, imagem diferente (16)**: esperado pelas mudanças visuais do polimento (ícone de inventário no lugar da caixa "Tab", leque/versos nos drops, HUD) somadas a divergências antigas (SSIM ~0,27 em `lobby_idle`/`hud_pause` indica baseline muito antigo, não só o polimento). Não separei quanto de cada diferença vem do polimento: **não investigado cenário a cenário**.
- Relatórios HTML lado a lado: `compare/report.html` dentro de cada pasta de run.
- Decisão humana pendente: revisar e, se aprovar, rodar `run_suite.ps1 -Approve`.

## Testes gdUnit4 e dependência do perfil real
Suíte completa (829 casos, sem `test_ritual_drag.gd`, que trava a suíte inteira desde antes): **0 falhas com `%APPDATA%` isolado e limpo**.

Contra o perfil real do jogador há falhas, de dois tipos:
| Grupo | Falhas | Origem | Status |
|---|---|---|---|
| `test_run_state` ×3, `test_menus_and_build` ×1 | 4 | O perfil real tem `upg_arcane_1` consumida (mana inicial 4, não 3) e os testes assumem perfil virgem (`Globals.profile` real é usado, só o `run` é zerado). | **Pré-existentes**: o commit V0.1 (1a822cff) dá as mesmas 4 falhas com uma cópia do perfil. Não causadas pelo polimento. |
| `test_upgrade_player` ×7 | 7 | A revelação de descoberta (nova) pausa o mundo no "segurar". | **Causadas pelo polimento, já corrigidas** (revelação sem pausa nesses testes). |
| `test_audio_system` ×1, `test_deck_manager` ×3 | 4 | Apareceram em execuções contra o perfil real/`user://` compartilhado; **não reproduziram** com cópia isolada do perfil, nem no V0.1, nem no polimento. | **Não investigadas a fundo**: parecem estado residual de `user://` de execuções anteriores (arquivos de config de áudio/pastas `_test_*`); causa não confirmada. |

Ao todo, rodando contra o perfil real: 5 falhas na rodada final antes da correção do teste de melhorias (4 pré-existentes + `test_audio_system`) e 26–27 na primeira (incluindo as 7+ de melhorias).

### Preservação do perfil real
`profile.json` do jogador **não foi modificado** (última escrita 19:04, antes dos testes finais; `claimed_spots`/coleção intactos). Porém, execuções de teste anteriores nesta sessão rodaram contra o `user://` real e **alteraram `audio_settings.cfg` e `settings.cfg`** (configurações de áudio/menu, ~19:25–19:27) e criaram pastas `_test_*`/`test_menu*` ali. Isso é um defeito de isolamento (abaixo), não perda de progresso. Valores atuais não foram comparados com os anteriores (não havia cópia anterior): se notar volume/vídeo diferente, é isso.

### Recomendações de isolamento (para a Consolidação Técnica)
1. `tools/run_tests.ps1` deve apontar `APPDATA` (ou `--user-data-dir`) para um diretório descartável por padrão, nunca o do jogador.
2. Testes de perfil/mana devem criar `Globals.profile = PlayerProfile.create_new()` e `profile_store` temporário no `before_test` (como já faz `test_upgrade_player`).
3. Configurações (`audio_settings.cfg`, `settings.cfg`) com caminho injetável em teste.
4. Proteção: falhar o teste se o caminho de gravação resolver para o perfil real.

## Achado de arquitetura ambiental (registrado, gerador NÃO alterado)
`CorruptionDecor.build` retorna cedo quando `corruption <= 0`, então a **região 01 fica sem nenhuma decoração**, ainda que o perfil peça `decor_density 0,5`. Isso acopla duas coisas independentes: *intensidade da corrupção* e *densidade de vegetação/decoração*. Diretriz para a reformulação futura: a corrupção deve ser um eixo independente da densidade e dos tipos de elementos ambientais; uma região sem corrupção não é uma região sem elementos ambientais (vegetação "sadia"). Detalhes em `environment-audit.md`.

## Próxima etapa (não iniciada)
Consolidação Técnica e Otimização Geral V0.3: legados obsoletos comprovados, música antiga que toca brevemente, CPU/GPU/memória, shaders que excedem limites de uniforms, carregamentos/transições, isolamento dos testes, desktop estável. Nenhuma funcionalidade nova nem APK até lá.

## Demais documentos
`CHANGELOG.md`, `environment-audit.md`, `audio-integration.md`, `spawn-materialization.md`, `evidence/`.
