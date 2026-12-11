# Consolidação Técnica V0.3 — relatório

Branch `feature/technical-consolidation-v03` (a partir de 00568b30). Sem push/merge, sem APK novo, sem mudança de mecânica/balanceamento.

## Testes
Suíte completa isolada: **846 casos, 0 falhas, 0 erros** (87/87 suítes, inclui `test_ritual_drag`). Código de saída 101 = aviso de órfãos do gdUnit, não falha.
Isolamento: `%APPDATA%` descartável por processo + `TestIsolationGuard` (mata execuções automatizadas cujo user:// esteja fora da raiz isolada);
vale para testes, cenários visuais e ferramentas de diagnóstico. O perfil real do jogador não foi tocado.
Causas corrigidas: hang de `test_ritual_drag` (await_millis com árvore pausada), flake de `test_audio_system` (duck residual), `Globals.player` pendurado.
Falhas "de perfil" anteriores (test_run_state ×3, test_menus_and_build ×1) eram dependência do perfil real; passam isoladas.

## Desempenho (desktop, janela fora da tela, 3 repetições, mesmas condições)
Antes × depois (execução limpa `after2`): quadro médio idle 0,79–0,97 ms → 0,80–0,98 ms; combate 1,32 → 1,31 ms; p99 inalterado;
carga de regiões 415–526 ms → 412–521 ms; pico de memória 725 → 729 MB (janela). **Sem diferença mensurável**: o desktop já estava leve.
A primeira execução "after" teve ruído (p99 de 11 ms) e foi descartada como interferência da máquina; mantida em `perf-game-after.json`.
Sem vazamento em 40 transições (nós/órfãos estáveis). Ganhos reais:
- `TerrainCache`: o solver de terrenos (~280 ms por região) é reaproveitado em visitas repetidas (primeira visita igual).
- Música/ambiente antigos removidos: ~9,6 MB empacotados a menos e fim da música antiga no início.

## Áudio
Causa raiz: `utils/globalAudio.tscn` tinha dois AudioStreamPlayers com autoplay (floresta + `music.mp3`); o autoplay dispara antes do `queue_free` do pai.
Removidos os players; teste `test_no_player_starts_by_itself_at_boot`.

## Shader
Reexecutado o APK V0.1 (emulador x86_64, swiftshader): `SceneShaderGLES3` e `CanvasShaderGLES3` falham com
"Fragment shader active uniforms exceed GL_MAX_FRAGMENT_UNIFORM_VECTORS (261)" (logs em `evidence/swiftshader_shader_errors.txt`).
O motor não imprime o nome do shader. Há 10 shaders canvas_item no projeto; candidatos por tamanho de uniforms: `utils/shader/crt` (22 uniforms) e `stars` (15).
**Não confirmado qual**; não se afirma relação com a queda no Android. Próximo passo: bissecção desativando um shader por vez no emulador (exige build de teste, fora do escopo autorizado).

## Limpeza (manifesto)
Removidos (commit 429da634): `music.mp3`, `music1.mp3`, `forest_ambient_loop.wav` (+.import) e 14 `*.tmp` rastreados. Prova: sem referências por cena/script/recurso/uid.
Exportação verificada: `check_export.ps1 -Boot` PASS, nada de desenvolvimento no pacote.
Candidatos NÃO removidos (precisam de decisão): `levels/_test/playground*.tscn`, `gui/landing.*` (fixado por cenários), `props/chair.tscn`, `redportal*.tscn`,
`player/enemyprojectile.tscn`, `utils/shader/acceleration.gdshader`, tilesets/props antigos em `assets/world` e `assets/props`, ~2900 ícones kenney, `assets/sounds/189640__yuval...wav`.
Lista completa: `python tools/audit/find_orphans.py`. Não é prova de obsolescência (heurística estática).

## Visual
Ver `visual-classification.md`: 14 cenários = mudança de HUD de mana (intencional), 8 = enquadramento do lobby (alteração de terceiros não commitada em `levels/lobby.tscn`), 0 regressões identificadas. Nenhum baseline alterado.

## Pendências
Shader exato; achado de navegação (572 erros de aresta); decisão sobre candidatos órfãos; `corruption = 0` desliga decoração (documentado, gerador intocado); decisão sobre zoom do lobby.
