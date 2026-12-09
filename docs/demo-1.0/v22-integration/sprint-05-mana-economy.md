# Sprint 05 — Economia de mana V01 (D-115)

## Escala antiga (investigada antes de converter)
30 MP máximos, 1 MP/s, custos 0 / 8 / 10 / 12 / 15 / 25 (basic, water, earth, fire, wind, life), +20 MP por abate comum, orbe +10 MP, Expansão Arcana +10 MP; HUD: 1 esfera = 10 MP. Os custos antigos **não** foram convertidos proporcionalmente: a escala deixou de ser "pontos" e virou **unidades inteiras** com regeneração de 1 unidade a cada 2 s.

## Regras implementadas (fonte única: `ManaPool`, `run.mana`)
- Capacidade **desbloqueada** (`maximum`, começa em 3, teto `hard_cap` = 10) ≠ **saldo** (`current`, fracionário, nunca acima da capacidade). A run começa cheia; nova unidade nasce **vazia** e é preenchida pela regeneração.
- Regeneração contínua 0,5 unidade/s no relógio do jogo (câmera lenta do ritual desacelera; jogo pausado congela). Efetiva = base × escala permanente × modificadores temporários.
- Custo inteiro 1–10, pago por inteiro (2,9 unidades não pagam um custo 3); ativação inválida (mana, recarga, alvo) não consome nada. Recargas e usos intactos.
- Interfaces reutilizáveis: `expand_capacity`, `set_capacity`, `set_base_regen`, `scale_regen`, `add_modifier(id, mult, segundos)`, `clear_modifiers`, `restore`; sinais `changed`, `gained`, `spent`, `capacity_changed`, `regen_changed`. Nenhuma árvore de progressão nem mudança de recompensas.
- Abates não dão mais mana (sem farm obrigatório; constante `MANA_PER_COMMON_KILL` = 0 continua configurável). Orbe de mana (recompensa alternativa existente) devolve 3 unidades. Expansão Arcana = +1 unidade de capacidade (teto de bônus 7 ⇒ máx. 10); saves guardam só os ids consumidos, então continuam compatíveis (derivado, nunca armazenado).
- Embaralhar continua custando 1 PV (inalterado).
- HUD (`ManaOrbs`): uma esfera por unidade **desbloqueada** (sem cadeados/espaços), cheia / vazia / enchendo radialmente em sequência, pixel nativo (CELL = 1), esfera nova aparece com animação. Não houve reformulação da HUD.

## Custos provisórios (mantêm a ordem antiga; balanceamento definitivo depois)
| carta | antes (MP) | agora (unidades) |
|---|---|---|
| basic | 0 | 1 |
| water | 8 | 2 |
| earth | 10 | 3 |
| fire | 12 | 4 |
| wind | 15 | 5 |
| life | 25 | 6 |
Dano, alcance, velocidade, hitbox e recarga não mudaram. Há sempre uma opção de 1 unidade (`basic`).

## Playtest
`.\tools\playtest.ps1 -Fresh -Card <id>` (arena universal) + F6/F7/F8 (Sprint 04) + F9/Shift+F9 capacidade, F10 taxa, F11 encher, F12 ×3 por 8 s.

## Limitações
Rótulos ainda dizem "MP" (cartas, orbe) até a sprint de HUD; as cartas demo experimentais (`water_lance` 10, `ember` 8) continuam com seus custos antigos (válidos, mas caros); telemetria mantém os nomes de campo `*_mp` (agora em unidades); o simulador de balanceamento ainda modela a escala antiga.
