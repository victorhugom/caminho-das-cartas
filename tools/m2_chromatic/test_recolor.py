"""Regression tests for the deterministic recolor tool. Run: python -I -m unittest discover -s tools/m2_chromatic -p "test_*.py"
Skipped when the official palette package is not on this machine."""
import hashlib, json, os, subprocess, sys, tempfile, unittest
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, "..", ".."))
PKG = os.environ.get("OMDC_PALETTE_PACKAGE", r"D:\Dev\Gamedev\_tools\omdc-palette-package\EP01_Vazio_Palette_Package_v1.0")
CFG = json.load(open(os.path.join(HERE, "vazio_lobby_map.json"), encoding="utf-8"))


def sha(p):
    return hashlib.sha256(open(p, "rb").read()).hexdigest()


def run(out):
    r = subprocess.run([sys.executable, "-I", os.path.join(HERE, "recolor.py"), "--out", out, "--package", PKG], capture_output=True, text=True)
    assert r.returncode == 0, r.stdout + r.stderr
    return json.load(open(os.path.join(out, "manifest.json"), encoding="utf-8"))


@unittest.skipUnless(os.path.isdir(PKG), "official palette package not available")
class RecolorTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.t1, cls.t2 = tempfile.TemporaryDirectory(), tempfile.TemporaryDirectory()
        cls.m1, cls.m2 = run(cls.t1.name), run(cls.t2.name)

    def test_deterministic(self):
        for s, files in self.m1["sets"].items():
            for rel, st in files.items():
                self.assertEqual(st["output_sha256"], self.m2["sets"][s][rel]["output_sha256"], rel)

    def test_originals_untouched(self):
        for rel, h in self.m1["originals"].items():
            self.assertEqual(sha(os.path.join(ROOT, rel)), h, rel)

    def test_committed_outputs_match_a_fresh_run(self):
        committed = json.load(open(os.path.join(HERE, "out", "manifest.json"), encoding="utf-8"))
        for s, files in self.m1["sets"].items():
            for rel, st in files.items():
                self.assertEqual(st["output_sha256"], committed["sets"][s][rel]["output_sha256"], f"stale committed output: {rel}")

    def test_size_and_alpha_preserved_and_no_invented_colours(self):
        for rel, spec in CFG["atlases"].items():
            src = Image.open(os.path.join(ROOT, rel)).convert("RGBA")
            dst = Image.open(os.path.join(self.t1.name, "vazio_poc", spec["out"])).convert("RGBA")
            self.assertEqual(src.size, dst.size)
            self.assertEqual(list(src.getchannel("A").getdata()), list(dst.getchannel("A").getdata()))
            rows = CFG["categories"][spec["category"]]["rows"]
            frm = {tuple(int(r["from"][i:i + 2], 16) for i in (1, 3, 5)) for r in rows}
            to = {tuple(int(r["to"][i:i + 2], 16) for i in (1, 3, 5)) for r in rows}
            orig = {p[:3] for p in src.getdata() if p[3] > 0}
            out = {p[:3] for p in dst.getdata() if p[3] > 0}
            self.assertLessEqual(out, (orig - frm) | to, "output contains a colour that is neither original-unmapped nor a declared target")

    def test_installed_production_atlases_are_the_verified_output(self):
        """assets/world/void_c2/ (what Godot imports) must be byte-identical to a fresh run: nobody edited them by hand."""
        for rel, spec in CFG["atlases"].items():
            installed = os.path.join(ROOT, "assets", "world", "void_c2", spec["out"])
            self.assertTrue(os.path.isfile(installed), installed)
            self.assertEqual(sha(installed), self.m1["sets"]["vazio_poc"][rel]["output_sha256"], f"stale installed atlas: {spec['out']}")

    def test_original_atlases_are_never_the_install_target(self):
        for rel in CFG["atlases"]:
            self.assertFalse(rel.startswith("assets/world/void_c2/"))
            self.assertTrue(os.path.isfile(os.path.join(ROOT, rel)))

    def test_poc_alternatives_are_opt_in(self):
        self.assertEqual({s for s in self.m1["sets"]}, {"vazio_poc"})

    def test_only_declared_files_are_written(self):
        written = {f for _, _, fs in os.walk(os.path.join(self.t1.name, "vazio_poc")) for f in fs}
        self.assertEqual(written, {s["out"] for s in CFG["atlases"].values()})

    def test_characters_enemies_and_effects_are_not_in_the_map(self):
        for rel in CFG["atlases"]:
            for banned in ("player", "enemies", "npc", "projectile", "lights", "gui"):
                self.assertNotIn(banned, rel)


if __name__ == "__main__":
    unittest.main()
