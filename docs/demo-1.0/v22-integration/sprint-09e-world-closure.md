# Sprint 09E — Fechamento estrutural do Mundo do Vazio

Estado: implementada, validada por testes dirigidos e pelo piloto automático do percurso. **Integration completa NÃO executada** (pedido da direção); **nenhum baseline aprovado**.

## Mapa final de conexões

| Ponte | Região A ↔ B | Tipo | Trava |
|---|---|---|---|
| 01_02, 02_03, 03_04, 04_05, 05_06 | rota 01→06 | principal | extremidade "para frente" fechada até o encontro da região estar CLEARED |
| 04_d | 04 ↔ Desafio | opcional | trava só durante combate ativo |
| 04_s | 04 ↔ Santuário | opcional | idem |
| d_x | Desafio ↔ Segredo | secreta | idem |

Tabela única: `WorldMap.BRIDGES`. Portais internos removidos (`RegionPortal`, diretiva `portal`). Portal = só entrada/saída de dungeon. Cada região continua uma cena carregada uma por vez. Ponte = faixa de 3×25 tiles no terreno (colisão nas bordas, navegação grátis) + arte aprovada (`assets/world/bridges/`, bytes originais) + portão físico (camada 8) + costura a 10,5 tiles da ilha. Não há como pular encontro obrigatório: a extremidade da rota é física.

## Entradas das dungeons

| Dungeon | Região | Identidade | Chaves | Diretiva |
|---|---|---|---|---|
| 1 | 02 | Castelinho | 1 | `entrance C castelinho 1` |
| 2 | 03 | Castelinho (composição própria) | 2 | `entrance K castelinho 2` |
| 3 | 04 | Alçapão Abissal | 3 | `entrance P alcapao 3` |
| 4 | 05 | Fortaleza V02 | 4 (legado: `requires_key=false`, qty 4, preservado) | `entrance K fortaleza 4` |

Requisitos = `DungeonIdentity.ACCESS`, comparados por teste com as portas de `levels/main.tscn`. Entrada abre uma `Door` real; saída devolve o jogador 44 px à frente da fachada (`DungeonEntrance.return_point`). Chave inicial `maingoldkey1` agora está na região 01 (uma vez por run). As duas entradas do Castelinho aparecem em regiões distintas (02 e 03) e respeitam a progressão.

## Interiores decorados (`DungeonDecor`)
Células escolhidas pelas plantas reais (canto/borda, só em salas, distância de âncoras e entre props, base de colisão pequena escrita à mão). Receitas por dungeon; 1 e 2 diferem na composição sem arte nova (d1: urnas/caixas/velas; d2: obeliscos/fissuras). Resultado: d1 8 props, d2 6, d3 10 (uma a menos que a receita onde a planta é apertada), d4 5.

## Navegação × fachada
`Region._bake_navigation` substitui a navegação do TileMap, nas regiões com entrada, por quads por tile menos as bases das fachadas (+10 px). Cenário `world_nav_facade_02` prova o inimigo contornando a base e alcançando o jogador (controle negativo reproduzido antes). IA global intacta.

## Fortaleza V02
Não reduzida; enquadramento avaliado em janela real (`world_framing_fortaleza`): porta, escadaria e arco legíveis no zoom 2,0. Nada mudou.

## Playtest `-World` (+ `-Route`)
`.\tools\playtest.ps1 -Fresh -World` ganhou F12 (piloto) e `-Route` (autônomo; imprime `[world-route] PASS/FAIL`, grava `user://world_route_report.json`). Cobre: chave inicial, portão fechado, encontros finitos pelo dano, 5 travessias, entrada/saída das 4 dungeons com chaves 1/2/3/4, áreas opcionais/secreta, reentrada de áreas concluídas, recompensa sem duplicar, preparação da região 06 (sem encontro/chefe, marcadores U/B). Resultado do último run: **59/60**; a falha era a minha expectativa (5 chaves = 1 inicial + 4), corrigida no código (não reexecutado após a correção de 1 linha). Bug real achado pelo piloto e corrigido: a costura ficava desarmada na chegada, impedindo voltar pela mesma ponte.

## Testes
gdUnit (dirigidos): `test_world_bridges`, `test_world_entrances`, `test_world_encounters`, `test_dungeon_decor`, `test_dungeon_identity` — 57 casos, 0 falhas. `tools/check.ps1` OK. Cenários reais novos: `world_bridge_branch_04_d`, `world_bridge_gate_01`, `world_nav_facade_02`, `world_framing_fortaleza`, `world_dungeon_roundtrip_02`, `dungeon_decor_{1..4}_*` (sem baseline). Capturas em `sprint-09e-captures/`.

## Pendências reais
- Integration/Full não rodadas; baselines não aprovados (G5/G6 reprovam de propósito).
- Divergência não investigada: o cenário de decoração da dungeon_2 loga 1 aviso do motor ("Navigation map synchronization … edge errors", 882 arestas; já existia no legado, ver CLAUDE.md "aviso de navegação").
- O NavigationServer headless não devolve caminhos: testes de navegação checam a geometria da malha; o comportamento é provado só em janela.
- Capacidade de mana na rota = 4 (vento/vida não conjuráveis) — achado da 09C, inalterado.
- Blocos `#` escuros (visual 09C) e Alçapão V03 (candidato baixado, não aplicado) aguardam decisão da direção.
- Interiores: decoração não cobre toda a receita onde a planta é apertada (aceito; sem excesso).
- Região 06: só estrutura; chefe = Sprint 10.

## Commits locais (sem push)
`de7f2323` entradas · `7c0deab2` pontes · `1f6a386a` navegação · `0f55e459` ida/volta e enquadramento · `9a040bf1` props nos interiores · `c085dcc8` piloto do percurso e costura armada. Preservados: `77cdb985`, `e1d02a0f`.
