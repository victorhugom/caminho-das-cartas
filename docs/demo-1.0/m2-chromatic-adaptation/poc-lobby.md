# M2 — Prova de conceito cromática do lobby (Mundo do Vazio)

Branch `demo/m2-chromatic-adaptation` (a partir da tag `demo-m1-accepted`). **Só o lobby.** Dungeons, outros mundos, personagens, inimigos, projéteis e UI **não foram tocados**. Fonte das cores: exclusivamente o pacote oficial `EP01_Vazio_Palette_Package_v1.0` (Lookdev C2 v1.0.0). **Atualização (2026-12-05): a versão D foi aprovada pelo usuário (D-69)**; produção e expansão em [void-world.md](void-world.md). O PoC (nó com teclas, cenários, alternativas de vegetação) está arquivado em `tools/m2_chromatic/poc/` e o gancho em `lobby.gd` foi removido; os caminhos abaixo refletem o estado original do PoC.

## 1. As quatro versões e como alternar no Godot

| | O que muda | Tecla |
|---|---|---|
| **A** | nada (cenário original) | F1 |
| **B** | só o `CanvasModulate` do lobby (`#ABAACB`, Névoa do pacote) sobre os assets originais | F2 |
| **C** | só os atlas recoloridos (Tilesets, vegetation, propsandbuildings), `CanvasModulate` original | F3 |
| **D** | atlas recoloridos + `CanvasModulate` frio suave `(0,86; 0,87; 0,97)` | F4 |
| extra | F6 escala de cinza · F7 alterna alternativas de vegetação V0→V3 · F9 tinge a `PointLight2D` do lobby (`#8E8CFF`) | |

**Como jogar:** abra o projeto no editor, rode o jogo (build de debug), entre no lobby e use as teclas (aparece um texto pequeno no canto superior esquerdo). Para já começar numa versão: `godot --path . -- --m2-poc=D --m2-veg=V1`. Em build exportada não existe (a pasta `tools/` não vai no pacote) e a versão **A é inerte**: os baselines do lobby continuam idênticos.

**Reversibilidade:** nada em disco é alterado (nenhum `.tscn`/`.tres`/PNG original). As texturas são trocadas **em memória** (o `TileSet` é compartilhado por todas as fases, então o nó restaura tudo ao sair do lobby: nenhuma dungeon recebe a cor). Remover o PoC = apagar `tools/m2_chromatic/` e as 4 linhas de `_add_chromatic_poc()` em `levels/lobby.gd`.

## 2. Processo (determinístico, não destrutivo)

`python -I tools/m2_chromatic/recolor.py` lê o mapa `tools/m2_chromatic/vazio_lobby_map.json`, confere que **cada cor de destino existe no pacote oficial com o id declarado**, troca **pixel a pixel** (tabela de cores, sem reamostragem, sem interpolação), preserva alpha, tamanho e **todas as cores não listadas**, verifica o sha256 dos originais antes/depois e grava `tools/m2_chromatic/out/` (+ `manifest.json` com sha256, contagem de pixels por regra e rastreabilidade para o id do pacote). Testes: `test_recolor.py` (6: determinismo, originais intactos, saída versionada = execução nova, alpha/tamanho, **nenhuma cor inventada**, só arquivos declarados) e `tests/test_chromatic_poc.gd` (6: A inerte, B só modulate, C só texturas, alpha/tamanho dos atlas, D e volta ao A, restauração ao sair da árvore).

**Classificação por função (e por que não é troca global):** só os tons "de ambiente" (chão, falésias, paredes, estátuas, casa) estão no mapa. Ficam **idênticos**: vermelhos vivos (`#F23535` portal, `#ED5059`, `#B0263E`…), madeiras, amarelos de vela, verdes e a vegetação azul (`#3D5C95`, `#7ECFAF`); e **nenhuma textura** de Maguinho, inimigos, NPC, projéteis, luzes ou UI.

## 3. Tabela de correspondência (Terreno/Estrutura) — rastreável ao pacote

| Original | Novo | id no pacote | Por quê |
|---|---|---|---|
| `#100D35` | `#0B0C28` | `atm.sombra_contato` | darkest outline/void tone -> animation contact shadow (almost the same value, slightly deeper) |
| `#3E1735` | `#0E1434` | `chao.mix_escuro` | dark plum speckle on the floor -> deepest terrain mix |
| `#4F2045` | `#16163A` | `marca.noite`, `chao.c1`, `rocha.c1` | floor shadow tone -> Noite / terrain C1 |
| `#65163F` | `#16163A` | `marca.noite`, `chao.c1` | rare deep magenta accent (0.2% of the atlas) -> C1 |
| `#6A3643` | `#213A5C` | `chao.c2`, `marca.orbita` | MAIN floor tone (red-brown) -> terrain C2 deep blue: dark large surface so red enemies stand out |
| `#4A3388` | `#263A66` | `rocha.c2` | violet structure/cliff mid-dark -> rock C2 (Lookdev C2) |
| `#845082` | `#4A4E6E` | `chao.c3` | mauve structure mid -> terrain C3 (cool light of the ground) |
| `#95647E` | `#6C70AC` | `rocha_v3.c3` | dusty pink mid-light on props -> cold light of the Sandbox v003r2 rock (NOT in the C2 set: flagged, to validate) |
| `#D78CA0` | `#B6A47C` | `rim.arco` | pink highlight on statues/buildings -> warm stone light (rim of the arches) |
| `#CE93D7` | `#C9A24A` | `rocha.c3`, `rim.preset` | lilac highlight -> rock C2 golden light (gold kept for punctual detail) |
| `#45283C` | `#16163A` | `marca.noite` | dark mauve shade on props -> C1 |

Três tons originais (o `#4F2045` dominante, o `#65163F` e o `#45283C`) fundem em `#16163A`: perdem-se 2 tons raros, sem efeito visível. A paleta C2 estrita só tem 4 tons de rocha; para não achatar as estátuas, usei também 1 tom da variante Sandbox v003r2 (`#6C70AC`, em 1,3 % de `propsandbuildings`) — **marcado para validação** (você decidiu avaliar C2 primeiro).

## 4. Medições (capturas reais 960×540 do jogo; caixas de amostra aproximadas; contraste = razão WCAG da cor média)

| Versão | Casaco do Maguinho (RGB médio) | Luminância do chão | Casaco×chão | **Eye×chão** | **Portal×chão** | Projétil×chão |
|---|---|---|---|---|---|---|
| A | [255, 193, 52] (matiz 42°, sat 0.8) | 0.0361 | 7.5 | 3.04 | 2.88 | 8.28 |
| B | [219, 159, 51] (matiz 39°, sat 0.77) | 0.0211 | 6.35 | 3.62 | 3.68 | 9.15 |
| C | [255, 193, 52] (matiz 42°, sat 0.8) | 0.0166 | 9.7 | 4.48 | 4.39 | 10.71 |
| D | [245, 195, 63] (matiz 44°, sat 0.74) | 0.0174 | 9.47 | 4.51 | 4.28 | 10.59 |

Leitura (medida, não declarada): **C/D elevam o contraste do inimigo vermelho de 3,0 para 4,5 e do portal de 2,9 para 4,3**, sem mexer em nenhum sprite; o chão fica ~2× mais escuro. **B (só modulate) é pior que C**: o modulate multiplica também o Maguinho (casaco 255,193,52 → 219,159,51: ~14 % mais escuro, matiz −3°) e não azula um chão vermelho (vira roxo). **No D o casaco muda +2° de matiz e −0,06 de saturação** (cor praticamente preservada); o `CanvasModulate` frio do D é leve de propósito.

## 5. Achados e limitações (honestos)

1. **Resíduo ameixa nas falésias** (cantos inferior/superior esquerdo): continua escuro-ameixa nas versões C/D. A camada `BG` é o único tile (10,2) #100D35, mas a cor exibida (`#2F122E` sem modulate) não vem dos atlas nem das luzes (testei ocultando luzes e modulate). **Causa não identificada**; está fora da área jogável. Investigar antes de qualquer expansão.
2. **Escala de cinza:** o Eye rosa tem luminância parecida com o chão em cinza (o contraste dele vem do **matiz**); o Maguinho, o portal e os projéteis mantêm separação clara. Se o objetivo é contraste também em luminância para o Eye, isso se resolve no cenário (chão ainda mais escuro/azul), não no inimigo.
3. **Estátuas/casa:** o dourado (C2 `#C9A24A`) ficou forte nas estátuas; pode ser reduzido a "ponto" mapeando `#CE93D7` para `#B6A47C`. Avalie visualmente.
4. **Ruído do chão:** o pontilhado azul-claro sobre azul-escuro lê mais texturizado que o original; é o `#213A5C`/`#16163A` do pacote.
5. **PointLight2D (F9):** quase sem efeito visível; o brilho central não é a causa do tom ameixa. Fica como opção extra.
6. **Rim light:** não aplicável a esta prova (é pixel art; nada de borda de luz foi aplicado). A divergência #ABAACB × #C9A24A continua **em aberto** e só entra se você pedir sprite-level.
7. **Vegetação:** `bluevegetation2`/`bluegrass` ficam **como estão** em A–D (V0). Alternativas separadas (F7): V1 pontas em Névoa, V2 azul-crepúsculo, V3 pontas douradas (risco: parece item/vela). O pacote **não** tem paleta oficial de vegetação do Vazio; nenhum verde institucional foi usado.
8. **Não feito:** dungeons (não expandido), baselines dos 3 cenários do lobby (pendência obrigatória do M2, só após a sua aprovação do lobby recolorido), M3, push.

## 6. Evidências (`D:\Dev\Gamedev\_tools\omdc-m2\`, fora do repositório)

`m2_poc_1_lobby_ABCD.png` · `m2_poc_2_combate_ABCD.png` (Maguinho, Eye, projéteis, portal) · `m2_poc_3_projetil_ABCD.png` · `m2_poc_4_cinza_lobby.png` · `m2_poc_5_cinza_combate.png` · `m2_poc_6_vegetacao.png` · `m2_poc_7_extra_luz.png` · `m2_poc_metricas.json`. Reproduzir: `tools\m2_chromatic\capture.ps1` (cenários em `tools/m2_chromatic/scenarios/`, **fora** de `tests/visual`, nunca entram nos gates).
