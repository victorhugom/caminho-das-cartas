# Suíte completa V0.5 em lotes isolados (2026-12-11)

12 lotes de até 8 arquivos (91 arquivos de teste), um processo Godot por lote, APPDATA descartável. Pico de RAM do Godot ~1,0 GB; nenhum aborto por memória.

| Lote | Casos | Erros | Falhas | Nós órfãos |
|---|---|---|---|---|
| 1 | 83 | 0 | 0 | 0 |
| 2 | 74 | 0 | 0 | 0 |
| 3 | 71 | 0 | 0 | 0 |
| 4 | 57 | 0 | 0 | 63 |
| 5 | 108 | 0 | 0 | 17 |
| 6 | 53 | 0 | 0 | 0 |
| 7 | 76 | 0 | 0 | 0 |
| 8 | 68 | 0 | 0 | 0 |
| 9 | 88 | 0 | 0 | 0 |
| 10 | 82 | 0 | 0 | 6 |
| 11 | 90 | 0 | 0 | 23 |
| 12 | 38 | 0 | 0 | 64 |

**Total: 888 casos, 0 erros, 0 falhas.** 853 (V0.4) + 35 novos (3 causa raiz, 25 save/Novo jogo, 7 cargas) = 888.

Nenhuma falha: não houve teste desatualizado a corrigir além de `test_card_charges.gd` (1 teste, atualizado de propósito: afirmava que cargas não eram salvas, regra substituída pela V0.5). Nenhuma regressão.

## Avisos de nós órfãos (registrados à parte)
Total 173 nós órfãos (lotes 4: 63, 5: 17, 10: 6, 11: 23, 12: 64). Os mesmos 173 da suíte V0.4 (63+17+6+87), apenas redistribuídos porque os lotes mudaram de composição (91 arquivos em vez de 88). **Não são falhas e não vieram dos testes novos** (a execução isolada dos arquivos novos mais `test_card_charges` reportou 0 órfãos). Fazem o gdUnit4 sair com código 101. Causa não investigada.
