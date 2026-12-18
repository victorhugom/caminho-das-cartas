class_name PropAnimator
extends Node
## Animates the props of the playable world with the frames and timings that already exist (RC12): the plants of the
## regions (4 frames, 5 fps like the lobby's plants) and the flicker of the braziers' light. ONE node per region/level
## drives every registered prop, so a prop is never duplicated (same sprite, same light, same collision as before).
##
## - Only the visual layer moves: the sprite keeps its foot/pivot (every frame is cut with the same local foot), the
##   position, the Y order and the collision of its owner.
## - Pause: this node is pausable, so the inventory/pause screens stop it with the rest of the world.
## - Reduced motion (MenuSettings.ambient_motion_on: a choice of the player, NOT the mobile default): nothing runs; each prop stays on its start frame at its base light energy.
## - Cost: props farther than ACTIVE_RADIUS from the player are skipped (re-evaluated a few times per second); a frame
##   is only written when it changes.

const FPS := 5.0  # the lobby plants' approved speed (bluegrass/blueflower: 5 fps, 4 frames)
const ACTIVE_RADIUS := 900.0
const SCAN_INTERVAL := 0.4
const FLICKER_AMOUNT := 0.14
const FLICKER_SPEED := 7.0

var _sprites: Array[Dictionary] = []  # {node, rects (Array[Rect2]) | frames (int), phase, fps, index, active}
var _lights: Array[Dictionary] = []  # {node, base, phase, active}
var _clock := 0.0
var _scan := 0.0


## `rects`: one region_rect per frame (same local foot in all of them). `phase` in frames: where in the loop it starts.
func add_region_frames(sprite: Sprite2D, rects: Array[Rect2], phase: float, fps := FPS) -> void:
	_sprites.append({"node": sprite, "rects": rects, "phase": phase, "fps": fps, "index": -1, "active": true})
	_show(_sprites[_sprites.size() - 1], int(floorf(phase)) % rects.size())


## A Sprite2D with `hframes` frames.
func add_hframes(sprite: Sprite2D, frame_count: int, phase: float, fps := FPS) -> void:
	_sprites.append({"node": sprite, "frames": frame_count, "phase": phase, "fps": fps, "index": -1, "active": true})
	_show(_sprites[_sprites.size() - 1], int(floorf(phase)) % frame_count)


## A sprite with ONE drawing: `frames` are the textures of PropFrames (cycle of 4, frame 0 = the original look).
func add_textures(sprite: Sprite2D, frames: Array[Texture2D], phase: float, fps: float) -> void:
	if frames.is_empty():
		return
	var entry := {
		"node": sprite, "textures": frames, "phase": phase, "fps": fps, "index": -1, "active": true,
		"rest_texture": sprite.texture, "rest_region": sprite.region_enabled, "rest_rect": sprite.region_rect
	}
	_sprites.append(entry)
	_show(entry, int(floorf(phase)) % frames.size())


func add_flicker(light: PointLight2D, phase: float) -> void:
	_lights.append({"node": light, "base": light.energy, "phase": phase, "active": true})


func animated_count() -> int:
	return _sprites.size() + _lights.size()


func _process(delta: float) -> void:
	if not MenuSettings.ambient_motion_on():
		_rest()
		return
	_clock += delta
	_scan -= delta
	if _scan <= 0.0:
		_scan = SCAN_INTERVAL
		_refresh_activity()
	step()


## One animation step at the current clock (also called by the tests).
func step() -> void:
	for entry in _sprites:
		if not entry["active"] or not is_instance_valid(entry["node"]):
			continue
		var count := _count_of(entry)
		# the epsilon keeps 0.2 s x 5 fps a whole frame despite float rounding
		var position := _clock * float(entry["fps"]) + float(entry["phase"]) + 0.0001
		var index := int(floorf(position)) % count
		if index != int(entry["index"]):
			_show(entry, index)
	for entry in _lights:
		if not entry["active"] or not is_instance_valid(entry["node"]):
			continue
		var t := _clock * FLICKER_SPEED + float(entry["phase"])
		var wobble := 0.6 * sin(t) + 0.3 * sin(t * 2.3 + 1.7) + 0.1 * sin(t * 5.1)
		(entry["node"] as PointLight2D).energy = float(entry["base"]) * (1.0 + FLICKER_AMOUNT * wobble)


func advance(seconds: float) -> void:  # tests: moves the clock without waiting for frames
	_clock += seconds


func _show(entry: Dictionary, index: int) -> void:
	entry["index"] = index
	var node := entry["node"] as Sprite2D
	if entry.has("textures"):
		# the frames are cut from the sprite's own region: the cropped texture replaces texture + region together
		node.region_enabled = false
		node.texture = (entry["textures"] as Array)[index]
	elif entry.has("rects"):
		node.region_rect = (entry["rects"] as Array)[index]
	else:
		node.frame = index


func _count_of(entry: Dictionary) -> int:
	if entry.has("textures"):
		return (entry["textures"] as Array).size()
	return (entry["rects"] as Array).size() if entry.has("rects") else int(entry["frames"])


## Reduced motion: every prop at rest on its own start frame and its base light.
func _rest() -> void:
	for entry in _sprites:
		if is_instance_valid(entry["node"]):
			if entry.has("textures"):
				# reduced motion: the untouched original sprite (texture and region as they were built)
				var sprite := entry["node"] as Sprite2D
				sprite.texture = entry["rest_texture"]
				sprite.region_enabled = entry["rest_region"]
				sprite.region_rect = entry["rest_rect"]
				entry["index"] = -1
				continue
			var count := _count_of(entry)
			var index := int(floorf(float(entry["phase"]))) % count
			if index != int(entry["index"]):
				_show(entry, index)
	for entry in _lights:
		if is_instance_valid(entry["node"]):
			(entry["node"] as PointLight2D).energy = float(entry["base"])


func _refresh_activity() -> void:
	var who := Globals.player as Node2D
	var center := who.global_position if who != null and is_instance_valid(who) else Vector2.ZERO
	var near_all := who == null or not is_instance_valid(who)
	for entry in _sprites:
		var node := entry["node"] as Node2D
		entry["active"] = (
			is_instance_valid(node) and (near_all or node.global_position.distance_to(center) <= ACTIVE_RADIUS)
		)
	for entry in _lights:
		var node := entry["node"] as Node2D
		entry["active"] = (
			is_instance_valid(node) and (near_all or node.global_position.distance_to(center) <= ACTIVE_RADIUS)
		)
