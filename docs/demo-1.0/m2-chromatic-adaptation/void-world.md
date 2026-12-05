# M2 — Mundo do Vazio completo (lobby, mapa/arena do chefe, 4 dungeons)

Branch `demo/m2-chromatic-adaptation`. **APROVADO artisticamente pelo usuário em 2026-12-05 após o playtest** ("estou muito satisfeito com o resultado"; direção cromática preservada, sem refinamentos visuais adicionais). Encerramento técnico: ver §9. Sem push; outros mundos intocados. Correspondências: [color-map.md](color-map.md). Prova de conceito e as 4 versões: [poc-lobby.md](poc-lobby.md).

## 1. Decisão: versão D (D-69)
Playtest comparativo A/B/C/D feito pelo usuário em 2026-12-05; **aprovada a versão D (F4)** = atlas recoloridos + `CanvasModulate` frio suave. É a direção cromática oficial do Mundo do Vazio. O lobby entra em produção **exatamente como a D** (mesmos atlas, mesmo modulate `(0,86; 0,87; 0,97)`); nada artístico foi alterado nele sem comparativo (itens do §5).

## 2. Como funciona em produção
* `tools/m2_chromatic/recolor.py --install` gera `assets/world/void_c2/{Tilesets,vegetation,propsandbuildings}.png` (pixel a pixel, tabela explícita, cores de destino conferidas no pacote oficial, sha256 dos originais antes/depois).
* `utils/void_chromatic.gd` (`VoidChromatic`) é anexado por `Level._ready()` e **só age nas 6 cenas do Vazio** (lista fechada; os playgrounds de teste mantêm o visual original). Troca texturas do `TileSet`, o `CanvasModulate` e, quando configurado, o parâmetro do shader de fundo, **em memória**; restaura tudo ao sair da cena. Nenhum `.tscn`/`.tres`/PNG original foi editado (regra 2 e 3 do CLAUDE.md), nenhum colisor, tile, posição ou script de gameplay mudou. `set_enabled(false)` devolve o visual original (usado nas comparações e nos testes).
* Level design, colisões e mecânicas: intactos (os atlas novos têm o mesmo tamanho e o mesmo canal alfa; `test_void_chromatic.gd` e `test_recolor.py` provam).

## 3. Resultado por ambiente
Pranchas antes/depois (cor e escala de cinza), 960×540 reais do jogo, com Maguinho, Eye vermelho, projétil, chave/portal/porta:
`D:\Dev\Gamedev\_tools\omdc-m2\void\{lobby,main,d1,d2,d3,d4}_antes_depois[_cinza].png` (fora do repositório).

| Ambiente | O que mudou | Observação |
|---|---|---|
| Lobby | só a versão D (aprovada) | falésias seguem ameixa (shader de fundo; §5.1) |
| Mapa do Vazio + arena do chefe (`main`) | atlas + modulate `(0,72; 0,78; 0,96)` + fundo azul | o chão da arena era cinza-chumbo e o fundo roxo; agora azul profundo; o chefe (lilás) e o Maguinho (amarelo) se separam do chão |
| Dungeons 1–4 | atlas + modulate `(0,28; 0,33; 0,56)` + fundo azul | o rosa/magenta do piso e das poças de vela some; as luzes quentes (vela, lustre, saída) agora destacam-se sobre o azul; grades/portas/chaves/painéis interativos mantêm laranja/magenta/dourado |

## 4. Medições (mesma metodologia para A e para o depois; cor-chave dos pixels vermelhos/amarelos × mediana do chão visível; HUD mascarado; **aproximado**, não é o ΔE de uma amostra calibrada)
| Ambiente | Chão: luminância A → D | Inimigo×chão, razão WCAG A → D | Inimigo×chão, ΔE76 A → D | Maguinho×chão, razão A → D |
|---|---|---|---|---|
| Lobby | 0,030 → 0,011 | 3,08 → 4,52 | 39 → 79 | 7,1 → 9,2 |
| Mapa/arena | 0,023 → 0,012 | 3,18 → 3,61 | 62 → 80 | 10,9 → 8,7 |
| Dungeon 1 | 0,012 → 0,015 | 3,43 → 3,16 | 52 → 75 | 11,2 → 11,6 |
| Dungeon 2 | 0,005 → 0,006 | 4,98 → 4,12 | 66 → 77 | 11,5 → 12,1 |
| Dungeon 3 | 0,011 → 0,013 | 3,66 → 3,65 | 59 → 69 | 8,2 → 9,5 |
| Dungeon 4 | 0,015 → 0,017 | 3,72 → 3,59 | 57 → 74 | 9,8 → 11,8 |

Leitura honesta: **a separação de cor inimigo×cenário melhora em todos os ambientes (ΔE +10 a +40)**; o contraste de **luminância** melhora no lobby e na arena, mas **nas dungeons fica igual ou ligeiramente menor** (o piso original já era muito escuro e a recoloração azul tem luminância semelhante; a dungeon 2 cai 4,98 → 4,12). Dungeons com modulate mais escuro recuperavam parte disso mas apagavam a distinção parede × vazio (candidatos medidos: `(0,36; 0,42; 0,66)` chão 0,020 / red 3,08 na dungeon 1 — claro demais; `(0,22; 0,27; 0,48)` chão 0,012 / red 3,28, mas paredes se fundem ao vazio). Na arena o Maguinho perde razão (10,9 → 8,7) porque o modulate azulado escurece o casaco (efeito já visto no PoC, B); o lobby usa a D aprovada. Todos permanecem acima de 3:1/7:1 nas leituras acima. Escala de cinza: inimigo e projétil mantêm separação; o Eye rosa continua separado mais por matiz que por luminância (limitação já registrada no PoC §5.2).

## 5. Achados e decisões que dependem do usuário (nada abaixo foi aplicado ao lobby aprovado)
1. **Falésias ameixa do lobby — causa identificada** (color-map.md §3): shader de nuvens do tile `BG (10,2)`, não PNG. Nas cenas novas (arena e dungeons) o fundo foi azulado; **no lobby ficou como na D aprovada**. Comparativo: `lobby_proposta_fundo_ameixa_azul.png` (D × D + fundo azul `(0,16; 0,12; 0,80)`). Recomendação: aplicar também no lobby para coerência (uma linha: `"bg_tint"` em `VoidChromatic.LEVELS`); depende da sua aprovação.
2. **Dourado das estátuas:** na captura do centro do lobby a D tem **2 935 px** de matiz dourado (38–52°) contra **329 px** com `#CE93D7 → #B6A47C` (pedra quente, sem dourado), −89 %; o casaco do Maguinho mantém separação em ambos (9,2 × 8,8). Comparativo: `lobby_proposta_dourado_estatuas.png`. Mantive o dourado da D; troca de uma linha no mapa + `recolor.py --install`.
3. `#6C70AC` (`rocha_v3.c3`) segue marcado para validação (fora do conjunto C2).
4. Vegetação azul preservada (V0); alternativas V1–V3 isoladas em `tools/m2_chromatic/poc/` (`recolor.py --with-poc-alternatives`).
5. Elementos em shader/partículas coloridos por código (`CombatFx`, `AimCrosshair`) e luzes de adereços (`candle`, `chandelier`: laranja/branco) **não** foram tocados; sobre o chão azul elas dão as poças quentes que hoje hierarquizam a luz.
6. Divergência rim light `#ABAACB` × `#C9A24A`: continua em aberto (D-68).

## 6. Validação técnica
| Item | Resultado |
|---|---|
| Originais | sha256 dos 3 atlas verificado antes/depois em cada execução do `recolor.py`; `test_recolor.py` (9 testes: determinismo, originais intactos, saída versionada = execução nova, **assets instalados = saída verificada**, alfa/tamanho, nenhuma cor inventada, só arquivos declarados, alternativas do PoC só sob flag) — OK |
| gdUnit4 | 123 casos, 0 falhas (inclui 7 novos de `test_void_chromatic.gd`); `test_chromatic_poc.gd` aposentado junto com o PoC (arquivado em `tools/m2_chromatic/poc/`) |
| Cenários visuais (suite completa) | cenários de playground (combate, impacto, órbita, paredes, dano, cartas): **PASS idêntico** (provam que o resto do jogo não mudou); lobby: `hud_pause`, `joystick_touch`, `landing_to_lobby`, `lobby_idle`, `lobby_walk` mudaram só de pixel (estado igual, 0 erros novos) → **baselines atualizados** (versão D aprovada); os 3 baselines adiados (D-66) **criados** após 3 execuções determinísticas cada |
| Política | `coverage.json`: as 3 entradas `baseline_deferred` foram **removidas** (agora têm baseline; entrada obsoleta reprova `policy.mjs check`); nenhum critério de gate foi enfraquecido; `policy.mjs check`: 31 cenários, 15 baselines, 16 `expectations_only`, 0 `baseline_deferred` |
| Erros de motor | só o aviso conhecido de malha de navegação (572 arestas no lobby); nada novo |
| Gate (G1–G8) | ver §7 |

## 7. Ferramentas temporárias
* PoC (nó com teclas F1–F9, cenários A–D, alternativas de vegetação, teste): movido para `tools/m2_chromatic/poc/`; o gancho em `levels/lobby.gd` foi **removido**. `tools/` não entra na build (G7).
* Geradores de comparativo desta etapa (`tools/m2_chromatic/void_world/`: cenários, métricas, pranchas): só desenvolvimento, fora de `tests/visual` (nunca entram nos gates), fora da build.
* Preservado para reuso: `recolor.py`, `vazio_lobby_map.json`, `test_recolor.py`, `out/manifest.json`.

## 8. Limitações
* Medições aproximadas (chave de cor, uma captura por ponto de interesse); a avaliação real é o seu playtest.
* Chefe, TriEye, portas/chaves e diálogos seguem sem cenário próprio (CLAUDE.md "Estado conhecido"); a arena foi verificada visualmente, sem baseline.
* Não testado em aparelho móvel; o shader de fundo tem ruído temporal, então a imagem exata do fundo varia por quadro (nos baselines do lobby ele é determinístico por `--fixed-fps`).
* A cópia headless do import gera os `.import` dos 3 PNG novos; em outra máquina o editor os gera ao abrir.

## 9. Encerramento do M2 (2026-12-05)
* **Aprovação visual do usuário:** registrada acima (D-72). As duas propostas do §5 (fundo azul no lobby, dourado suave) **não foram pedidas e ficam NÃO aplicadas**; o lobby permanece a versão D aprovada.
* **Ajustes de teste após a decisão D-71:** `tools/visual/test_policy.mjs` e `tests/test_visual_policy.gd` ainda afirmavam que os 3 cenários do lobby estavam `baseline_deferred`; agora afirmam o estado final (baseline aprovado existe e a entrada saiu da política). A asserção ficou **mais estrita**, não mais frouxa.
* **Gate final e verificações de exportação:** resultado em `D:\Dev\Gamedev\_tools\omdc-gate-m2-void\last-gate.md` (resumo em `closure-m2.md`).
