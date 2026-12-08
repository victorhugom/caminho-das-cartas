# V22 — Terra V04: espigões em linha (D-110)

Data: 2026-12-08 · Branch: `demo/v22-earth-spikes` (a partir de `c06e455`, M4.5, sem push) · Estado: **APROVADA pelo diretor em 2026-12-08, após playtest** (mecânica aprovada, visual aprovado pelo playtest, parâmetros atuais mantidos). **Pendência única: som** (etapa de integração sonora; SFX_043/044 do ElevenLabs, nada gerado). Baselines dos 4 cenários `ability_earth_*` aprovadas na mesma data (commit `cb33717`); as do M4.5 e os 3 cenários antigos que misturam M4.5 + Terra seguem pendentes.

## Origem e decisão

- Handoff V22 (`OMDC_Handoff_Mestre_V22.md` §4): "Terra: espigões emergem sequencialmente em linha, alcance limitado, dano em área; não projétil voador". Arte aprovada: `terra_v04.zip` (6 folhas RGBA 256×32, 8 quadros 32×32, 12 FPS, pivô (16,25)).
- Mateos, 2026-12-08: "Terra será spikes agora". Parâmetros propostos e **aprovados** no mesmo dia (abaixo). Implementar agora, em branch nova, sem esperar a revisão do M4.5.
- Auditoria e staging do pacote V22 (fora do repositório): `<TOOLS>\omdc-v22\AUDITORIA_V22.md`, `PROGRESSO_V22.md`.

## Regra implementada

| Parâmetro | Valor | Onde |
|---|---|---|
| Dano, custo, recarga, usos | **inalterados**: 3, 10 MP, 1,10 s, 10 usos | `AbilityTuning._TABLE` / `card_config_earth_shoot.tres` |
| Espigões por lançamento | 5 | `AbilityTuning.EARTH_SPIKE_COUNT` |
| Espaçamento | 32 px (alcance 160 px a partir da carta orbital) | `EARTH_SPIKE_SPACING` |
| Intervalo | 0,08 s (linha completa em 0,32 s) | `EARTH_SPIKE_INTERVAL` |
| Parede | a linha para antes da primeira parede/móvel (raio de física nas camadas de corpo da máscara do projétil) | `EarthSpikes.plan_line` |
| Área de acerto de cada espigão | círculo de 14 px na base | `EARTH_SPIKE_HIT_RADIUS` (detalhe técnico, não fazia parte da proposta: ajustar no playtest) |
| Explosão final | o último espigão também atinge o raio AREA já existente (`AbilityDef.area_radius`, 32 px) | `EarthSpikes._raise` |
| Acertos | cada alvo leva o dano **no máximo uma vez por lançamento** (linha + explosão) | `EarthSpikes._hurt_around` |

Sequência visual: `cast` na carta; espigões `small`, `medium`, `large`, `large`; o último usa `aoe`; `dust` sob cada espigão. Filtro nearest. O nó se remove sozinho ao fim da animação.

## Arquivos

- Novos: `player/abilities/earth_spikes.gd`; `assets/props/projectile/earth_v04/{cast,small,medium,large,aoe,dust}.png` (cópias byte a byte do pacote aprovado; nenhum asset existente alterado); `tests/test_earth_spikes.gd`; `tests/visual/scenarios/ability_earth_spikes.json`.
- Alterados: `AbilityDef` (enum `Delivery`, campo `delivery`); `AbilityTuning` (constantes, `_DELIVERY`, texto da carta); `Player._cast` (só a entrega `GROUND_SPIKES` toma o caminho novo; probe `last_earth_spikes`); `HurtBox.take_hit()` (o mesmo caminho de dano do projétil, agora reutilizável; `take_projectile` inalterado por fora); `coverage.json`.
- Não alterados: `earth_projectile.tres`, `earth_projectile-Sheet.png` e a lógica dos outros tiros.

## Evidências

- `check.ps1`: OK (novos scripts limpos; legados sem piora: `player.gd` 3 → 3).
- gdUnit: 414/414 (9 casos novos em `test_earth_spikes.gd`: 5 espigões a 32 px, parede corta a linha, aparecem em sequência, dano 3 uma vez, explosão só no último, alvo invulnerável ignorado, nó se libera, demais cartas continuam projéteis).
- Cenário `ability_earth_spikes` (janela real, 30 FPS): lançamento no f9, espigões nos f9/11/13/16/18, Eye (3 PV) atingido uma vez no f11 e morto, nó liberado no f38, 0 erros do motor. Determinismo: 3 execuções idênticas (quadros, estado, snapshots).
- Baseline do cenário: **não criado** (precisa da aprovação humana); por isso G5/G6 acusam NO-BASELINE para ele.

## Sprint 01 (consolidação)

Ver `sprint-01-earth-consolidation.md`: causa dos quadros 21–23 de `drag_real_mouse` (a dica da Terra), mutações dos testes, simulador, 8 direções, paredes e a arena `playtest.ps1 -Earth`.

## Limitações e pendências

- Sem playtest humano ainda: legibilidade dos espigões (arte 32 px nativa) com a câmera real, sensação de alcance (160 px contra o antigo projétil de alcance longo) e o raio de acerto de 14 px.
- ~~Simulador de balanceamento~~: atualizado no Sprint 01 (`earth-spikes-balance.md`); os relatórios M4/M4.5 seguem históricos, com a Terra-projétil.
- Som: continua o som de tiro atual; os sons Terra do ElevenLabs (SFX_043/044) estão no lote de áudio não exportado.
- Fogo V04 (meteoro): implementado no Sprint 02, ver [fire-meteor.md](fire-meteor.md).
