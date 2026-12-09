# Sprint 04 — Integração visual das cartas e do combate (D-114)

Pacotes usados (`OMDC_V22_STAGING/Arte/.../01_combate`): `arcanos_v02` (básico, rajada, pesado), `elementais_v02` (água, ar), `omdc_sprint1_orbitais_v03` (cartas orbitais 16×24 em camadas + 5 bordas), `omdc_vfx_orbitais_v01` (auras 12×40×40). Fogo V04 e Terra V04 já estavam integrados e **não foram tocados**. Nada foi regenerado.

## Correspondência assets ↔ ids reais
| Id real | Orbital (pacote) | Projétil (conjuração/percurso/impacto) | Observação |
|---|---|---|---|
| `basic` | `basico` | `basic_v02` (arcanos/basico) | integrado |
| `water` | `agua` | `water_v02` (elementais/agua) | integrado |
| `wind` | `ar` | `air_v02` (elementais/ar) | integrado (id real = `wind`, pacote chama de "ar") |
| `fire` | `fogo` | `fire_v04` (Sprint 02) | só a carta orbital é nova |
| `earth` | `terra` | `earth_v04` (Sprint 01) | só a carta orbital é nova |
| `life` | — | — | sem símbolo no pacote: mantém a arte antiga |
| (sem carta) | `rajada`, `pesado` | `burst_v02`, `heavy_v02` | assets importados e prontos (`orbit_key` + `art_dir`); **não há carta original com esses ids**, nenhuma carta foi criada |

## Como funciona (sem scripts por carta)
- `OrbitalArt`: camadas base+símbolo+borda nativas (nearest), aura por raridade (modulate). Raridade = dado da carta (`AbilityDef.rarity`, `CardDefinition.rarity`); a classificação definitiva não está documentada, então **todas as originais são Comum**; nada de regra de progressão/distribuição.
- `ProjectileConfig.art_dir`: `Projectile` anima a faixa de percurso em loop e toca o impacto uma vez no contato (dano e hitbox continuam no mesmo instante de antes); `Shooter` toca a conjuração como flash na ponta da carta (16 FPS, não atrasa o tiro). Cartas sem `art_dir` seguem com a folha 6×2 antiga.
- Pivôs: centro (16,16); Sprite2D centralizado; filtro nearest; mira 360° e origem na carta orbital intactas.

## Pendências criativas
Raridades finais; efeito sonoro; arte de `life`; cartas Rajada/Pesado (decisão de design); validar escala da carta orbital 16×24 (antes 12×18) e a velocidade do flash de conjuração em playtest.
