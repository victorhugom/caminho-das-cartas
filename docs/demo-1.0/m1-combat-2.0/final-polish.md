# M1 — Polimento final (2026-12-04)

Branch `demo/m1-combat-aim`, sem push e sem merge. Decisões D-35..D-40 em `decisions.md`. Nada aqui é aprovação visual, sonora ou de "feeling":
o que foi provado automaticamente está separado, no fim, do que depende de você.

## Causas encontradas

| Item | Causa |
|---|---|
| Cursor invisível | O jogo escondia o cursor do SO (`Input.MOUSE_MODE_HIDDEN` em `landing.gd` e ao fechar a pausa). O cursor customizado que o `CardAim` registrava (`set_custom_mouse_cursor`) existia, mas um cursor oculto não é desenhado. Era um segundo sistema de cursor, sem dono único |
| Carta nunca "à frente" | O `Player` tem `y_sort_enabled = true`: os filhos são desenhados pelo **y de cada um**, e a ordem na árvore (`move_child`) é ignorada. A carta (y local −16) ficava sempre atrás do sprite (y 0), em qualquer direção. Já era assim antes desta etapa |
| Sem som de tiro | O som (`assets/sounds/magicshoot.mp3`) era uma **trilha de áudio em 0,1 s das animações `attack_down/up/left/right`**, tocando no `AudioStreamPlayer2D` do jogador; o tiro saía por uma trilha de chamada em 0,4 s (`attack()`). No M1 (`cb5758f`) o tiro passou a sair na entrada e essas animações deixaram de tocar: som e tiro se separaram. Histórico: `git show 1a4744a:player/player.gd` (`prepare_attack`) |
| Tiros junto às paredes | Reproduzido com física real (24 direções, 1200 posições encostadas em paredes por mapa, `main`, `dungeon_2`, `lobby`): o teste de 3 raios paralelos deixava passar paredes finas e quinas, e **1,2 % / 2,7 % / 1,8 % dos tiros que saíam nasciam sobrepostos à parede** (o projétil morria no nascimento e a carta era gasta). Nenhum nascia *além* de uma parede (isso o teste antigo já evitava) |
| Impactos | Auditoria: nada foi perdido pelo novo sistema (o `Projectile` é o mesmo; o Eye mantém a animação `hit` com seu som). O feedback que existia era só um tipo de faísca para qualquer contato |

## Soluções

- **Crosshair** (`player/character_components/aim_crosshair.gd`, `AimCrosshair`): `CanvasLayer` na camada 127, desenha em coordenadas de tela no ponto real do mouse (centro do pixel central = hotspot).
  Regras para exibir: jogador no controle (`can_process()`, vivo), cursor dentro da janela, mouse como dispositivo de mira, não está sobre controle interativo (`MOUSE_FILTER_STOP`),
  não é toque nem mobile. Quando oculto, pede o cursor convencional. Em execução de cenário (determinística) nunca mexe no cursor do SO.
  `CardAim` não registra mais cursor nenhum.
- **Órbita e profundidade** (`CardAim`): carta sobre o raio da mira, na distância da elipse; cima/diagonais de cima = atrás, baixo/diagonais de baixo = à frente;
  a troca ocorre nos extremos laterais (carta ao lado do corpo, sem "pulo" sobre a silhueta) com histerese de 0,05. Implementação: a carta assume o y do sprite do corpo ±0,1 px
  (ordenação local; sem `z_index`; o Player não muda de posição entre inimigos/paredes/props). O centro da mira não se move (o deslocamento de y é descontado em `orbit_center()`).
- **Muzzle**: continua a 18 px (raio X + 4) em todas as direções (D-37), então direção e origem do tiro são idênticas às aprovadas.
- **Som**: `Player` toca o mesmo asset em um `AudioStreamPlayer2D` próprio (`ShotSound`, mesmo bus e volume do player do personagem, polifonia 2) em `try_fire`, depois que o tiro sai e a carta é consumida.
  Rejeições (cooldown, parede colada, sem carta, pausa) retornam antes e não tocam. Sons dos inimigos intocados (nenhum `.tscn` alterado).
- **Paredes**: `CardAim.solve_shot` testa o **casco do projétil** (15,5×6 px) e o caminho; se a ponta da carta não serve, procura a maior distância válida (e refina em 12 passos) para o projétil parar logo antes do obstáculo; se nem a 6 px couber, bloqueia sem gastar carta.
  Resultado nos mesmos mapas: **0** tiros nascendo sobrepostos (antes 310 / 680 / 202 de ≈26 000 / 25 000 / 11 000).
  Contrapartida (esperada): tiros que antes nasciam mortos agora são recuados ou bloqueados, então a fração bloqueada subiu ~1,4 ponto percentual.
- **Impactos** (`Projectile`, `CombatFx`): `hit_kind` = `enemy` / `wall` / `expired` / `other`. Inimigo: faíscas da cor do elemento + brancas; parede: poeira cinza menor; expiração: só some (sem contato, sem faísca).
  Flash branco de 0,12 s no Eye e no TriEye (`CombatFx.hit_flash`). Sem camera shake, sem mudança de dano.

## Parâmetros no Inspector

O `CardAim` é criado por código, então os parâmetros da órbita ficam no **Inspector do `Player`**, grupo **Card orbit** (valem ao iniciar a cena; o `Player` os repassa ao `CardAim`):

| Parâmetro (`Player`) | Padrão | O que faz |
|---|---|---|
| `card_orbit_radius_x` | 14 | raio horizontal (era o raio do círculo) |
| `card_orbit_radius_y` | 10 | raio vertical (achatamento conservador; igual ao X = círculo) |
| `card_orbit_center_offset` | (0, 0) | desloca o centro da órbita (e a origem da mira) a partir da âncora no peito (0, −16) |

Parâmetros do próprio `CardAim` (acessíveis pelo remoto do editor com o jogo rodando): `muzzle_extra` (4; o Muzzle fica a `máx(raio X, raio Y) + muzzle_extra` do centro em qualquer direção),
`depth_hysteresis` (0,05), `recoil_px`, `min_aim_distance`, `wall_margin`, `min_spawn_distance`, `projectile_half_*`. Mudar os raios **não** muda a origem nem a direção do tiro, só onde a carta aparece
(se o raio X crescer, o Muzzle acompanha: `máx(raio X, raio Y) + 4`).

## Resultados reais

| Item | Resultado |
|---|---|
| gdUnit4 completo | **101/101**, 0 falhas, 0 erros, 0 órfãos (antes 68; +33: profundidade, crosshair, paredes/quinas com física real, impactos) |
| Cenários novos com expectativas | `combat_orbit_depth`, `combat_orbit_full`, `combat_crosshair` (960×540, 1920×1080, zoom 3,5), `combat_shot_audio`, `combat_walls_corners`, `combat_impacts`: **ALL EXPECTATIONS MET** |
| Cenários antigos reexecutados | `combat_aim_wall` (11,75 px exatos), `combat_attack`, `combat_aim_eye`, `combat_move_and_shoot`, `combat_aim_360`, câmera 540/720/1080, `combat_aim_cursor_while_moving`, `combat_click_over_ui`: expectativas atendidas |
| Determinismo (3 execuções) | **DETERMINÍSTICO** nos 12 cenários novos/alterados (arquivo `determinism-m1-final.txt`). `combat_shot_audio` foi não determinístico enquanto sondava `AudioStreamPlayer2D.playing` (segue o mixer em tempo real, não o relógio fixo): a sonda foi removida, o critério de aceite (`balance = 0`) não mudou |
| `tools/check.ps1` | corrigido (B7); testado com 0, 1 e 2 `.gd` novos; busca só no repositório |
| Lint | novos limpos; modificados não pioraram (card_aim 1→1, player 2→2, projectile 1→0, demais iguais) |
| Gates | ver `gate-m1-final.txt` (G1 com `-BaseRef 1a4744a` e snapshot novo em `omdc-gate-m1-final`; o snapshot original ficou intacto) |

## O que foi comprovado automaticamente × o que é seu

**Comprovado (estado/geometria):** carta em pé em todos os ângulos; carta no raio da mira, na elipse; frente/trás nos 4 quadrantes e diagonais e só 2 trocas por volta, nos extremos, sem tremer;
ordem do Player entre irmãos/mundo intacta (sem `z_index`); crosshair no ponto do mouse (3 resoluções/zoom), hotspot e cruz simétricos, oculto em pausa/diálogo/morte/toque/fora da janela, cursor convencional pedido;
um som iniciado por tiro que sai, zero por rejeição (`shot_sound_balance = 0`); o asset é o mesmo das 4 animações; paredes/quinas/poste fino sem nascimento sobreposto; tipos de impacto.

**Depende de você (audiovisual):** se a cruz tem boa leitura e tamanho nos seus monitores; se a profundidade "convence" como órbita 3D (e os raios 14/10); se o som está audível, no volume e no momento certos
(a captura de áudio dos vídeos mostra rajadas de energia nos instantes dos tiros e nenhuma nos bloqueios, o que **não** prova que o som está agradável); se os impactos transmitem contato; o toque em aparelho real.

## Evidências (`D:\Dev\Gamedev\_tools\omdc-evidence\`)

1. Prancha da carta (4 quadrantes, diagonais e lados): `m1f_orbit_sheet.png` · tamanho do crosshair nas 3 resoluções: `m1f_crosshair_sizes.png`
2. Órbita completa: `m1f_combat_orbit_full.mp4`
3. Movimento + disparos simultâneos: `m1f_combat_move_and_shoot.mp4`
4. Disparos junto a parede/quina: `m1f_combat_walls_corners.mp4`
5. Com áudio (stream AAC capturado pelo Movie Maker): `m1f_combat_shot_audio.mp4` (rajada + bloqueado + clique rejeitado) e `m1f_combat_impacts.mp4` (tiros e impactos no Eye e na parede)

## Pendências e limitações

- **Som de impacto**: não adicionei. Existem `hit.mp3`, `strongimpact.mp3`, `punch.mp3`, `tentaclehit.mp3`, `har_impact_on_ground.mp3`; não posso julgar qual combina. O Eye já toca o próprio som de dano. Decisão sua.
- Tiro "paralelo" com o corpo colado na parede (face a < 3 px do centro) é bloqueado, porque o projétil de 6 px nasceria sobreposto: previsível, sem gastar carta. Se incomodar, a alternativa é afinar o casco (decisão de design).
- O crosshair troca para o cursor convencional sobre controles que consomem clique (botão "Comprar", prompt "E"); as cartas do HUD continuam "mundo" (item F do playtest anterior).
- Crosshair na `canvas_items` sem tamanho-base (D-22): a cruz escala com a janela; revisar no M4.
- Nenhum baseline visual foi aprovado; G5/G6 continuam vermelhos por design. Toque/mobile: simulado, sem aparelho real.
