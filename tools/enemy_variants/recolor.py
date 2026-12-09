"""DESCONTINUADO (Sprint 09B): os recolors de inimigo gerados por este script (09A) NAO foram aprovados pela direcao de arte.
A arte de Basic/Medium/Advanced vem do pacote OMDC_Enemy_Tiers_V01 (assets/enemies/tiers/..., docs/enemy-variants.md).
NAO rodar para regravar assets/enemies/variants/*: isso restauraria os recolors rejeitados. Mantido so como historico;
os projeteis (eye_projectile_t2/t3) continuam sendo os desta ferramenta.

Recolor controlado dos inimigos basicos (Sprint 09A): troca de paleta 1-para-1 sobre os sprites ORIGINAIS.
Colormap por luminancia no corpo + acentos saturados. Nenhum pixel muda de posicao, alfa ou contorno
(o contorno escuro so esquenta um pouco para nao "sumir" em cenarios vermelhos). Sem geracao de imagem.
Uso:  python -I tools/enemy_variants/recolor.py            (regrava assets/enemies/variants/*.png)
      python -I tools/enemy_variants/recolor.py --check    (so confere que o mapa cobre todas as cores do original)
"""
import sys
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
SRC = ROOT / "assets" / "enemies"
OUT = SRC / "variants"

# COLORMAP (gradient map): as cores de CORPO do original sao ordenadas por luminancia e lidas numa rampa por tier, entao
# a relacao de luz/sombra e igual em todos os tiers e a saturacao e baixa (corpo "terroso"). Os ACENTOS (pupila, brilho,
# detalhe) ficam fora da rampa e sao os pontos de saturacao do inimigo.
BODY_LUMA = {  # cor original -> luminancia (0.2126 R + 0.7152 G + 0.0722 B)
    (16, 13, 53): 17,  # contorno
    (101, 22, 63): 42,  # corpo escuro
    (132, 44, 67): 64,  # sombra quente
    (132, 80, 130): 95,  # corpo medio
    (206, 147, 215): 164,  # luz
}
RAMPS = {  # luminancia -> cor, por tier (contorno sempre escuro e quente: nao some em fundo vermelho)
    2: [(0, (36, 18, 10)), (42, (110, 62, 28)), (95, (190, 120, 50)), (164, (240, 190, 100)), (255, (255, 240, 190))],
    3: [(0, (40, 12, 12)), (42, (122, 36, 28)), (95, (198, 76, 44)), (164, (240, 132, 84)), (255, (255, 214, 170))],
}
ACCENT = {  # cor original -> (tier 2, tier 3): saturacao so aqui
    (176, 38, 62): ((236, 120, 24), (255, 70, 32)),  # detalhe
    (242, 53, 53): ((255, 190, 50), (255, 214, 60)),  # brilho do detalhe / pupila
    (255, 255, 255): ((255, 255, 255), (255, 255, 255)),
    (235, 255, 164): ((255, 238, 160), (255, 246, 196)),  # iris/brilho do olho
    (126, 207, 175): ((255, 214, 120), (255, 230, 150)),
    (237, 215, 62): ((255, 232, 96), (255, 240, 130)),
}


def ramp_color(tier: int, luma: float) -> tuple:
    stops = RAMPS[tier]
    for (l0, c0), (l1, c1) in zip(stops, stops[1:]):
        if luma <= l1:
            t = (luma - l0) / float(l1 - l0)
            return tuple(round(c0[i] + (c1[i] - c0[i]) * t) for i in range(3))
    return stops[-1][1]


BODY = {}
for _color in list(BODY_LUMA) + list(ACCENT):
    if _color in BODY_LUMA:
        BODY[_color] = (ramp_color(2, BODY_LUMA[_color]), ramp_color(3, BODY_LUMA[_color]))
    else:
        BODY[_color] = ACCENT[_color]
PROJECTILE = {
    (236, 255, 168): ((255, 224, 150), (255, 232, 170)),
    (222, 229, 86): ((255, 164, 52), (255, 122, 40)),
    (242, 53, 53): ((222, 72, 20), (236, 40, 32)),
    (176, 38, 62): ((150, 40, 20), (130, 20, 30)),
    (255, 255, 255): ((255, 255, 255), (255, 255, 255)),
}
JOBS = [
    ("enemy1-Sheet.png", "eye", BODY),
    ("melee-Sheet.png", "melee", BODY),
    ("enemy_basic_projectile-Sheet.png", "eye_projectile", PROJECTILE),
]


def recolor(src: Path, table: dict, tier_index: int) -> Image.Image:
    im = Image.open(src).convert("RGBA")
    px = im.load()
    unknown = set()
    for y in range(im.height):
        for x in range(im.width):
            r, g, b, a = px[x, y]
            if a == 0:
                continue
            new = table.get((r, g, b))
            if new is None:
                unknown.add((r, g, b))
                continue
            px[x, y] = (*new[tier_index], a)
    if unknown:
        raise SystemExit("cores sem mapa em %s: %s" % (src.name, sorted(unknown)))
    return im


def main() -> None:
    if "--i-know-this-is-rejected-art" not in sys.argv:
        sys.exit("recolor.py esta descontinuado (arte rejeitada). Veja o cabecalho do arquivo.")
    OUT.mkdir(parents=True, exist_ok=True)
    for file, name, table in JOBS:
        for tier_index, tier in enumerate((2, 3)):
            img = recolor(SRC / file, table, tier_index)
            if "--check" not in sys.argv:
                img.save(OUT / ("%s_t%d.png" % (name, tier)))
            print("ok", name, "tier", tier, img.size)


if __name__ == "__main__":
    main()
