class_name PropFrames
extends RefCounted
## Frames of the world props that have ONE drawing only (the brazier's flame, flowers, bushes, tree crowns), made at load
## time from the pixels of the project's own sprite (RC12 playtest): no art file is edited or added. Rows move sideways
## by whole pixels (a "lick" of the flame / a breeze on the plant), more the higher they are, and the lowest rows never
## move, so the foot (pivot, collision, Y order) is exactly the original one. The frame 0 of the cycle is the
## untouched sprite (reduced motion shows it).

enum Kind { FLAME, PLANT, CROWN }

const COUNT := 4  # frames of one cycle (the lobby plants use 4 too)

static var _cache := {}


## Textures of one cycle for `texture` (or only its `rect`, when given): [original-looking frame 0, 1, 2, 3].
static func build(texture: Texture2D, rect: Rect2, kind: Kind) -> Array[Texture2D]:
	var key := "%s|%s|%d" % [texture.resource_path, rect, kind]
	if _cache.has(key):
		return _cache[key]
	var out: Array[Texture2D] = []
	var source := texture.get_image()
	if source == null or source.is_empty():
		return out
	if source.is_compressed():
		source.decompress()
	source.convert(Image.FORMAT_RGBA8)
	var area := Rect2i(rect) if rect.size != Vector2.ZERO else Rect2i(Vector2i.ZERO, source.get_size())
	var base := source.get_region(area)
	var height := base.get_height()
	var top_part := _animated_rows(base, kind)
	for k in COUNT:
		if k == 0:
			out.append(ImageTexture.create_from_image(base))
			continue
		out.append(ImageTexture.create_from_image(_shifted(base, top_part, kind, k)))
	_cache[key] = out
	return out


## First row (from the top) that never moves: everything above it is the animated part.
static func _animated_rows(image: Image, kind: Kind) -> int:
	var h := image.get_height()
	match kind:
		Kind.FLAME:
			return _flame_rows(image)
		Kind.CROWN:
			return int(h * 0.5)
		_:
			return int(h * 0.6)


## The flame of a brazier is the part above its bowl: the first row (from the top) after the flame where the sprite
## becomes wider than the flame, which is the bowl's rim. Falls back to 42 % of the height.
static func _flame_rows(image: Image) -> int:
	var h := image.get_height()
	var widest := 0
	var rim := int(h * 0.42)
	for y in h:
		var w := _opaque_width(image, y)
		if w > widest:
			widest = w
		if y > 4 and widest > 0 and w >= int(widest * 1.05) and y > int(h * 0.25):
			rim = y
			break
	return clampi(rim, 4, h - 1)


static func _opaque_width(image: Image, y: int) -> int:
	var first := -1
	var last := -1
	for x in image.get_width():
		if image.get_pixel(x, y).a > 0.1:
			if first < 0:
				first = x
			last = x
	return 0 if first < 0 else last - first + 1


static func _shifted(base: Image, rows: int, kind: Kind, k: int) -> Image:
	var out := Image.create(base.get_width(), base.get_height(), false, Image.FORMAT_RGBA8)
	var w := base.get_width()
	var amplitude := {Kind.FLAME: 2.2, Kind.PLANT: 1.2, Kind.CROWN: 1.0}[kind] as float
	var wave := {Kind.FLAME: 0.55, Kind.PLANT: 0.25, Kind.CROWN: 0.2}[kind] as float
	for y in base.get_height():
		var shift := 0
		if y < rows:
			var weight := 1.0 - float(y) / float(rows)  # 1 at the top, 0 at the first fixed row
			shift = roundi(amplitude * weight * sin(float(k) * PI * 0.5 + float(y) * wave))
		for x in w:
			var from_x := x - shift
			if from_x >= 0 and from_x < w:
				out.set_pixel(x, y, base.get_pixel(from_x, y))
	return out
