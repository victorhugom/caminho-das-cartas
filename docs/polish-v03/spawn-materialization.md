# Preparação para a animação de materialização dos inimigos (Polish V0.3)

**Estado: ARQUITETURA PRONTA, DESLIGADA POR PADRÃO.** Nenhum sprite provisório foi criado. Quantidade, dificuldade e
distribuição dos inimigos **não mudaram**; sem a arte aprovada, nenhum inimigo muda de tempo de ativação.

## Auditoria do spawn existente
`EncounterController` reserva o ponto (anel de aviso no chão, `telegraph_seconds`) → `_materialize` →
`EnemyCatalog.spawn(id, parent, pos)` → o inimigo nasce já **ativo** (IA, ataques, colisões e áreas de dano ligados no
mesmo quadro). O jogador nunca nasce sobre o ponto (`PLAYER_CLEARANCE`, realoca). Orçamento/abates contam o inimigo desde o
spawn.

## Estados
`TELEGRAPH` (anel de aviso, já existia) → `EMERGING` (novo) → `ACTIVE`.

## O que `EnemyMaterialization` garante enquanto `EMERGING`
- Sem IA nem ataques nem timers: o nó do inimigo fica em `process_mode = DISABLED` (o componente continua, pausável).
- **Sem dano de contato e sem ser atingido**: `collision_layer/mask = 0` e todas as `Area2D` (HurtBox, caixas de golpe)
  com `monitoring/monitorable = false`. Sem colisão: não bloqueia o jogador nem projéteis.
- Ao terminar, restaura **exatamente** o que salvou (modo de processo, camadas, áreas, cor) e emite `finished`.
- Pausa do jogo pausa a emergência (não avança sozinha).
- Um inimigo nunca inicia duas vezes; destruído no meio (jogador morreu, cena trocada) leva o componente junto.

## Pontos de sincronização
- `started` — antecipação/áudio inicial; pede `enemy.materialize` (mudo enquanto `audio/events/enemy.materialize.tres` não existir).
- `impact` — em `impact_at` (0–1 da duração): para o "assentar" visual/sonoro.
- `finished` — o inimigo já está ativo.

## Como a arte entra (sem mudar código)
1. Na cena do inimigo (via MCP), criar no `AnimationPlayer` uma animação chamada **`materialize`**. Se existir, ela comanda a
   emergência e a termina (`animation_finished`); caso contrário vale `duration` com fade neutro do sprite existente.
2. Ligar `enabled = true` em `MaterializationConfig` (ou salvar `res://enemies/materialization_config.tres`).
3. Reutilização: o componente só pede um `Node2D`; serve a Olhinho, Tri-Olho, Xamã e variantes (`EnemyCatalog.spawn` aplica).

## Limites conhecidos
- O chefe (`VoidBoss`) e o Boss encounter usam outro caminho (cena própria) e **não** passam por `EnemyCatalog.spawn`.
- Durante a emergência o inimigo é imune: se a direção quiser que ele possa ser atingido, é decisão de design (não tomada).
- Só testado com dados: sem arte, o efeito visível é um fade neutro; nada foi validado visualmente como "bonito".

Testes: `tests/test_enemy_materialization.gd` (desligado por padrão, inércia, restauração exata, ordem dos eventos, animação).
