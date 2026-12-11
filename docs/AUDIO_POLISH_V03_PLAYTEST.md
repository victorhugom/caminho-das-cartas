# Audio Polish V0.3 — playtest (2026-12-11)

**Estado: BLOQUEADO NA RECUPERAÇÃO DOS BINÁRIOS. Nada integrado, nenhuma build preparada, NÃO APROVADO.** A aprovação final depende da escuta de Mateos.

Fontes lidas (Drive): `OMDC_Audio_Combat_Polish_V03.md`, `OMDC_Audio_Polish_Manifesto_37.csv` (cópia em `docs/audio-polish-v03/`), `OMDC_Audio_Polish_V02_R02.md` (**não li o conteúdo**: as 31 linhas V0.2 vieram só do manifesto CSV; sem binários, a leitura não mudaria o resultado desta rodada), `00B_ATUALIZACAO_AUDIO_114_VERIFICADOS.md`, trecho de exportação do `OMDC_Audio_Handoff_V07.md`.

## 1. Bloqueio: por que os 6 (e os 31) takes não foram recuperados

O procedimento usado nos 114 originais exige **uma** destas vias (Handoff V07 §2): (a) a ferramenta do conector ElevenLabs `creative_get_flow_run_status` (devolve `media[].master_url` assinada), (b) a interface web autenticada do Flow, (c) pasta local sincronizada. Nesta sessão:

| Via | Resultado |
|---|---|
| Conector ElevenLabs (`creative_get_flow_run_status`) | **Não disponível**: busca de ferramentas por "elevenlabs" e pelo nome da ferramenta não encontrou nada. |
| Navegador autenticado (Claude in Chrome / built-in) | Sem ferramentas de navegador nesta sessão. |
| Drive | Os 6 V0.3 e os 31 V0.2 **não estão** (só o ZIP dos 114, SHA-256 `b159ce87…56cc`, e os documentos/CSV). Nenhum MP3 `Polish`. |
| Disco local | Nenhum arquivo `sfx_*_polish_*`, `sfx_earth_spikes_rupture_*`, `sfx_meteor_*_01`, `sfx_water_splash_*` em `D:\Dev\Gamedev` ou Downloads. |
| API direta com chave | Não tentei: não há chave configurada e não procuro credenciais (regra do handoff: nunca pedir/colar tokens). |

Não gerei, não regenerei, não gastei créditos e **não fabriquei substitutos**. A confirmação de que os 31 takes V0.2 já foram recuperados também não é possível: **não estão** em lugar nenhum acessível (o banco de runtime atual é só o dos 114).

### O que preciso (exportação manual mínima, sem crédito)
Do Flow `JCrJlbeNjuP9oteQJZ6d`, baixar os **6 MP3 V0.3** (sessions no CSV: `lYf4Abp3…`, `EEu0C9zV…`, `mjSdr0sY…`, `H38dKq3f…`, `9EN1BU8A…`, `Tl7QjavX…`) para uma pasta, p.ex. `D:\Dev\Gamedev\_tools\omdc-audio-polish\V03\Originals\` (ou subir ao Drive), mantendo os nomes-base do manifesto. Opcional: os 31 V0.2 em `...\V02\Originals\`. Alternativa: rodar a sessão em que o conector ElevenLabs esteja ativo. Depois:

```
python -I tools/audio/ingest_polish.py docs/audio-polish-v03/OMDC_Audio_Polish_Manifesto_37.csv <pasta_originais> <pasta_saida> --revision V03
```
Isso preenche `manifesto_verificado.csv` (SHA-256, codec, duração, pico) e cria os WAV de runtime (PCM 16 bit, 44,1 kHz, mono, sem normalizar). Faltando algum arquivo, sai com código 2 e lista os ausentes.

## 2. O que foi feito sem os binários
1. **Ferramenta de ingestão/verificação** `tools/audio/ingest_polish.py`. Testada com: pasta vazia (6 × MISSING, exit 2); 2 tons **sintéticos de teste** (válidos → 2 `yes`, WAV gerado, pico medido) e 1 arquivo corrompido (→ `INVALID`). Os tons de teste ficaram no scratch e **não** estão no repositório nem em runtime.
2. **Auditoria dos eventos e gatilhos reais** (§3), confrontada com o código, para a integração assim que os arquivos chegarem.
3. **Plano A/B e rollback** (§4/§5).

## 3. Auditoria: eventos reais × proposta do documento

| Família | Evento real hoje | Gatilho no código | Observação para a integração |
|---|---|---|---|
| POL_010 tiro básico | `combat.player_cast` (bus Player, −2,5 dB, 3 vozes, cooldown 0,06) | `PlayerAudio.cast` (`player_audio.gd:90`), só quando o projétil realmente sai | Substituição direta do arquivo do evento. Doc propõe Combat/−8 dB/2 vozes; o bus real é `Player`: manter o bus e ajustar o ganho pelo A/B. |
| POL_011 impacto básico | `combat.hit_enemy` (Combat, −5 dB, 4 vozes); parede = `combat.hit_wall` | `projectile.gd:230-233` | Parede e inimigo já são eventos distintos (G-C). |
| POL_012 espinhos | `card.earth_hit` **por espinho** (com rampa de volume/pitch), `card.earth_cast` no lançamento | `earth_spikes.gd:142` | **Divergência:** o doc quer **uma ruptura por lançamento**; hoje cada espinho (5, intervalo 0,08 s, total 0,4 s) emite o cue, com progressão de pitch/volume desenhada. O take V0.3 dura 1,08 s com 3 estalos. Tocá-lo uma vez no primeiro espinho exige **mudar a regra atual** (silenciar os cues por espinho): decisão de Mateos após escutar; não alterei. |
| POL_013 splash | `card.water_hit` (Combat, −1 dB, 3 vozes) | `projectile.gd:233` (`HIT_EVENT`) | Impacto já separado do `card.water_cast` (lançamento). Troca de arquivo do `water_hit`. |
| POL_014 meteoro queda | **não existe evento** (docs/audio.md: "queda do meteoro: sem asset dedicado") | `fire_meteor.gd`: fase `conjuring` (0,33 s) → `falling` (`_begin_fall`, `fall_time` 0,25 s padrão) → `impact` | **Divergência de duração:** o take dura 1,20 s, a queda real dura ~0,25 s (e a sequência inteira conjuração+queda ~0,58 s). Para terminar na colisão ele teria de começar ~0,6 s antes da queda (na conjuração) e ficaria mais longo que o conjunto. Não alterei a animação para justificar o áudio; decidir após escutar (cortar/encurtar ou iniciar na conjuração). Novo evento `card.fire_fall` seria necessário. |
| POL_015 meteoro impacto | `card.fire_hit` (Combat, +5,5 dB, 1 voz, cooldown 0,1) | `fire_meteor.gd:196` em `_impact()`, uma vez por meteoro | Já é uma vez por meteoro, independente de alvos. O ganho atual (+5,5 dB) é de um asset antigo: o novo exigirá recalibrar. |

Também há `card.sacrifice` etc. (V0.2) no código, sem arquivos novos para eles.

## 4. Plano de integração A/B (a executar quando os binários existirem)
- Originais em `Audio/Polish_V03/Originals` (fora de `res://`), runtime candidato em `assets/sounds/polish_v03/` (WAV da ferramenta).
- Seleção A/B por **argumento/variável de ambiente** lida pelo `GlobalAudio` já existente (`OMDC_AUDIO_BANK=v03`), que troca somente o arquivo de 5 eventos (`combat.player_cast`, `combat.hit_enemy`, `card.earth_hit`, `card.water_hit`, `card.fire_hit`) mantendo bus/limites; padrão = banco atual. Sem segundo autoload, sem apagar nada.
- Alterações de gatilho (espinhos uma vez por lançamento; evento de queda do meteoro) só com aprovação, depois da escuta.

## 5. Rollback
Nenhum arquivo do jogo foi alterado nesta rodada. Quando houver integração: o banco anterior permanece intacto; voltar = não definir `OMDC_AUDIO_BANK` (ou `git checkout` do `.tres`).

## 6. Gates
| Gate | Estado |
|---|---|
| G-A (37 IDs conferidos, binário recuperado, hash/codec/duração, licença) | IDs e prompts conferidos contra o manifesto (37 linhas: 31 V0.2 + 6 V0.3, 6 V03 verificadas por contagem). **Binários: NÃO RECUPERADOS. Hash/codec/duração/licença: NÃO VERIFICADOS.** Licença comercial continua **não verificada**. |
| G-B transientes/clipping/headroom/A-B | NÃO EXECUTADO (sem arquivos) |
| G-C tiro/impactos | NÃO EXECUTADO (gatilhos auditados no código, §3) |
| G-D terra/água/meteoro | NÃO EXECUTADO (divergências de duração/gatilho registradas, §3) |
| G-E combate intenso, polifonia, ducking Music (falha intermitente do AUDIO-M1) | NÃO EXECUTADO |
| G-F regressão V0.2, volume persistente, testes, build | Nada alterado no jogo; suíte da V0.5: 888/0 (ver `docs/save-v05/`). Build de playtest **não** preparada. |
| G-G escuta e aprovação de Mateos | PENDENTE |

Música aprovada, sistemas existentes e áudios anteriores: intactos. Sem gameplay alterado, sem baselines tocados.
