# Sprint 09C — distribuição inicial de inimigos (referência, aprovada na 09B)

Referência **inicial** para a 09C (level design). Os mapas **não** foram reorganizados na 09B. Quantidades sujeitas a balanceamento.

| Inimigo | Área 01 | Área 02 | Área 03 | Área 04 | Área 05 |
|---|---:|---:|---:|---:|---:|
| melee_t1 | 3 | 6 | 9 | 8 | 8 |
| melee_t2 | 0 | 0 | 1 | 6 | 10 |
| melee_t3 | 0 | 0 | 0 | 0 | 4 |
| eye_t1 | 0 | 2 | 4 | 5 | 4 |
| eye_t2 | 0 | 0 | 1 | 4 | 6 |
| eye_t3 | 0 | 0 | 0 | 0 | 4 |
| xama_t1 (Xamã Basic) | 0 | 0 | 0 | 2 | 4 |
| **Total** | **3** | **8** | **15** | **25** | **40** |

- Limites simultâneos por área: **1, 3, 5, 8 e 12**.
- **91** inimigos regulares obrigatórios no total.
- O Xamã é apresentado na região 04 (A Travessia) e expandido na 05 (A Corrupção).
- Ids no catálogo: `melee_t1..3`, `eye_t1..3`, `xama_t1` (`EnemyCatalog.spawn(id, parent, pos)`). Medium/Advanced do Xamã são só arte para uso futuro (`assets/enemies/xama/tiers/`), não variantes jogáveis.
