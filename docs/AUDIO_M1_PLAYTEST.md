# AUDIO-M1 — Playtest de áudio e game juice

**Estado: PRONTO PARA ESCUTA MANUAL. NÃO APROVADO.** A aprovação definitiva depende da avaliação manual de Mateos. Testes
automatizados passando provam gatilhos, limites, pausa, volumes e integridade de arquivos — **não** a qualidade artística.
Fonte de referência: `OMDC_Audio_Handoff_V07.md` (Drive, lido integralmente nas seções 1–5 e 7). Branch `demo/v22-earth-spikes`.

## 1. O que já existia e o que o M1 fez
O áudio foi integrado no Sprint 11 (arquitetura `GlobalAudio` + `SoundEvent`; guia e tabela completa evento→arquivo→bus→dB em
`docs/audio.md`). O AUDIO-M1 **não regenerou nada nem gastou crédito**: re-validou os assets contra o handoff, fechou uma lacuna de
gatilho, preparou o pacote de playtest e registrou o que falta ouvir.

## 2. Arquivos integrados (verificação independente, somente leitura)
Script novo: `tools/audio/verify_m1.py` (originais × manifesto de runtime × recursos de evento). Resultado desta rodada:

| Verificação | Resultado |
|---|---|
| Originais do handoff (§7) presentes e não vazios | **114/114** (`_tools/omdc-v22/audio-recovery/originals`) |
| SHA-256 dos originais = `src_sha256` do `runtime_manifest.json` | **114/114 sem divergência**; 114 hashes distintos (sem take duplicado) |
| Cópias de runtime com cabeçalho válido | **111** (107 WAV + 4 OGG: 3 masters + 1 ambiente); 3 takes excluídos por avaliação técnica do Sprint 11 (`footstep_01`, `footstep_04`, `ui_navigate_02`) |
| Recursos `audio/events` + `audio/themes` | 61 recursos, 113 referências de arquivo, **todas resolvem** |
| Geração/créditos | nenhuma; originais não foram alterados |

Música: **Ecos do Vazio (MUS_001) integral**, um único arquivo (`mus_void_echoes_master_01.ogg`; introdução 6,78 s + laço de 12
compassos a 70 BPM; `layers` com 1 faixa). **Sem Demucs e sem stems.** MUS_002 (menu) e MUS_003 (encerramento) também integrais.

## 3. Eventos e gatilhos reais (57 eventos)
Cada evento é emitido por `GlobalAudio.cue(id)` no ponto de confirmação da jogabilidade (não por input bloqueado nem por animação):
tiro/impacto (`projectile.gd`, `player_audio.gd`, magias), dano/cura/mana/cartas/passos (`player_audio.gd`), inimigos
(`enemy_eye.gd`, `enemy_tri_eye.gd` via `swing_started`), chefe (`void_boss.gd`, `void_tentacles.gd`, `boss_encounter.gd`),
Monstro/ultimate (`player_ultimate.gd`, `sausage_monster.gd`), área limpa (`encounter_controller.gd`), melhoria
(`upgrade_fx.gd`), inventário (`tarot_ritual.gd`), narrativa (`region.gd`, `lilia.gd`, `boss_encounter.gd`).

**Alteração de código deste marco:** `gui/pause_screen.gd` — `ui.resume` tocado na retomada real do menu de pausa legado (par de
`ui.pause`). Nenhuma mecânica, baseline ou balanceamento foi tocado.

**Eventos aprovados no handoff sem gatilho real (não inventei mecânica para encaixar som):**
| Evento | Motivo |
|---|---|
| `ui.navigate` (SFX_035) | não há navegação de menu por cursor/teclado com ponto único de transição |
| `ui.results` (SFX_042) | não existe tela de resultados; a tela final (`DemoEnd`) é texto + música de encerramento |
| `world.portal_open` (SFX_018) | candidato: `BossEncounter._make_portal`, que já toca `story.void_complete` — **decisão artística de Mateos** (sobreposição) |
Lacunas herdadas (sem asset): Xamã, queda do meteoro, rugido de transição de fase do chefe; TriEye sem estado de alerta.

## 4. Controles independentes de volume
Inventário (Tab) → botão **Áudio**: Geral, **Música**, **Efeitos**, Ambiente + mudo; persistem em `user://audio_settings.cfg`
(`GlobalAudio.set_user_volume`, buses Master/Music/Ambience/SFX; Combat/Player/UI são buses de projeto sob SFX). Cobertos por
`tests/test_audio_settings.gd` (5) e `tests/test_audio_system.gd`.

## 5. Build de playtest
`tools/build-audio-playtest.ps1` → `D:\Dev\Gamedev\_tools\omdc-audio-m1\` (fora do repositório). Usa o preset real
(`check_export.ps1 -Boot`: **PASS — nenhum arquivo de desenvolvimento no pacote; boot do pacote sem erro de script/parse**; PCK 55,9 MB,
8.208 arquivos). **Não é um .exe**: não há export templates do Godot instalados; os lançadores executam o PCK com o Godot 4.7.2
instalado (`Jogar.bat`, `Jogar_painel_de_audio.bat` com overlay de eventos/vozes, `Jogar_atalhos_de_teste.bat` com F1–F6 para saltar às
regiões, F9 derrota encontro/chefe). Perfil separado `audio-m1` (o perfil real não é tocado). Observação: o PCK foi montado a partir da
**árvore de trabalho**, que inclui alterações de terceiros ainda não commitadas (Xamã, lobby, project.godot).
Gerar um .exe distribuível exige instalar export templates (decisão/ação do usuário) e, antes de qualquer distribuição, **verificar a
licença comercial do áudio (NÃO verificada)**.

## 6. Testes executados
| Teste | Resultado |
|---|---|
| `verify_m1.py` (integridade, §2) | PASS |
| gdUnit: `test_audio_system` (16), `test_audio_mix` (3), `test_audio_settings` (5) | 24/24 em 2 execuções do conjunto e 2 do `test_audio_system` isolado; **1 falha intermitente em 1 de 5 execuções** (§7) |
| `check_export.ps1 -Boot` | PASS |
| Cenário visual `combat_shot_audio` (janela real) | PASS (`expectations_only`, 0 erros de motor, **sem baseline**: nenhum baseline criado/alterado) |
| `tools/check.ps1` (parse/lint/format) | PASS |
| Pacote reconstruído após a alteração (`ui.resume`): PCK SHA-256 `77BA6818D58FA4678652F76ED2BAD5E2537CA60E9200AA826FA4AF8CC773B400` | PASS (mesmos checks do §5 + 6 cartas pelo catálogo) |
NÃO EXECUTADO: sessão de escuta, gravação de gameplay com áudio (a infraestrutura captura imagem, não áudio), medição de clipping/picos
em combate intenso, validação de loop por ouvido, regressão completa de baselines.

## 7. Problemas encontrados
1. **Teste intermitente** `test_audio_system > test_user_volumes_are_clamped_persisted_and_only_for_the_player_buses`: falhou uma vez
   (bus Music −10,615 dB × esperado −10,46 ±0,05) numa execução simultânea à exportação; 4 reexecuções passaram. Causa provável: ducking
   (tween de `GlobalAudio.duck`) em curso — dependência de tempo do teste, não defeito comprovado do produto. Não foi alterado para forçar
   aprovação; registrado como pendência de isolamento do teste.
2. `ui.unavailable`: takes fracos elevados +20/+24 dB — **precisa de escuta**.
3. Três eventos sem gatilho real (§3); lacunas de asset (§3).

## 8. Impedimentos técnicos
* Sem export templates → sem .exe (PCK + lançadores).
* Sem captura de áudio nos cenários → qualidade/mixagem só por escuta humana.
* Stems/Demucs: adiados por decisão do usuário; música sem camadas reais (ganho conservador por estado).
* Licença comercial dos áudios não verificada (obrigatório antes de distribuir).

## 9. Roteiro de escuta para Mateos (marque aprovado/ajustar)
1. Música: Ecos do Vazio no Vazio (introdução → laço; emenda audível? fadiga em sessão longa?), transição ao entrar em combate/chefe, volume vs. efeitos (Inventário → Áudio: mexa Música e Efeitos separadamente).
2. Combate: tiro de cada elemento (básico/água/terra/fogo), impactos (inimigo/parede), morte de inimigo, mana (pickup/cheia), dano e vida crítica, cartas (selecionar/esgotada/embaralhar), cura.
3. Inimigos: alerta, preparação, tiro, golpe corpo a corpo, repetição/cansaço dos takes.
4. Mundo: área limpa, melhoria, ponte/travessia, abertura/fechamento do inventário, pausa legada (ui.pause/resume).
5. Chefe e Monstro: aparição, preparação/impacto dos tentáculos, derrota, despertar, ultimate (início/golpes/passos/fim), purificação, conclusão.
6. Marque: **`ui.unavailable`**, volume do `story.awakening` (+9 dB), `fire_hit` (+5,5 dB), e as lacunas (Xamã/meteoro/transição de fase).
Decisão pendente: ligar `world.portal_open` ao portal após o chefe?
