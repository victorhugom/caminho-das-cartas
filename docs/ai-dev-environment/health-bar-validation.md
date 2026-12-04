# Defeito B — `HealthBar` e `max_health` (corrigido)

Sintoma: com `max_health` ≠ 9 no save, `HealthBar.update_hearts` lançava
`Invalid access of index '1' on a base object of type 'Array[Node]'` (`health_bar.gd:47`) ou
`Index p_frame = -2 is out of bounds` (`heart.gd`), e a interface não respeitava o máximo.

## Causas (três, todas confirmadas por teste que falhava antes)

| # | Causa | Evidência antes da correção |
|---|---|---|
| 1 | `Player._ready` trocava `health.max_health` mas **não** `current_health`, que ficava no 9 padrão da cena (o `SausageMonster` já fazia certo, linha 50) | cenário `health_save_max_low`: `hp=9 (esperado 5)`; `…_high`: `hp=9 (esperado 12)` — o jogador começava com mais vida que o máximo, ou "ferido" com máximo maior |
| 2 | `set_max_hearts` criava `max_health/3` corações com divisão **inteira**: 5→1, 2→0, 10→3 | `hearts=1 (esperado 2)`; gdUnit: contagem de corações |
| 3 | `update_hearts` **pulava o coração de índice `full_hearts`** quando `PV % 3 == 0`, deixando um quadro desatualizado (ex.: 4→3 PV continuava mostrando 1/3). Também ocorria no 9 padrão, e com PV < 0 (dano excedente) ou > max estourava o índice | gdUnit: falhas em PV múltiplos de 3 e com overkill/fora de faixa |
| + | corações removidos em `set_max_hearts` nunca eram liberados (nós órfãos) | gdUnit: **10 órfãos** antes, 0 depois |

## Correção (3 arquivos, 8 linhas de código)

* `player/player.gd`: `health.current_health = health.max_health` logo após definir o máximo do save (o jogador começa cheio).
* `gui/healthBar/health_bar.gd`: corações = `ceili(max/3)` (o último coração tem só os terços restantes, ex. máx. 5 → `[3, 2]`);
  `update_hearts` limita `PV` a `0..max` e **redesenha todos** os corações (`clamp(PV − 3i, 0, 3)`); corações removidos passam a ser liberados.
* Estilo visual idêntico (mesmos sprites e quadros). A conta do 9 padrão não muda, exceto pelo quadro desatualizado, que agora é correto.

## Testes de regressão (escritos e executados **antes** da correção — falharam — e depois — passam)

| Camada | Antes | Depois |
|---|---|---|
| `tests/test_health_bar.gd` (9 testes): contagem de corações para máx. 1,2,3,4,5,6,7,9,10,12,15; vida cheia; dano passo a passo (5, 9, 12); dano real via sinal de `Health`; cura passo a passo; dano excedente; valores fora de faixa; troca de `Health` (transformação 9→6→9); 9 padrão inalterado | 22 erros, 46 falhas, 10 órfãos | **9/9**, 0 órfãos |
| `health_save_max_low` (save com máx. 5) e `health_save_max_high` (máx. 12), pelo fluxo real de carregamento do save | `hp=9`, `hearts=1`, erros de motor | HP inicial = máx., 2 e 4 corações, dano, cura exata até o máximo, **0 erros de motor** (asserções `expect`; determinísticos em 3 execuções) |

Verificado: valores **inferiores** (5), **iguais** (9) e **superiores** (12) a 9; dano, cura, dano excedente e carregamento de save.
Evidência visual (folha de revisão): máx. 5 mostra 2 corações (o 2º com 2 terços) e máx. 12 mostra 4; PV 1 acende só um terço.

## Achados correlatos (não corrigidos; fora de escopo)

* `Health.increase_health` **não limita ao máximo** (cura > faltante passa do máximo); o jogo só cura de 1 em 1 com a poção, então não
  ocorre hoje. A barra mostra clamp.
* Cada atribuição `HealthBar.health = x` reconecta `health_changed` sem desconectar o `Health` anterior: após transformar e voltar,
  conexões antigas continuam chamando `update_hearts` (idempotente hoje, mas frágil).
* `Health.decrease_health` deixa `current_health` negativo no dano excedente (a barra agora trata).
* A barra de vida dos inimigos (`enemies/components/health_bar.gd`, 1 coração por PV) é outro componente e não foi tocada.
