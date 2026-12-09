"""Sprint 07 / Fase A: mockups da HUD sobre capturas reais do jogo (espaco nativo 1152x648, assets aprovados)."""
import math, os, sys
from PIL import Image, ImageDraw, ImageFont, ImageFilter, ImageEnhance, ImageChops

SP = r"C:\Users\mateo\AppData\Local\Temp\claude\s\769697856714\scratchpad"
PACK = SP + r"\pack"
REPO = r"D:\Dev\Gamedev\O Mistério das Cartas\O Mistério das Cartas (GIT)\aprendendoGodot"
RUNS = r"D:\Dev\Gamedev\_tools\omdc-runs"
OUT = sys.argv[1] if len(sys.argv) > 1 else SP + r"\mock\out"
os.makedirs(OUT, exist_ok=True)
W, H = 1152, 648

# ---- tokens (paleta semantica) -------------------------------------------------
INK = (22, 20, 44)          # fundo de painel
INK_A = (22, 20, 44, 215)
GOLD = (240, 212, 130)      # selecao / titulos
GOLD_D = (150, 120, 60)
PAPER = (235, 232, 250)     # texto
MUTED = (150, 146, 180)
MANA = (96, 150, 255)
MANA_HI = (170, 215, 255)
DANGER = (255, 80, 90)
OK = (130, 235, 190)
LINE = (86, 76, 150)

FONT = REPO + r"\assets\fonts\Minecraft.ttf"
def font(sz): return ImageFont.truetype(FONT, sz)
F8, F16, F24 = font(16), font(16), font(24)  # Minecraft: 16 = tamanho base de leitura no espaco 1152x648

def text(d, xy, s, f=F16, fill=PAPER, outline=(8, 6, 20), anchor="la", width=2):
    x, y = xy
    if outline:
        for dx in range(-width, width + 1):
            for dy in range(-width, width + 1):
                if dx or dy: d.text((x + dx, y + dy), s, font=f, fill=outline, anchor=anchor)
    d.text((x, y), s, font=f, fill=fill, anchor=anchor)

def nearest(im, k): return im.resize((im.width * k, im.height * k), Image.NEAREST)
def load(p): return Image.open(p).convert("RGBA")

BASE = load(PACK + r"\omdc_cartas_tiro_v03\base.png")
FRAMES = {r: load(PACK + rf"\omdc_cartas_tiro_v03\molduras\{r}.png") for r in ("comum", "incomum", "rara", "epica", "lendaria")}
ART = {k: load(PACK + rf"\omdc_cartas_tiro_v03\arte\{k}.png") for k in ("agua", "ar", "basico", "fogo", "terra", "rajada", "pesado")}
ICON = {k: load(PACK + rf"\omdc_atributos_v05_completo\{k}.png") for k in ("mana", "recarga", "dano", "alcance", "area_efeito", "cadencia", "vitalidade")}
SEL = load(PACK + r"\omdc_interacao_v01\selecao.png")
HEART = load(REPO + r"\assets\gui\heart.png")
VERSO = load(PACK.replace("pack", "") + "..\\..\\..\\..\\..\\..\\..\\Dev\\Gamedev\\_tools\\omdc-v22\\OMDC_V22_STAGING\\Arte\\OMDC_Handoff_Mestre_V22\\02_cartas\\verso_ornamental_v04.png") if False else None

def icon(name, px):
    return ICON[name].resize((px, px), Image.BOX)

# ---- cenario real ----------------------------------------------------------------
def scene(snap, erase=True):
    """Captura real 960x540 -> 1152x648, sem a faixa cinza do fundo e com a HUD antiga apagada."""
    im = Image.open(snap).convert("RGB")
    if erase:  # apaga a HUD antiga (espaco 960x540) copiando nevoa vizinha
        def patch(box, src):
            w, h = box[2] - box[0], box[3] - box[1]
            r = im.crop((src[0], src[1], src[0] + w, src[1] + h)).filter(ImageFilter.GaussianBlur(3))
            m = Image.new("L", (w, h), 0)
            ImageDraw.Draw(m).rectangle((10, 10, w - 10, h - 10), fill=255)
            im.paste(r, (box[0], box[1]), m.filter(ImageFilter.GaussianBlur(7)))
        patch((0, 0, 175, 125), (330, 110))
        patch((200, 395, 760, 480), (200, 300))
    top = im.crop((0, 0, 960, 447))
    full = Image.new("RGB", (960, 540))
    full.paste(top, (0, 0))
    full.paste(top.transpose(Image.FLIP_TOP_BOTTOM).crop((0, 0, 960, 93)), (0, 447))
    full = full.resize((W, H), Image.LANCZOS)
    return full.convert("RGBA")

def dim(im, k): return ImageEnhance.Brightness(im).enhance(k)

# ---- componentes ---------------------------------------------------------------
def orb_image(px):
    """Orbe da mana: icone aprovado (mana.png) em `px`."""
    return icon("mana", px)

def mana_row(base, x, y, units, filled, orb=24, gap=4, label=True, new_at=None, denied=False):
    """Linha de orbes: exatamente `units` unidades; `filled` pode ser fracionario (preenchimento radial)."""
    d = ImageDraw.Draw(base)
    on = orb_image(orb)
    off = ImageEnhance.Brightness(ImageEnhance.Color(on).enhance(0.35)).enhance(0.38)
    for i in range(units):
        ox = x + i * (orb + gap)
        frac = max(0.0, min(1.0, filled - i))
        base.alpha_composite(off, (ox, y))
        if frac > 0:
            r = (orb / 2) * math.sqrt(frac)
            m = Image.new("L", (orb, orb), 0)
            ImageDraw.Draw(m).ellipse((orb / 2 - r, orb / 2 - r, orb / 2 + r, orb / 2 + r), fill=255)
            lit = on.copy(); lit.putalpha(ImageChops.multiply(on.getchannel("A"), m))
            base.alpha_composite(lit, (ox, y))
        if new_at is not None and i == new_at:
            for k, a in ((orb // 2 + 6, 90), (orb // 2 + 11, 45)):
                ring = Image.new("RGBA", (orb + 30, orb + 30), (0, 0, 0, 0))
                ImageDraw.Draw(ring).ellipse((orb // 2 + 15 - k, orb // 2 + 15 - k, orb // 2 + 15 + k, orb // 2 + 15 + k), outline=MANA_HI + (a,), width=2)
                base.alpha_composite(ring, (ox - 15, y - 15))
        if denied:
            ring = Image.new("RGBA", (orb, orb), (0, 0, 0, 0))
            ImageDraw.Draw(ring).ellipse((0, 0, orb - 1, orb - 1), outline=DANGER + (255,), width=2)
            base.alpha_composite(ring, (ox, y))
    if label:
        text(d, (x + units * (orb + gap) + 6, y + orb // 2), f"{math.floor(filled + 1e-6)}/{units}", F16, PAPER, anchor="lm")

def hearts(base, x, y, hp, maxhp, critical=False):
    """HP em unidades de 3 por sprite 16x16 (heart.png tem 4 quadros: 0..3), escala 2x."""
    n = math.ceil(maxhp / 3)
    for i in range(n):
        u = max(0, min(3, hp - i * 3))
        fr = HEART.crop((u * 16, 0, u * 16 + 16, 16))
        k = 2
        yy = y + (i // 9) * 34
        xx = x + (i % 9) * 34
        sprite = nearest(fr, k)
        if critical and u > 0:  # pulso: halo vermelho
            glow = Image.new("RGBA", (50, 50), (0, 0, 0, 0))
            ImageDraw.Draw(glow).ellipse((2, 2, 47, 47), fill=DANGER + (70,))
            base.alpha_composite(glow.filter(ImageFilter.GaussianBlur(5)), (xx - 9, yy - 9))
        base.alpha_composite(sprite, (xx, yy))

def vignette(base, a=62):
    v = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    px = v.load()
    for yy in range(0, H, 2):
        for xx in range(0, W, 2):
            dx = abs(xx - W / 2) / (W / 2); dy = abs(yy - H / 2) / (H / 2)
            t = max(0.0, max(dx, dy) - 0.72) / 0.28
            al = int(a * t * t)
            for ax in (0, 1):
                for ay in (0, 1):
                    if xx + ax < W and yy + ay < H: px[xx + ax, yy + ay] = (200, 20, 40, al)
    base.alpha_composite(v)

def pip_x(d, c, r=8, col=PAPER, w=3):
    d.line((c[0] - r, c[1] - r, c[0] + r, c[1] + r), fill=(8, 6, 20), width=w + 2)
    d.line((c[0] - r, c[1] + r, c[0] + r, c[1] - r), fill=(8, 6, 20), width=w + 2)
    d.line((c[0] - r, c[1] - r, c[0] + r, c[1] + r), fill=col, width=w)
    d.line((c[0] - r, c[1] + r, c[0] + r, c[1] - r), fill=col, width=w)

def card(art, name, cost, rarity="comum", state="ok", key=1, cd=None, missing=0, uses=None, selected=False):
    """Carta da mao 88x132 (V03 modular): base + arte 76x76 + moldura de raridade; 100% dinamica (dados de CardDefinition).
    state: ok | cooldown | nomana | exhausted"""
    c = BASE.copy()
    a = ART[art].copy()
    c.alpha_composite(a, (6, 25))
    if state == "cooldown":
        shade = Image.new("RGBA", a.size, (6, 5, 18, 170))
        keep = int(a.height * (cd[1]))  # fracao que ja voltou (de baixo para cima)
        shade.paste((0, 0, 0, 0), (0, a.height - keep, a.width, a.height))
        c.alpha_composite(shade, (6, 25))
        ImageDraw.Draw(c).line((6, 25 + a.height - keep, 81, 25 + a.height - keep), fill=PAPER + (255,), width=2)
    if state == "nomana":
        g = ImageEnhance.Color(a).enhance(0.45)
        c.paste(ImageEnhance.Brightness(g).enhance(0.62), (6, 25), a)
    if state == "exhausted":
        g = ImageEnhance.Brightness(ImageEnhance.Color(a).enhance(0.2)).enhance(0.45)
        c.paste(g, (6, 25), a)
    c.alpha_composite(FRAMES[rarity])
    d = ImageDraw.Draw(c)
    # nome (faixa superior)
    text(d, (44, 14), name, F16, PAPER, anchor="mm", width=1)
    # custo (faixa inferior esquerda): orbe + inteiro; "sem mana" = orbe vazio + numero vermelho + falta N
    ic = icon("mana", 18)
    if state == "nomana":
        ic = ImageEnhance.Brightness(ImageEnhance.Color(ic).enhance(0.25)).enhance(0.55)
    c.alpha_composite(ic, (7, 106))
    text(d, (28, 115), str(cost), F16, DANGER if state == "nomana" else PAPER, anchor="lm", width=1)
    if state == "nomana":
        d.rectangle((6, 105, 40, 126), outline=DANGER + (255,), width=1)
    # direita: usos (so se finitos)
    if uses is not None:
        text(d, (82, 115), f"x{uses}", F16, PAPER, anchor="rm", width=1)
    if state == "cooldown":
        text(d, (44, 63), f"{cd[0]:.1f}s", F24, PAPER, anchor="mm", width=2)
        c.alpha_composite(icon("recarga", 18), (64, 106))
    if state == "exhausted":
        pip_x(d, (44, 63), 16, PAPER, 5)
        text(d, (82, 115), "x0", F16, PAPER, anchor="rm", width=1)
    out = Image.new("RGBA", (88, 150), (0, 0, 0, 0))
    out.alpha_composite(c, (0, 18))
    # etiqueta da tecla (acima)
    od = ImageDraw.Draw(out)
    od.rectangle((38, 0, 50, 14), fill=PAPER + (255,), outline=(8, 6, 20), width=1)
    od.text((44, 7), str(key), font=font(16), fill=(20, 18, 40), anchor="mm")
    if selected:
        out = Image.alpha_composite(out, Image.new("RGBA", out.size, (0, 0, 0, 0)))
        sel = Image.new("RGBA", (96, 150), (0, 0, 0, 0))
        sd = ImageDraw.Draw(sel)
        # cantoneiras douradas (V01): 4 L de 10px nos cantos da moldura
        L = 12
        x0, y0, x1, y1 = 0, 14, 95, 149
        for (cx, cy, sx, sy) in ((x0, y0, 1, 1), (x1, y0, -1, 1), (x0, y1, 1, -1), (x1, y1, -1, -1)):
            sd.line((cx, cy, cx + sx * L, cy), fill=GOLD + (255,), width=3)
            sd.line((cx, cy, cx, cy + sy * L), fill=GOLD + (255,), width=3)
        full = Image.new("RGBA", (96, 150), (0, 0, 0, 0)); full.alpha_composite(out, (4, 0)); full.alpha_composite(sel)
        return full
    return out

def hand(base, cards_spec, y=496, lift=8):
    gap = 14
    n = len(cards_spec)
    total = n * 88 + (n - 1) * gap
    x = (W - total) // 2
    for i, spec in enumerate(cards_spec):
        c = card(**spec)
        sel = spec.get("selected")
        off = 4 if sel else 0
        base.alpha_composite(c, (x + i * (88 + gap) - (4 if sel else 0) + 0, y - (lift if sel else 0)))

def info_badge(base, x, y, owned, cap):
    """Reserva: unico elemento permanente fora da mao; a lista de controles so aparece 60 s / sob demanda."""
    d = ImageDraw.Draw(base)
    d.rectangle((x, y, x + 196, y + 30), fill=INK_A, outline=LINE + (255,))
    text(d, (x + 8, y + 15), "Q", F16, GOLD, anchor="lm", width=1)
    text(d, (x + 28, y + 15), f"Inventário {owned}/{cap}", F16, PAPER, anchor="lm", width=1)

def caption(base, s, sub=None):
    d = ImageDraw.Draw(base)
    d.rectangle((0, 0, W, 0), fill=None)

def save(im, name, scale=1):
    im = im.convert("RGB")
    if scale != 1: im = nearest(im, scale)
    im.save(os.path.join(OUT, name))
    return im

SNAP = RUNS + r"\combat_attack\suite-20261208-233625\snapshots\mid_fight.png"
SNAP2 = RUNS + r"\mana_hud_units\suite-20261208-233625\snapshots\u10_partial.png"
SNAP3 = RUNS + r"\ritual_draw_flow\suite-20261208-233625\snapshots\revealed.png"

def hud_frame(bg, units, filled, hp, spec, owned=8, critical=False, new_at=None, denied=False, orb=24, callouts=None):
    b = scene(bg)
    if critical: vignette(b)
    hearts(b, 28, 22, hp, 27, critical)
    d = ImageDraw.Draw(b)
    mana_row(b, 28, 66, units, filled, orb=orb, new_at=new_at, denied=denied)
    # chave (so se > 0)
    key = load(REPO + r"\assets\gui\heart.png") if False else None
    text(d, (28, 108), "Chave x 0", F16, GOLD, anchor="lm", width=1)
    info_badge(b, W - 216, 20, owned, 12)
    hand(b, spec)
    return b

if __name__ == "__main__":
    pass
