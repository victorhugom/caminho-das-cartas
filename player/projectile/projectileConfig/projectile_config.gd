class_name ProjectileConfig extends Resource

@export var name: String
@export var damage: int = 1
@export var element: Enums.ELEMENTS
@export var target: Enums.CHAR_TYPES
@export var projectileTexture: Texture2D
## V2.2 sheets (Sprint 04): folder with `percurso.png` (loop), `impacto.png` (once) and `conjuracao.png` (muzzle
## flash), each 8 frames of 32x32 at 12 FPS. "" = the old 6x2 sheet in `projectileTexture`.
@export_dir var art_dir := ""

func sheet(name: String) -> Texture2D:
	if art_dir == "":
		return null
	var path := "%s/%s.png" % [art_dir, name]
	return load(path) as Texture2D if ResourceLoader.exists(path) else null
