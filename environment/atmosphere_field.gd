class_name AtmosphereField
extends RefCounted
## Open world: the atmosphere is a function of POSITION only (decision D2: no progress, no "purify"). On an island the
## island's profile; on a bridge a blend that follows how far along it the player is. Pure functions, no scene needed.
##
## `rects`: island id -> Rect2 (px). The progress along a bridge needs no bridge geometry: between two islands A and B,
## t = dA / (dA + dB) where dX is the distance to island X's rectangle (0 on the island). It is 0 on A, 1 on B, monotonic and
## continuous across the whole bridge, whatever its shape.

const SMOOTH := true  # smoothstep on t: the colour eases in/out of each island instead of changing linearly from its edge


## Distance from `p` to `rect` (0 inside).
static func distance_to(rect: Rect2, p: Vector2) -> float:
	var dx := maxf(maxf(rect.position.x - p.x, 0.0), p.x - rect.end.x)
	var dy := maxf(maxf(rect.position.y - p.y, 0.0), p.y - rect.end.y)
	return Vector2(dx, dy).length()


## {a: id, b: id, t: float}: the two nearest islands (ordered by id so the pair does not flip) and the blend A->B at `p`.
## Inside an island: a == b and t == 0.
static func sample(p: Vector2, rects: Dictionary) -> Dictionary:
	var ids: Array = rects.keys()
	if ids.is_empty():
		return {"a": "", "b": "", "t": 0.0}
	ids.sort_custom(func(x: Variant, y: Variant) -> bool: return distance_to(rects[x], p) < distance_to(rects[y], p))
	var first: String = ids[0]
	if ids.size() == 1 or distance_to(rects[first], p) <= 0.0:
		return {"a": first, "b": first, "t": 0.0}
	var second: String = ids[1]
	var a := first if first < second else second
	var b := second if a == first else first
	var da := distance_to(rects[a], p)
	var db := distance_to(rects[b], p)
	var t := da / maxf(da + db, 0.001)
	if SMOOTH:
		t = t * t * (3.0 - 2.0 * t)
	return {"a": a, "b": b, "t": t}
