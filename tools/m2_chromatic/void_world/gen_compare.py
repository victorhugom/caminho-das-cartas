"""TEMPORARY (M2 void world, dev only, never in tests/visual): builds comparison scenarios per environment and variant.
usage: gen_compare.py   (writes scenarios/m2v_<env>_<variant>.json)"""
import json, os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "scenarios"); os.makedirs(OUT, exist_ok=True)
D = "Color(0.86, 0.87, 0.97, 1)"
ENVS = {
  "lobby": ("res://levels/lobby.tscn", [("door", (783, 972)), ("combat", (840, 930)), ("center", (974, 650))]),
  "main": ("res://levels/main.tscn", [("key", (941, 434)), ("door1", (1518, 1414)), ("boss", (4710, 2490)), ("switch", (4645, 3385))]),
  "d1": ("res://levels/dungeons/dungeon_1.tscn", [("exit", (1008, 1198)), ("key", (924, 1105)), ("switch", (988, 359))]),
  "d2": ("res://levels/dungeons/dungeon_2.tscn", [("exit", (1073, 1105)), ("key", (1074, 1232)), ("switch", (768, 782))]),
  "d3": ("res://levels/dungeons/dungeon_3.tscn", [("exit", (1200, 1007)), ("key", (1096, 921)), ("switch", (879, 658))]),
  "d4": ("res://levels/dungeons/dungeon_4.tscn", [("exit", (975, 917)), ("key", (790, 779)), ("switch", (1047, 1131))]),
}
def skin_ops(variant):
    """variant: 'A' | 'D' | dict(modulate=..., bg=...) -> ops applied at frame 1"""
    if variant == "A":
        return [{"op": "call", "frame": 1, "node": "VoidChromatic", "method": "set_enabled", "args": ["false"]}]
    ops = []
    if isinstance(variant, dict):
        if variant.get("modulate"):
            ops.append({"op": "set", "frame": 2, "node": "CanvasModulate", "prop": "color", "value": variant["modulate"]})
        if variant.get("bg"):
            ops.append({"op": "call", "frame": 2, "node": "VoidChromatic", "method": "_tint_background", "args": [variant["bg"]]})
            ops.append({"op": "call", "frame": 2, "node": "VoidChromatic", "method": "_refresh_tilemaps", "args": []})
    return ops
def build(env, variant, vname, gray=False):
    scene, pts = ENVS[env]
    ops = skin_ops(variant)
    snaps = []
    if env != "lobby":
        ops.append({"op": "spawn", "frame": 1, "scene": "res://player/player.tscn", "parent": ".", "name": "Player", "pos": "Vector2(%d, %d)" % (pts[0][1][0] - 60, pts[0][1][1] + 40)})
    f = 3
    for i, (nm, (x, y)) in enumerate(pts):
        ops.append({"op": "set", "frame": f, "node": "Player", "prop": "global_position", "value": "Vector2(%d, %d)" % (x - 70, y + 40)})
        ops.append({"op": "spawn", "frame": f, "scene": "res://enemies/enemyEye.tscn", "parent": ".", "name": "Eye%d" % i, "pos": "Vector2(%d, %d)" % (x + 80, y + 40)})
        ops.append({"op": "set", "frame": f, "node": "Eye%d" % i, "prop": "speed", "value": "0"})
        ops.append({"op": "aim", "frame": f + 8, "angle_deg": 0})
        ops.append({"op": "action", "frame": f + 9, "action": "ui_attack", "pressed": True})
        ops.append({"op": "action", "frame": f + 10, "action": "ui_attack", "pressed": False})
        snaps.append({"frame": f + 18, "name": nm})
        f += 28
    if gray:
        pass
    spec = {"name": "m2v_%s_%s" % (env, vname), "description": "void world comparison", "scene": scene, "seed": 4242,
            "window": [960, 540], "fps": 30, "frames": f + 2,
            "user_data": {"max_health": 9, "deck": [{"card": "res://cards/configs/card_config_basic_shoot.tres", "quantity": 20}]},
            "inputs": ops, "snapshots": snaps, "probes": [{"name": "player_pos", "node": "Player", "prop": "global_position"}]}
    json.dump(spec, open(os.path.join(OUT, spec["name"] + ".json"), "w"), indent=1)
if __name__ == "__main__":
    import ast
    variants = json.loads(sys.argv[1]) if len(sys.argv) > 1 else {"A": "A", "D": "D"}
    envs = sys.argv[2].split(",") if len(sys.argv) > 2 else list(ENVS)
    for env in envs:
        for vname, v in variants.items():
            build(env, v, vname)
    print("ok", list(variants), envs)
