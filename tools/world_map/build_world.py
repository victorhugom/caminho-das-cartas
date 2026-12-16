"""Mundo do Vazio (montagem definitiva): gera as plantas globais (world/layouts/*.txt) e a geometria das pontes.

Uso:  python -I tools/world_map/build_world.py <islands.json> <saida_world_layouts_dir>

Entradas: islands.json (extract_islands.py: piso das nove ilhas em tiles de 32 px, origem = canto da referencia),
          tools/world_map/legacy_layouts/*.txt (plantas anteriores: so os MARCADORES de jogo sao reaproveitados),
          os eixos das pontes e as posicoes de entradas medidos em REFERENCIA.png (abaixo, px da imagem).
Saida:    <dir>/<regiao>.txt (cabecalho `origin:`; scale 1 = 1 celula = 1 tile) e <dir>/world_bridges.json.

Os marcadores (J inicio, s spawn, t gatilho, R recompensa, B/U chefe, C/D/F cartas, Q chave, H cura, # ruina) sao
REMAPEADOS da planta antiga por posicao relativa dentro da ilha e encaixados no piso mais proximo: o desenho do
encontro nao muda, so a forma da ilha. Nada e sorteado: a saida e deterministica.
"""

import json
import math
import os
import sys

WORLD_SCALE = float(os.environ.get("OMDC_WORLD_SCALE", "1.0"))
PX = 32.0 / WORLD_SCALE  # px da imagem por tile do jogo
HERE = os.path.dirname(os.path.abspath(__file__))
REGION_IDS = {
    "01": "01_despertar",
    "02": "02_primeiro_contato",
    "03": "03_descoberta",
    "04": "04_travessia",
    "05": "05_corrupcao",
    "06": "06_encontro",
    "d": "d_desafio",
    "s": "s_santuario",
    "x": "x_segredo",
}
# pontes: id -> (a, b, vertices do eixo em px da imagem de a para b, exceto as cabeceiras que sao calculadas)
# "h" = horizontal na linha y, "v" = vertical na coluna x; cada esquina e um vertice (x, y)
BRIDGES = {
    "01_02": ("01", "02", [("h", 2238, "01"), ("corner", 434, 2238), ("v", 434, "02")]),
    "02_03": ("02", "03", [("h", 1774, "02"), ("h", 1774, "03")]),
    "03_04": ("03", "04", [("h", 1626, "03"), ("corner", 1072, 1626), ("v", 1072, "04")]),
    "04_05": ("04", "05", [("v", 915, "04"), ("corner", 915, 807), ("h", 807, "05")]),
    "05_06": ("05", "06", [("h", 496, "05"), ("h", 496, "06")]),
    "04_d": ("04", "d", [("h", 1252, "04"), ("h", 1252, "d")]),
    "04_s": ("04", "s", [("h", 1130, "04"), ("h", 1130, "s")]),
    "d_x": ("d", "x", [("h", 1182, "d"), ("corner", 70, 1182), ("v", 70, "x")]),
}
# entradas de dungeon (px da imagem: meio da base da fachada) medidas em REFERENCIA.png
ENTRANCES = {"02": ("C", 411, 1752), "04": ("P", 1046, 1146), "05": ("K", 428, 588)}


def tile_of(px, py):
    return (int(px // PX), int(py // PX))


def load_islands(path):
    data = json.load(open(path))
    return {k: {tuple(c) for c in v["cells"]} for k, v in data["islands"].items()}


def parse_legacy(name):
    text = open(os.path.join(HERE, "legacy_layouts", name + ".txt"), encoding="utf-8").read().replace("\r", "")
    head, rows = text.split("---\n", 1)
    meta = {"bridge": {}, "card": {}, "entrance": {}, "heal": {}, "key": {}}
    for line in head.splitlines():
        p = line.split()
        if p and p[0] in meta and len(p) >= 3:
            meta[p[0]][p[1]] = " ".join(p[2:])
    rows = [r for r in rows.split("\n")]
    while rows and not rows[-1].strip():
        rows.pop()
    cells = {}
    for y, row in enumerate(rows):
        for x, ch in enumerate(row):
            if ch != " ":
                cells.setdefault(ch, []).append((x, y))
    return meta, rows, cells


def bridge_geometry(islands):
    out = {}
    docks = {}  # regiao -> tiles extras (piers) que entram na ilha
    for bid, (a, b, spec) in BRIDGES.items():
        verts = []
        # vertices fixos (esquinas) e direcoes dos trechos
        legs = []
        for item in spec:
            if item[0] in ("h", "v"):
                legs.append(item)
        corner = [it for it in spec if it[0] == "corner"]
        if not corner:  # reta: o eixo e a linha y (h) e vai de a ate b
            _, y, _ = spec[0]
            ty = int(y // PX)
            ia, ib = islands[a], islands[b]
            xa = [c[0] for c in ia if c[1] == ty]
            xb = [c[0] for c in ib if c[1] == ty]
            if not xa or not xb:
                raise SystemExit("ponte %s: eixo y=%s fora das ilhas" % (bid, y))
            if max(xa) < min(xb):
                head_a, head_b = max(xa) + 1, min(xb) - 1
            else:
                head_a, head_b = min(xa) - 1, max(xb) + 1
            verts = [(head_a, ty), (head_b, ty)]
        else:
            _, cx, cy = corner[0]
            ctx, cty = tile_of(cx, cy)
            ends = []
            for leg in legs:
                kind, coord, isl = leg
                cells = islands[isl]
                if kind == "h":  # anda na horizontal a partir da esquina ate a ilha
                    xs = [c[0] for c in cells if c[1] == cty]
                    step = 1 if min(xs) > ctx else -1
                    x = ctx
                    while (x, cty) not in cells:
                        x += step
                    ends.append((x - step, cty))
                else:
                    ys = [c[1] for c in cells if c[0] == ctx]
                    step = 1 if min(ys) > cty else -1
                    y = cty
                    while (ctx, y) not in cells:
                        y += step
                    ends.append((ctx, y - step))
            verts = [ends[0], (ctx, cty), ends[1]]
        # a faixa de 3 tiles da cabeceira nao pode encostar em piso de ilha: recua a cabeceira para o vazio e estende a
        # ilha com um pequeno pier (tiles entre o contato e a nova cabeceira)
        for end, nxt, isl in ((0, 1, spec[0][-1]), (-1, -2, spec[-1][-1])):
            head = verts[end]
            into = (_sgn(verts[nxt][0] - head[0]), _sgn(verts[nxt][1] - head[1]))
            side = (-into[1], into[0])
            ilha = islands[a if end == 0 else b]
            start = head
            while any((head[0] + side[0] * k, head[1] + side[1] * k) in ilha for k in (-1, 0, 1)):
                head = (head[0] + into[0], head[1] + into[1])
            piers = set()
            t = start
            while t != head:
                for k in (-1, 0, 1):
                    piers.add((t[0] + side[0] * k, t[1] + side[1] * k))
                t = (t[0] + into[0], t[1] + into[1])
            docks.setdefault(a if end == 0 else b, set()).update(piers)
            verts[end] = head
        # orientacao a -> b: o primeiro vertice deve ficar do lado de a
        ca = _centroid(islands[a])
        d0 = abs(verts[0][0] - ca[0]) + abs(verts[0][1] - ca[1])
        d1 = abs(verts[-1][0] - ca[0]) + abs(verts[-1][1] - ca[1])
        if d1 < d0:
            verts.reverse()
        length = sum(max(abs(verts[i + 1][0] - verts[i][0]), abs(verts[i + 1][1] - verts[i][1])) for i in range(len(verts) - 1))
        seam = _seam_arc(verts, length)
        out[bid] = {"path": [list(v) for v in verts], "seam": seam, "length": length}
    return out, docks


def _sgn(v):
    return (v > 0) - (v < 0)


def _centroid(cells):
    return (sum(c[0] for c in cells) / len(cells), sum(c[1] for c in cells) / len(cells))


def _seam_arc(verts, length):
    """Costura no meio do eixo; se cair perto de uma esquina, empurra para o meio do maior trecho reto."""
    legs = []
    acc = 0
    for i in range(len(verts) - 1):
        n = max(abs(verts[i + 1][0] - verts[i][0]), abs(verts[i + 1][1] - verts[i][1]))
        legs.append((acc, acc + n))
        acc += n
    mid = length / 2.0
    for lo, hi in legs:
        if lo + 4 <= mid <= hi - 4:
            return mid + 0.5
    lo, hi = max(legs, key=lambda l: l[1] - l[0])
    return (lo + hi) / 2.0 + 0.5


def dock_tiles(verts, island):
    """3 de largura x 3 de profundidade para dentro da ilha, junto a cada cabeceira (o piso da ponte encosta na ilha)."""
    out = set()
    for end, nxt in ((verts[0], verts[1]), (verts[-1], verts[-2])):
        dx = (nxt[0] > end[0]) - (nxt[0] < end[0])
        dy = (nxt[1] > end[1]) - (nxt[1] < end[1])
        back = (-dx, -dy)
        side = (-dy, dx)
        for depth in (1, 2, 3):
            for across in ((-2, -1, 0, 1, 2) if depth == 1 else (-1, 0, 1)):
                out.add((end[0] + back[0] * depth + side[0] * across, end[1] + back[1] * depth + side[1] * across))
    return out


def retarget(old_cells, island, fixed, forbidden=frozenset()):
    """Posicao relativa na ilha antiga -> tile de piso mais proximo (e livre) da ilha nova."""
    old_floor = [pos for ch, v in old_cells.items() if ch not in "#" for pos in v]  # todas as celulas marcadas
    allpos = [pos for v in old_cells.values() for pos in v]
    ox0, ox1 = min(p[0] for p in allpos), max(p[0] for p in allpos)
    oy0, oy1 = min(p[1] for p in allpos), max(p[1] for p in allpos)
    nx0, nx1 = min(c[0] for c in island), max(c[0] for c in island)
    ny0, ny1 = min(c[1] for c in island), max(c[1] for c in island)
    interior = {c for c in island if all((c[0] + dx, c[1] + dy) in island for dx in (-2, -1, 0, 1, 2) for dy in (-2, -1, 0, 1, 2))}
    taken = set(fixed)
    result = {}
    start = None
    order = "JBUCDFQHRs#t"
    for ch in sorted(old_cells, key=lambda c: order.index(c) if c in order else 99):
        if ch in ".,":
            continue
        for (x, y) in old_cells[ch]:
            fx = (x + 0.5 - ox0) / max(ox1 - ox0 + 1, 1)
            fy = (y + 0.5 - oy0) / max(oy1 - oy0 + 1, 1)
            tx = nx0 + fx * (nx1 - nx0 + 1)
            ty = ny0 + fy * (ny1 - ny0 + 1)
            block = 2 if ch in "t#" else 1
            pool = interior if (ch not in "t#" and interior) else island
            best = None
            for c in pool:
                if c in forbidden:
                    continue
                if ch == "s" and start is not None and math.hypot(c[0] - start[0], c[1] - start[1]) < 6.0:
                    continue  # nunca nasce inimigo no inicio seguro (6 tiles = 192 px, como na planta antiga)
                if any((c[0] + i, c[1] + j) not in island for i in range(block) for j in range(block)):
                    continue
                if any((c[0] + i, c[1] + j) in taken for i in range(block) for j in range(block)) and ch not in "t":
                    continue
                d = (c[0] + block / 2 - tx) ** 2 + (c[1] + block / 2 - ty) ** 2
                if best is None or d < best[0]:
                    best = (d, c)
            if best is None:
                continue
            c = best[1]
            for i in range(block):
                for j in range(block):
                    cell = (c[0] + i, c[1] + j)
                    if ch == "t" and cell in taken:
                        continue  # o gatilho nunca apaga inicio, spawn, recompensa...
                    result[cell] = ch
                    taken.add(cell)
                    if ch == "J":
                        start = cell
    return result


def main():
    islands = load_islands(sys.argv[1])
    out_dir = sys.argv[2]
    geo, piers = bridge_geometry(islands)
    json.dump({k: {"path": v["path"], "seam": v["seam"]} for k, v in geo.items()}, open(os.path.join(out_dir, "world_bridges.json"), "w"), indent=1)
    # docks: piso extra junto as cabeceiras
    extra = {k: set(piers.get(k, set())) for k in islands}
    for bid, (a, b, _) in BRIDGES.items():
        verts = [tuple(v) for v in geo[bid]["path"]]
        extra[a] |= dock_tiles(verts, islands[a]) & _near(verts[0])
        extra[b] |= dock_tiles(verts, islands[b]) & _near(verts[-1])
    report = {}
    for key, rid in REGION_IDS.items():
        island = set(islands[key]) | extra[key]
        if key == "x":  # ilhota minuscula: a mascara sai furada; usa o retangulo preenchido da sua caixa
            xs0 = [c[0] for c in islands[key]]
            ys0 = [c[1] for c in islands[key]]
            island |= {(cx, cy) for cx in range(min(xs0), max(xs0) + 1) for cy in range(min(ys0), max(ys0))}  # sem a ultima linha: la comeca a ponte
        meta, rows, old_cells = parse_legacy(rid)
        fixed = {}
        if key in ENTRANCES:
            ch, px, py = ENTRANCES[key]
            fixed_tile = tile_of(px, py)
            fixed[fixed_tile] = ch
            island.add(fixed_tile)
        skip = set(meta["bridge"])  # as pontes agora vem da geometria global
        if key in ENTRANCES:
            skip |= set(meta["entrance"])
        skip.add("#")  # a referencia nao tem muros de ruina: so pedras na borda (arte), sem obstaculo de combate
        kept = {ch: v for ch, v in old_cells.items() if ch not in skip}
        forbidden = set()
        for (ex, ey), _ch in fixed.items():  # a fachada (256x288 px = 8x9 tiles) e a area logo a frente ficam livres
            forbidden |= {(ex + dx, ey + dy) for dx in range(-5, 6) for dy in range(-10, 4)}
        markers = retarget(kept, island, set(fixed), forbidden)
        for t, ch in fixed.items():
            markers[t] = ch
        xs = [c[0] for c in island]
        ys = [c[1] for c in island]
        x0, x1, y0, y1 = min(xs) - 1, max(xs) + 1, min(ys) - 1, max(ys) + 1
        lines = ["scale: 1", "origin: %d %d" % (x0, y0)]
        for ch, name in meta["card"].items():
            lines.append("card %s %s" % (ch, name))
        for ch, name in meta["entrance"].items():
            lines.append("entrance %s %s%s" % (ch, name, " hidden" if key == "03" else ""))  # REFERENCIA: D2 sem fachada
        for ch, name in meta["key"].items():
            lines.append("key %s %s" % (ch, name))
        for ch, name in meta["heal"].items():
            lines.append("heal %s %s" % (ch, name))
        lines.append("---")
        for y in range(y0, y1 + 1):
            row = ""
            for x in range(x0, x1 + 1):
                if (x, y) in island:
                    row += markers.get((x, y), ".")
                else:
                    row += " "
            lines.append(row.rstrip())
        open(os.path.join(out_dir, rid + ".txt"), "w", encoding="utf-8", newline="\n").write("\n".join(lines) + "\n")
        report[rid] = {"tiles": len(island), "origin": [x0, y0], "size": [x1 - x0 + 1, y1 - y0 + 1]}
    json.dump(report, sys.stdout)


def _near(head):
    return {(head[0] + i, head[1] + j) for i in range(-4, 5) for j in range(-4, 5)}


main()
