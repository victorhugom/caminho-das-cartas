# Perfis ambientais — como criar e modificar (Sprint 08)

Um **perfil ambiental** (`EnvironmentProfile`, `environment/profiles/<id>.tres`) guarda TODOS os números visuais de uma
região: paleta, névoa, luz, corrupção, partículas e conjunto de props. Região nova = um `.tres`; **nenhum shader nem
script é duplicado** e nenhum mapa guarda valores visuais (isso é o que permite a Sprint 09 redistribuir áreas).

## Peças (uma por camada, nenhuma dentro do render do personagem, inimigos, props ou HUD)
| Peça | Onde | Fonte |
|---|---|---|
| Céu cósmico | `CanvasLayer -20` (atrás do mundo) | Névoa Cósmica V02 (`shaders/cosmic_sky.gdshader`) |
| Névoa | `CanvasLayer 0` (acima do mundo, abaixo da HUD) | Névoa Cósmica V02 (`shaders/fog_veil.gdshader`), unshaded, não lê a tela |
| Luz local | `PointLight2D` filha do jogador, sem sombras | `luz_radial_128.png` (Atmosfera V01) |
| Partículas | `CPUParticles2D` no mundo (≤ 30, 8×8 px) | `particulas_8px.png` |
| Corrupção | `CorruptionDecor` (sprites sem colisão) | Corrupção V02, `assets/environment/corruption/NN/` |
| Atlas da região | troca de textura do TileSet (em memória) | `assets/world/regions/NN/` (recolor dos pacotes sobre os PNG reais) |

Código: `environment/environment_controller.gd` (liga tudo; `EnvironmentController.attach(level)` é chamado por `Level._ready`),
`environment/environment_registry.gd` (**a única tabela cena → perfil**), `environment/corruption_decor.gd`.

## Campos do perfil
`Mundo`: `override_ambient`, `ambient_color` (CanvasModulate; falso = mantém o ambiente atual do mapa) · `atlas_dir`
(pasta de atlas da região; vazio = o visual atual do M2) · `Céu`: `outdoor` (falso = dungeon: sem céu nem névoa),
`sky_space/nebula/nebula_high` · `Névoa`: `fog_enabled`, `fog_strength`, `fog_density`, `fog_dark/light`,
`fog_clear_radius` (raio sem névoa ao redor do jogador) e `fog_outer_radius` · `Luz`: `light_color`, `light_energy`,
`light_scale` · `Corrupção`: `corruption` (0–1), `corruption_region` ("01"–"06"), `props` (tipos de
`CorruptionDecor.KINDS`: fissure membrane nodules roots flower flower_tall plant tree arch), `decor_density`, `natural_density` (vegetação natural independente da corrupção; -1 = legado) ·
`Partículas`: `particle_count`, `particle_color`, `particle_speed_min/max`.

## Criar ou modificar (sem editar `.tres` como texto)
```powershell
# duplicar um perfil e mudar valores (valida antes de gravar; ~35 s por causa do import do Godot)
.\tools\edit-environment.ps1 -Id 07_nova -From 03_descoberta -Json '{"set":{"fog_strength":0.5,"light_color":"#88aaff","corruption":0.4}}'
.\tools\edit-environment.ps1 -Id 05_corrupcao -Show                      # consulta
.\tools\edit-environment.ps1 -Config perfis.json                          # varios de uma vez: [{"id","from","set":{...}}]
```
Cores = `"#rrggbb"` (ou `"#rrggbbaa"`), listas = lista JSON, números = números. Depois aponte a cena no
`EnvironmentRegistry.SCENES` (e inclua o id em `SEQUENCE` para aparecer no playtest). Também dá para duplicar o `.tres` no
editor do Godot (Inspetor) — o `problems()` do perfil e o teste `tests/test_environment.gd` pegam erro de configuração.

## Progressão cromática (perfis entregues)
`01_despertar` azul/ciano frio (visual do M2 mantido) → `02_primeiro_contato` azul-violeta → `03_descoberta` violeta →
`04_travessia` púrpura/magenta → `05_corrupcao` magenta/vermelho → `06_encontro` (boss) vermelho quente; `dungeon` =
interior (sem céu/névoa; luz local fria + partículas). Cores de luz e névoa vêm dos presets aprovados da Atmosfera V01
(`assets/environment/atmosphere/presets_v01.json`). **Quem usa qual perfil em qual área = Sprint 09.**

## Anti-cintilação (por que a névoa não pisca)
Não amostra a tela nem sprites; ruído e máscara vivem no espaço de mundo; câmera e jogador são gravados em
`RenderingServer.frame_pre_draw` (sem defasagem de quadro); a opacidade só muda por interpolação (transição de perfil e
alívio de combate) — o teste `test_the_fog_changes_opacity_smoothly_and_never_jumps` mede o salto por quadro.

## Playtest
`.\tools\playtest.ps1 -Fresh -Environment` — F1/F2 perfil, F3 névoa, F4 luz (0/0,5/1/1,5), F5 corrupção, F6 partículas,
F7/F8 seis olhos vivos / remover, F9 encher vida e mana, F10 alívio de combate, F11 painel, F12 relatório no console.
Entre pela porta do lobby para o mapa externo. Desempenho: `.\tools\perf-environment.ps1`.
