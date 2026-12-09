"""Recolor controlado dos inimigos basicos (Sprint 09A): troca de paleta 1-para-1 sobre os sprites ORIGINAIS.
Cada cor da paleta original vira uma cor fixa da rampa do tier. Nenhum pixel muda de posicao, alfa ou contorno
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

# cor original -> (tier 2 ambar/laranja, tier 3 incandescente/avermelhado)
BODY = {
    (16, 13, 53): ((42, 16, 22), (36, 8, 14)),  # contorno
    (101, 22, 63): ((120, 54, 18), (96, 12, 16)),  # corpo escuro
    (132, 44, 67): ((158, 66, 24), (140, 20, 20)),  # sombra quente
    (132, 80, 130): ((205, 112, 38), (214, 52, 28)),  # corpo medio
    (206, 147, 215): ((255, 196, 96), (255, 138, 52)),  # luz
    (176, 38, 62): ((226, 82, 26), (255, 96, 30)),  # detalhe
    (242, 53, 53): ((255, 134, 44), (255, 204, 64)),  # brilho do detalhe
    (255, 255, 255): ((255, 255, 255), (255, 255, 255)),  # branco (olhos/dentes)
    (235, 255, 164): ((255, 238, 150), (255, 246, 190)),  # iris/brilho do olho
    (126, 207, 175): ((255, 214, 120), (255, 230, 150)),
    (237, 215, 62): ((255, 232, 96), (255, 240, 130)),
}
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
    OUT.mkdir(parents=True, exist_ok=True)
    for file, name, table in JOBS:
        for tier_index, tier in enumerate((2, 3)):
            img = recolor(SRC / file, table, tier_index)
            if "--check" not in sys.argv:
                img.save(OUT / ("%s_t%d.png" % (name, tier)))
            print("ok", name, "tier", tier, img.size)


if __name__ == "__main__":
    main()
