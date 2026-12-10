# gdlint: disable=max-returns
extends SceneTree
## Cria/consulta/edita eventos sonoros (`audio/events/*.tres`) e temas (`audio/themes/*.tres`) pelo
## ResourceSaver (Sprint 11):
## tools/edit-sound.ps1. Modos: --build <spec.json> [--force] | --list | --show <id> | --config <json>
## (lista de {"id","set":{}}).
## Campos editaveis de evento: volume_db pitch_min pitch_max cooldown max_voices priority spatial max_distance bus
## plays_when_paused note variants (lista de res://...) variant_gain_db; de tema: volume_db loop
## loop_offset state_db note.
## Saida: SND_OK / SND_CHANGE / SND_ERROR / SND_LIST / SND_SHOW / SND_WRITE <res://caminho>.

const EVENT_DIR := "res://audio/events/"
const THEME_DIR := "res://audio/themes/"
const EVENT_FIELDS := [
	"volume_db",
	"pitch_min",
	"pitch_max",
	"cooldown",
	"max_voices",
	"priority",
	"spatial",
	"max_distance",
	"bus",
	"plays_when_paused",
	"note",
	"variants",
	"variant_gain_db",
	"source",
]
const THEME_FIELDS := ["volume_db", "loop", "loop_offset", "state_db", "note", "fade_in", "bus", "layers"]


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var code := 0
	if args.has("--build"):
		code = _build(args[args.find("--build") + 1], args.has("--force"))
	elif args.has("--list"):
		code = _list()
	elif args.has("--show"):
		code = _show(args[args.find("--show") + 1])
	elif args.has("--config"):
		code = _apply(args[args.find("--config") + 1])
	else:
		print("SND_ERROR nenhum modo")
		code = 1
	quit(code)


func _load_json(path: String) -> Variant:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return null
	return JSON.parse_string(f.get_as_text())


func _stream(path: String) -> AudioStream:
	return load(path) as AudioStream


func _streams(paths: Array) -> Array[AudioStream]:
	var out: Array[AudioStream] = []
	for p in paths:
		var s := _stream(String(p))
		if s == null:
			print("SND_ERROR arquivo de audio nao importado/inexistente: %s" % p)
		else:
			out.append(s)
	return out


func _save(res: Resource, path: String) -> bool:
	if ResourceSaver.save(res, path) != OK:
		print("SND_ERROR nao gravou %s" % path)
		return false
	print("SND_WRITE ", path)
	return true


func _build(spec_path: String, force: bool) -> int:
	var spec: Variant = _load_json(spec_path)
	if not (spec is Dictionary):
		print("SND_ERROR spec ilegivel: %s" % spec_path)
		return 1
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(EVENT_DIR))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(THEME_DIR))
	var bad := 0
	for e: Dictionary in spec["events"]:
		var path := EVENT_DIR + String(e["id"]) + ".tres"
		if ResourceLoader.exists(path) and not force:
			continue
		var event := SoundEvent.new()
		event.id = StringName(e["id"])
		_set_fields(event, e, EVENT_FIELDS)
		event.variants = _streams(e["variants"])
		if not event.problems().is_empty():
			print("SND_ERROR ", "; ".join(event.problems()))
			bad += 1
			continue
		bad += 0 if _save(event, path) else 1
	for t: Dictionary in spec["themes"]:
		var path := THEME_DIR + String(t["id"]) + ".tres"
		if ResourceLoader.exists(path) and not force:
			continue
		var theme := MusicTheme.new()
		theme.id = StringName(t["id"])
		_set_fields(theme, t, THEME_FIELDS)
		theme.layers = _streams(t["layers"])
		if not theme.problems().is_empty():
			print("SND_ERROR ", "; ".join(theme.problems()))
			bad += 1
			continue
		bad += 0 if _save(theme, path) else 1
	print("SND_OK build" if bad == 0 else "SND_ERROR %d falhas" % bad)
	return 1 if bad else 0


func _set_fields(res: Resource, values: Dictionary, allowed: Array) -> void:
	for key: String in values:
		if key in ["id", "variants", "layers"] or not allowed.has(key):
			continue
		var cur: Variant = res.get(key)
		var v: Variant = values[key]
		if key == "bus":
			v = StringName(v)
		elif key == "variant_gain_db":
			v = PackedFloat32Array(v)
		elif cur is float:
			v = float(v)
		elif cur is int:
			v = int(v)
		res.set(key, v)


func _dump(res: Resource, fields: Array) -> Dictionary:
	var out := {"id": String(res.get("id"))}
	for key: String in fields:
		var v: Variant = res.get(key)
		if v is Array and key in ["variants", "layers"]:
			v = (v as Array).map(func(s: Resource) -> String: return s.resource_path if s != null else "")
		elif v is PackedFloat32Array:
			v = Array(v)
		elif v is StringName:
			v = String(v)
		out[key] = v
	return out


func _list() -> int:
	for id in SoundCatalog.ids():
		var e := SoundCatalog.get_event(id)
		print(
			(
				"SND_LIST %s bus=%s vol=%.1f pitch=%.2f-%.2f cd=%.2f voices=%d prio=%d takes=%d%s"
				% [
					id,
					e.bus,
					e.volume_db,
					e.pitch_min,
					e.pitch_max,
					e.cooldown,
					e.max_voices,
					e.priority,
					e.variants.size(),
					" 2D" if e.spatial else ""
				]
			)
		)
	var dir := DirAccess.open(THEME_DIR)
	if dir != null:
		for f in dir.get_files():
			if f.ends_with(".tres"):
				var t := load(THEME_DIR + f) as MusicTheme
				print(
					(
						"SND_LIST theme:%s bus=%s vol=%.1f loop=%s offset=%.2f layers=%d"
						% [t.id, t.bus, t.volume_db, t.loop, t.loop_offset, t.layers.size()]
					)
				)
	print("SND_LIST problemas=%d" % SoundCatalog.problems().size())
	return 0


func _show(id: String) -> int:
	var e := SoundCatalog.get_event(StringName(id))
	if e != null:
		print("SND_SHOW ", JSON.stringify(_dump(e, EVENT_FIELDS)))
		return 0
	var path := THEME_DIR + id + ".tres"
	if ResourceLoader.exists(path):
		print("SND_SHOW ", JSON.stringify(_dump(load(path), THEME_FIELDS)))
		return 0
	print("SND_ERROR '%s' nao existe" % id)
	return 1


func _apply(spec_path: String) -> int:
	var spec: Variant = _load_json(spec_path)
	if spec is Dictionary:
		spec = [spec]
	if not (spec is Array):
		print("SND_ERROR config ilegivel")
		return 1
	var bad := 0
	for item: Dictionary in spec:
		var id := String(item.get("id", ""))
		var is_theme := ResourceLoader.exists(THEME_DIR + id + ".tres")
		var path := (THEME_DIR if is_theme else EVENT_DIR) + id + ".tres"
		var base := String(item.get("from", id))
		var src_path := (THEME_DIR if is_theme else EVENT_DIR) + base + ".tres"
		if not ResourceLoader.exists(src_path):
			print("SND_ERROR '%s' nao existe" % base)
			bad += 1
			continue
		var res: Resource = load(src_path).duplicate() if base != id else load(path)
		var before := _dump(res, THEME_FIELDS if is_theme else EVENT_FIELDS)
		var sets: Dictionary = item.get("set", {})
		if sets.has("variants") or sets.has("layers"):
			var key := "layers" if is_theme else "variants"
			var list := _streams(sets.get(key, sets.get("variants", [])))
			if is_theme:
				(res as MusicTheme).layers = list
			else:
				(res as SoundEvent).variants = list
		_set_fields(res, sets, THEME_FIELDS if is_theme else EVENT_FIELDS)
		if base != id:
			res.set("id", StringName(id))
			path = EVENT_DIR + id + ".tres"
		var problems: PackedStringArray = (res as MusicTheme).problems() if is_theme else (res as SoundEvent).problems()
		if not problems.is_empty():
			print("SND_ERROR ", "; ".join(problems))
			bad += 1
			continue
		var after := _dump(res, THEME_FIELDS if is_theme else EVENT_FIELDS)
		for key: String in after:
			if str(before.get(key)) != str(after[key]):
				print("SND_CHANGE %s.%s: %s -> %s" % [id, key, before.get(key), after[key]])
		bad += 0 if _save(res, path) else 1
		print("SND_OK ", id)
	return 1 if bad else 0
