"""Sprint 09D - integra as identidades de dungeon (OMDC_Dungeons_Implementacao_V02) em assets/dungeons/<id>/.

Procedimento do adendo V02, de forma reproduzivel:
  1. gerar.py (V01) roda ANTES, sobre os PNG brutos do projeto, para uma pasta de staging (--gen). Ver o README.
  2. Este script (a) confere os SHA-256 do adendo, (b) mescla SOMENTE os retangulos DGwall (0,256,384,512) e piso
     (416,256,512,352) do atlas gerado sobre o atlas dessaturado aprovado (assets/world/void_c2/Tilesets.png),
     preservando dimensoes, alfa e todo o resto, (c) copia entrada e props, (d) POR ULTIMO substitui a entrada da
     Fortaleza pela V02 (256x288 RGBA) e confere o hash.
Uso:  python -I build_identity_assets.py --pkg <pasta com os 2 zips V01/V02 extraidos> --gen <saida do gerar.py> --project <raiz>
Nunca rode o gerador V01 sobre assets/dungeons sem reaplicar o passo (d): este script ja o faz.
"""

import argparse
import hashlib
import json
import shutil
import zipfile
from pathlib import Path

from PIL import Image

IDS = {"01_castelinho": "castelinho", "02_alcapao": "alcapao", "03_fortaleza": "fortaleza"}
RECTS = {"dgwall": (0, 256, 384, 512), "piso": (416, 256, 512, 352)}
SHA = {
    "OMDC_Dungeons_Identidade_V01.zip": "24300c2db4022a7760584f6e280094118ae72c1ff96fd34a18c2f3d67822e25b",
    "OMDC_Fortaleza_Perspectiva_V02.zip": "646ded72fc125a9932dd84b0c672eb4a7ed9e0d7a6c837b6e931e67d014d319a",
    "fortaleza_entrada_v02": "8d5fc7ad73a96dc4f411c19b98fbb2d5526ad68655550611377e2a401fbc3a4e",
}
KEEP_PROPS = [
    "altar", "ameia", "arco_passagem", "arco_raizes", "caixa", "circulo_ritual", "entulho",
    "estandarte", "estatua", "fissura", "obelisco", "ruina_parede", "tocha", "urna", "velas",
]  # fmt: skip


def sha(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--pkg", type=Path, required=True)
    ap.add_argument("--gen", type=Path, required=True)
    ap.add_argument("--project", type=Path, required=True)
    args = ap.parse_args()
    for name in ("OMDC_Dungeons_Identidade_V01.zip", "OMDC_Fortaleza_Perspectiva_V02.zip"):
        assert sha(args.pkg / name) == SHA[name], f"hash do pacote difere: {name}"
    fort_entry = args.pkg / "fort" / "entrada.png"
    assert fort_entry.exists() and sha(fort_entry) == SHA["fortaleza_entrada_v02"], "entrada V02 com hash errado"
    base = Image.open(args.project / "assets/world/void_c2/Tilesets.png").convert("RGBA")
    assert base.size == (768, 1632)
    out_root = args.project / "assets/dungeons"
    manifest: dict = {"fonte": "OMDC_Dungeons_Implementacao_V02", "sha_pacotes": SHA, "conjuntos": {}}
    for src_id, dst_id in IDS.items():
        gen = Image.open(args.gen / src_id / "Tilesets.png").convert("RGBA")
        assert gen.size == base.size
        merged = base.copy()
        for rect in RECTS.values():
            merged.paste(gen.crop(rect), rect[:2])
        # o alfa do atlas regional tem de continuar identico (mascara de formas), e nada fora dos retangulos muda
        assert merged.getchannel("A").tobytes() == base.getchannel("A").tobytes(), "alfa mudou"
        for rect in RECTS.values():
            assert merged.crop(rect).tobytes() == gen.crop(rect).tobytes()
        mask = Image.new("L", base.size, 255)
        for rect in RECTS.values():
            mask.paste(0, rect)  # 255 = fora dos retangulos: tem de ser pixel a pixel igual ao atlas regional
        assert Image.composite(merged, Image.new("RGBA", base.size), mask).tobytes() == Image.composite(
            base, Image.new("RGBA", base.size), mask
        ).tobytes(), "pixels fora dos retangulos mudaram"
        d = out_root / dst_id
        (d / "props").mkdir(parents=True, exist_ok=True)
        merged.save(d / "Tilesets.png")
        for p in KEEP_PROPS:
            f = args.gen / src_id / "props" / f"{p}.png"
            if f.exists():
                shutil.copyfile(f, d / "props" / f"{p}.png")
        shutil.copyfile(args.gen / src_id / "entrada.png", d / "entrada.png")
        manifest["conjuntos"][dst_id] = {"gerado_de": src_id}
    # passo (d): a entrada V02 da Fortaleza vale sempre por ultimo
    shutil.copyfile(fort_entry, out_root / "fortaleza" / "entrada.png")
    final = out_root / "fortaleza" / "entrada.png"
    assert sha(final) == SHA["fortaleza_entrada_v02"]
    im = Image.open(final)
    assert im.size == (256, 288) and im.mode == "RGBA"
    for dst_id in IDS.values():
        d = out_root / dst_id
        manifest["conjuntos"][dst_id]["sha256"] = {
            "Tilesets.png": sha(d / "Tilesets.png"),
            "entrada.png": sha(d / "entrada.png"),
        }
    (out_root / "manifest.json").write_text(json.dumps(manifest, indent=1, ensure_ascii=False), encoding="utf-8")
    print("ok:", ", ".join(IDS.values()), "| entrada Fortaleza V02 sha", sha(final)[:12])


if __name__ == "__main__":
    main()
