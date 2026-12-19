class_name IslandActivator
extends RefCounted
## Open world: which islands of a world are alive. The island the player is on plus its neighbours across a bridge (so the
## next one is already running when the player reaches the seam: no hitch at the crossing). Everything else stays drawn but
## frozen (Region.set_active). Hysteresis comes from the stage: the "current" island only changes when the player is
## clearly closer to another one, so the set does not flap at the seam.

## ids of the islands that must be active. `neighbours(id) -> Array` gives the islands linked to `id` by a bridge.
static func active_set(current: String, neighbours: Callable) -> Array[String]:
	var out: Array[String] = []
	if current == "":
		return out
	out.append(current)
	for other: Variant in neighbours.call(current):
		if not out.has(str(other)):
			out.append(str(other))
	return out


## The island that owns the player: stays `current` unless another rectangle is closer by more than `margin` px
## (hysteresis against back-and-forth at the middle of a bridge). `rects`: id -> Rect2.
static func owner_of(p: Vector2, current: String, rects: Dictionary, margin := 24.0) -> String:
	if rects.is_empty():
		return current
	var best := current
	var best_d := INF if current == "" or not rects.has(current) else AtmosphereField.distance_to(rects[current], p)
	var cur_d := best_d
	for id: String in rects:
		var d := AtmosphereField.distance_to(rects[id], p)
		if d < best_d:
			best = id
			best_d = d
	if best != current and cur_d != INF and cur_d - best_d <= margin:
		return current  # not clearly closer: keep the owner
	return best
