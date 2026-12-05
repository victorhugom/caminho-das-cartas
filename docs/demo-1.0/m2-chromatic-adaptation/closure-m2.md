# Encerramento do M2 — Adaptação cromática do Mundo do Vazio

Data: 2026-12-05. Branch: `demo/m2-chromatic-adaptation` -> merge local `--no-ff` em `production/demo-1.0`, tag `demo-m2-accepted`.
Nenhum push (remoto de outro dono).

## Aprovação
- Direção cromática **versão D** aprovada pelo responsável (D-69); mundo completo aprovado artisticamente (D-72).
- Direção preservada sem refinamentos adicionais. Propostas só comparativas, **não aplicadas**: fundo azul no lobby
  (`bg_tint`) e dourado suave das estátuas.

## Gates (`tools/gate.ps1`, relatório final)
G1 PASS (170 mudanças no escopo) · G2 PASS · G3 PASS (123 casos gdUnit4, 0 falhas; 14 testes de infra; 9 testes do recolor) ·
G4 PASS · G5 PASS (31 cenários) · G6 PASS (15/15 baselines, 16 só-expectativas, 0 adiados) · G7 PASS (pck 48,2 MB, 7176 arquivos,
sem arquivos de desenvolvimento) · G8 PASS.

## Integridade dos originais
Os atlas originais não são alterados: `recolor.py` verifica sha256 dos originais e nunca os usa como destino
(testes `test_recolor.py`). A skin é em memória (`utils/void_chromatic.gd`), restaurada ao sair da cena; só 6 cenas listadas.
Outros mundos e playgrounds de teste mantêm o visual original (teste dedicado).

## Build exportada
`check.pck` contém `utils/void_chromatic.gd` e os três `assets/world/void_c2/*.png.import` (os PNG entram como textura importada).

## Sem regressão de jogabilidade
Baselines de cenários de combate no playground passaram idênticos; suíte completa verde.

## Ferramentas temporárias
`tools/m2_chromatic/void_world/` (geradores de comparativos) e `tools/m2_chromatic/poc/` (PoC arquivado): isolados em `tools/`,
fora da build (G7).

## Limitações / pendências
- Revisão humana visual das masmorras sem cenário próprio (G6 informa).
- Contraste de luminância nas masmorras igual ou ligeiramente menor (ΔE melhorou); documentado em `void-world.md`.
