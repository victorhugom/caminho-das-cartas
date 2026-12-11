# Roteiro de diagnóstico em aparelho Android físico

Objetivo: obter, num celular real, logs, FPS, tempo de quadro (P50/P95/P99), memória, temperatura e erros gráficos da V0.4, e fechar a
pergunta em aberto: **a causa da queda da V0.1 permanece INDETERMINADA até esta validação.** Nada aqui foi executado em aparelho físico ainda;
o script foi autoteste no emulador (`evidence/device_capture_script_selftest_emulator.json`: 430 quadros medidos, memória e erros capturados).

## Preparação (uma vez)
1. Aparelho: Opções do desenvolvedor → Depuração USB; cabo; aceitar a chave RSA. Anotar modelo, SoC, RAM, versão do Android; carregar a bateria > 50 %,
   modo de desempenho padrão, brilho fixo, sem economia de bateria, aparelho em temperatura ambiente (esperar esfriar entre execuções).
2. PC: `adb devices` mostra `device`. (adb desta máquina: `D:\Dev\Gamedev\_tools\android\sdk\platform-tools\adb.exe`).
3. Instalar a V0.4 (`apk-install.md`). Se já houver V0.1, instale por cima (mesma assinatura).

## A. Captura sem recompilar (tempo de quadro externo) — `tools\android\device_capture.ps1`
```
.\tools\android\device_capture.ps1 -Apk .\O-Misterio-das-Cartas-Android-Playtest-v0.4.apk -Seconds 240 -Scenario "lobby -> regiao 01 -> combate" -OutDir .\cap-01
```
Enquanto o script amostra, **jogar o cenário** (lista abaixo). Saída em `cap-01\`: `device.txt` (modelo/SoC/GLES/tela/RAM), `summary.json` (FPS médio,
P50/P95/P99/máx em ms, quadros > 33 ms, PSS inicial/máximo/final, temperatura da bateria), `logcat_full.txt`, `logcat_godot.txt`,
`errors_and_graphics.txt` (SCRIPT ERROR, SceneShader/CanvasShader, GL/EGL, FATAL, SIGSEGV, lowmemorykiller…), `meminfo_end.txt`, `gfxinfo_end.txt`, `thermal_end.txt`.
Frame time vem de `dumpsys SurfaceFlinger --latency` da camada SurfaceView (BLAST) do jogo (instante de apresentação de cada quadro), ≈1 amostra a cada 1,5 s.
Limite: o SurfaceFlinger guarda ~127 quadros por consulta; a 60 fps cobre 2,1 s, então a 1,5 s não há buracos; com FPS > 85 haveria.

Cenários (3 repetições cada, anotar hora e o que o jogador viu):
1. Menu → Novo jogo → lobby parado (60 s).  2. Lobby andando + esquiva + abrir/fechar inventário.
3. Região 01 → combate completo do encontro (≈2–3 min).  4. Região 03 ou 05 em combate intenso (muitos inimigos/projéteis).
5. Travessia de ponte entre regiões e retorno.  6. Região 06 / chefe (se alcançável).  7. 15 min contínuos (térmica e memória).
8. Segundo plano: Home por 30 s e voltar; rotação/bloqueio de tela.

## B. Medição interna por cena (carga, draw calls, nós, memória do motor) — APKs de diagnóstico ARM64 (já construídas, **sem teste em aparelho**)
Local: `D:\Dev\Gamedev\_tools\omdc-delivery-v04\apk\`
- `OMDC-diagnostico-desempenho-arm64.apk`: abre sozinha, carrega lobby/região 01/03/05/06 e imprime `ANDROID_PERF {json}` (tempo de carga, média/p50/p95/p99/máx do quadro,
  draw calls, nós, memória estática e de vídeo). Rodar: `adb install -r …; adb logcat -c; monkey…; adb logcat -s godot | findstr ANDROID_PERF` (≈1 min). Primeira linha `ANDROID_PERF_START` traz GPU/API/CPU.
- `OMDC-diagnostico-shaders-arm64.apk`: testa cada shader do jogo isoladamente e imprime os limites reais do GPU (`PROBE_*`, incluindo `GL_MAX_FRAGMENT_UNIFORM_VECTORS`).
  Também grava telas; observar a tela (esquerda azul = retângulo simples, direita vermelha = shader custom).
- Reconstruir: `.\tools\android\export_probe.ps1 -Probe perf_probe|shader_probe -Device -OutFile <arquivo.apk>`.
**Reinstale a V0.4 depois** (mesmo pacote). Nunca comparar números do emulador com os do aparelho (`performance-results.md`).

## C. Gráficos
1. Ler `errors_and_graphics.txt` e procurar `SceneShaderGLES3`, `CanvasShaderGLES3`, `uniform`, `Failed to compile`. **Zero ocorrências em aparelho** = a hipótese de limitação
   SwiftShader (ver `shader-diagnosis.md`) se confirma; qualquer ocorrência = anotar a linha completa, o GPU (`device.txt`) e rodar a APK de shaders para isolar o shader.
2. Capturas de tela do aparelho (`adb exec-out screencap -p > a.png`) do menu, lobby, região 01, 03, 05: procurar tela preta, CRT/estrelas faltando, texturas listradas.
3. Registrar versão do driver: `adb shell dumpsys SurfaceFlinger | grep GLES`.

## D. Critérios sugeridos (para a direção ajustar)
- Mediana ≥ 30 fps; P95 ≤ 40 ms; P99 ≤ 66 ms; < 2 % dos quadros > 33 ms em combate; pico de PSS < 70 % da RAM livre; temperatura da bateria < 42 °C em 15 min;
  0 linhas de erro gráfico; 0 reinícios do app. (Metas provisórias, não aprovadas.)

## E. Queda da V0.1
Se o aparelho ainda tiver a V0.1: (1) reproduzir a queda na V0.1 com `adb logcat -c` antes e `adb logcat -d > v01.txt` depois (procurar FATAL EXCEPTION, signal 11,
`lowmemorykiller`, `ANR in`); (2) repetir o mesmo passo na V0.4. Só então a causa pode ser declarada. Sem isso, permanece **indeterminada**.

## Entregar de volta
Pasta `cap-*` inteira + modelo/Android + observações do jogador (travadas percebidas, minuto aproximado).
