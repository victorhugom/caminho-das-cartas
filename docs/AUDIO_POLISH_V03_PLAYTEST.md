# Audio Polish V0.3 — playtest (2026-12-11)

**Estado: binários recuperados e verificados; banco V0.3 integrado como A/B opt-in; validação técnica concluída; build de playtest montada. NÃO APROVADO: a aprovação do banco V0.3 depende da escuta de Mateos (G-G).** O banco **atual continua sendo o padrão**.

Branch `feature/audio-polish-v03` (a partir de `feature/save-v05`; commits `6eb5eb78` e `b57a048d` preservados, sem reescrita de histórico). Nada de push/merge. Alterações de terceiros no working tree (`xama_sprite_frames.tres`, `lobby.tscn`, `project.godot`) intocadas e fora dos commits.

## 1. Recuperação e integridade dos seis originais

Procedência: `baixar_omdc_audio_v03.py` (fornecido pelo ChatGPT, subido ao Drive; **lido integralmente antes de executar**: só `urllib` para as URLs assinadas dos seis geradores existentes no ElevenLabs, sem chave de API, sem chamada de geração; cópia em `docs/audio-polish-v03/evidence/`). Executado às 18:56 UTC (URLs expiravam 21:00 UTC). Nenhuma geração, nenhum crédito consumido.

Resultado: `Validated 6/6; failed: none`. Cada arquivo: `ffprobe` (codec mp3), decodificação completa com `ffmpeg -xerror`, SHA-256, cópia por criação exclusiva (nunca sobrescreve). Pasta (originais **não alterados**): `D:\Dev\Gamedev\_tools\omdc-audio-polish\V03\Originals\`. (O destino foi `...\Gamedev\_tools`: o caminho pedido, `Gamedev_tools`, não existia e parecia faltar uma barra; é também o padrão do script.)

| ID | Arquivo | Bytes | Duração | SHA-256 do MP3 original |
|---|---|---|---|---|
| POL_010 | sfx_basic_cast_polish_01 | 25 946 | 0,48 s | `d1697e14…c9700` |
| POL_011 | sfx_basic_hit_polish_01 | 25 946 | 0,48 s | `fa6ad552…701b8` |
| POL_012 | sfx_earth_spikes_rupture_01 | 35 559 | 1,08 s | `8601eaf5…cfcf8` |
| POL_013 | sfx_water_splash_hit_01 | 28 453 | 0,64 s | `a0370600…2891f` |
| POL_014 | sfx_meteor_descent_01 | 37 231 | 1,20 s | `81733b98…fc3b` |
| POL_015 | sfx_meteor_impact_01 | 41 828 | 1,48 s | `ed0f1fc9…187bc0197` |

Todos: mp3, 44,1 kHz, estéreo. Hashes completos: `evidence/sha256_originais.txt` e `evidence/manifest_download_v03.csv`. Os dois takes de tiro (POL_010/011) têm **o mesmo tamanho em bytes (25 946)** com SHA-256 diferentes e picos diferentes (−6,4 e −0,2 dBFS): são arquivos distintos.

`tools/audio/ingest_polish.py --revision V03`: **6 verificados, 0 ausentes/inválidos** (exit 0). Gerou os WAV de runtime (PCM 16 bit, 44,1 kHz, **mono**, sem normalização) e `manifesto_verificado.csv` (`evidence/manifesto_verificado_v03.csv`).

**Não verificado:** licença comercial (continua pendente, como em todo o áudio do projeto); os 31 takes V0.2 não foram recuperados nesta rodada (fora do pedido).

## 2. Integração (banco A/B)

Código: `audio/audio_bank.gd` (`AudioBank`, filho do `GlobalAudio`; usa o mecanismo já existente `override_events`, que só vive em memória e nunca grava). Nenhum `.tres` de evento foi editado, nenhum arquivo do banco atual foi tocado. WAV de runtime em `assets/audio/sfx/polish_v03/`.

- **Padrão = banco ATUAL** (nenhum override). V0.3 liga com `OMDC_AUDIO_BANK=v03`, `-- --audio-bank=v03` ou o `Jogar_AB_v03.bat`.
- **Tecla End** alterna ATUAL ⇄ V0.3 **só em build de debug** (o `.bat` do playtest roda o PCK pelo executável do Godot, que é debug). Em build de release a tecla não existe.
- **Indicador discreto:** texto pequeno (12 px) no canto inferior esquerdo, `AUDIO: V0.3 [End]` / `AUDIO: ATUAL [End]`; destaca por 2,5 s ao alternar e fica a 35 % de opacidade; não capta cliques; **só aparece depois que o A/B é usado** (ou se o V0.3 foi pedido na partida). Sem uso do A/B, nada na tela.
- Rollback: End de novo, ou não definir `OMDC_AUDIO_BANK`.

### Parâmetros finais (os ganhos igualam o RMS médio dos takes atuais; ajuste fino é da escuta)

| Evento | Arquivo V0.3 | volume_db | Outros ajustes | Bus (inalterado) |
|---|---|---|---|---|
| `combat.player_cast` | basic_cast_polish_01 | −6,4 (atual −2,5, 4 variantes) | 1 take (sem variação de take; pitch 0,95–1,05 do evento) | **Player** |
| `combat.hit_enemy` | basic_hit_polish_01 | −11,0 (atual −5,0) | — | Combat |
| `card.earth_hit` | earth_spikes_rupture_01 | +9,6 (atual −9,0 + rampa dos espinhos) | **cooldown 0,5 s, 1 voz** (atual 0,07 s, 3 vozes) | Combat |
| `card.water_hit` | water_splash_hit_01 | −7,0 (atual −1,0) | — (gatilho de impacto preservado) | Combat |
| `card.fire_hit` | meteor_impact_01 | −7,5 (atual +5,5) | — (1 vez por meteoro, independente) | Combat |
| `card.fire_fall` (**novo, só no banco V0.3**) | meteor_fall_adapted_01 | −12,0 | 0,25 s; 2 vozes; herda bus/espacialização de `card.fire_hit` | Combat |

Medições de nível (RMS médio / pico, dBFS) atual × V0.3: `evidence/levels_current_vs_v03.md`.

### Espinhos de terra: uma ruptura por conjuração
O gatilho continua sendo o cue de **cada** um dos 5 espinhos (`earth_spikes.gd`, 0,08 s de intervalo; **não alterei a mecânica**). No banco V0.3 o evento aceita 1 voz e tem cooldown de 0,5 s (> 5 × 0,08 s): só o primeiro espinho soa, com a cauda natural de 1,08 s, sem sobrepor cinco cópias. O primeiro espinho chega com −11 dB e pitch 0,95 (rampa desenhada para 5 cues), por isso o ganho de +9,6 dB. **Efeito colateral a ouvir:** no banco V0.3 a ruptura nasce no 1º espinho e termina depois dos 0,4 s da sequência. Nenhum cue para os demais espinhos. O comportamento do banco atual é idêntico ao anterior (testado).

### Meteoro: adaptação da descida de 1,2 s para 0,25 s
- **Por quê:** a queda real é `FireMeteor.fall_time = 0,25 s` (`MeteorDelivery.fall`); a conjuração dura 0,33 s antes. O take de 1,20 s não cabe sem alterar a animação, o que foi vetado.
- **Como:** cópia, nunca o original: `ffmpeg -i sfx_meteor_descent_01.wav -ss 0 -t 0.25 -af "afade=t=in:d=0.005,afade=t=out:st=0.23:d=0.02" -ac 1 -ar 44100 -sample_fmt s16`. Mantém os **primeiros 0,25 s** (ataque e subida do silvo), com fade-in de 5 ms e fade-out de 20 ms contra clique. Sem time-stretch, sem pitch, sem edição de conteúdo. Pico −2,0 dBFS, RMS médio −14,6 dB. O original de 1,2 s fica no mesmo diretório (`sfx_meteor_descent_01.wav`, não referenciado por nenhum evento) e o MP3 original, na pasta de originais.
- **Disparo:** `cue_if_defined(&"card.fire_fall")` em `FireMeteor._begin_fall()` (uma linha; **silencioso no banco atual**, onde o evento não existe). O impacto (`card.fire_hit`, em `_impact()`) permanece **independente**, uma vez por meteoro.
- **Limitação a ouvir:** um corte de 0,25 s do silvo termina no ar, sem o "arrasto" final que o take completo tem; a cauda do impacto cobre. Se ficar curto/abrupto, alternativas (iniciar o take cheio na conjuração) exigem decisão sua.

### Pico de −0,1 dBFS no impacto do meteoro (investigação, original intocado)
O ingest sinalizou `pico −0,1 dBFS` (medido no MP3 decodificado). Em sample no WAV de runtime: **uma única amostra** a −0,16 dBFS (32 153/32 768), aos 24,9 ms (o transiente); **0 amostras clipadas** (|x| ≥ 32 767); nenhuma outra amostra a menos de 100 LSB do pico. Não é clipping: é um transiente isolado de MP3 com margem de 0,16 dB. **No jogo** o evento entra com −7,5 dB, ficando em torno de −7,7 dBFS antes do bus; no teste de estresse (§4) o Master chegou a −3,2 dBFS com tudo junto. Ação: **nenhuma alteração no arquivo**; o ganho do evento já dá folga. **Não medido:** true peak (inter-sample) em 4× — a medição `ebur128` não retornou valor nesta rodada.

## 3. Resultados dos testes

| Verificação | Resultado |
|---|---|
| Suíte completa em 12 lotes isolados (AppData descartável) | **894 casos, 0 falhas, 0 erros, 0 skipped.** Pico de RAM do Godot 1 137 MB, mínimo de RAM livre 1,72 GB, nenhum aborto por memória (`evidence/suite_summary.txt`, `evidence/suite_batches/`). Orphans (lotes 4, 5, 10, 11, 12: 63/17/6/23/64) são do gdUnit, sem falha; não os investiguei. Comparação com a V0.5: 888 casos; não reconciliei a diferença exata de contagem (+6) arquivo a arquivo. |
| `tests/test_audio_polish_v03.gd` (6 casos) | arquivos carregam com a duração recuperada; padrão = banco atual e sem evento de queda; eventos V0.3 válidos, **bus do tiro básico = Player**, recurso base não mutado e rollback sem resíduo; **5 cues de espinho → 1 voz** (e banco atual intacto: >1); cópia de queda = `fall` real (0,25 s) e original de 1,2 s mantido; queda e impacto independentes; indicador só após uso do A/B |
| `check_export -Boot` (pacote real) | passou: sem arquivo de desenvolvimento, boot sem erro de script, `CATALOG_SMOKE_OK 6`, `WORLD_SMOKE_OK 9`, `REGION_SMOKE_OK 9`. (A 1ª tentativa estourou os 240 s, provavelmente reimportando os assets novos; a 2ª passou em 4 min 17 s.) |

## 4. Gates

| Gate | Estado |
|---|---|
| G-A IDs/hash/codec/duração | **Verificado** (6/6). Licença comercial: **NÃO VERIFICADA**. |
| G-B transientes/clipping/headroom | Executado: 0 amostras clipadas nos 7 WAV; picos em dBFS: cast −6,5, hit −0,5, earth −6,2, water −2,0, descent −0,8, fall_adapted −2,0, impact −0,2 (sample); ver investigação acima. A/B de nível: igualado por RMS. |
| G-C tiro/impactos | Gatilhos reais conferidos (anexo §7) e testados; bus Player mantido. **Sync percebido: NÃO EXECUTADO (escuta).** |
| G-D terra/água/meteoro | Testados tecnicamente (1 ruptura/conjuração, impacto de água inalterado, queda 0,25 s + impacto independente). **Qualidade: escuta.** |
| G-E combate intenso, polifonia, mix | `tools/diag/audio_stress_probe.ps1`, 14 s sintéticos com música, `--audio-driver Dummy`: banco atual máx. 15 vozes, pico Master −2,3 dBFS; banco V0.3 máx. 15 vozes, pico Master −3,2 dBFS; 0 clipping; V0.3 recusa 40 cues de espinho (cooldown, intencional) e **não recusou nenhum outro evento**. **Ducking da música (falha intermitente do AUDIO-M1): NÃO EXECUTADO/NÃO MEDIDO.** Probe não é escuta nem prova balanceamento. Evidência: `evidence/stress_current.txt`, `stress_v03.txt`. |
| G-F regressão e save V0.5 | Suíte 894/0 (acima). Relação de branches abaixo. Nenhum baseline visual tocado; balanceamento inalterado. |
| G-G escuta e aprovação de Mateos | **PENDENTE.** |

### Save V0.5 não reintroduzido
`git merge-base --is-ancestor c93716ed HEAD` → verdadeiro: a `feature/audio-polish-v03` **contém** o commit do save V0.5 (`feature/save-v05`, `c93716ed`), com `Globals._dev_deck_default()` falso por padrão e `reset_campaign_state`. A build é gerada desta branch; `test_save_v05_root_cause` (3) e `test_save_v05` (25) passam na suíte acima. O perfil usado pelo playtest é separado (`--profile=audio-m1`).
**Não feito:** não joguei o fluxo Novo Jogo na build exportada (só testes e a probe da V0.5).

## 5. Build de playtest

`D:\Dev\Gamedev\_tools\omdc-audio-m1\` (gerada por `tools/build-audio-playtest.ps1`; fora do repositório; **desktop, Windows, requer o Godot 4.7.2 instalado**): `Jogar.bat` (banco ATUAL), `Jogar_AB_v03.bat` (começa no V0.3), `Jogar_painel_de_audio.bat`, `Jogar_atalhos_de_teste.bat`, `LEIA-ME.txt`. End alterna em todos. O PCK contém os 7 WAV de `polish_v03` (originais MP3 não vão no pacote). Não é APK.

## 6. O que ouvir (checklist para Mateos)
1. Tiro básico: caráter e nível × atual; cast em rajada (cooldown 0,06 s, 3 vozes) sem empilhar áspero.
2. Impacto básico em inimigo × parede (parede continua o som atual).
3. Espinhos: uma ruptura com cauda natural; começa no 1º espinho, 5 espinhos visuais depois. Faz sentido, ou prefere ancorar no último espinho?
4. Água: splash no impacto.
5. Meteoro: o silvo de 0,25 s durante a queda e o impacto independente; o impacto em relação ao atual (ganho −7,5 dB × atual +5,5 dB com outro asset).
6. Níveis relativos à música e entre si (ajustes finos por `Jogar_painel_de_audio.bat`).
7. Ducking da música durante combate intenso (ponto não medido).

## 7. Anexo — auditoria de gatilhos (feita antes da integração; as decisões estão no §2)
| Família | Evento real hoje | Gatilho no código | Observação para a integração |
|---|---|---|---|
| POL_010 tiro básico | `combat.player_cast` (bus Player, −2,5 dB, 3 vozes, cooldown 0,06) | `PlayerAudio.cast` (`player_audio.gd:90`), só quando o projétil realmente sai | Substituição direta do arquivo do evento. Doc propõe Combat/−8 dB/2 vozes; o bus real é `Player`: manter o bus e ajustar o ganho pelo A/B. |
| POL_011 impacto básico | `combat.hit_enemy` (Combat, −5 dB, 4 vozes); parede = `combat.hit_wall` | `projectile.gd:230-233` | Parede e inimigo já são eventos distintos (G-C). |
| POL_012 espinhos | `card.earth_hit` **por espinho** (com rampa de volume/pitch), `card.earth_cast` no lançamento | `earth_spikes.gd:142` | **Divergência:** o doc quer **uma ruptura por lançamento**; hoje cada espinho (5, intervalo 0,08 s, total 0,4 s) emite o cue, com progressão de pitch/volume desenhada. O take V0.3 dura 1,08 s com 3 estalos. Tocá-lo uma vez no primeiro espinho exige **mudar a regra atual** (silenciar os cues por espinho): decisão de Mateos após escutar; não alterei. |
| POL_013 splash | `card.water_hit` (Combat, −1 dB, 3 vozes) | `projectile.gd:233` (`HIT_EVENT`) | Impacto já separado do `card.water_cast` (lançamento). Troca de arquivo do `water_hit`. |
| POL_014 meteoro queda | **não existe evento** (docs/audio.md: "queda do meteoro: sem asset dedicado") | `fire_meteor.gd`: fase `conjuring` (0,33 s) → `falling` (`_begin_fall`, `fall_time` 0,25 s padrão) → `impact` | **Divergência de duração:** o take dura 1,20 s, a queda real dura ~0,25 s (e a sequência inteira conjuração+queda ~0,58 s). Para terminar na colisão ele teria de começar ~0,6 s antes da queda (na conjuração) e ficaria mais longo que o conjunto. Não alterei a animação para justificar o áudio; decidir após escutar (cortar/encurtar ou iniciar na conjuração). Novo evento `card.fire_fall` seria necessário. |
| POL_015 meteoro impacto | `card.fire_hit` (Combat, +5,5 dB, 1 voz, cooldown 0,1) | `fire_meteor.gd:196` em `_impact()`, uma vez por meteoro | Já é uma vez por meteoro, independente de alvos. O ganho atual (+5,5 dB) é de um asset antigo: o novo exigirá recalibrar. |

Também há `card.sacrifice` etc. (V0.2) no código, sem arquivos novos para eles.


## 8. Nota histórica
A versão anterior deste documento (commit `b57a048d`) registrava o bloqueio da recuperação; foi resolvida pelo script acima.
