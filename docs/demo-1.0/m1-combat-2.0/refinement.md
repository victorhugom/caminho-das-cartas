# M1 — Refinamento (2026-12-04)

Branch `demo/m1-combat-aim`, sem push. Decisões do usuário: D-31, D-32, D-33, D-34 (ver `decisions.md`). Nada aqui é aprovação visual.

## D-31 — cadência única de 0,5 s
`Player.fire_cooldown_for` passa a usar sempre o comprimento de `attack_down` (0,5 s) / `shoot_speed`; `attack_right` (0,6 s) não conta mais.
`CardDataProjectile.fire_cooldown` (opcional) continua mandando quando definido.
Prova: `test_cooldown_is_the_same_in_every_direction` (8 direções) e `combat_move_and_shoot` (mira à direita: cooldown 0,5, 5 rajadas em 2,3 s; antes 4).

## D-32 — projéteis comuns não colidem entre si
Causa do achado: projétil do jogador (camada 64) tinha 512 na máscara e o do inimigo (512) tinha 64.
As camadas ficam nas cenas (`.tscn`, só via MCP), então a regra está no código: `Shooter.projectile_mask()` remove 64 e 512 da máscara de todo projétil
(API vetorial e API de string: Eye e Salsicha continuam usando o mesmo caminho, sem outra mudança). Paredes, móveis e hurtboxes intactos.
Porta aberta: `Shooter.intercepts_projectiles = true` mantém a máscara original (testado); nenhuma carta interceptadora foi implementada.
Provas: `tests/test_combat_refinement.gd` (máscaras; tiros frontais atravessam-se numa simulação de física real; o interceptor ainda encontra o outro;
**teste de mutação**: com a regra removida, 2 desses testes falham) e `combat_attack` (agora com expectativas: o Eye perde 3→2→1→morre,
e ainda acerta o jogador 9→8→7 com a API de string intacta).

## D-33 — mira × suavização da câmera
Investigação: a direção usava `posição do personagem agora` com `câmera do último quadro`. Entre dois quadros renderizados a física pode mover o personagem
(1–2 ticks), então o tiro saía de uma combinação que ninguém viu. Em `combat_aim_cursor_while_moving` (cursor parado na tela, personagem andando para a direita,
botão segurado) essa leitura mista erraria **1,44°** em alguns tiros.
Correção (a suavização da câmera não foi tocada): `CardAim` roda depois da câmera (`process_priority = 100`), captura o par câmera+personagem do quadro renderizado
e o disparo usa esse par (`CardAim.shown_direction`, `solve_shot`). Resultado: o tiro sai exatamente na direção que a carta mostrava
(`last_shot_card_error_deg = 0.0` em todos os tiros, expectativa do cenário). Teste unitário: `test_shot_uses_the_cursor_as_rendered_not_a_half_updated_frame`.
Limite que continua verdadeiro e **não é erro**: com o cursor parado e o personagem andando, o ângulo muda alguns graus (no cenário, de -48,9° para -54,1°),
porque a câmera suave deixa o personagem deslocado na tela e a mira é "da carta que você vê até o cursor que você vê". Se isso incomodar no playtest, as opções
são reduzir a suavização ou travar o ângulo por um instante: decisão sua.

## D-34
Placeholder mantido, em pé e orbitando a cabeça (coberto por `test_every_angle_points_the_card_and_the_muzzle_exactly`, que confere `card.global_rotation = 0`).

## `mouse_filter` da InteractionUI — efeitos colaterais
- É um `Control` de tela cheia, só de exibição (sem `gui_input`, sem botões). Fica abaixo de `Hud` e da cena na árvore; os únicos autoloads abaixo dele são
  `Globals` e `Helper` (sem UI). Logo, ao deixar de engolir cliques, nenhuma interface que antes estava bloqueada passa a receber clique.
- O prompt "E - Falar" (`RichTextLabel`, filtro STOP) continua consumindo cliques sobre o texto enquanto visível (igual a antes).
- Os botões de diálogo (Continuar/Cancelar) são `Button` (STOP): consomem o clique, não atiram. **Sem cenário automático** (diálogos não têm cobertura); item do playtest.
- Antes do M1 o ataque era lido em `_input`, que vê o clique **antes** da UI: disparava mesmo sobre botões e o `InteractionUI` era irrelevante. Agora é `_unhandled_input` (UI que consome o clique não atira), e por isso o filtro do `InteractionUI` precisou ser `IGNORE`.
- Provas (cenário `combat_click_over_ui`, cliques reais roteirizados): clique no mundo atira; clique sobre as cartas do HUD (controles PASS) atira (igual a antes);
  com o jogo pausado, cliques não atiram; ao retomar, atira.
- Nota: o HUD de cartas atirando ao ser clicado é consequência de as cartas serem PASS; se não for desejado, é decisão de design (item F do playtest).

## `project.godot` — hunk pendente
`git diff project.godot`: uma linha em `[editor_plugins]`, acrescenta `res://addons/godot_mcp/plugin.cfg` à lista `enabled`. É a habilitação **local** do plugin MCP
(`tools/mcp/setup.ps1` e `godot-mcp-local.md` mandam fazê-la no editor e não commitá-la). `addons/godot_mcp/` está no `.gitignore` e não existe num clone novo;
commitar a linha faria o editor de qualquer outra máquina reclamar de plugin ausente. Decisão: **mantido como alteração local, fora de todos os commits** (staging por caminho,
nunca `git add -A`/`-a`). Não foi descartado. O Godot reescreve essa linha sempre que o plugin é habilitado, então ela volta se for revertida.

## Resultados
| Item | Resultado |
|------|-----------|
| gdUnit4 completo | **68/68**, 0 falhas, 0 erros, 0 órfãos (antes 63; +5 testes: refinamento ×4 e mira renderizada) |
| Determinismo (3 execuções, quadros, estado e hashes idênticos) | **DETERMINÍSTICO** nos 10 cenários novos/alterados: `combat_move_and_shoot`, `combat_aim_camera_540/720/1080` (os 4 que faltavam), `combat_aim_cursor_while_moving`, `combat_click_over_ui`, `combat_attack`, `combat_aim_360`, `combat_aim_wall`, `combat_aim_eye` (+ nova rodada de `combat_move_and_shoot` depois da D-31) |
| Cenários com expectativas | todos os novos e `combat_attack` e `combat_move_and_shoot` atualizados: **ALL EXPECTATIONS MET** |
| Parse / lint / format | parse ok em 6 arquivos; lint do novo `.gd` limpo; arquivos modificados não pioraram (card_aim 1→1, shooter 0→0, player 2→2, test_card_aim 3→3, characterization 1→1); `gdformat` do novo ok |
| `tools\check.ps1` | **não executável com exatamente 1 `.gd` novo** (bug B7 do `technical-backlog.md`); o equivalente foi rodado à mão, acima |
| Gate completo (`-AllowedPaths player/**,interactable/**,tests/**,docs/**`) | G3 PASS (68), G4 PASS, G7 PASS, G8 PASS. **G1 FAIL**: o snapshot é de 2026-12-02 (nunca refeito depois da consolidação), então lista 495 arquivos de commits anteriores, e o hunk local de `project.godot`. **G2 FAIL**: só pelo bug B7 do `check.ps1` (ele varreu 2302 arquivos de outro projeto); o lint/format real foi conferido à mão (linha acima). **G5/G6 FAIL por design**: baselines antigos não aprovados. Nenhum critério foi alterado e nenhum snapshot novo foi tirado (esconderia as mudanças do M1 do G1) |
| Regressão visual (`run_suite` completo) | 21 cenários rodaram sem erro novo. Estado idêntico ao pré-M1 em `damage_taken`, `hud_pause`, `lobby_idle`, `lobby_walk`, `card_use_and_draw`; `joystick_touch` difere só do baseline velho (idêntico ao pré-M1); `combat_attack` difere de propósito (D-32). Diferenças de pixel = a carta orbital nova no HUD/mundo. **Nenhum baseline aprovado** |

Evidências: `D:\Dev\Gamedev\_tools\omdc-evidence\` (`determinism-m1-refinement.txt`, `suite-m1-refinement.txt`, `gate-m1-refinement.txt`, vídeos).
