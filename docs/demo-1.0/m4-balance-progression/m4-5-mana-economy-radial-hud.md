# M4.5 — Economia de mana, HUD radial e orbe (relatório)

> Estado: **implementado em commits locais; aguarda aprovação visual dos baselines.** Sem push. Nenhuma cena de produção foi alterada (Godot MCP desconectado: ver §8). Os danos, custos e recargas das cartas são os do M3.

## 1. O que mudou no jogo
| Parâmetro | Antes (M3) | Agora (experimental) | Onde |
|---|---|---|---|
| Mana máxima inicial | 100 MP | **30 MP** | `AbilityTuning.MAX_MANA` → `PlayerBaseStats.max_mana()` |
| Regeneração natural | 8 MP/s | **1 MP/s** (relógio do jogo: pausa congela, câmera lenta divide) | `MANA_REGEN_PER_SECOND`, `ManaPool.tick` |
| Abate comum | +5 MP | **+20 MP** (limitado ao máximo; um abate paga uma vez) | `MANA_PER_COMMON_KILL`, `Player.on_enemy_killed` |
| Abate de chefe | 0 | **0** (decisão aberta) | `MANA_PER_BOSS_KILL` |
| Elite | — | **não existe categoria**: nada foi criado | — |
| Expansão Arcana | +10 | **+10 sobre 30 = 40 MP** (derivado do perfil; a base nunca é gravada) | `PlayerStats.derive` |
| Orbe de mana | — | **+10 MP**, 1×/run, sem aumentar o máximo | `AbilityTuning.MANA_ORB_AMOUNT` |

Perfil sem upgrades inicia com 30 MP / 3 corações / 3 esferas; com Expansão Arcana, 40 MP / 4 esferas (testado, também após morte, vitória e recarga do perfil do disco).

## 2. HUD de esferas (`player/abilities/mana_orbs.gd`)
* Uma esfera por 10 MP (`ceil(máx/10)`): 30→3, 40→4, 100→10; preenchimento parcial.
* Preenchimento **radial do centro**, área proporcional à fração real (raio ∝ √fração; testado: a área acesa de 10 %, 25 %, 50 %, 75 %, 90 % fica a ≤ 6 pontos da fração). Vazia = contorno azul + interior escuro; parcial = núcleo luminoso que cresce; cheia = preenchimento total + halo discreto. Pixel art desenhada em código (células de 2 px), **arte provisória** (definitiva: M8).
* O valor mostrado persegue o real (160 MP/s para cima, 280 MP/s para baixo) e **sempre termina exato**: regeneração é seguida 1:1 (crescimento lento e contínuo, sem pulso); abate = expansão rápida + pulso só nas esferas afetadas; gasto = contração rápida + flash; recusa de cast = piscar vermelho; nova esfera = materializa (escala 0→1 em 0,45 s) quando o máximo cresce.
* O rótulo numérico "30 / 30" permanece (leitura exata). O espaço `TransformationSlot` ao lado, reservado para a ultimate, foi preservado.
* O som da nova esfera é o do fx do upgrade (`powerupupgrade.mp3`, já tocado na ativação): não há um segundo som para não dobrar.
* Os custos das cartas **não** foram alterados (12, 8, 15, 10, 25: 4 de 5 não são múltiplos de 10; a esfera parcial mostra o resto).

## 3. Orbe de mana (O-11)
O ponto de um upgrade permanente que o perfil já tem (encontrado, consumido ou ponto já reivindicado) deixa de dar a carta e passa a dar um **orbe**: `PickupResolver.Outcome.MANA_ORB`. +10 MP limitados ao máximo; **não consome** com mana cheia (`MANA_ORB_FULL`, o prompt diz "Mana cheia", fica no mundo); recarregar a cena na mesma run não o traz de volta (ponto de escopo da run); uma nova run o traz de novo. Arte: o sprite da carta, azul e menor (marcador provisório). Telemetria: `orbs`, `mana_from_orbs_mp`.

## 4. Telemetria nova (só dev; `user://telemetry`, `tools\telemetry_report.ps1`)
`mana_max_mp`, `mana_seconds_starved_s` (< 8 MP, o custo da carta paga mais barata), `mana_seconds_full_s`, `mana_denied`, `mana_from_orbs_mp`, `orbs`, `upgrades`, `defeated_by_type` (inclui o chefe). Já existiam mana natural/abates/desperdício, tiros, acertos, cartas usadas, dano por fonte, tempo em combate. A telemetria só observa.

## 5. Testes
* gdUnit4: **405 casos, 0 falhas** (eram 379): `test_mana_economy` (30 MP, 40 MP com Expansão derivada, regen, pausa, abate +20 uma vez e limitado, chefe 0, custos, persistência entre cenas, nova run, telemetria), `test_mana_orbs` (contagem, vazia/parcial/cheia, lei da área, perseguição exata, pulso só nas esferas afetadas, esfera nova, HUD real 3→4), `test_mana_orb_reward` (orbe, limite, cheio, recarga de cena, nova run). Testes antigos com "100 MP" foram migrados para a economia nova; os que medem recarga/cadência de cartas usam uma reserva maior **explícita** (`_roomy_mana`) porque 12+8+15 = 35 > 30.
* Cenário determinístico novo **`mana_orbs_hud`** (3 execuções idênticas, 215/215 quadros distintos): 30 MP → Fogo (18) → Água (10) → 3 MP + regeneração → abate +20 → máximo 40 e 4ª esfera. Comparativo antes/depois: `img/hud-before-after.png`.
* Cenários antigos cujas expectativas guardavam "100 MP": expectativas atualizadas para 30 (`ability_blocked_by_wall`, `combat_aim_wall`, `combat_walls_corners`); `card_select_fire` e `ritual_draw_flow` ampliam a reserva para 100 (testam seleção/relógio lento, não a economia; o número do relógio lento passou de +4,75 para +0,59 MP em 89 quadros = 89/30 s × 0,2 × 1 MP/s); `ability_mana_cooldown` recupera mana por recompensa de abate em vez de regeneração de 8 MP/s; `upgrade_activation` espera 40. **Nenhum critério do gate foi alterado**; todos os estados dos cenários que mudaram diferem **só no campo `mana`** (verificado quadro a quadro), o resto é idêntico.
* Simulador: `sim.test.mjs` 9/9; fixture relido do código (economia e recarga do dash 0,5 s/1 decremento, confirmados em `player.gd`); detector de deriva intacto e agora fixa a economia.

## 6. Simulação da nova economia (SIMULADA, não medida) — `simulation-m4-5.md`
Resumo (300 sementes, premissas do M4.0b, cartas do M3):
* **Mãos com Vidinha** (Fogo/Terra + Vidinha ilimitada) continuam vencendo (98–100 %), mas **perdem mais vida** (≈ 56 PV por partida contra 36 na economia antiga; a Vidinha cura ~52 PV): a mana apertada empurra o jogador para o Básico gratuito (tiros pagos 20–22 % contra 34–46 %).
* **Mãos de dois tiros pagos sem cura** (Água+Vento, Fogo+Água) **colapsam**: vitória 0 % (perigo 1,0) e 1–8 % (perigo 0,5), contra 2–7 % e 74–89 % na economia antiga; morrem na primeira metade (`main_2`). O lote 1 melhora (+10 MP, +1 coração: áreas 1,7 → 2,6) mas não recupera. **É o achado mais importante para o próximo lote de balanceamento**: 30 MP / 1 MP/s / +20 só se sustenta com o Básico e com a Vidinha; as cartas pagas não se pagam sozinhas (Terra e Água sim, só com acerto alto; Fogo e Vento não).
* Mana desperdiçada com a barra cheia: 33–54 % (Fogo/Terra) e até 84 % só com o Básico: o jogador chega ao teto porque os abates dão 20 MP e quase não há o que gastar.
* Chefe (50 PV, 0 mana): 22–31 % de vitória com cartas pagas e 9 PV, 67–77 % só com o Básico: a luta é do Básico.
* **Ciclo:** os inimigos **reaparecem ao recarregar a cena** (só itens são lembrados na run): é um caminho repetível de recuperação de mana (e de vida via Vidinha). **Não alterado**; decisão aberta.
* Sustentabilidade da Terra: saldo +5,7 MP por Eye abatido a 75 % de acerto; Fogo −13,8, Vento −21,3, Água −2,4. Vidinha custa 83 % da barra de 30 MP.

## 7. Decisões abertas (nada implementado)
Cargas máximas da Vidinha; trava global de cadência; mana do chefe (hoje 0); memória de abates por run (reentrada de cena); recompensa de elite (não há elites); valor da Agilidade (O-14) e tempo de segurar (O-15); reduzir o custo do Vento/Fogo ou subir a regeneração se os playtests confirmarem o colapso das mãos sem cura.

## 8. Pendências técnicas
* **Distribuição das cartas nas cenas (O-16): bloqueada** — Godot MCP desconectado. Plano exato, posições verificadas e riscos em `upgrades-batch1-distribution.md` §6.
* Baselines: 14 aguardam aprovação humana (4 sem baseline + 10 com diferença visual só no HUD). Nenhum foi atualizado.
* Arte definitiva das esferas/orbe/cartas: M6/M8 (briefing em `art-briefing-upgrade-cards.md` §esferas).

## 9. Playtest
```powershell
.\tools\playtest.ps1 -Fresh -Upgrades          # perfil isolado e novo; as 3 cartas de upgrade ao lado do jogador
.\tools\playtest.ps1 -Fresh                    # início real (o playtest.ps1 sempre usa a coleção real): só a carta Básica
.\tools\playtest.ps1 -Upgrades                 # sem -Fresh: mantém o perfil do slot (mostra a persistência entre partidas)
.\tools\telemetry_report.ps1 -Last 5 -StartMode real_collection
```
Roteiro: (1) início com 3 corações e 3 esferas, "30 / 30"; (2) gaste mana e conte 1 MP/s; (3) mate um inimigo: +20 e pulso; (4) pegue e segure 0,5 s Vitalidade (4 corações) e Expansão Arcana (4 esferas, "40 / 40", a nova esfera materializa); (5) morra/recomece: os atributos persistem e as cartas não voltam (os pontos viram **orbes**; com mana cheia o orbe espera); (6) lute contra o chefe e observe o ritmo. Telemetria em `user://telemetry` (o script resume).
