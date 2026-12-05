# M2 — Correspondências cromáticas definitivas (Mundo do Vazio)

Fonte única das cores novas: pacote oficial `EP01_Vazio_Palette_Package_v1.0` (Lookdev C2 v1.0.0). Tabela executável: `tools/m2_chromatic/vazio_lobby_map.json` (cada cor de destino é conferida contra `paleta_vazio_ep01.json` pelo id declarado; a ferramenta aborta se não bater). Versão **D** aprovada pelo usuário em 2026-12-05.

## 1. Atlas (troca pixel a pixel, alfa/tamanho/grade idênticos)

Aplicada a `Tilesets.png`, `vegetation.png` e `propsandbuildings.png` (os únicos atlas do `TileSet` `assets/mainTileAsset.tres`, compartilhado por lobby, mapa do Vazio/arena do chefe e as 4 dungeons). Saída: `assets/world/void_c2/` (importada pelo Godot); originais intactos.

| Original | Novo | id no pacote | Papel |
|---|---|---|---|
| `#100D35` | `#0B0C28` | `atm.sombra_contato` | contorno/vazio mais escuro |
| `#3E1735` | `#0E1434` | `chao.mix_escuro` | pontilhado escuro do chão |
| `#4F2045` | `#16163A` | `marca.noite`, `chao.c1`, `rocha.c1` | sombra do chão |
| `#65163F` | `#16163A` | `marca.noite`, `chao.c1` | acento magenta raro |
| `#6A3643` | `#213A5C` | `chao.c2`, `marca.orbita` | **chão principal** (marrom-avermelhado → azul profundo) |
| `#4A3388` | `#263A66` | `rocha.c2` | falésia/estrutura média-escura |
| `#845082` | `#4A4E6E` | `chao.c3` | estrutura média |
| `#95647E` | `#6C70AC` | `rocha_v3.c3` | rosa-poeira de adereços (**fora do conjunto C2: validar**) |
| `#D78CA0` | `#B6A47C` | `rim.arco` | realce rosa de estátuas/casa → pedra quente |
| `#CE93D7` | `#C9A24A` | `rocha.c3`, `rim.preset` | realce lilás → dourado pontual |
| `#45283C` | `#16163A` | `marca.noite` | sombra malva de adereços |

**Mantidas idênticas (por função):** vermelhos vivos (`#F23535` portal, `#ED5059`, `#B0263E`…), madeiras (`#915637`…), amarelos de vela/chave, verdes, a vegetação azul (`#3D5C95`, `#7ECFAF`, `bluevegetation2.png`, `bluegrass.png`), e **nenhuma textura** de Maguinho, inimigos, NPC, chefe, projéteis, luzes ou UI. Três tons fundem em `#16163A` (perdem-se 2 tons raros, sem efeito visível).

## 2. Ambiente por cena (em memória, `utils/void_chromatic.gd`)

| Cena | `CanvasModulate` original | `CanvasModulate` novo | Fundo de nuvens (shader) |
|---|---|---|---|
| `lobby.tscn` | (0,975; 0,860; 0,808) | **(0,86; 0,87; 0,97)** — versão D aprovada | **inalterado** (ameixa; ver §3 e proposta) |
| `main.tscn` (mapa do Vazio + arena do chefe) | (0,411; 0,800; 0,833) | (0,72; 0,78; 0,96) | `colour_muiltiplier2` → (0,16; 0,12; 0,80) |
| `dungeon_1…4.tscn` | (0,277; 0,252; 0,382) / (0,173; 0,284; 0,393) | (0,28; 0,33; 0,56) | idem |

Por que não o mesmo modulate do lobby: o das dungeons é escuro de propósito (poças de luz de velas/lustres sobre fundo escuro). Com o do lobby o chão ficava ~1,7× mais claro que o original e o contraste do inimigo caía; escurecer demais (`(0,22; 0,27; 0,48)`) apagava a distinção parede × vazio. Os candidatos testados e medidos estão no registro `void-world.md` §4.

## 3. Fundo ameixa (achado)

O "resíduo ameixa" nas falésias do lobby e o fundo roxo da arena **não vêm de PNG**: o tile `(10,2)` do `TileSet` (camada `BG`) tem um `ShaderMaterial` (`utils/materials/star_material.tres`, `utils/shader/stars.gdshader`) cujos parâmetros `colour_muiltiplier` × `colour_muiltiplier2` = (0,64; 0,09; 0,69) dão a nuvem ameixa. Nem o atlas recolorido nem o `CanvasModulate` frio alteram esse matiz de forma útil. A correção, onde aplicada, troca só `colour_muiltiplier2` numa **cópia** do material em memória (o `.tres` compartilhado não é tocado).

## 4. Reprodução

```
python -I tools/m2_chromatic/recolor.py --install      # regenera out/ + assets/world/void_c2/ (verifica sha256 dos originais)
python -B -I -m unittest discover -s tools/m2_chromatic -p "test_*.py"
```
