# Sprint 11 — Identidade sonora e game juice

Branch `demo/v22-earth-spikes`; commits locais sobre `786b4361` (Sprint 10 preservado). Guia tecnico: `docs/audio.md`.

## Entregue
* **Arquitetura data-driven**: `SoundEvent` (57 eventos em `audio/events/`), `MusicTheme` (4 temas), `SoundCatalog`,
  `GlobalAudio` reescrito (cue com variantes, cooldown, limite por evento, orcamento global de 28 vozes por prioridade,
  duck, volumes do jogador persistidos), `MusicDirector` (estados EXPLORATION/ALERT/COMBAT/BOSS/RESOLUTION com
  histerese; mesmo tema nunca reinicia; `loop_offset` aplicado em runtime; pronto para `AudioStreamSynchronized`).
* **Buses**: Master → Music, Ambience, SFX → Combat, Player, UI (+ `Legacy` mutado para os sons antigos presos a
  animacoes). Volumes de Musica/Efeitos do jogador integrados a `GlobalAudio.step_user_volume` (nao ha tela de opcoes de
  volume nova nesta sprint: ver pendencias).
* **Arquivos**: pacote `OMDC_Audio_Originais_V07_VERIFICADOS_114.zip` (SHA-256 `b159ce87…2cc`) extraido fora de res://,
  verificado contra o manifesto; originais intactos; **111 copias de runtime** (WAV SFX, OGG musica/ambiente) com
  medicoes em `tools/audio/runtime_manifest.json`; 3 takes excluidos por avaliacao tecnica.
* **Ganchos reais** (sons so em eventos confirmados): tiro (so se o projetil sai), impacto em inimigo/parede
  (`Projectile.show_hit`, uma vez por colisao), morte, dano, passos, cura, mana, cartas (selecionar/adquirir/esgotada),
  quatro elementos (conjuracao + impacto; espinhos: progressao com impacto final destacado, sem empilhar cinco), inimigos
  (alerta, telegrafo, disparo — 1 por rajada —, golpe, morte), chefe (aparicao, carga, golpe, tentaculos via
  `swing_started`, morte), Ultimate (inicio, golpe, passos, fim), resolucao (morte → purificacao → despertar → conclusao
  do Vazio, sequenciais, com duck da trilha), portal de mundo (ponte fisica **nao** usa o som de portal), fim da demo
  (`ending_beyond` + `ui.results`), area limpa, aprimoramento, inventario/pausa, narrativa (despertar, primeira carta,
  Lilia, segredo — uma vez por run).
* **Playtest**: `.\tools\playtest.ps1 -Fresh -Audio` (overlay + ajuste em memoria). Edicao: `tools\edit-sound.ps1`.
* **Sobras da Sprint 10**: captura `tentacles_emerged` retemporizada (frames 432/462, probe `tentacles` no cenario;
  tentaculo visivel no PNG); retorno da transformacao ja coberto por `test_void_boss`/cenario (HUD/camera sem erro de
  motor). Debito de `player/player.gd` (lint max-file-lines 4 problemas, +audio) registrado no backlog.

## Evidencia
* `tests/test_audio_system.gd` (19 casos incl. `test_audio_mix.gd`): catalogo/streams (111 arquivos), buses, cue unico,
  cooldown, variantes sem repeticao, limites de voz, orcamento global, pausa, duck sem reiniciar, estados de musica,
  loops, camadas sinteticas, volumes, roteamento legado, rajada de combate denso, pontes sem som de portal.
* Cenario `combat_shot_audio`: 5 tiros = 5 cues, tiro recusado/bloqueado = 0 (PASS, expectativas).
* Cenario `boss_fight_region_06`: 0 erros de motor, 17 capturas.

## Limites (honestos)
* **Nenhuma escuta humana foi feita**; testes tecnicos nao provam qualidade, mix ou adequacao de cada som.
* **Licenca comercial dos audios: nao verificada** — registrar antes de publicar.
* Sem gravacao de gameplay com audio (infra atual captura so imagem).
* Musica: masters sem stems; intensidade por ganho conservador, **nao** e camadas adaptativas reais.
* Lacunas: Xama, queda do meteoro, rugido de fase do chefe, deteccao do TriEye, takes fracos de `ui.unavailable`.
* Sem tela de opcoes de volume dedicada (so API + teclas M); `Level._input` ainda silencia Master com M.
