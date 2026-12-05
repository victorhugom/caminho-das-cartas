"""TEMPORARY (dev only): before/after boards per environment -> D:/Dev/Gamedev/_tools/omdc-m2/void/"""
import glob, os, colorsys
from PIL import Image, ImageDraw, ImageOps
R = "D:/Dev/Gamedev/_tools/omdc-runs"; OUT = "D:/Dev/Gamedev/_tools/omdc-m2/void"; os.makedirs(OUT, exist_ok=True)
SNAPS = {"lobby": ["door", "combat", "center"], "main": ["key", "door1", "boss", "switch"], "d1": ["exit", "key", "switch"],
         "d2": ["exit", "key", "switch"], "d3": ["exit", "key", "switch"], "d4": ["exit", "key", "switch"]}
NAMES = {"lobby": "Lobby", "main": "Mapa do Vazio + arena do chefe", "d1": "Dungeon 1", "d2": "Dungeon 2", "d3": "Dungeon 3", "d4": "Dungeon 4"}
def load(env, v, s): return Image.open(f"{R}/m2v_{env}_{v}/{v}/snapshots/{s}.png").convert("RGB")
def board(env, gray=False, W=720):
    snaps = SNAPS[env]; H = int(540 * W / 960); pad = 22
    sh = Image.new("RGB", (W * 2 + 6, (H + pad) * len(snaps)), (24, 24, 24)); d = ImageDraw.Draw(sh)
    for i, s in enumerate(snaps):
        for j, (v, lab) in enumerate([("A", "ANTES (original)"), ("D", "DEPOIS (Vazio recolorido)")]):
            im = load(env, v, s).resize((W, H), Image.NEAREST)
            if gray: im = ImageOps.grayscale(im).convert("RGB")
            sh.paste(im, (j * (W + 6), i * (H + pad) + pad)); d.text((j * (W + 6) + 4, i * (H + pad) + 5), f"{NAMES[env]} - {s} - {lab}{' (cinza)' if gray else ''}", fill=(255, 255, 255))
    p = f"{OUT}/{env}_antes_depois{'_cinza' if gray else ''}.png"; sh.save(p); print(p)
for env in SNAPS:
    board(env); board(env, gray=True)
# lobby decision boards
def row(variants, snap_list, name, W=640):
    H = int(540 * W / 960); pad = 22
    sh = Image.new("RGB", (W * len(snap_list) + 6 * (len(snap_list) - 1), (H + pad) * len(variants)), (24, 24, 24)); d = ImageDraw.Draw(sh)
    for r, (v, lab) in enumerate(variants):
        for c, s in enumerate(snap_list):
            sh.paste(load("lobby", v, s).resize((W, H), Image.NEAREST), (c * (W + 6), r * (H + pad) + pad)); d.text((c * (W + 6) + 4, r * (H + pad) + 5), f"{lab} - {s}", fill=(255, 255, 255))
    sh.save(f"{OUT}/{name}"); print(name)
row([("D", "D aprovada (padrao)"), ("GB", "D + fundo azul (proposta)")], ["door", "combat"], "lobby_proposta_fundo_ameixa_azul.png")
row([("D", "D aprovada (padrao)"), ("G", "D + dourado suave (proposta)")], ["center", "combat"], "lobby_proposta_dourado_estatuas.png")
def gold(p):
    im = Image.open(p).convert("RGB"); n = 0; px = im.load(); W, H = im.size
    for y in range(0, H, 1):
        for x in range(0, W, 1):
            h, s, v = colorsys.rgb_to_hsv(*[c / 255 for c in px[x, y]]); h *= 360
            if 38 <= h <= 52 and s > .4 and v > .55: n += 1
    return n
for v in ("D", "G"): print("gold-ish px (lobby center)", v, gold(f"{R}/m2v_lobby_{v}/{v}/snapshots/center.png"))
