## Defect B: the HUD HealthBar must respect any configured max_health (below, equal to and above 9), through
## damage, healing and out-of-range values. One heart = 3 HP; a heart shows its remaining thirds (frame 0..3).
## For a max that is not a multiple of 3 the last heart simply has fewer thirds (e.g. max 5 -> hearts [3, 2]).
## Player start-up (save loading) is covered by the scenarios health_save_max_low / health_save_max_high.
extends GdUnitTestSuite

const BAR_SCENE := "res://gui/healthBar/healthBar.tscn"
const MAXES: Array[int] = [1, 2, 3, 4, 5, 6, 7, 9, 10, 12, 15]

var _bar: HealthBar
var _health: Health


func _make(max_hp: int) -> void:
	_health = auto_free(Health.new())
	_health.max_health = max_hp
	add_child(_health)  # Health._ready() starts at full health
	_bar = auto_free((load(BAR_SCENE) as PackedScene).instantiate()) as HealthBar
	add_child(_bar)
	_bar.health = _health


## Ideal frames for `current` HP: heart i holds thirds [3i, 3i+3) and is clamped to the max.
func _expected(max_hp: int, current: int) -> Array[int]:
	var out: Array[int] = []
	var cur := clampi(current, 0, max_hp)
	for i in ceili(max_hp / 3.0):
		out.append(clampi(cur - i * 3, 0, 3))
	return out


func _frames() -> Array[int]:
	var out: Array[int] = []
	for heart in _bar.get_children():
		out.append(heart.sprite.frame)
	return out


func test_heart_count_matches_max_health() -> void:
	for m in MAXES:
		_make(m)
		(
			assert_int(_bar.get_child_count())
			. override_failure_message(
				"max %d: expected %d hearts, got %d" % [m, ceili(m / 3.0), _bar.get_child_count()]
			)
			. is_equal(ceili(m / 3.0))
		)


func test_full_health_is_displayed_for_every_max() -> void:
	for m in MAXES:
		_make(m)
		assert_array(_frames()).override_failure_message("max %d full" % m).is_equal(_expected(m, m))


func test_damage_step_by_step_matches_expected_hearts() -> void:
	for m in [5, 9, 12]:
		_make(m)
		for current in range(m, -1, -1):
			_bar.update_hearts(current)
			assert_array(_frames()).override_failure_message("max %d, hp %d" % [m, current]).is_equal(
				_expected(m, current)
			)


func test_real_damage_through_health_signal() -> void:
	# decrease_health() emits health_changed, which is what the game uses (not direct update_hearts calls).
	for m in [5, 9, 12]:
		_make(m)
		while _health.current_health > 0:
			_health.decrease_health(1)
			(
				assert_array(_frames())
				. override_failure_message("max %d after damage, hp %d" % [m, _health.current_health])
				. is_equal(_expected(m, _health.current_health))
			)


func test_healing_step_by_step_matches_expected_hearts() -> void:
	for m in [5, 9, 12]:
		_make(m)
		_health.decrease_health(m)  # to 0
		while _health.current_health < m:
			_health.increase_health(1)
			(
				assert_array(_frames())
				. override_failure_message("max %d healed to %d" % [m, _health.current_health])
				. is_equal(_expected(m, _health.current_health))
			)


func test_overkill_damage_does_not_break_the_bar() -> void:
	# decrease_health() lets current_health go below zero (e.g. 2 damage at 1 HP): the bar must stay valid.
	for m in [5, 9, 12]:
		_make(m)
		_health.decrease_health(m - 1)
		_health.decrease_health(3)
		assert_array(_frames()).override_failure_message("max %d overkill" % m).is_equal(_expected(m, 0))


func test_values_out_of_range_are_clamped() -> void:
	_make(9)
	_bar.update_hearts(-4)
	assert_array(_frames()).is_equal([0, 0, 0])
	_bar.update_hearts(40)
	assert_array(_frames()).is_equal([3, 3, 3])


func test_bar_follows_a_new_health_with_another_max() -> void:
	# What the game does when transforming (sausage monster has max 6) and when it comes back.
	_make(9)
	var other: Health = auto_free(Health.new())
	other.max_health = 6
	add_child(other)
	_bar.health = other
	assert_int(_bar.get_child_count()).is_equal(2)
	assert_array(_frames()).is_equal([3, 3])
	_bar.health = _health
	assert_int(_bar.get_child_count()).is_equal(3)
	assert_array(_frames()).is_equal([3, 3, 3])


func test_default_nine_hp_visuals_are_unchanged() -> void:
	# Regression guard for the existing, correct behaviour at max 9: 3 hearts, thirds shown as before.
	_make(9)
	assert_array(_frames()).is_equal([3, 3, 3])
	_health.decrease_health(1)
	assert_array(_frames()).is_equal([3, 3, 2])
	_health.decrease_health(2)
	assert_array(_frames()).is_equal([3, 3, 0])
	_health.decrease_health(4)
	assert_array(_frames()).is_equal([2, 0, 0])
