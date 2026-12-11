# Changelog — Estabilização V0.4 (branch `feature/stabilization-v04`)

Base: `feature/technical-consolidation-v03`. Sem push, sem merge. Mecânicas, arte, áudio e level design aprovados preservados.

## Correções
- **Exportação (crítico):** `world/layouts/*.txt` (plantas das 9 regiões) agora entram no pacote (`include_filter`, mesclado por `apply_export_filters.ps1`). Antes, nenhuma região carregava em build exportada. (`ca96ce06`)
- **Navegação:** lobby deixa de empilhar polígonos (Grass sob Floor): 572 erros de aresta → 0 (`TileNav.dedupe`). (`882cb24d`)
- **Decoração:** `EnvironmentProfile.natural_density` desacopla a vegetação natural da corrupção (região 01 com corrupção 0 deixa de ser vazia; regiões 02–06 idênticas). (`74ddfefd`)
- **Áudio:** música/ambiente antigos no boot — verificado como resolvido (`audio-boot-verification.md`).
- Documentação: o comando de abrir o jogo por ADB da V0.1 estava errado (`GodotApp` não é exportada); correto = `monkey -p … -c android.intent.category.LAUNCHER 1`.

## Verificação e ferramentas
- `check_export.ps1 -Boot` agora: pacote sem arquivos de desenvolvimento · boot sem erros · catálogo (6 cartas) · `WORLD_SMOKE_OK 9` · **`REGION_SMOKE_OK 9`** (entra em cada região do jogo exportado: planta carregada, terreno e jogador). Requisitos obrigatórios das futuras exportações. `check_export_pck.mjs` falha se faltar dado de runtime (`MISSING`).
- Diagnóstico: `tools/diag/*` (nav, decoração, áudio de boot), `tools/android/export_probe.ps1 -Device` (sondas ARM64), `tools/android/device_capture.ps1` (captura em aparelho), `tools/audit/classify_orphans.py`, `build_visual_sheets.py`.
- Testes: `test_tile_nav.gd` (4), `test_environment.gd` ampliado.

## Documentação / entregas
`REPORT.md`, `shader-diagnosis.md`, `orphan-classification.*`, `obsolete-candidates-manifest.md`, `visual-divergences/` (22 comparativos), `evidence/lobby_zoom/` (11 comparativos), `performance-results.md`, `apk-install.md`, `android-device-diagnostics.md`.

## Versão
Android `0.4-playtest`, versionCode 2 (arm64). Histórico completo: `evidence/commit_history.txt`.
- 2026-12-11: validação final: suíte 853/0 em lotes, smokes 9/9, 6 assets reservados (ver REPORT.md).
