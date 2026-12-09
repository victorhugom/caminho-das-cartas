"""Sprint 09A: dessatura os atlas das regioes quentes (04-06) para os inimigos serem os PONTOS de saturacao da cena.
Idempotente: sempre parte dos PNG versionados em HEAD (`git show HEAD:...`), nunca do arquivo ja alterado.
Uso: python -I tools/enemy_variants/desaturate_regions.py [--from-ref HEAD]  (depois: git add assets/world/regions)
"""
import colorsys
import io
import subprocess
import sys
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
SAT = {"04": 0.80, "05": 0.50, "06": 0.42}  # fator de saturacao por regiao (1.0 = igual)
FILES = ["Tilesets.png", "vegetation.png", "propsandbuildings.png"]
REF = sys.argv[sys.argv.index("--from-ref") + 1] if "--from-ref" in sys.argv else "HEAD"


def source(region: str, name: str) -> Image.Image:
    rel = "assets/world/regions/%s/%s" % (region, name)
    data = subprocess.run(["git", "show", "%s:aprendendoGodot/%s" % (REF, rel)], cwd=ROOT.parent, capture_output=True).stdout
    if not data:
        data = subprocess.run(["git", "show", "%s:%s" % (REF, rel)], cwd=ROOT, capture_output=True, check=True).stdout
    return Image.open(io.BytesIO(data)).convert("RGBA")


def main() -> None:
    for region, factor in SAT.items():
        for name in FILES:
            im = source(region, name)
            px = im.load()
            for y in range(im.height):
                for x in range(im.width):
                    r, g, b, a = px[x, y]
                    if a == 0:
                        continue
                    h, s, v = colorsys.rgb_to_hsv(r / 255.0, g / 255.0, b / 255.0)
                    nr, ng, nb = colorsys.hsv_to_rgb(h, s * factor, v)
                    px[x, y] = (round(nr * 255), round(ng * 255), round(nb * 255), a)
            im.save(ROOT / "assets" / "world" / "regions" / region / name)
            print("ok", region, name, factor)


if __name__ == "__main__":
    main()
