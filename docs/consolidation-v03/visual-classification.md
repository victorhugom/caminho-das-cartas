# Classificação das divergências visuais (22 cenários em FAIL)

Método: os 22 cenários em FAIL foram reexecutados no commit V0.1 (1a822cff) e comparados pixel a pixel
(limiar de 24/255) com a execução atual. Nenhum baseline foi aprovado ou sobrescrito. Dados: `evidence/visual_v01_vs_now.json`.

| Classe | Cenários | Evidência |
|---|---|---|
| A. Mudança visual intencional (HUD de mana, escala nova), ≈0,1–0,3 % dos pixels, só no canto superior direito (764,17)-(946,62) | ability_earth_arena/directions/spikes/wall, ability_mana_cooldown, card_select_fire, combat_attack, combat_impacts, combat_orbit_depth, combat_walls_corners, damage_taken, deck_fan_screen, drag_real_mouse, ritual_draw_flow | bbox idêntica em todos; resto da imagem igual |
| B. Divergência de estado por alteração aprovada (zoom/câmera do lobby), ≈30–47 % dos pixels | combat_click_over_prompt, combat_crosshair, combat_shot_in_deck_area, hud_pause, joystick_touch, landing_to_lobby, lobby_idle, lobby_walk | todos passam pelo lobby; ver nota abaixo |
| C. Possível regressão | nenhuma identificada | — |
| D. Sem referência aprovada | cenários `menu_*` | baselines inexistentes |

Nota (B): o working tree contém alteração de terceiros não commitada em `levels/lobby.tscn` (remove `camera_zoom = 2.5`).
Ela não é minha e não foi tocada; é a provável causa do enquadramento diferente. Decisão sobre esse zoom é da direção.
Os comparativos lado a lado existentes estão em `compare/report.html` de cada execução em `<TOOLS>\omdc-runs\_polish_suite`
(atual) e `_v01_suite` (V0.1).
