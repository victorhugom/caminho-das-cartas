class_name FanLayout
extends RefCounted
## Geometry of the card fan of the deck screen (pure, no nodes): for `count` cards in `width` pixels it returns, per
## card, the offset from the fan centre and the tilt. Spacing and tilt adapt: a few cards sit apart with a gentle
## curve, 12 cards overlap partially and fit the same width.

const MAX_TILT := deg_to_rad(16.0)
const TILT_PER_STEP := deg_to_rad(2.2)
## fraction of the card width between two neighbours when there is room (the rest overlaps a little)
const IDEAL_STEP := 0.86
const ARCH := 16.0


## [{x, y, rot}] left to right; x/y are offsets from the fan centre (the card centre), rot in radians.
static func compute(count: int, width: float, card_width: float) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if count <= 0:
		return out
	var step := card_width * IDEAL_STEP
	if count > 1:
		step = minf(step, (width - card_width) / float(count - 1))
	var max_tilt := minf(MAX_TILT, TILT_PER_STEP * float(count - 1))
	var arch := ARCH * minf(1.0, float(count - 1) / 4.0)
	for i in count:
		var t := 0.0 if count == 1 else (float(i) / float(count - 1)) * 2.0 - 1.0
		out.append({"x": (float(i) - float(count - 1) / 2.0) * step, "y": t * t * arch, "rot": t * max_tilt})
	return out


## Total width the fan occupies (centres span + one card)
static func span(count: int, width: float, card_width: float) -> float:
	var cards := compute(count, width, card_width)
	if cards.is_empty():
		return 0.0
	return float(cards[-1]["x"]) - float(cards[0]["x"]) + card_width
