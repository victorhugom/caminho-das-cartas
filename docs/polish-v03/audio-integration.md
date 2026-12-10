# Preparação para os novos efeitos sonoros (Polish V0.3)

**Estado: PREPARADO, NÃO INTEGRADO.** Nenhum arquivo de áudio novo foi criado, substituído ou simulado. Os arquivos reais
(ElevenLabs) ainda não foram entregues. Eventos sem arquivo ficam **mudos** (`GlobalAudio.cue_if_defined`): nada de
placeholder, nada de aviso no log. Quando `audio/events/<id>.tres` existir (`tools\edit-sound.ps1`), o som passa a tocar
sem mudar código.

| Efeito previsto | Evento | Situação | Ponto de integração |
|---|---|---|---|
| Vocalização de dano do Maguinho | `player.hurt_voice` (novo) | gancho pronto, **sem arquivo** | `PlayerAudio._on_health_changed` (só em perda real, não fatal, não shuffle) |
| Impacto de dano | `player.hurt` (existe, arquivo atual) | trocar os takes pelo arquivo novo | idem |
| Morte do Maguinho | `player.death` (existe) | trocar os takes | `PlayerAudio._on_health_empty` (vida zerou; sem `hurt` junto) |
| Dissolução ácida do inimigo | `enemy.death` (existe, atual) / `enemy.dissolve` (reservado) | trocar takes ou criar o evento | `EnemyEye`/`EnemyTriEye` ao morrer (`GlobalAudio.cue(&"enemy.death", self)`) |
| Materialização do inimigo | `enemy.materialize` (novo) | gancho pronto na arquitetura de spawn, **sem arquivo** | `Materialization` (ver `spawn-materialization.md`) |
| Sacrifício de vida no shuffle | `card.sacrifice` (novo) | gancho pronto, **sem arquivo** | `PlayerAudio._on_health_changed` com `Health.loss_reason == &"sacrifice"` |
| Embaralhamento mágico | `card.shuffle` (existe) | trocar takes | `TarotRitual._play("shuffle")` |
| Revelação das cartas | `ui.card_pick` (existe, "deal") / `card.reveal` (reservado) | trocar takes ou criar o evento | `TarotRitual` (`SOUND_EVENTS`) |
| Coleta comum | `card.acquire` (existe) | trocar takes | `PlayerAudio._on_pickup_reported` |
| Descoberta inédita | `card.discover` (novo) | gancho pronto, **sem arquivo** | `CardDiscoveryOverlay`, no instante do impacto |

## Regras garantidas por teste (`tests/test_audio_hooks.gd`)
- O áudio de dano só toca quando o jogador **perde vida de fato** (a tentativa absorvida/invulnerável não chega a `Health`).
- Golpe **fatal** toca só `player.death`: sem `player.hurt` nem `player.hurt_voice` por cima.
- O **shuffle** paga 1 de vida com `Health.loss_reason = &"sacrifice"`: toca `card.sacrifice` (quando houver arquivo) e
  **não** toca dano. Antes desta etapa o shuffle tocava `player.hurt` (a voz de dano) — corrigido.
- Evento sem arquivo = silêncio, `false`, sem placeholder.

## Como integrar quando os arquivos chegarem
1. Colocar os WAV/OGG em `assets/audio/sfx/...` (não alterar arte/áudio aprovados já existentes sem pedido).
2. `.\tools\edit-sound.ps1` para criar o `.tres` do evento novo (ou trocar `variants` do existente), bus `Player`/`Combat`/`UI`.
3. Rodar `tests/test_audio_system.gd` (valida todos os eventos) e `tests/test_audio_hooks.gd`.
4. Licença comercial dos arquivos novos: registrar em `docs/audio.md` (não verificada aqui).
