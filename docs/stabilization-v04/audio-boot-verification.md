# Áudio — a música antiga no início está resolvida?

**Sim, verificado em execução (V0.4, janela real, driver de áudio padrão).**

Causa original (commit `f3b2e7f1`): `utils/globalAudio.tscn` tinha dois `AudioStreamPlayer` com `autoplay` (ambiente da floresta + `music.mp3`); o autoplay dispara no
`_ready` dos filhos, antes do pai poder liberá-los, então a música antiga soava por um instante. Os dois nós saíram da cena; os arquivos `music.mp3` e
`forest_ambient_loop.wav` foram removidos do projeto (commit `429da634`).

Prova atual (`tools/diag/audio_boot_probe.gd`, saída em `evidence/audio_boot_probe.txt`): boot do menu principal real durante 6 s, varrendo TODOS os
`AudioStreamPlayer*` a cada quadro (117 quadros):
- os dois arquivos antigos **não existem** (`ResourceLoader.exists` = false) ⇒ não podem tocar;
- o único player que tocou foi `/root/GlobalAudio/Music/B` (MusicDirector), a partir do 2º quadro, com a trilha atual (Ogg de 46,9 s);
- resultado `AUDIO_PROBE_RESULT OK`.
Guarda permanente: `tests/test_audio_system.gd::test_no_player_starts_by_itself_at_boot`.
Limite: é uma varredura de nós com driver de áudio, não escuta humana; o mesmo vale para o Android, onde a APK V0.4 não contém os arquivos antigos (não verificado em aparelho).
