"""Compoe as capturas do modo de inspecao (world: fundo transparente) no mapa global e gera as comparacoes.

Uso:  python -I tools/world_map/compose_world.py <dir_inspecao> <REFERENCIA.png> <saida_dir> [<ceu.png>]

A composicao e OFFLINE: as nove capturas (cenas reais do Godot, mesma projecao 1:1) sao posicionadas por coordenada
global sobre um fundo cosmico unico. Nenhum pixel da referencia entra na imagem renderizada; a referencia so aparece nas
imagens de comparacao (lado a lado e sobreposicao a 50%), rotuladas.
"""

import json
import os
import sys

from PIL import Image, ImageDraw


def main():
    src, ref_path, out = sys.argv[1], sys.argv[2], sys.argv[3]
    os.makedirs(out, exist_ok=True)
    ref = Image.open(ref_path).convert("RGB")
    W, H = ref.size
    base = Image.open(sys.argv[4]).convert("RGBA") if len(sys.argv) > 4 else Image.new("RGBA", (W, H), (14, 10, 30, 255))
    sky = Image.new("RGBA", (W, H), (14, 10, 30, 255))
    if base.size != (W, H):  # ladrilha o ceu capturado
        for y in range(0, H, base.height):
            for x in range(0, W, base.width):
                sky.paste(base, (x, y))
    else:
        sky = base
    canvas = sky.copy()
    order = ["06_encontro", "05_corrupcao", "04_travessia", "03_descoberta", "02_primeiro_contato", "01_despertar", "d_desafio", "s_santuario", "x_segredo"]
    for rid in order:
        png = os.path.join(src, "region_%s.png" % rid)
        if not os.path.exists(png):
            continue
        meta = json.load(open(os.path.join(src, "region_%s.json" % rid)))
        x, y, _, _ = meta["rect"]
        im = Image.open(png).convert("RGBA")
        canvas.alpha_composite(im, (int(x), int(y)))
        im.save(os.path.join(out, "regiao_%s.png" % rid))
    canvas.convert("RGB").save(os.path.join(out, "mapa_completo_godot.png"))
    # lado a lado (referencia | godot), rotulado
    side = Image.new("RGB", (W * 2 + 20, H + 40), (20, 20, 20))
    side.paste(ref, (0, 40))
    side.paste(canvas.convert("RGB"), (W + 20, 40))
    d = ImageDraw.Draw(side)
    d.text((10, 10), "REFERENCIA.png (apresentacao: titulo e placas fazem parte dela)", fill=(255, 255, 255))
    d.text((W + 30, 10), "Renderizacao das cenas reais do Godot (composicao offline por coordenada global)", fill=(255, 255, 255))
    side.save(os.path.join(out, "lado_a_lado.png"))
    Image.blend(ref, canvas.convert("RGB"), 0.5).save(os.path.join(out, "sobreposicao_50.png"))


main()
