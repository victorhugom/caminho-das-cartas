from mock import *

VERSO = load(r"D:\Dev\Gamedev\_tools\omdc-v22\OMDC_V22_STAGING\Arte\OMDC_Handoff_Mestre_V22\02_cartas\verso_ornamental_v04.png")

def panel(im, box, fill=INK_A, outline=LINE):
    d = ImageDraw.Draw(im)
    d.rectangle(box, fill=fill, outline=outline + (255,), width=2)

def tag(im, xy, s, col=GOLD):
    d = ImageDraw.Draw(im)
    text(d, xy, s, F16, col, anchor="lm", width=2)

# ---------------------------------------------------------------- 01 / 02: HUD
spec3 = [dict(art="basico", name="Básico", cost=1, key=1, selected=True),
         dict(art="agua", name="Água", cost=2, key=2, state="cooldown", cd=(0.6, 0.55)),
         dict(art="fogo", name="Fogo", cost=4, key=3, state="nomana")]
b = hud_frame(SNAP, 3, 2.4, 19, spec3)
save(b, "01_hud_3_unidades.png")

spec10 = [dict(art="basico", name="Básico", cost=1, key=1),
          dict(art="terra", name="Terra", cost=3, key=2, selected=True),
          dict(art="ar", name="Vento", cost=5, key=3)]
b = hud_frame(SNAP2, 10, 7.4, 22, spec10, new_at=9)
save(b, "02_hud_10_unidades.png")

# ---------------------------------------------------------------- 03: combate critico + mana insuficiente
specC = [dict(art="basico", name="Básico", cost=1, key=1, selected=True),
         dict(art="terra", name="Terra", cost=3, key=2, state="nomana"),
         dict(art="ar", name="Vento", cost=5, key=3, state="nomana")]
b = hud_frame(SNAP, 4, 1.3, 2, specC, critical=True, denied=True)
d = ImageDraw.Draw(b)
text(d, (28, 150), "[nota] vida crítica: pulso + vinheta", F16, MUTED, anchor="lm", width=2)
text(d, (28, 172), "[nota] mana: orbes piscam em anel", F16, MUTED, anchor="lm", width=2)
save(b, "03_combate_vida_critica_sem_mana.png")

# ---------------------------------------------------------------- 04: folha de estados
sheet = Image.new("RGBA", (W, H), INK + (255,))
d = ImageDraw.Draw(sheet)
text(d, (36, 34), "ESTADOS DA CARTA NA MÃO", F24, GOLD, anchor="lm")
text(d, (36, 62), "Cada estado muda a FORMA (ícone, número ou traço), não só a cor. Tudo vem de CardDefinition + runtime.", F16, MUTED, anchor="lm", outline=None)
states = [
    ("Disponível", dict(art="agua", name="Água", cost=2), "arte intacta,\ncusto branco"),
    ("Selecionada", dict(art="basico", name="Básico", cost=1, selected=True), "sobe 8 px,\ncantoneiras"),
    ("Em recarga", dict(art="agua", name="Água", cost=2, state="cooldown", cd=(0.6, 0.55)), "ampulheta e tempo;\narte revela\nde baixo p/ cima"),
    ("Sem mana", dict(art="fogo", name="Fogo", cost=4, state="nomana"), "orbe vazio + custo\nem caixa vermelha"),
    ("Esgotada", dict(art="terra", name="Terra", cost=3, state="exhausted"), "X, usos x0,\narte cinza"),
]
x = 46
for i, (lab, sp, note) in enumerate(states):
    sp = dict(sp); sp["key"] = i + 1
    c = card(**sp)
    sheet.alpha_composite(nearest(c, 2), (x - (8 if sp.get("selected") else 0), 150 - (16 if sp.get("selected") else 0)))
    text(d, (x + 88, 100), lab, F16, GOLD, anchor="mm")
    for j, ln in enumerate(note.split("\n")):
        text(d, (x + 88, 460 + j * 20), ln, F16, PAPER, anchor="mm", outline=None)
    x += 218
# rodape: feedback de acao negada
text(d, (36, 548), "Ação negada (mana insuficiente): orbes piscam em anel vermelho (0,4 s), a carta treme 3 quadros e o\nnúmero de orbes que FALTAM aparece em  -N  sobre o custo. Sem som novo (reaproveita o existente).", F16, PAPER, anchor="la", outline=None)
text(d, (36, 610), "Raridade = moldura (comum, incomum, rara, épica, lendária); nunca texto extra na mão.", F16, MUTED, anchor="la", outline=None)
save(sheet, "04_estados_da_carta.png")

# ---------------------------------------------------------------- 05: inventario / ritual
bg = dim(scene(SNAP, True), 0.38)
d = ImageDraw.Draw(bg)
vig = Image.new("RGBA", (W, H), (10, 8, 30, 120)); bg.alpha_composite(vig)
# cabecalho
text(d, (W // 2, 44), "TIRAGEM DE TARÔ", F24, GOLD, anchor="mm")
text(d, (W // 2, 74), "Escolha uma carta e o espaço da mão que ela ocupa.", F16, PAPER, anchor="mm", outline=None)
text(d, (W - 48, 44), "Esc  Fechar", F16, MUTED, anchor="rm")
d.line((48, 96, W - 48, 96), fill=GOLD_D + (255,), width=2)
# baralho oculto
bg.alpha_composite(VERSO.resize((88, 132), Image.NEAREST) if VERSO.size != (88, 132) else VERSO, (60, 140))
text(d, (104, 290), "7 cartas", F16, PAPER, anchor="mm")
text(d, (104, 310), "na reserva", F16, MUTED, anchor="mm", outline=None)
# reveladas
text(d, (400, 124), "CARTAS REVELADAS", F16, GOLD, anchor="mm")
reveals = [("terra", "Terra", 3, True), ("ar", "Vento", 5, False), ("agua", "Água", 2, False)]
for i, (art, nm, co, hov) in enumerate(reveals):
    c = card(art=art, name=nm, cost=co, key=i + 1, selected=hov)
    # sem etiqueta de tecla nas reveladas: recorta o topo
    c = c.crop((0, 14, c.width, c.height))
    bg.alpha_composite(c, (260 + i * 112 - (4 if hov else 0), 140 - (6 if hov else 0)))
# seta de arrastar
d.line((304, 296, 304, 338), fill=GOLD + (255,), width=3)
d.polygon([(298, 336), (310, 336), (304, 346)], fill=GOLD + (255,))
text(d, (330, 320), "arraste para um espaço da mão", F16, GOLD, anchor="lm")
# comparacao (tooltip ancorado a carta sob o cursor vs carta do espaço alvo)
px, py = 610, 118
panel(bg, (px, py, px + 340, py + 196))
text(d, (px + 14, py + 20), "Terra  ->  espaço 3", F16, GOLD, anchor="lm", width=1)
rows = [("dano", "Dano", "2,5", "3", "+0,5"), ("mana", "Mana", "4", "3", "-1"), ("recarga", "Recarga", "0,9 s", "1,1 s", "+0,2 s")]
for r, (ic, lab, a, bb, delta) in enumerate(rows):
    yy = py + 54 + r * 38
    bg.alpha_composite(icon(ic, 24), (px + 14, yy - 12))
    text(d, (px + 48, yy), lab, F16, PAPER, anchor="lm", width=1)
    text(d, (px + 110, yy), f"{a}  ->  {bb}", F16, PAPER, anchor="lm", width=1)
    good = (ic == "dano") or (ic == "mana")
    text(d, (px + 326, yy), delta, F16, OK if good else DANGER, anchor="rm", width=1)
text(d, (px + 14, py + 176), "Espigões em linha; o último explode.", F16, MUTED, anchor="lm", outline=None)
# shuffle
bx, by = 976, 134
panel(bg, (bx, by, bx + 140, by + 96))
text(d, (bx + 70, by + 24), "Embaralhar", F16, GOLD, anchor="mm", width=1)
bg.alpha_composite(icon("vitalidade", 24), (bx + 34, by + 44))
text(d, (bx + 68, by + 56), "- 1", F16, PAPER, anchor="lm", width=1)
text(d, (bx + 70, by + 84), "Revela outras 3", F16, MUTED, anchor="mm", outline=None)
# estado invalido (1 de vida)
panel(bg, (bx, by + 118, bx + 140, by + 214), fill=(22, 20, 44, 150), outline=(86, 76, 120))
text(d, (bx + 70, by + 142), "Embaralhar", F16, MUTED, anchor="mm", width=1)
pip_x(d, (bx + 44, by + 168), 7, DANGER, 3)
text(d, (bx + 68, by + 168), "1 vida", F16, DANGER, anchor="lm", width=1)
text(d, (bx + 70, by + 198), "precisa de 2+", F16, MUTED, anchor="mm", outline=None)
# mao
d.line((48, 372, W - 48, 372), fill=GOLD_D + (255,), width=2)
text(d, (48, 396), "MÃO DE COMBATE", F16, GOLD, anchor="lm")
text(d, (48, 420), "3 / 3 espaços", F16, MUTED, anchor="lm", outline=None)
hand_specs = [dict(art="basico", name="Básico", cost=1, key=1), dict(art="agua", name="Água", cost=2, key=2),
              dict(art="fogo", name="Fogo", cost=4, key=3)]
for i, sp in enumerate(hand_specs):
    c = card(**sp)
    xx = 332 + i * 112
    bg.alpha_composite(c, (xx, 420))
    if i == 2:  # alvo valido do arraste: contorno tracejado dourado + "troca"
        for k in range(0, 100, 10):
            d.line((xx - 6 + k, 436, xx - 6 + k + 5, 436), fill=GOLD + (255,), width=3)
            d.line((xx - 6 + k, 570, xx - 6 + k + 5, 570), fill=GOLD + (255,), width=3)
        for k in range(0, 140, 10):
            d.line((xx - 6, 436 + k, xx - 6, 436 + k + 5), fill=GOLD + (255,), width=3)
            d.line((xx + 94, 436 + k, xx + 94, 436 + k + 5), fill=GOLD + (255,), width=3)
        text(d, (xx + 44, 590), "soltar: Fogo volta à reserva", F16, GOLD, anchor="mm", width=1)
text(d, (48, 470), "Soltar sobre um espaço\ntroca a carta; sobre um\nespaço vazio, ocupa.", F16, PAPER, anchor="la", outline=None)
# mana/vida sempre visiveis no ritual (reduzidos)
hearts(bg, 28, 22, 19, 27)
mana_row(bg, 28, 66, 6, 4.2)
save(bg, "05_ritual_inventario.png")

# ---------------------------------------------------------------- 06: antes/depois (recorte real)
old = Image.open(RUNS + r"\ability_mana_cooldown\suite-20261208-233625\snapshots\wind_refused_low_mana.png").convert("RGB")
oc = old.crop((230, 420, 730, 540)).resize((1000, 240), Image.NEAREST)
new = hud_frame(SNAP, 3, 2.4, 19, spec3).convert("RGB")
nc = new.crop((330, 470, 830, 648)).resize((1000, 356), Image.NEAREST)
ab = Image.new("RGB", (1048, 24 + 240 + 24 + 356 + 24), INK)
dd = ImageDraw.Draw(ab)
dd.text((24, 4), "AGORA (captura real, Sprint 05)", font=F16, fill=GOLD)
ab.paste(oc, (24, 28))
dd.text((24, 24 + 240 + 28 - 20), "PROPOSTA (mesmo estado, 2x nearest)", font=F16, fill=GOLD)
ab.paste(nc, (24, 24 + 240 + 28 + 8))
ab.save(OUT + r"\06_antes_depois.png")

# ---------------------------------------------------------------- 07: design system
ds = Image.new("RGBA", (W, H), INK + (255,))
d = ImageDraw.Draw(ds)
text(d, (36, 34), "DESIGN SYSTEM COMPACTO  -  1 Theme + 1 script de tokens (ui_tokens.gd)", F24, GOLD, anchor="lm")
# paleta
text(d, (36, 84), "PALETA SEMÂNTICA", F16, GOLD, anchor="lm")
pal = [("ink", INK), ("line", LINE), ("paper", PAPER), ("muted", MUTED), ("gold", GOLD), ("mana", MANA), ("ok", OK), ("danger", DANGER)]
for i, (n, c) in enumerate(pal):
    xx = 36 + i * 134
    d.rectangle((xx, 104, xx + 118, 144), fill=c, outline=(255, 255, 255), width=1)
    text(d, (xx, 160), n, F16, PAPER, anchor="lm", outline=None)
    text(d, (xx, 180), "#%02X%02X%02X" % c, F16, MUTED, anchor="lm", outline=None)
text(d, (36, 206), "gold = seleção | mana = recurso | ok = melhoria | danger = falta/perigo | cor nunca é o único sinal", F16, MUTED, anchor="lm", outline=None)
# tipografia
text(d, (36, 250), "TIPOGRAFIA  -  Minecraft.ttf (já no projeto)", F16, GOLD, anchor="lm")
for i, (lab, sz) in enumerate([("Título 24", 24), ("Corpo 16 - legível a 1152×648", 16), ("Micro 8 - não usar em combate", 8)]):
    text(d, (36, 282 + i * 30), lab, font(max(sz, 8)) if sz != 8 else font(8), PAPER, anchor="lm", outline=None)
# escala / espacamento
text(d, (620, 250), "ESCALA E ESPAÇAMENTO (grade de 4 px)", F16, GOLD, anchor="lm")
for i, s in enumerate([4, 8, 12, 16, 24]):
    d.rectangle((620 + i * 70, 272, 620 + i * 70 + s, 272 + s), fill=GOLD)
    text(d, (620 + i * 70, 306), str(s), F16, MUTED, anchor="lm", outline=None)
text(d, (620, 330), "carta 88x132 | orbe 24 | borda 2", F16, PAPER, anchor="lm", outline=None)
# bordas / estados
text(d, (36, 372), "BORDAS E ESTADOS", F16, GOLD, anchor="lm")
for i, (lab, col, w, dash) in enumerate([("repouso", LINE, 2, False), ("foco", PAPER, 2, False), ("seleção", GOLD, 3, False), ("alvo", GOLD, 2, True), ("negado", DANGER, 2, False)]):
    xx = 36 + i * 118
    if dash:
        for k in range(0, 100, 12): d.line((xx + k, 396, xx + k + 6, 396), fill=col, width=w); d.line((xx + k, 436, xx + k + 6, 436), fill=col, width=w)
        for k in range(0, 40, 12): d.line((xx, 396 + k, xx, 396 + k + 6), fill=col, width=w); d.line((xx + 100, 396 + k, xx + 100, 396 + k + 6), fill=col, width=w)
    else:
        d.rectangle((xx, 396, xx + 100, 436), outline=col, width=w)
    text(d, (xx + 50, 416), lab, F16, PAPER, anchor="mm", outline=None)
# icones
text(d, (36, 470), "ICONOGRAFIA (atlas de atributos aprovado)", F16, GOLD, anchor="lm")
for i, n in enumerate(["mana", "vitalidade", "dano", "recarga", "alcance", "area_efeito", "cadencia"]):
    ds.alpha_composite(icon(n, 32), (36 + i * 84, 490))
    text(d, (52 + i * 84, 538), {"vitalidade":"vida","area_efeito":"area","cadencia":"cadenc."}.get(n,n), F16, MUTED, anchor="mm", outline=None)
# microanimacoes
text(d, (620, 372), "MICROANIMAÇÕES (80-450 ms)", F16, GOLD, anchor="lm")
for i, ln in enumerate(["nova unidade de mana: anel expande 450 ms", "recarga voltou: pulso de moldura 150 ms", "ação negada: tremor 3 quadros + anel vermelho",
                        "vida crítica: pulso lento 1,2 s + vinheta 12%", "carta selecionada: sobe 8 px em 100 ms", "abrir ritual: cartas entram em 80 ms de intervalo"]):
    text(d, (620, 400 + i * 24), "- " + ln, F16, PAPER, anchor="lm", outline=None)
text(d, (36, 590), "Reuso: CardView (carta), ManaOrbs, HeartRow, Tooltip e StatRow servem HUD, ritual, deck e coleção.", F16, GOLD, anchor="lm", outline=None)
save(ds, "07_design_system.png")

print("ok")
