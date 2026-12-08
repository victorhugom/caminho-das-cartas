# V22 — Fogo V04: meteoro no ponto do cursor (D-112)

Data: 2026-12-08 · Branch: `demo/v22-earth-spikes` (sem push) · Estado: **entregue para playtest** (validação proporcional; ver [sprint-02-fire-meteor.md](sprint-02-fire-meteor.md)). Aguardam: aprovação visual/baselines e playtest do diretor; som.

## Origem e decisão

- Handoff V22 (`OMDC_Handoff_Mestre_V22.md` §4): "Fogo: meteoro cai sobre o alvo; área; não projétil de trajetória reta". Arte aprovada: `fogo_v04.zip` (3 folhas 256×32, 8 quadros 32×32, 12 FPS, pivô (16,16), `percurso` com a cabeça para +X). Copiada byte a byte para `assets/props/projectile/fire_v04/` (SHA-256 idêntico ao do pacote); nada foi regenerado.
- Diretor, 2026-12-08 (Sprint 02): parâmetros iniciais autorizados e **paredes protegem** (diferente da proposta do Sprint 01B, que dizia que não bloqueavam nem protegiam).
- Plano técnico anterior: [fire-v04-technical-plan.md](fire-v04-technical-plan.md) (proposta; este documento é o que foi realmente implementado).

## Regra implementada

| Parâmetro | Valor | Onde |
|---|---|---|
| Entrega | `AbilityDef.Delivery.METEOR` | `AbilityTuning._DELIVERY` |
| Dano | 2,5, **só no impacto**, no máximo uma vez por inimigo (o `Health` carrega a fração: 2 PV agora, 0,5 guardado) | `AbilityTuning._TABLE` (inalterado) |
| Custo / usos | 12 MP / usos da carta **inalterados** (`card_config_fire_shoot.tres` não foi tocado) | `_TABLE` |
| Recarga | **0,50 → 0,90 s** (a única mudança de balanceamento; provisória) | `_TABLE` |
| Alcance | 48–192 px a partir da carta orbital (`target_point()` limita o cursor; sem cursor, o alcance máximo ao longo da mira) | `FIRE_METEOR_RANGE_MIN/MAX` |
| Raio do impacto | 32 px | `FIRE_METEOR_RADIUS` |
| Tempo | conjuração 0,33 s (na carta) + queda 0,25 s = impacto **0,58 s** após o clique | `FIRE_METEOR_CONJURE/FALL` |
| Queda | vertical, de 160 px acima do ponto, curva quadrática (acelera); `percurso` girado 90° (cabeça para baixo) | `FIRE_METEOR_FALL_HEIGHT` |
| Impacto | arte `impacto` em **2×** (64 px = o diâmetro da área de dano), 12 FPS nativo | `FIRE_METEOR_IMPACT_SCALE` |
| Ponto | confirmado no clique e **fixo**: não persegue ninguém nem acompanha o jogador | `FireMeteor.impact_point` |

### Obstáculos e validade do alvo (paredes protegem)

- **Ponto ilegal** = dentro de um colisor de parede/móvel **ou** sem linha reta livre desde os pés do jogador (um raio nas camadas 3+4, as mesmas do `CardAim.obstacle_mask`). O clique é **recusado**: não gasta mana, não conta uso, não inicia recarga, não cria o efeito; a carta treme (`play_fizzle`) e `Player.meteors_refused` conta a recusa. Isso impede atingir salas fechadas através da parede.
- **Proteção no impacto:** cada alvo dentro do raio só leva o dano se houver linha reta livre entre o centro do impacto e os **pés** dele (plano do chão, o mesmo critério da Terra). Inimigo separado do centro por parede não recebe dano (`targets_shielded` conta).
- Reaproveita a infraestrutura existente: consultas físicas diretas (`intersect_point`, `intersect_ray`, `intersect_shape`) nas máscaras de parede e de hurt box; nenhum sistema novo.
- **Área jogável:** não existe, hoje, uma região de navegação consultável nas cenas (nenhum `NavigationRegion2D` nos `.tscn`). Fora da área jogável é, na prática, atrás/dentro dos colisores de parede que cercam as masmorras, e portanto já é recusado pela regra acima. **Limitação:** um ponto num vazio sem parede (ex.: o playground de teste, que não tem borda) é aceito.
- **Limite conhecido:** se os pés do jogador estiverem *dentro* de um colisor de parede (caso já conhecido da Terra), o raio começa num corpo e a conjuração é recusada.

### Antecipação e leitura visual

- **Enquanto o Fogo é a carta selecionada**, a mira mostra um anel de pixel art (quadrados de 1 px em pixels inteiros, tracejado) no ponto que seria atingido; fica **vermelho** quando o clique seria recusado (sem mana ou ponto ilegal). Para qualquer outra carta nada aparece (`CardAim.PreviewStyle.METEOR`, reaproveita `show_preview`).
- **Depois do clique** o ponto ganha o marcador fixo: o anel da área completa + um segundo anel que **fecha** sobre o centro até o instante do impacto (progresso 0 → 1 em 0,58 s) + um ponto central. Não há arte de telegrafia no pacote: o marcador é procedural.
- Conjuração na carta orbital (`conjuracao` esticada para 0,33 s, acompanha a carta se a mira muda), queda com luz laranja (`PointLight2D` com a textura de luz do projeto) que viaja com o meteoro, flash de luz e fagulhas (`CombatFx.burst`) no impacto. O feedback de dano é o do sistema atual (`HurtBox.take_hit`: flash, números, recompensa de mana, telemetria).
- Os efeitos se removem sozinhos ao fim da animação de impacto (`finished`).
- Observação visual: o playground de teste tem um `CanvasModulate` (0,41; 0,80; 0,83) que esverdeia o laranja onde não há luz; a luz quente do meteoro compensa. As masmorras reais usam o ambiente delas.

## Arquitetura

- `player/abilities/fire_meteor.gd` (`FireMeteor`, novo): relógio próprio em `_process` (segue `Engine.time_scale` e pausa com a árvore), fases `conjuring → falling → impact → done`, sondas (`phase`, `has_impacted`, `elapsed`, `impact_point`, `targets_damaged`, `targets_shielded`) e as funções estáticas `target_ok`, `line_clear`, `sync_preview`, `draw_ring`.
- `AbilityDef`: `Delivery.METEOR` e `target_range_min`; `AbilityTuning`: tabela de entrega, constantes `FIRE_METEOR_*`, texto da carta.
- `Player._cast`: o ramo `METEOR` valida o ponto (via o mesmo caminho de recusa dos tiros bloqueados, sem gastar nada) e chama `FireMeteor.cast`; todo o resto do pipeline (mana, recarga, telemetria, som de disparo, recuo da carta) é o do tiro comum. `_sync_shot_preview` mantém o anel.
- `CardAim`: `PreviewStyle`, `preview_range_min` (o `target_point()` respeita o mínimo de 48 px). Os cartões TARGETED continuam com a linha tracejada.
- **Auxiliares compartilhados:** nenhum foi extraído do código da Terra. O dano em área da Terra (`_hurt_around`) e o do meteoro (`_hurt_area`) divergem em um ponto essencial (a verificação de parede) e somam ~15 linhas cada; extrair agora acoplaria duas habilidades por pouco benefício. Reavaliar quando houver um terceiro uso.
- Arena de playtest: `player/abilities/fire_playtest.gd` (estende a arena da Terra, que permanece intacta).

## Testes

- gdUnit: `tests/test_fire_meteor.gd` (16 casos: números da carta, nada antes do impacto, impacto em 0,58 s, uma vez por inimigo, vários inimigos, raio de 32 px, parede protege, parede ao lado não protege, plano dos pés, entra/sai antes do impacto, ponto fixo e queda vertical, arte 2× = área, limpeza, alvo invulnerável, ponto em parede, ponto atrás de parede, parede além do ponto), `tests/test_fire_meteor_player.gd` (10: mana/recarga/sem projétil, ponto fixo, recarga bloqueia, sem mana, recusas sem custo, limites 48/192, anel só com o Fogo, anel vermelho, demais cartas intactas), `tests/test_fire_playtest.gd` (5). Nove asserções antigas foram atualizadas pelas mudanças intencionais (recarga, Fogo deixou de ser projétil, texto da carta, anel do Fogo depois de uma carta TARGETED).
- Cenários determinísticos (janela real, 30 FPS): `ability_fire_meteor`, `ability_fire_range`, `ability_fire_wall`, `ability_fire_dodge`, `ability_fire_arena`. Baselines **não** criados (precisam de aprovação humana).
- Mutação: parcial (F01–F17), o resto adiado para a auditoria do marco; ver `sprint-02-fire-meteor.md`.

## Simulador de balanceamento

Os relatórios históricos (M4.0b, M4.5, Terra) seguem **byte a byte** idênticos: a recarga do Fogo foi congelada em 0,50 s no modelo histórico (`M45_FIRE_COOLDOWN`), porque eles descrevem a carta da data deles. O meteoro **não** foi modelado no simulador: os números da carta serão reavaliados no balanceamento global e a economia de mana vai ser redesenhada.

## Fora do escopo (não feito)

- Som definitivo (ElevenLabs; 0/114 exportados; nenhum áudio gerado): o meteoro usa o som de disparo atual.
- Nova economia global de mana (máx. 10, início em 3), HUD/UI (reservado à skill UI UX Pro Max), outras habilidades.
