# M3 — Fechamento técnico da primeira entrega (para playtest)

Estado do commit local integrado (combate, mana, habilidades, deck, inventário e ritual): **os 187 testes gdUnit passam; os gates finais NÃO foram medidos de novo e os baselines NÃO foram aprovados.** Entrega jogável, **NÃO aceita** (sem merge, sem tag de aceite, sem push). Commit local isolado na branch `demo/m3-cards-mana-inventory`.

## Origem e M2
Branch criada de `production/demo-1.0` @ `6ba64cb` (merge do M2, tag `demo-m2-accepted`). Fechamento do M2: `../m2-chromatic-adaptation/closure-m2.md`.
A paleta e a recoloração aprovadas **não foram tocadas** (nenhum arquivo de `assets/`, `levels/` ou `utils/void_chromatic.gd` mudou).

## Como experimentar
Abra uma dungeon (o lobby não usa cartas): botão esquerdo = ataque básico (grátis); **1/2/3** = Fogo/Água/Vento na direção da mira; **Q** = abre/fecha a tiragem
(primeira grátis; **Embaralhar** custa 1 vida e fica bloqueado com 1); clique numa carta revelada e depois na posição da mão (1–3) que ela substitui.
Com o menu aberto o mundo roda a 20 % (`AbilityTuning.RITUAL_SLOW_MOTION`; 1.0 desliga) e não se ataca.

## Gates (`tools/gate.ps1`, base `demo-m2-accepted`)
| Gate | Resultado |
|---|---|
| G1 escopo | PASS |
| G2 estático | PASS |
| G3 gdUnit4 | **PASS — 187 casos, 0 falhas, 0 órfãos** (verificado após o gate; o gate mediu 171 antes dos testes de deck/ritual) |
| G3 infra / recolor | PASS (14 + 9) |
| G4 parse | PASS |
| G5 comportamento | **FAIL por baselines pendentes**: `combat_attack`, `combat_impacts`, `combat_orbit_depth`, `damage_taken` (só o HUD novo; SSIM ≈ 0,95) e `combat_walls_corners` (HUD + probes). Estado exato igual nos 4 primeiros; os demais cenários PASS |
| G6 visual | SKIP (nenhum arquivo gráfico mudou) |
| G7 exportação | PASS (pck 48,3 MB, sem arquivos de desenvolvimento) |
| G8 limitações | este documento |
Nenhum critério de gate foi alterado. **Nenhum baseline foi aprovado.** Prancha: `D:\Dev\Gamedev\_tools\omdc-m3\hud-board.png`.

## Pendências visuais (decisão do usuário)
Aprovar (ou pedir ajustes) `combat_attack`, `combat_impacts`, `combat_orbit_depth`, `damage_taken`, `combat_walls_corners` e criar o baseline de `ability_mana_cooldown` **depois do playtest do HUD**.

## Limitações conhecidas
* HUD e ritual são **estrutura funcional**, não polimento final: sem tela de **seleção inicial** das 3 habilidades (lógica pronta), sem animações finais, sons existentes reaproveitados (**aguardam audição**), partículas simples.
* Estado da partida (`Globals.run_cards`) **não é salvo em disco**; mana e cooldowns reiniciam ao trocar de cena.
* Abertura da tiragem **desligada no lobby** (as cartas não existem lá, como a mão antiga).
* Diálogos **não pausam** o jogo (comportamento original): as teclas 1/2/3 continuam ativas durante uma conversa — decisão a tomar no M3.5/M4.
* Cartas legadas de Terra/Cura/Transformação não têm habilidade no M3 (Transformação é M5; Cura é D-54, em avaliação).
* Sem cenário visual do ritual (só testes de lógica/UI em gdUnit); previsto no backlog.
* Teste de abuso de câmera lenta feito por lógica (relógio de jogo único); validação humana do "feeling" a 20 % pendente.
