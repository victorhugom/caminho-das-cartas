# Mapa do Vazio V03 — polimento ambiental

Branch `feature/art-v03-integration`. Sem push/merge. **Nenhum baseline ou golden foi alterado.** Layouts, colisões, navegação, pontes, acessos, chaves e regras de gameplay: **inalterados** (a auditoria `tools/world/audit_mapa_vazio_v03.py` não foi afetada: nada em `world/layouts/` ou nas tabelas foi tocado).

## Alterações (commits locais isolados)

| Commit | O quê |
|---|---|
| `d1f55767` | **Santuário**: perfil exclusivo `environment/profiles/s_santuario.tres` (luz ciano-teal `#6fe3d4` energia 0,62; névoa/céu teal moderados; corrupção 0; raio sem névoa 190). `WorldMap.s_santuario` aponta para ele. Orbe, pedestal e layout intactos. |
| `42ae4cd2` + `d0fce244` | **Bordas e volumes**: passada de borda em `CorruptionDecor`, dirigida pelo perfil (`rim_density`, `rim_style`, `rim_props`). Fragmentos de ruína dos props nativos das dungeons (entulho, ameia, parede em ruína, obelisco, arco) **fora da borda** da ilha, e corrupção/vegetação na faixa interna de 1 célula. Só visual (`Sprite2D` puro), sem colisão nem navegação, a 4+ células das cabeceiras das pontes, centro das ilhas intocado, padrão desligado (`rim_density` 0). Configurados: 01_ilha 1,0 (castelinho) · 02 1,4 · 03 1,5 (castelinho) · 04 1,5 (alçapão) · 05 2,4 e 06 2,2 (fortaleza, com corrupção na borda) · Santuário 0,7. Tabela própria `RIM_KINDS`; contador próprio `rim_count`. |
| `db56ae77` | **Entradas e pontes**: `PointLight2D` discreto no vão de cada entrada de dungeon (cor por identidade, energia 0,45) e na cabeceira de cada ponte (frio, 0,32). **Alçapão** da Travessia: mesma posição, mesma porta, mesmo acesso (3 chaves); só ganhou brilho e leitura. Sem segunda entrada. |

Névoa: **não foi alterada globalmente** (nenhum `fog_*` mudou, exceto o perfil novo do Santuário). Pedestais já tinham luz própria; ficaram como estavam.

## Testes executados

| Verificação | Resultado |
|---|---|
| gdUnit completa (`run_tests.ps1`) | **908 casos, 0 erros, 0 falhas** (904 anteriores + 4 novos da borda) |
| `test_environment` (25), `test_world_entrances` (7), `test_world_bridges` (8), `test_dungeon_identity` (14), `test_world_encounters` (23) | passam |
| Testes novos | borda só visual e sem filhos/colisão; fora do piso e centro limpo; contadores de corrupção/natureza inalterados e legado com `rim_density` 0; perfis válidos e props existentes |
| Lint (`gdlint`/`gdparse`) dos `.gd` tocados | limpo |
| Cenários com expectativas de estado, janela real | `boss_fight_region_06`, `world_bridge_branch_04_d`, `world_dungeon_roundtrip_02`, `world_nav_facade_02`: **ok**, 0 erro de motor |
| Cenários de captura | 9 `world_region_*`, 3 `world_entrance_*`, `world_bridge_gate_01`, 9 `polish_review_*`: rodaram, 0 erro de motor (todos `NO-BASELINE`: nunca tiveram baseline aprovado) |
| Desempenho (`perf-game.ps1`, janela real) | médias 1,05–1,10 ms (antes 0,77–0,92), p99 ≤ 3,2 ms nas ilhas, **0 picos > 20 ms**; nós r05 392→586, r06 461→667; textura 126/154 MB igual. A alta de ~0,2 ms aparece até no lobby, que não mudou: ruído da máquina com o jogo aberto. |
| `-Mode Full` / gate G5-G6 | **NÃO EXECUTADO** (baselines ausentes) |

## Evidências

`D:\Dev\Gamedev\_tools\omdc-mapa-vazio-v03\polimento\`: `comparacao_final_nove_regioes_vs_mockup.png` (mockup + as nove ilhas, composição sem névoa e com névoa) · `folha_bordas_antes_depois.png` (cada ilha: sem borda / com borda sem névoa / com borda e névoa) · `folha_entradas_pontes_antes_depois.png` · `antes/` e `depois/` (capturas brutas).
O gancho que desliga a névoa nos cenários `polish_review_*` é **só de captura**; no jogo a névoa permanece.

## Pendências

**Aprovação artística (todas):** Santuário teal, bordas, brilho das entradas.

**Diferenças que continuam em relação ao mockup (exigem arte nova ou decisão):**
- Rochas/penhascos sob as ilhas, desníveis em degraus e contorno orgânico rico: o terreno vem do TileSet e as ilhas continuam com silhueta recortada em blocos. As bordas agora têm fragmentos de ruína, mas **não** um volume de pedra por baixo.
- Fachada da Fortaleza (05) e do Castelinho: no mockup são muito maiores que o sprite nativo; não foram reescaladas (identidade pixel art/escala do projeto).
- Círculo ritual gravado na arena 06, fogueira/tenda na 05, poço e ruínas baixas na 04, tochas acesas nas pontes de D/S, props de Desafio/Segredo: não criados.
- Santuário: pedra continua azul (atlas 01); só luz, névoa e céu são teal. Teal-verde pleno exigiria atlas próprio.
- Os fragmentos de borda parecem "ruínas flutuantes" soltas; sem rocha de apoio, isso é intencionalmente discreto.
- Nas ilhas Desafio e Segredo (perfil 04_travessia) a borda usa o estilo alçapão.

**Pré-existentes (não tocados):** lobby (`lobby_idle/walk`) sem baseline atualizado; vegetação M2 divergente; builds desktop/APK **anteriores a esta rodada** (não regerados).
