"""Mundo do Vazio (montagem definitiva): mede REFERENCIA.png e grava o gabarito em tiles de 32 px do jogo.

Uso:  python -I tools/world_map/extract_islands.py <REFERENCIA.png> <saida_dir>

Escala global uniforme = 1,0 (1 px da imagem = 1 px do jogo): a ponte P02 mede ~731 px na imagem (704 px entre bordas
no contrato V03), as arvores nativas (224 px) ocupam ~220 px e o conteudo da fachada do Castelinho (224 px) ~206 px.
Logo 1 tile (32 px) = 32 px da imagem. OMDC_WORLD_SCALE altera a escala (1,25 = ilhas maiores, sprites nativos).
Origem = canto superior esquerdo da imagem. Nada da imagem vira textura: so mascaras e coordenadas.

Saidas:  mask_floor.png (piso de ilha, 1 = piso), mask_bridge.png, islands.json (tiles por ilha, caixa, componentes),
         tiles_debug.png (grade de tiles colorida por ilha para conferencia).
"""

import json
import sys

import numpy as np
from PIL import Image, ImageFilter

import os

WORLD_SCALE = float(os.environ.get("OMDC_WORLD_SCALE", "1.0"))  # px do jogo por px da imagem
PX_PER_TILE = 32.0 / WORLD_SCALE  # px da imagem por tile do jogo (32 px)
TITLE_CUT_Y = 150  # titulo/legenda da apresentacao: fora do cenario
# centros aproximados (px da imagem) de cada ilha, conforme 00_EXECUTAR.md
CENTRES = {
    "01": (1050, 2270),
    "02": (400, 1750),
    "03": (1700, 1750),
    "04": (1050, 1190),
    "05": (440, 580),
    "06": (1410, 390),
    "d": (370, 1210),
    "s": (1760, 1100),
    "x": (70, 985),
}


def box_mean(x, k):
    from numpy.lib.stride_tricks import sliding_window_view as sw

    p = np.pad(x, k // 2, mode="edge")
    return sw(p, (k, k)).mean(axis=(2, 3))


def texture_mask(rgb):
    lum = rgb.mean(axis=2)
    m = box_mean(lum, 5)
    sd = np.sqrt(np.maximum(box_mean(lum * lum, 5) - m * m, 0))
    return sd > 3.0  # as ilhas tem granulado; o vazio e nuvem lisa (estrelas sao pontos isolados)


def morph(mask, op, size):
    im = Image.fromarray((mask * 255).astype("uint8"))
    f = ImageFilter.MaxFilter(size) if op == "dilate" else ImageFilter.MinFilter(size)
    return np.array(im.filter(f)) > 127


def bridge_mask(rgb):
    r, g, b = (rgb[..., i].astype(int) for i in range(3))
    wood = (r > 125) & (r < 220) & (g > 65) & (g < 150) & (b < 90) & (r - b > 65) & (r > g + 35)
    return wood


def main():
    ref, out = sys.argv[1], sys.argv[2]
    rgb = np.array(Image.open(ref).convert("RGB"))
    h, w, _ = rgb.shape
    tex = texture_mask(rgb)
    tex[:TITLE_CUT_Y, :760] = False
    tex = morph(morph(tex, "dilate", 9), "erode", 9)  # fecha buracos (legendas, flores)
    tex = morph(morph(tex, "erode", 11), "dilate", 11)  # remove estrelas e rebarbas
    wood = bridge_mask(rgb)
    wood = morph(morph(wood, "dilate", 15), "erode", 15)  # tabuas -> faixa continua da ponte
    wood[:TITLE_CUT_Y, :760] = False
    # ilha = textura que nao e madeira (as pontes sao tratadas a parte, por eixos)
    floor = tex & ~morph(wood, "dilate", 13)  # so a faixa (as pontas se encaixam no piso real)
    floor = morph(morph(floor, "erode", 9), "dilate", 9)
    Image.fromarray((floor * 255).astype("uint8")).save(out + "/mask_floor.png")
    Image.fromarray((wood * 255).astype("uint8")).save(out + "/mask_bridge.png")
    tw, th = int(np.ceil(w / PX_PER_TILE)), int(np.ceil(h / PX_PER_TILE))
    grid = np.zeros((th, tw), dtype=bool)
    for ty in range(th):
        for tx in range(tw):
            y0, y1 = int(ty * PX_PER_TILE), int(min((ty + 1) * PX_PER_TILE, h))
            x0, x1 = int(tx * PX_PER_TILE), int(min((tx + 1) * PX_PER_TILE, w))
            grid[ty, tx] = floor[y0:y1, x0:x1].mean() >= 0.5
    # buracos internos (objetos, legendas) sao piso: preenche o que nao alcanca a borda do quadro
    outside = np.zeros_like(grid)
    stack = [(x, y) for x in range(tw) for y in (0, th - 1)] + [(x, y) for y in range(th) for x in (0, tw - 1)]
    while stack:
        x, y = stack.pop()
        if 0 <= x < tw and 0 <= y < th and not grid[y, x] and not outside[y, x]:
            outside[y, x] = True
            stack += [(x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)]
    grid = ~outside
    # componentes conexos (4 vizinhos) em tiles
    label = -np.ones_like(grid, dtype=int)
    comps = []
    for ty in range(th):
        for tx in range(tw):
            if grid[ty, tx] and label[ty, tx] < 0:
                stack = [(tx, ty)]
                label[ty, tx] = len(comps)
                cells = []
                while stack:
                    x, y = stack.pop()
                    cells.append((x, y))
                    for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                        nx, ny = x + dx, y + dy
                        if 0 <= nx < tw and 0 <= ny < th and grid[ny, nx] and label[ny, nx] < 0:
                            label[ny, nx] = len(comps)
                            stack.append((nx, ny))
                comps.append(cells)
    islands = {}
    for key, (cx, cy) in CENTRES.items():
        tx, ty = int(cx / PX_PER_TILE), int(cy / PX_PER_TILE)
        best = None
        for i, cells in enumerate(comps):
            if len(cells) < 20:
                continue
            d = min(abs(x - tx) + abs(y - ty) for x, y in cells[:: max(1, len(cells) // 400)])
            if best is None or d < best[0]:
                best = (d, i)
        cells = comps[best[1]]
        xs = [c[0] for c in cells]
        ys = [c[1] for c in cells]
        islands[key] = {
            "component": best[1],
            "tiles": len(cells),
            "bbox": [min(xs), min(ys), max(xs), max(ys)],
            "cells": sorted(cells, key=lambda c: (c[1], c[0])),
        }
    json.dump({"px_per_tile": PX_PER_TILE, "grid": [tw, th], "islands": islands}, open(out + "/islands.json", "w"))
    dbg = np.array(Image.open(ref).convert("RGB").resize((tw * 8, th * 8), Image.NEAREST)) // 3
    palette = {k: (60 + 25 * i % 200, 200 - 20 * i, 80 + 17 * i * 3 % 150) for i, k in enumerate(CENTRES)}
    for k, isl in islands.items():
        for x, y in isl["cells"]:
            dbg[y * 8 : y * 8 + 7, x * 8 : x * 8 + 7] = np.array(palette[k]) + dbg[y * 8, x * 8]
    Image.fromarray(dbg.clip(0, 255).astype("uint8")).save(out + "/tiles_debug.png")
    for k, isl in islands.items():
        print(k, isl["tiles"], "tiles", isl["bbox"], "comp", isl["component"])
    print("componentes totais >=20 tiles:", sum(1 for c in comps if len(c) >= 20))


main()
