# APK V0.4 — instruções de instalação

Arquivo: `O-Misterio-das-Cartas-Android-Playtest-v0.4.apk` (82.180.954 bytes ≈ 78,4 MiB)
SHA-256: `c76e775e59962e6940d6ec80ba3fa8d21265a82fc829a14a39725ded930401b5`
Pacote `com.omdc.misteriodascartas`, versionCode **2** / `0.4-playtest`, ARM64 (`arm64-v8a`), paisagem, targetSdk 36, mínimo Android 7.0 (API 24),
assinada com a chave de **debug** do Godot (a mesma da V0.1: instalar por cima mantém o progresso). Não pede permissões. Não é build da Play Store.

**Estado de verificação:** NÃO testada em aparelho físico. A variante x86_64 equivalente rodou no emulador (menu, Novo jogo, lobby, joystick/esquiva, 0 erros do motor).
Esta APK é a primeira que contém as plantas das regiões; as anteriores (inclusive a V0.1) não permitem carregar regiões.

## No aparelho
1. Copie a APK para o aparelho (cabo, Drive, e-mail). 2. Abra-a; se pedir, permita "Instalar apps desconhecidos" para o app usado.
3. Instale e abra "O Mistério das Cartas" (jogar na horizontal). 4. Atualizar = instalar a nova por cima.

## Pelo computador (ADB, depuração USB ligada)
```
adb devices
adb install -r O-Misterio-das-Cartas-Android-Playtest-v0.4.apk
adb shell monkey -p com.omdc.misteriodascartas -c android.intent.category.LAUNCHER 1
adb logcat -s godot
```
Atenção: `adb shell am start -n …/com.godot.game.GodotApp` (que constava no INSTALL da V0.1) **falha** com SecurityException (a atividade não é exportada; o alias é `GodotAppLauncher`). Use o `monkey` acima.

## Observações
- Dados do jogo na pasta privada do app; desinstalar apaga tudo. "App não instalado" = desinstale versão assinada com outra chave.
- **Cuidado com as APKs de diagnóstico** (`OMDC-diagnostico-*.apk`): usam o MESMO pacote e a mesma assinatura; instalar uma substitui o jogo
  (e o progresso fica, mas o jogo some até reinstalar a V0.4). São só para o roteiro de diagnóstico.
- Primeira carga do lobby no emulador demorou ≈34 s (emulador, 3 vCPU); em aparelho real deve ser bem menor, mas não foi medido.
