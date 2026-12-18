extends SceneTree
const PF := preload("res://environment/prop_frames.gd")
## Evidence: writes a strip with the cycle of each single-drawing prop kind (x4 zoom). Run with --script and an out path.
func _init() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	var rows: Array = [
		["res://assets/dungeons/fortaleza/props/tocha.png", PF.Kind.FLAME],
		["res://assets/world/corrupcao_v02/06/flor_grande.png", PF.Kind.PLANT],
		["res://assets/world/corrupcao_v02/01/arvore_folhagem_nova.png", PF.Kind.CROWN],
	]
	var cell := 4
	var sheet := Image.create(1100, 900, false, Image.FORMAT_RGBA8)
	sheet.fill(Color(0.12, 0.13, 0.2))
	var y := 4
	for row: Array in rows:
		var frames: Array[Texture2D] = PF.build(load(row[0]) as Texture2D, Rect2(), row[1])
		var x := 4
		var tallest: int = 0
		for f in frames:
			var img: Image = f.get_image()
			img.resize(img.get_width() * cell, img.get_height() * cell, Image.INTERPOLATE_NEAREST)
			sheet.blend_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), Vector2i(x, y))
			x += img.get_width() + 8
			tallest = maxi(tallest, img.get_height())
		y += tallest + 8
	sheet.save_png(out)
	quit()
