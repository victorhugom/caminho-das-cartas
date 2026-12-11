# Resultados de desempenho V0.4

## Desktop (Windows, janela fora da tela, 3 repetições; antes = V0.3 consolidada)
| Métrica | Antes | V0.4 |
|---|---|---|
| quadro idle (ms) | 0,79–0,97 | 0,73–0,88 |
| combate (ms) | 1,32 | 1,20 |
| p99 (ms) | — | ≤ 3,35 |
| pico de memória | 725 MB | 726 MB |
| carga de região (aquecida) | 504 ms | 504 ms |
Sem regressão. 1ª repetição após editar o projeto tem carga de região ≈ 2 s (cache de importação frio). Arquivos: `evidence/desktop_perf_before_vs_v04.txt`, `perf-game-v04.json`.

## Android — EMULADOR x86_64 (GPU do PC via gfxstream, 3 vCPU). NÃO é celular.
| Cena | carga | quadro médio | p95 | p99 | draw calls | nós | mem. estática | vídeo |
|---|---|---|---|---|---|---|---|---|
| lobby | 34,4 s (fria) | 130,3 ms | 145,7 | 153,0 | 63 | 368 | 73 MB | 154 MB |
| região 01 | 0,95 s | **8420 ms — medição inválida** (1 quadro, pico de carregamento) | | | 84 | 314 | 77 MB | 154 MB |
| região 03 | 1,07 s | 140,9 | 153,7 | 212,4 | 87 | 336 | 77 MB | 155 MB |
| região 05 | 1,27 s | 130,4 | 143,0 | 153,2 | 93 | 395 | 78 MB | 155 MB |
| região 06 | 1,05 s | 138,9 | 155,8 | 216,5 | 99 | 461 | 83 MB | 155 MB |
Física 0,4–1,1 ms e navegação ≤ 0,83 ms por quadro. Uma cena vazia roda a ≈ 24 ms no mesmo emulador, e o autoteste do `device_capture.ps1` mediu o menu a 19,7 fps médios
(P95 102 ms, P99 442 ms, PSS máx 224 MB). O custo está na emulação de renderização, não em física/navegação. Fonte: `evidence/android_emulator_perf_hostgpu.txt`.
Conclusão: **nenhum número de FPS/P95/P99/memória de celular existe.** Medir conforme `android-device-diagnostics.md`.
