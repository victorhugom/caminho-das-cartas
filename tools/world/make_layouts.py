"""Gera world/layouts/*.txt a partir dos dados do Mapa Mestre V02 (envelopes, obstaculos, spawns, portais em coordenadas
LOCAIS = globais - origem) mais os marcadores de gameplay desta sprint. O .txt gerado e a fonte de verdade depois disto:
edite-o a mao para refinar. Uso: python -I tools/world/make_layouts.py   (reescreve TODOS os .txt: so para recomecar)."""
import os, sys

OUT = os.path.join(os.path.dirname(__file__), "..", "..", "world", "layouts")


def island(w, h, cut):
    g = [[" "] * w for _ in range(h)]
    for y in range(h):
        for x in range(w):
            corner = (x < cut or x >= w - cut) and (y < cut or y >= h - cut)
            if not corner:
                g[y][x] = "."
    return g


def put(g, x, y, ch):
    assert g[y][x] != " ", (x, y, ch)
    g[y][x] = ch


def rect(g, x, y, w, h, ch):
    for yy in range(y, y + h):
        for xx in range(x, x + w):
            put(g, xx, yy, ch)


def make(name, w, h, cut, header, obstacles=(), spawns=(), marks=(), triggers=(), trails=()):
    g = island(w, h, cut)
    for (x, y, ow, oh) in obstacles:
        rect(g, x, y, ow, oh, "#")
    for (x, y, ow, oh) in trails:
        rect(g, x, y, ow, oh, ",")
    for (x, y, ow, oh) in triggers:
        rect(g, x, y, ow, oh, "t")
    for (x, y) in spawns:
        put(g, x, y, "s")
    for (x, y, ch) in marks:
        put(g, x, y, ch)
    text = "\n".join(header) + "\n---\n" + "\n".join("".join(r).rstrip() for r in g) + "\n"
    with open(os.path.join(OUT, name + ".txt"), "w", encoding="utf-8", newline="\n") as f:
        f.write(text)


os.makedirs(OUT, exist_ok=True)
S = "scale: 2"
# 01 O Despertar (16x12) - portal de saida a oeste (0,5); chegada do Lobby no sul
make("01_despertar", 16, 12, 2, [S, "portal E 01_to_02", "card C water"],
     obstacles=[(4, 3, 2, 2), (11, 3, 2, 2)], spawns=[(6, 4), (10, 6), (13, 8)],
     marks=[(0, 5, "E"), (6, 10, "J"), (8, 7, "C"), (8, 2, "R")], triggers=[(5, 6, 6, 1)])
# 02 Primeiro Contato (20x15): chegada ao sul (10,14), saida a leste (19,7)
make("02_primeiro_contato", 20, 15, 2, [S, "portal A 02_from_01", "portal E 02_to_03", "card C earth"],
     obstacles=[(5, 4, 3, 3), (13, 8, 3, 3)], spawns=[(3, 3), (17, 3), (3, 11), (17, 11)],
     marks=[(10, 14, "A"), (19, 7, "E"), (10, 12, "J"), (10, 2, "R")], triggers=[(7, 9, 6, 1)])
# 03 A Descoberta (19x17): chegada oeste (0,9), saida oeste (0,3); santuario de cartas ao sul
make("03_descoberta", 19, 17, 2, [S, "portal A 03_from_02", "portal E 03_to_04", "card C water", "card D earth", "card F wind"],
     obstacles=[(7, 5, 5, 4)], spawns=[(3, 3), (16, 3), (5, 11), (16, 10), (9, 3), (9, 11)],
     marks=[(0, 9, "A"), (0, 3, "E"), (2, 8, "J"), (7, 14, "C"), (9, 14, "D"), (11, 14, "F"), (9, 1, "R")],
     triggers=[(4, 12, 11, 1)])
# 04 A Travessia (20x16): chegada sul (10,15); saida 05 a oeste (0,5); D oeste (0,10); S leste (19,6)
make("04_travessia", 20, 16, 2,
     [S, "portal A 04_from_03", "portal E 04_to_05", "portal D 04_to_d", "portal S 04_to_s", "portal F 04_from_d", "portal G 04_from_s"],
     obstacles=[(4, 3, 3, 3), (13, 8, 3, 3)], spawns=[(3, 3), (17, 3), (3, 12), (17, 12), (10, 3), (14, 13)],
     marks=[(10, 15, "A"), (0, 5, "E"), (0, 10, "D"), (19, 6, "S"), (1, 10, "F"), (18, 6, "G"), (10, 13, "J"), (10, 7, "X"), (10, 1, "R")],
     triggers=[(8, 4, 7, 1)], trails=[(10, 8, 1, 6)])
# 05 A Corrupcao (22x18): chegada sul (17,17), saida 06 a leste (21,7)... descanso R no centro
make("05_corrupcao", 22, 18, 2, [S, "portal A 05_from_04", "portal E 05_to_06"],
     obstacles=[(4, 4, 3, 4), (15, 4, 3, 4), (4, 11, 3, 4), (15, 11, 3, 4)],
     spawns=[(3, 3), (19, 3), (3, 15), (20, 12), (2, 9), (20, 9), (11, 2), (11, 16)],
     marks=[(17, 17, "A"), (21, 8, "E"), (17, 15, "J"), (11, 8, "R")], triggers=[(8, 12, 6, 1)])
# 06 O Encontro (24x19): arena ampla sem obstaculos; B = boss, U = purificacao (Sprint 10)
make("06_encontro", 24, 19, 2, [S, "portal A 06_from_05"],
     marks=[(0, 14, "A"), (3, 14, "J"), (12, 7, "B"), (12, 3, "U")])
# D Desafio (13x10)
make("d_desafio", 13, 10, 2, [S, "portal F d_from_04", "portal G d_to_04", "portal X d_to_x", "portal Y d_from_x"],
     obstacles=[(3, 2, 2, 2)], spawns=[(2, 5), (6, 1), (6, 8)],
     marks=[(12, 6, "G"), (12, 5, "F"), (0, 3, "X"), (1, 3, "Y"), (10, 5, "J"), (6, 4, "R")], triggers=[(7, 2, 1, 6)])
# S Santuario (12x11): recuperacao limitada
make("s_santuario", 12, 11, 2, [S, "portal F s_from_04", "portal G s_to_04", "heal H 2"],
     marks=[(0, 6, "G"), (1, 6, "F"), (2, 6, "J"), (7, 4, "H")])
# ? Segredo (4x5): recompensa oculta
make("x_segredo", 4, 5, 1, [S, "portal F x_from_d", "portal G x_to_d", "card C earth"],
     marks=[(3, 2, "G"), (3, 3, "F"), (2, 3, "J"), (1, 2, "C")])
print("ok")
