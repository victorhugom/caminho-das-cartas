"""Mundo do Vazio (montagem definitiva): gera world/layouts/world_art.json = objetos fixos de cada ilha.

Uso:  python -I tools/world_map/build_art.py <saida.json>

Posicoes: pe do objeto em px GLOBAIS (= px da REFERENCIA.png, escala 1,0), medidas na referencia. Os sprites sao do
projeto (nativos). O pe de cada textura sai da caixa alfa (centro-base). Nada e sorteado.
"""

import json
import os
import sys

from PIL import Image

REPO = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
K = 1.2  # as posicoes abaixo foram lidas na imagem exibida a 1705 px de largura: x1,2 = px originais (2048)

ATLAS_N = {"01": "01", "02": "02", "03": "03", "04": "04", "05": "05", "06": "06", "d": "04", "s": "03", "x": "04"}
IDENT = {"01": "castelinho", "02": "castelinho", "03": "castelinho", "04": "alcapao", "05": "fortaleza", "06": "fortaleza",
         "d": "castelinho", "s": "castelinho", "x": "castelinho"}
BRAZIER = {"castelinho": ("#7fe8ff", 0.55), "alcapao": ("#ff8fb0", 0.55), "fortaleza": ("#ffa060", 0.6)}
REGION_ID = {
    "01": "01_despertar", "02": "02_primeiro_contato", "03": "03_descoberta", "04": "04_travessia", "05": "05_corrupcao",
    "06": "06_encontro", "d": "d_desafio", "s": "s_santuario", "x": "x_segredo",
}

# (kind, x, y) em coordenadas de exibicao (pe do objeto)
OBJECTS = {
    "01": [("disc", 875, 1862), ("tree_dead", 748, 1868), ("tree_crown", 1000, 1868), ("sprout", 943, 1812),
           ("sprout", 722, 1955), ("sprout", 826, 1962), ("sprout", 1026, 1950)],
    "02": [("tree_dead", 172, 1450), ("tree_crown", 497, 1450), ("brazier", 203, 1472), ("brazier", 483, 1472),
           ("sprout", 157, 1560), ("sprout", 518, 1560)],
    "03": [("tree_dead", 1248, 1420), ("tree_crown", 1537, 1420), ("sprout", 1475, 1322), ("sprout", 1222, 1552),
           ("sprout", 1342, 1580), ("sprout", 1566, 1556)],
    "04": [("tree_dead", 712, 960), ("tree_crown", 1036, 960), ("brazier", 795, 892), ("brazier", 950, 892),
           ("brazier", 733, 1000), ("brazier", 1011, 1000), ("sprout", 686, 1086), ("sprout", 1060, 1086),
           ("rocks", 1030, 1075), ("bush", 725, 1075)],
    "05": [("tree_dead", 192, 465), ("tree_dead", 537, 465), ("brazier", 221, 512), ("brazier", 500, 512),
           ("sprout", 168, 612), ("sprout", 305, 642), ("sprout", 565, 622), ("rocks", 535, 588), ("bush", 208, 588)],
    "06": [("disc", 1175, 300), ("tree_dead", 975, 292), ("tree_dead", 1357, 292), ("rocks", 1345, 442),
           ("bush", 992, 435), ("sprout", 1265, 205), ("sprout", 945, 465), ("sprout", 1383, 470)],
    "d": [("statue", 308, 1040), ("tree_dead", 196, 995), ("tree_crown", 418, 995), ("sprout", 365, 930),
          ("sprout", 182, 1085), ("sprout", 268, 1092), ("sprout", 430, 1085)],
    "s": [("circle", 1468, 922), ("tree_dead", 1362, 895), ("tree_crown", 1565, 895), ("sprout", 1517, 840),
          ("sprout", 1345, 980), ("sprout", 1425, 1000), ("sprout", 1577, 990)],
}


def bbox(path, rect=None):
    im = Image.open(os.path.join(REPO, path)).convert("RGBA")
    if rect:
        im = im.crop((rect[0], rect[1], rect[0] + rect[2], rect[1] + rect[3]))
    b = im.getchannel("A").getbbox()
    return b, im.size


def make(kind, key, x, y, idx):
    n = ATLAS_N[key]
    ident = IDENT[key]
    res = "res://"
    pos = [round(x * K), round(y * K)]
    if kind == "tree_dead":
        tex = "assets/world/corrupcao_v02/%s/arvore_original.png" % n
        b, _ = bbox(tex)
        return {"tex": res + tex, "foot": [(b[0] + b[2]) // 2, b[3] - 6], "pos": pos, "block": [18, 10], "name": "ArvoreSeca%d" % idx}
    if kind == "tree_crown":
        tex = "assets/world/corrupcao_v02/%s/arvore_folhagem_nova.png" % n
        b, _ = bbox(tex)
        return {"tex": res + tex, "foot": [(b[0] + b[2]) // 2, b[3] - 6], "pos": pos, "block": [18, 10], "name": "ArvoreCopa%d" % idx}
    if kind == "brazier":
        tex = "assets/dungeons/%s/props/tocha.png" % ident
        color, energy = BRAZIER[ident]
        return {"tex": res + tex, "foot": [16, 46], "pos": pos, "block": [14, 8], "name": "Braseiro%d" % idx,
                "light": {"color": color, "energy": energy, "scale": 1.1}}
    if kind == "statue":
        tex = "assets/dungeons/castelinho/props/estatua.png"
        return {"tex": res + tex, "foot": [29, 78], "pos": pos, "block": [30, 10], "name": "Estatua"}
    if kind == "disc":
        tex = "assets/world/portal/portal_mundos_inativo_96.png"
        return {"tex": res + tex, "foot": [48, 92], "pos": pos, "name": "Disco"}
    if kind == "circle":
        tex = "assets/dungeons/%s/props/circulo_ritual.png" % ident
        return {"tex": res + tex, "foot": [48, 58], "pos": pos, "name": "Circulo"}
    if kind == "sprout":
        tex = "assets/world/regions/%s/vegetation.png" % n
        # RC12: the plant is a 4-frame loop (frame centres below, same bottom row); every frame is cut with the same
        # local foot, so the sprite keeps its pivot while PropAnimator cycles the rects (5 fps, like the lobby plants)
        centers = [79, 113, 146, 176]
        rects = [[cx - 15, 167, 31, 62] for cx in centers]
        k = idx % 2
        return {"tex": res + tex, "rect": rects[k], "foot": [centers[k], 221], "pos": pos,
                "name": "Broto%d" % idx, "anim": {"rects": rects, "phase": k}}
    if kind == "rocks":
        tex = "assets/world/regions/%s/vegetation.png" % n
        rect = [476, 51, 75, 47]
        b, _ = bbox(tex, rect)
        return {"tex": res + tex, "rect": rect, "foot": [rect[0] + (b[0] + b[2]) // 2, rect[1] + b[3] - 3], "pos": pos,
                "block": [48, 12], "name": "Pedras%d" % idx}
    if kind == "bush":
        tex = "assets/world/corrupcao_v02/%s/flor_grande.png" % n
        b, _ = bbox(tex)
        return {"tex": res + tex, "foot": [(b[0] + b[2]) // 2, b[3] - 2], "pos": pos, "name": "Arbusto%d" % idx}
    raise SystemExit("tipo desconhecido " + kind)


def main():
    out = {}
    for key, items in OBJECTS.items():
        objs = [make(kind, key, x, y, i) for i, (kind, x, y) in enumerate(items)]
        out[REGION_ID[key]] = {"procedural_decor": False, "objects": objs}
    out["x_segredo"] = {"procedural_decor": False, "objects": []}
    json.dump(out, open(sys.argv[1], "w"), indent=1)
    print("objetos:", sum(len(v["objects"]) for v in out.values()))


main()
