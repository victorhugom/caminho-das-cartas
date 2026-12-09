# Sprint 08 — Identidade visual dos ambientes (Mundo do Vazio)

Execução autônoma, protocolo simplificado. Nada de geometria de mapa, HUD da Sprint 07, mana, cartas ou inimigos foi alterado.
Guia de uso/criação de perfis: `docs/environment-profiles.md`.

## Auditoria (o que existia × o que foi feito)
| Tema | Antes | Agora |
|---|---|---|
| Cor do mundo | M2 "versão D" (atlas `void_c2` + CanvasModulate) em lobby/main/dungeons | mantida para o lobby; regiões 02–06 com atlas recoloridos |
| Tilesets | só o recolor M2 | `assets/world/regions/NN/` (Tilesets = terreno orgânico V03 + paredes/pisos das Salas V01; vegetation e props = Reuso V01), gerados pelos scripts dos pacotes sobre os PNG reais (SHA conferido, alfa e dimensões idênticos); TileSet/colisões/terrains intactos (só troca de textura em memória, reversível) |
| Névoa | não existia | Névoa Cósmica V02 (shader do sandbox adaptado) |
| Luz | velas/postes do mapa | luz radial local do jogador (Atmosfera V01) + as do mapa |
| Corrupção | só sprites soltos em props | `CorruptionDecor` com os 66 sprites da Corrupção V02 (provisória) |
| Partículas | — | 4 sprites 8×8 da Atmosfera V01 |
| Perfis | — | `EnvironmentProfile` + 7 `.tres`, `EnvironmentRegistry`, `edit-environment.ps1` |

Não importados (conforme o handoff): Névoa V01, corrupção V01, conceitos de IA, `project.godot` do sandbox, previews/GIFs.
Pontes de madeira (V02) e a árvore opção 01: não integradas (dependem da geometria da Sprint 09). `salas` (DGwall) entram só como cor de atlas.

## Perfis implementados
`01_despertar` · `02_primeiro_contato` · `03_descoberta` · `04_travessia` · `05_corrupcao` · `06_encontro` · `dungeon`.
Cores de luz/névoa vêm dos presets aprovados (`assets/environment/atmosphere/presets_v01.json`); opacidade de névoa
0,57 → 0,95 de força (× densidade 0,66), corrupção 0 → 0,95, partículas 18 → 28. Distribuição provisória
(`EnvironmentRegistry.SCENES`): lobby=01, mapa principal=02, dungeons=dungeon. **A distribuição definitiva é da Sprint 09.**

## Arquitetura anti-cintilação
Camadas separadas (céu −20 · mundo · partículas z20 · névoa 0 · HUD 1); névoa unshaded sem ler a tela; ruído e máscara no
espaço do mundo; uniformes gravados em `frame_pre_draw`; opacidade só por interpolação (transição de perfil 2 s, alívio de
combate ×0,5 com inimigos a < 260 px). Medido: diferença média entre quadros consecutivos com câmera/jogador parados
= 0,114 (com névoa) × 0,105 (sem névoa) em 0–255; pixels que mudam > 8 = 0,56 % × 0,17 % (olhos e balas em movimento).
Teste automatizado: salto máximo de opacidade por quadro < 0,02 (transição de perfil + entrada de inimigo).

## Desempenho (máquina de desenvolvimento, RTX 3060, janela 1152×648, 6 olhos vivos, mapa principal, perfil 06)
`.\tools\perf-environment.ps1 -Repeats 4` (mediana das execuções; vsync não consegue ser desligado nesta máquina: a mediana
fica no teto do monitor, 6,9 ms ≈ 144 Hz, em TODAS as variantes):
| Variante | p50 ms | média ms | p95 ms | p99 ms | chamadas de desenho |
|---|---|---|---|---|---|
| linha de base (sem atmosfera) | 6,89 | 8,95 | 23,6 | 66,0 | 80 |
| completo (névoa+luz+corrupção+partículas) | 6,90 | 8,08 | 17,0 | 44,7 | 77 |
| sem névoa | 6,90 | 7,23 | 14,0 | 28,6 | 77 |
| sem luz | 6,90 | 7,36 | 15,1 | 30,4 | 77 |
| sem corrupção (348 sprites) | 6,90 | 7,24 | 16,7 | 29,0 | 81 |
| sem partículas | 6,90 | 6,94 | 14,8 | 18,7 | 81 |
| tudo desligado | 6,90 | 7,21 | 14,7 | 25,9 | 79 |

Leitura honesta: nenhuma variante degrada a mediana; as diferenças em média/p95/p99 estão dentro do ruído da máquina (o
mesmo código "tudo desligado" varia mais entre execuções do que as variantes entre si; picos de 40–60 ms aparecem também na
linha de base e vêm de IA/navegação com 6 olhos). Tempos de GPU medidos oscilam 0,7–6 ms entre execuções (clock da placa)
e não separam as variantes. Custo estrutural: névoa = 1 retângulo de tela com 2 amostras de ruído (sem ler a tela), céu = 3
amostras, luz = 1 PointLight2D sem sombras, partículas ≤ 28 CPU, corrupção ≤ 480 sprites estáticos (sem processamento por quadro).
Limitações: um só PC, sem placa de vídeo fraca nem aparelho móvel; sem comparação em export release.

## Validação
Quick: lint/format limpos; `tests/test_environment.gd` (perfis válidos, progressão fria→quente, mistura exata, camadas entre mundo e
HUD, névoa sem saltos, luz filha do jogador, decoração determinística/sem colisão/fora de obstáculos, sprites de todas as
regiões, atlas de região com dimensões originais). Integration (base da Sprint 07): testes 397/397, lint limpo, motor limpo, 51 cenários sem erro novo. Cenários novos (`environment_profiles`,
`environment_lobby`, `environment_dungeon`) rodam sem erro de motor; **baselines não aprovados** (cenários de HUD/lobby/combate
mudam de propósito: luz, névoa e partículas).

## Capturas (reais, `sprint-08-ambiente/`)
`progressao_cromatica.png`, `comparacao_nevoa.png`, `p0X_*.png` (perfis 01–06; fog/light/corruption off), `lobby_fog_on/off.png`,
`dungeon_profile.png`. As cenas de captura usam o ponto (1000, 1700) do mapa principal (área aberta com olhos vivos).

## Limitações reais
- Corrupção V02 é *provisória*; paletas do Reuso V01/Terreno V03 são *propostas* — recolor aplicado como pedido, sujeito a aprovação do diretor.
- 06 (boss) é intencionalmente quente e saturado; no playtest verificar contraste do jogador/olhos e ajustar `ambient_color`/`fog_*` no perfil.
- Troca de atlas entre perfis é instantânea (sem fusão de texturas); a transição gradual vale para névoa, luz, cor, partículas e densidade.
- A região 01 usa o visual M2 (não troca atlas); `assets/world/regions/01` existe para a Sprint 09.
- Dungeons: perfil único; progressão das dungeons não implementada (fora de escopo).
- Joystick/mobile e export release com a atmosfera: sem teste em aparelho.
- Cintilação do preview antigo: não reproduzida em captura nem em teste; confirmar no playtest humano (`-Environment`, F3 liga/desliga a névoa).
