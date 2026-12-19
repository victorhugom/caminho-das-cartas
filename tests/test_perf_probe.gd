## Open-world fase 0: the measurement probe is off by default (costs nothing) and its statistics are right.
extends GdUnitTestSuite


func test_stats_of_known_frames() -> void:
	var times := PackedFloat32Array()
	for i in 100:
		times.append(10.0)
	times[40] = 50.0  # one hitch
	var s := PerfProbe.stats(times)
	assert_int(s["frames"]).is_equal(100)
	assert_float(s["max_ms"]).is_equal(50.0)
	assert_float(s["avg_ms"]).is_equal_approx(10.4, 0.001)
	assert_float(s["p95_ms"]).is_equal(10.0)  # the hitch is the worst 1 %, not the 95th percentile


func test_stats_of_nothing_is_zero_not_an_error() -> void:
	var s := PerfProbe.stats(PackedFloat32Array())
	assert_int(s["frames"]).is_equal(0)
	assert_float(s["max_ms"]).is_equal(0.0)


func test_probe_is_not_attached_without_the_flag() -> void:
	if OS.get_environment(PerfProbe.ENV_FLAG) != "":
		return  # someone is measuring: the flag is on by design
	assert_object(PerfProbe.attach(self)).is_null()


func test_mark_stores_a_snapshot_and_resets_the_window() -> void:
	var probe := PerfProbe.new()
	add_child(probe)
	probe._process(0.016)
	probe._process(0.032)
	var snap := probe.mark("bridge")
	assert_str(snap["label"]).is_equal("bridge")
	assert_int(snap["frames"]).is_equal(2)
	assert_int(probe.snapshot()["frames"]).is_equal(0)
	assert_int(probe.marks.size()).is_equal(1)
	assert_str(probe.report()).contains("bridge:")
	probe.queue_free()
