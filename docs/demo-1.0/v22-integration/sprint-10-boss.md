# Sprint 10 — O Encontro com a Sombra (2026-12-10)

**Estado:** implementada; validada por testes dirigidos (`tests/test_void_boss.gd` 16 casos + suites relacionadas 86/86) e pelo cenário `boss_fight_region_06` (930 quadros, 0 erros do motor). Integration/Full **não executados**; baselines **não aprovados**.

## O que entrou
- **Chefe**: `VoidBoss` reaproveitado; com `BossDefinition` (`enemies/defs/boss_void_shadow.tres`) usa cérebro de estados (CHASE/WINDUP/ACT/RECOVER/TRANSITION/DEAD), fases a 70 % / 35 %. Sem definição = chefe legado intacto. Todos os números (vida, dano, tempos de aviso, distâncias, pulsos) vivem na definição → Sprint 12.
- **Ataques e antecipações**: golpe físico (brilho), investida (linha vermelha, direção travada), leque (brilho), tentáculos (mãos + aviso de 0,5 s no chão antes de nascerem; início seguro). Arte aprovada do Drive em `assets/enemies/boss/` (hash em SHA256.txt).
- **Sequência narrativa** (`world/boss_encounter.gd`): apresentação → luta (ponte de volta trancada) → derrota → purificação → **integração da sombra** (não destruição) → desbloqueio da transformação → prova controlada (`r06_prova`, 10 inimigos, carga cheia uma vez) → portal para o Mundo da Terra → fim da demo (`gui/demo_end.gd`). Chaves em `RunState.world`: `boss:purified`, `boss:trial`, `boss:ended`.
- **Ultimate**: `UltimateState` em `RunState`; só destrava pela integração; carrega por abates comuns (`AbilityTuning.ULTIMATE_KILLS_TO_CHARGE`=12; chefe não conta); **Q** gasta a carga e transforma em SausageMonster por `ULTIMATE_DURATION`=14 s; carta no HUD. Independente de baralho e mana.
- HUD/pausa (09E→10): sem número de mana, Tab/Esc abrem o inventário = menu de pausa com pausa real.

## Playtest
`.\tools\playtest.ps1 -Fresh -World` (F6 salta à região 06; **F9 na 06 derrota o chefe**); piloto: `-World -Route`. Cenário: `tools\visual\run_scenario.ps1 -Scenario boss_fight_region_06`. Capturas reais: `sprint-10-captures/`.

## Pendências / limites
- Legendas narrativas, arte do portal e tela final são provisórias; sem áudio (sem ElevenLabs).
- Balanceamento provisório (Sprint 12).
- `player/player.gd` passou de 1000 linhas (max-file-lines do lint legado, 3→4 problemas); extrair a Ultimate para componente é dívida registrada.
- Transformação dentro de `Region` verificada por cenário/teste de gatilho; sem varredura exaustiva de câmera/HUD pós-reversão.
- `world_route_check.gd` não foi estendido com os passos do chefe (cobertura: cenário + testes).
