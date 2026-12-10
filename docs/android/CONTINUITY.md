# Continuidade — Android Playtest V0.1

Estado: branch `feature/android-playtest` (commits locais por etapa; nada mesclado nem enviado). Relatório: `android-playtest-v0.1.md`.

## Mapa do código novo
| Peça | Arquivo | Papel |
|---|---|---|
| Cargas | `player/abilities/card_charges.gd`, `run_card_state.gd` (`charges`), `player.gd` (`_cast`) | pagamento atômico depois do disparo; cargas por unidade |
| Regras multitouch | `gui/touch/touch_aim_router.gd` | dedo capturado por controle; preparar / mirar / soltar / cancelar |
| Ponte p/ gameplay | `player/touch_combat.gd` | chama `select_shot`, `try_fire`, `begin/confirm_preparation`, `press_slot` |
| Controles + botões | `gui/touch/touch_controls.gd` | toque cru por índice de dedo; ações = as do teclado |
| Layout | `gui/touch/touch_layout.gd` | funções puras (razões, áreas seguras) |
| Indicador de mira | `gui/touch/touch_aim_indicator.gd` | trajetória / espinhos / alvo no chão |
| Ligação | `player/abilities/ability_hud.gd` | cria `TouchControls` quando `TouchControls.wanted()` |
| Exportação | `tools/android/export_apk.ps1`, `export_presets.cfg` (local) | APK debug; `-EmulatorBuild` = x86_64 só p/ emulador |

`TouchControls.wanted()` = `OS.has_feature("mobile")` ou `OMDC_TOUCH=1` ou `TouchControls.force_enabled`. No desktop com
`OMDC_TOUCH=1` o mouse vira toque (`emulate_touch_from_mouse`), útil para olhar o HUD sem aparelho.

## Ambiente de build (fora do repositório, em `D:\Dev\Gamedev\_tools\android`)
`sdk\` (platform-tools, build-tools 35.0.1, android-35, emulator, system image API 34 x86_64) · `export_templates\templates\`
(templates oficiais 4.7.2.stable) · `godot_portable\` (cópia do editor com `editor_data` próprio) · `debug.keystore` (chave de
DEBUG descartável) · `avd\` (AVD `omdc_pixel6`). `export_presets.cfg` é local/ignorado: o preset Android usa
`custom_template/debug` apontando para o template acima e `package/unique_name=com.omdc.misteriodascartas`.

## Pendências (nenhuma bloqueia o playtest)
1. **Playtest em aparelho físico** (checklist em `PLAYTEST_CHECKLIST.md`).
2. Perfil de desempenho em dispositivo real; ajustar densidade de partículas/inimigos se < 30 FPS.
3. Baselines: HUD (luzes de carga) altera capturas de cenários de combate; `ability_mana_cooldown`, `card_select_fire`,
   `ability_earth_wall`, `combat_walls_corners`, `ritual_draw_flow` mudam de estado por causa das cargas — **revisar e aprovar
   por humano**; as baselines do Lobby seguem divergentes (pré-existente) e não foram tocadas.
4. Salvar/carregar descarta cargas pagas (por desenho; ver relatório).
5. `tests/test_ritual_drag.gd` trava (timeout, pré-existente). `test_audio_system` tem um teste instável (pré-existente).
6. Assinatura: chave de debug; para distribuir fora do playtest, assinar com chave própria (release).
7. Ícone/splash: usam `icon512.png` e a splash existente (sem arte nova).
