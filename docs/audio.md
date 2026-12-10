# Audio do OMDC (Sprint 11)

Guia de integracao para agentes e designers. **Regra:** gameplay emite *ids de evento*; arquivo, bus, volume, pitch,
cooldown, limite de vozes e prioridade vivem em dados (`audio/events/*.tres`, `SoundEvent`). Nenhum script de gameplay
carrega arquivo de som (teste: `tests/test_audio_mix.gd`).

## Arquitetura

* `audio/sound_event.gd` (`SoundEvent`): id, `variants` (takes, sem repeticao imediata), `bus`, `volume_db`,
  `pitch_min/max`, `cooldown`, `max_voices`, `priority`, `spatial`, `plays_when_paused`.
* `audio/sound_catalog.gd` (`SoundCatalog`): carrega e valida `audio/events/`. `SoundCatalog.problems()` deve ser vazio.
* `utils/global_audio.gd` (autoload `GlobalAudio`, ja existente, reescrito): `cue(id, at, opts)`, orcamento global de
  `MAX_VOICES = 28` (cede ao de menor prioridade), `duck(bus, db, s, quem)`, volumes do jogador
  (`set_user_volume/step_user_volume`, so Master/Music/Ambience/SFX, persistidos), `toggle_mute`, probes (`play_log`,
  `plays`, `refused`) e `override_events` (ajuste em memoria).
* `audio/music_director.gd` + `audio/music_theme.gd`: **uma** trilha continua por tema; estados
  `EXPLORATION < ALERT < COMBAT < BOSS < RESOLUTION` por pedidos (`request(fonte, estado)`/`release`), com histerese
  (nao desce de imediato). Temas: `void_echoes` (MUS_001), `main_theme` (MUS_002), `ending_beyond` (MUS_003),
  `void_ambience` (AMB_001).
* `player/player_audio.gd`: sons do Maguinho a partir do estado confirmado (passos, dano, cura, mana, cartas, tiro).
  Reutilizado como componente para os passos do Monstro e do chefe.
* `MeleeCollisionBox.swing_started`: ponto unico de "golpe corpo a corpo confirmado" (borda de subida de `monitoring`).

## Buses

Master → Music, Ambience, SFX → (Combat, Player, UI, Legacy). `Legacy` esta **mutado**: recebe os sons antigos presos
a trilhas de animacao de cenas (nao editaveis como texto), substituidos pelos eventos. `SoundEvent.VALID_BUSES` =
{SFX, Combat, Player, UI}. O jogador controla Musica e Efeitos; Combat/Player/UI sao de projeto.

## Pausa / inventario

Inventario = pausa real. Vozes de mundo sao `PAUSABLE`; de interface (`plays_when_paused`) `ALWAYS`. Musica e
ambiente sofrem *duck* (`PAUSE_DUCK_DB`) e **nao reiniciam** ao fechar. O inventario toca `ui.inventory_open/close`
uma vez cada; `ui.pause/resume` so existem no menu de pausa legado (cenas sem jogador).

## Como adicionar

1. **Carta nova**: eventos `card.<elemento>_cast/_hit` ja existem por elemento; carta de elemento existente = nada.
   Som proprio: `tools\edit-sound.ps1` (ver `-Help`) cria/duplica um `SoundEvent` e o gameplay apenas aponta o id.
2. **Inimigo/chefe novo**: `GlobalAudio.cue(&"enemy.cast", self)` nos pontos reais (telegrafo, disparo, golpe via
   `swing_started`, morte). Variacao de intensidade = `opts` (`volume_db`, `pitch`), conservadora.
3. **Mundo novo**: `GlobalAudio.play()` na regiao (idempotente) e, se houver tema, um `MusicTheme` em `audio/themes/`.
4. **Arquivos**: originais ficam fora do repositorio; `tools/audio/build_runtime.py` gera as copias de runtime
   (WAV p/ SFX, OGG p/ musica/ambiente) e `runtime_manifest.json` (SHA, loudness, headroom, loop). Nao edite `.import`.
5. Ajuste: `tools\edit-sound.ps1 -Id <evento> ...` (volume, pitch, variantes, limites, prioridade).

## Playtest de audio

`.\tools\playtest.ps1 -Fresh -Audio` (debug): overlay com ultimas reproducoes/vozes/estado da musica; `[` `]` escolhem o
evento, `\` toca, `- =` volume, `; '` pitch (em memoria), F9 imprime o ajuste para levar ao `edit-sound.ps1`, F8 oculta.

## Mapeamento evento → arquivo

| Evento | Origem | Bus | dB | Pitch | Cooldown | Vozes | Prior. | Takes |
|---|---|---|---|---|---|---|---|---|
| `combat.player_cast` | SFX_001 | Player | -2.5 | 0.95–1.05 | 0.06 | 3 | 7 | 4 |
| `combat.hit_enemy` | SFX_002 | Combat | -5.0 | 0.93–1.07 | 0.04 | 4 | 8 | 3 |
| `combat.hit_wall` | SFX_003 | Combat | -0.5 | 0.93–1.07 | 0.06 | 3 | 4 | 2 |
| `enemy.death` | SFX_005 | Combat | -6.5 | 0.94–1.06 | 0.05 | 3 | 7 | 3 |
| `mana.pickup` | SFX_009 | Player | -2.5 | 0.98–1.02 | 0.08 | 2 | 5 | 3 |
| `mana.full` | SFX_010 | Player | +0.5 | 1.00–1.00 | 3.0 | 1 | 6 | 1 |
| `player.hurt` | SFX_004 | Player | +3.0 | 0.96–1.04 | 0.15 | 1 | 10 | 3 |
| `player.footstep` | SFX_011 | Player | -9.5 | 0.92–1.08 | 0.16 | 2 | 2 | 2 |
| `player.dash` | SFX_012 | Player | -13.0 | 0.97–1.03 | 0.1 | 1 | 6 | 3 |
| `player.heal` | SFX_020 | Player | +5.0 | 1.00–1.00 | 0.3 | 1 | 8 | 2 |
| `player.low_hp` | SFX_021 | Player | -1.0 | 1.00–1.00 | 6.0 | 1 | 9 | 2 |
| `player.death` | SFX_041 | Player | +2.5 | 1.00–1.00 | 0 | 1 | 10 | 1 |
| `card.select` | SFX_006 | Player | -7.5 | 0.98–1.02 | 0.08 | 1 | 6 | 2 |
| `card.acquire` | SFX_007 | SFX | +0.0 | 1.00–1.00 | 0.2 | 1 | 8 | 2 |
| `card.depleted` | SFX_008 | Player | +0.0 | 1.00–1.00 | 0.4 | 1 | 7 | 2 |
| `card.shuffle` | SFX_013 | UI | -2.5 | 1.00–1.00 | 0.2 | 1 | 6 | 2 |
| `card.earth_cast` | SFX_043 | Player | -5.5 | 0.96–1.04 | 0.08 | 2 | 7 | 2 |
| `card.earth_hit` | SFX_044 | Combat | -9.0 | 0.94–1.06 | 0.07 | 3 | 8 | 2 |
| `card.water_cast` | SFX_045 | Player | +0.0 | 0.97–1.03 | 0.06 | 3 | 7 | 2 |
| `card.water_hit` | SFX_046 | Combat | -1.0 | 0.95–1.05 | 0.05 | 3 | 8 | 2 |
| `card.fire_cast` | SFX_047 | Player | -5.0 | 0.97–1.03 | 0.1 | 1 | 7 | 2 |
| `card.fire_hit` | SFX_048 | Combat | +5.5 | 0.96–1.04 | 0.1 | 2 | 9 | 2 |
| `card.air_cast` | SFX_049 | Player | -3.5 | 0.97–1.03 | 0.06 | 3 | 7 | 2 |
| `card.air_hit` | SFX_050 | Combat | -1.0 | 0.95–1.05 | 0.05 | 3 | 8 | 2 |
| `enemy.alert` | SFX_025 | Combat | -8.0 | 0.97–1.03 | 1.5 | 2 | 6 | 2 |
| `enemy.charge` | SFX_022 | Combat | -8.5 | 0.98–1.02 | 0.3 | 3 | 7 | 2 |
| `enemy.cast` | SFX_023 | Combat | -11.5 | 0.95–1.05 | 0.08 | 3 | 6 | 2 |
| `enemy.swipe` | SFX_024 | Combat | -1.5 | 0.96–1.04 | 0.15 | 2 | 7 | 2 |
| `boss.appear` | SFX_026 | Combat | -7.0 | 1.00–1.00 | 0 | 1 | 10 | 1 |
| `boss.charge` | SFX_027 | Combat | -8.5 | 0.98–1.02 | 0.4 | 1 | 9 | 2 |
| `boss.slam` | SFX_028 | Combat | -8.5 | 0.97–1.03 | 0.25 | 2 | 9 | 2 |
| `boss.death` | SFX_029 | Combat | -6.5 | 1.00–1.00 | 0 | 1 | 10 | 1 |
| `monster.awaken` | SFX_030 | Player | -1.0 | 1.00–1.00 | 0 | 1 | 10 | 1 |
| `monster.ultimate_start` | SFX_031 | Player | -3.5 | 1.00–1.00 | 0 | 1 | 10 | 2 |
| `monster.swipe` | SFX_032 | Player | -5.0 | 0.96–1.04 | 0.12 | 2 | 8 | 3 |
| `monster.footstep` | SFX_033 | Player | -0.5 | 0.94–1.06 | 0.2 | 2 | 4 | 3 |
| `monster.ultimate_end` | SFX_034 | Player | -1.5 | 1.00–1.00 | 0 | 1 | 9 | 2 |
| `world.area_clear` | SFX_016 | SFX | +0.0 | 1.00–1.00 | 2.0 | 1 | 9 | 2 |
| `world.upgrade` | SFX_017 | SFX | -1.0 | 1.00–1.00 | 0.5 | 1 | 9 | 2 |
| `world.portal_open` | SFX_018 | SFX | -1.5 | 1.00–1.00 | 1.0 | 1 | 9 | 2 |
| `world.portal_traverse` | SFX_019 | SFX | -2.0 | 1.00–1.00 | 1.0 | 1 | 9 | 2 |
| `story.awakening` | SFX_051 | SFX | +9.0 | 1.00–1.00 | 0 | 1 | 8 | 1 |
| `story.first_card` | SFX_052 | SFX | +0.0 | 1.00–1.00 | 0 | 1 | 8 | 1 |
| `story.lilia` | SFX_053 | SFX | -1.5 | 1.00–1.00 | 1.0 | 1 | 6 | 1 |
| `story.secret` | SFX_054 | SFX | +6.0 | 1.00–1.00 | 1.0 | 1 | 8 | 1 |
| `story.purification` | SFX_055 | SFX | -2.5 | 1.00–1.00 | 0 | 1 | 10 | 1 |
| `story.void_complete` | SFX_056 | SFX | -1.0 | 1.00–1.00 | 0 | 1 | 10 | 1 |
| `ui.inventory_open` | SFX_014 | UI | -3.5 | 1.00–1.00 | 0.15 | 1 | 6 | 2 |
| `ui.inventory_close` | SFX_015 | UI | -4.5 | 1.00–1.00 | 0.15 | 1 | 6 | 2 |
| `ui.card_pick` | SFX_006 | UI | -7.5 | 0.96–1.04 | 0.08 | 2 | 6 | 2 |
| `ui.navigate` | SFX_035 | UI | -9.0 | 0.98–1.02 | 0.05 | 1 | 4 | 1 |
| `ui.confirm` | SFX_036 | UI | -4.0 | 1.00–1.00 | 0.1 | 1 | 6 | 2 |
| `ui.cancel` | SFX_037 | UI | -5.0 | 1.00–1.00 | 0.1 | 1 | 6 | 2 |
| `ui.unavailable` | SFX_038 | UI | -4.0 | 1.00–1.00 | 0.15 | 1 | 6 | 2 |
| `ui.pause` | SFX_039 | UI | -0.5 | 1.00–1.00 | 0.3 | 1 | 6 | 1 |
| `ui.resume` | SFX_040 | UI | -3.0 | 1.00–1.00 | 0.3 | 1 | 6 | 1 |
| `ui.results` | SFX_042 | UI | -2.0 | 1.00–1.00 | 0 | 1 | 7 | 2 |


Arquivos usados em runtime: **111** (107 takes de SFX + 3 masters de musica + ambiente), dos 114 originais verificados;
takes excluidos por avaliacao tecnica (`footstep_01`, `footstep_04`, `ui_navigate_02`) ficam so nos originais. Estado de loop: MUS_001 intro 6,78 s + laco de 12 compassos a 70 BPM
(`loop_offset` aplicado em runtime); AMB_001 com costura de laco validada no manifesto; MUS_003 sem laco.

## Lacunas registradas (nada foi gerado nem forcado)

* **Xama** (cast/encantamento): nenhum efeito do pacote encaixa; permanece sem som proprio.
* **Queda do meteoro**: sem asset dedicado (usa conjuracao + impacto reais).
* **Rugido de transicao de fase do chefe**: sem asset dedicado.
* **TriEye**: nao tem estado de deteccao (so golpe e morte).
* `ui.unavailable`: takes muito fracos, elevados +20/+24 dB; **precisa de escuta humana**.
* **Musica por camadas**: MUS_001/002/003 sao masters completos, sem stems; a intensidade por estado e so ganho
  conservador (`state_db` ≤ 6 dB). A estrutura `AudioStreamSynchronized` esta pronta (`layers` + `layer_state_db`),
  nao ha camadas reais. BPM de MUS_002 nao confirmado.
* **Licenca comercial dos audios: NAO VERIFICADA.** A existencia dos arquivos nao prova direito de distribuicao;
  confirmar termos do gerador/plano antes de qualquer publicacao.
* **Escuta humana: NAO REALIZADA.** Os testes provam gatilhos, limites, pausa, volumes e transicoes; nao a qualidade.
* **Gravacao de gameplay com audio**: NAO realizada (a infraestrutura de cenarios captura imagem, nao audio).
