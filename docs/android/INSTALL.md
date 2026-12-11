# O Mistério das Cartas — Android Playtest V0.1 · Instalação

APK: `O-Misterio-das-Cartas-Android-Playtest-v0.1.apk` (debug, assinada com a chave de debug do Godot, ARM64, paisagem,
pacote `com.omdc.misteriodascartas`, versionCode 1 / `0.1-playtest`, Android 7.0+ / API 24+).
**Não é uma build da Play Store.** Não pede nenhuma permissão.

## No aparelho
1. Copie a APK para o celular/tablet (cabo, Drive, e-mail).
2. Abra o arquivo no aparelho. Se pedir, permita "Instalar apps desconhecidos" para o app que o abriu (Arquivos / Chrome / Drive).
3. Instale e abra "O Mistério das Cartas". Jogue na horizontal.
4. Para atualizar, instale a nova APK por cima (mesma assinatura de debug; o progresso salvo fica).

## Pelo computador (ADB)
Requer "Opções do desenvolvedor → Depuração USB" ligada e o cabo conectado.
```
adb devices                                   # o aparelho deve aparecer como "device"
adb install -r O-Misterio-das-Cartas-Android-Playtest-v0.1.apk
adb shell monkey -p com.omdc.misteriodascartas -c android.intent.category.LAUNCHER 1   # (a atividade GodotApp nao e exportada: am start -n ...GodotApp falha com SecurityException; o alias e GodotAppLauncher)
adb logcat -s godot                           # log do jogo (para relatar erros)
```
O `adb` desta máquina de desenvolvimento está em `D:\Dev\Gamedev\_tools\android\sdk\platform-tools\adb.exe`.

## Dados do jogo
- Perfil, coleção e configurações ficam na pasta privada do app (`user://`); desinstalar apaga tudo
  (`package/retain_data_on_uninstall=false`; sem backup automático).
- O modo de gráficos reduzido (arte plana do menu, menos efeitos) é o padrão inicial no Android; mude em Opções.

## Se algo falhar
- "App não instalado": desinstale uma versão anterior assinada com outra chave e instale de novo.
- Tela preta ao abrir: anote o modelo do aparelho e a versão do Android e envie o `adb logcat -s godot`.
