# Demo 1.0 RC1 — Roteiro e resultados de playtest

Build: ver `DEMO_1_0_AUDIT.md` §5 (commit `5e5ec111`). **Resultados abaixo = automáticos/simulados. Playtest humano: NÃO EXECUTADO.**

## Como jogar
* Desktop: `D:\Dev\Gamedev\_tools\omdc-export\demo-1.0-rc1\Jogar.bat` (perfil separado `rc1`; o perfil real não é tocado). `Jogar_atalhos_de_teste.bat` acrescenta atalhos de depuração do Mundo (F1–F6 regiões, F8 enche vida/mana, F9 derrota inimigos/chefe) — **só para chegar rápido; não avaliar balanceamento com eles**.
* Android: instalar `O-Misterio-das-Cartas-Demo1.0-RC1.apk` (debug, ARM64). Procedimento: `docs/android/`.
* Piloto automático: `.\tools\playtest.ps1 -Fresh -World -Route` (janela real).

## Resultados por área
| Área | Método | Resultado |
|---|---|---|
| Boot / pacote | `check_export.ps1 -Boot` | PASS (6 cartas, 9 regiões construídas e entradas, sem arquivos de dev) |
| Menu | cenários `boot_*`, relatório V0.2 | boot OK; **playtest humano pendente** |
| Combate/mira/UI | gdUnit + `combat_click_over_ui`, `combat_shot_in_deck_area`, `combat_click_over_prompt` | estado igual ao baseline; pixels divergem (HUD nova, esperado) |
| Mana consumo/regen, shuffle, cartas | gdUnit (924/924) | PASS |
| Vida/dano/morte | `damage_taken`, `health_save_max_*` | estado PASS; pixel diverge (HUD nova) |
| HUD leque | `hud_leque_states` 15/15; resoluções 640×360…2560×1080 | PASS (visual: ver `docs/hud-leque-v01/evidence`) |
| Ultimate | rota: carga cheia → Q → Monstro → retorno | PASS (após correção do sinal duplicado) |
| Chaves/portas/pontes/4 dungeons | `-Route` | PASS (chaves 1 inicial + 1 por dungeon = 5; Dungeon II exige 2) |
| Chefe | `boss_fight_region_06` (930 quadros) + rota | PASS 0 erros |
| Fim da demo | rota | PASS (tela final aparece e pausa) |
| Re-entrada 06→05→04 após o fim | rota | **FAIL ×4** (pré-existente; ver Audit §3) |
| Tutorial | sem cenário dedicado | NÃO EXECUTADO |
| Áudio | boot; sem audição | NÃO EXECUTADO (humano) |
| Performance | sem medição nova | NÃO EXECUTADO nesta rodada (`tools/perf`) |
| Android toque | `touch_hud_20x9`, `touch_attack_inputs` simulados | PASS simulado; **aparelho NÃO EXECUTADO** |

## Roteiro humano sugerido (~20–30 min)
1. Menu → Novo jogo → Lobby/tutorial (movimentar, mirar, atirar infinito, cartas 1–3, esquiva, interagir E).
2. Região 01: pegar a chave, encontro, ponte abre. Observar a HUD: leque ao passar o mouse, mana central, munição acima da mão, vida em triângulos, embaralhar custa 1 vida.
3. 02→03→04: entrar/sair das dungeons 1–3 (D2 pede 2 chaves); opcionais Desafio/Santuário/Segredo.
4. Dungeon 4; região 05; região 06: introdução, luta (saídas travadas), purificação, integração, **Ultimate (Q) após 12 abates ou pela prova**, portal → tela final.
5. Anotar: morte/restart, travamentos, colisões, falta de áudio, sensação de dificuldade, legibilidade da HUD em tela cheia.

## Bugs conhecidos / adiados
* P1: 4 passos de re-entrada pós-fim no piloto (investigar se é artefato do piloto).
* P1: alterações do editor não commitadas (`lobby.tscn` sem `camera_zoom = 2.5`; `project.godot` sem `orientation`).
* P1: Android sem aparelho; HUD touch mantém o arranjo antigo.
* P1: nó antigo `HealthBar` em `HUD.tscn` (removido em runtime).
* P2: `Health.increase_health` sem teto; recarga da esquiva decrementa em dobro; `item_id` duplicados em `dungeon_2.tscn`/`main.tscn` (precisam de MCP); `props/chair.tscn`; `mana_orbs_hud` (cenário legado 0/12); `card_select_fire` mana 10 vs 100; baselines visuais divergentes (aprovação humana); licença comercial de áudio; capacidade de mana 4 na rota (vento/vida inconjuráveis); `.tmp` versionados. Fontes: `docs/ai-dev-environment/technical-backlog.md`.
* Nenhum item P2 foi "consertado de passagem" (regra do projeto).
