# M1 — Combat 2.0: evidência (2026-12-04)

Branch `demo/m1-combat-aim` (sem push). Nada aqui é aprovação visual/de "feeling": isso depende do usuário.

## O que foi feito
Mira 360° por carta orbital (`CardAim`), API vetorial do `Shooter` (a string API continua para Eye/Sausage), tiro no input (sem keyframe),
segurar para atirar respeitando a cadência, movimento livre durante o ataque, muzzle seguro contra paredes, feedback (recuo, faíscas,
fizzle), cursor em cruz, `aim_source` MOUSE / MOVE_DIRECTION (mobile) / STICK (futuro). Carta sempre em pé (desenho do usuário).

## Resultados reais
- gdUnit4: **63/63** (13 do Shooter/cartas/caracterização + 16 `test_card_aim` + restante), 0 falhas.
- `tools\check.ps1`: OK (nenhum arquivo piorou).
- Cenários novos (expectativas atendidas, determinísticos em 3 execuções): `combat_aim_360`, `combat_move_and_shoot`, `combat_aim_wall`,
  `combat_aim_camera_540/720/1080`, `combat_aim_eye`.
- Gate: G7/G8 PASS; G1 falha só pelo hunk local de `project.godot`; **G5/G6 vermelhos de propósito** (baselines antigos, nenhum aprovado).
- Regressão: `joystick_touch` é idêntico ao pré-M1 (baseline velho). `combat_attack` mudou de estado: ver D-32.

## Parede (D-06 revisada)
Regra v3 medida nos mapas reais com `diag_wall_rule.gd.txt`: ~1,2–3,0 % dos tiros perto de parede ainda encostam na parede ao nascer.
Tiro encostado (< 6 px) é bloqueado sem gastar carta (provado por `shots_blocked` e uso da carta inalterado).

## Mudanças fora do pedido (registro)
- `InteractionUI.mouse_filter = IGNORE`: a tela cheia engolia o clique do mouse no desktop.
- Op de cenário `spawn_wall` (somente teste) além de `aim` e `mouse_move`.

## Vídeos (Movie Maker, convertidos com ffmpeg)
`D:\Dev\Gamedev\_tools\omdc-evidence\`: `m1_combat_aim_360.mp4`, `m1_combat_move_and_shoot.mp4`, `m1_combat_aim_eye.mp4`.

## Pendente / limites
Mouse real do SO e gamepad não têm prova automática (só eventos roteirizados); mobile sem aparelho; arte da carta é placeholder;
baselines não aprovados; D-31..D-34 em `decisions.md`.

## Refinamento (D-31..D-34)
Ver `refinement.md` (resultados, vídeos `m1r_*.mp4`, hunk de `project.godot`) e `playtest.md` (roteiro manual).


## Polimento final

Ver `final-polish.md` (relatório) e `playtest-final.md` (roteiro curto). Vídeos e pranchas `m1f_*` em `_tools\omdc-evidence\`.

## Encerramento técnico (V2.2)

Ver `closure.md` (G5 em detalhe, G6 não aplicável, proposta de baselines, `.uid`) e as pranchas `m1g5_sheet_pixel_only.png` / `m1g5_sheet_combat_attack.png` em `_tools\omdc-evidence\`.
