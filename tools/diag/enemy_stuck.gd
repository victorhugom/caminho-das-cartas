extends Node
## Diagnostico RC11: inimigos presos em props. Para cada prop BLOQUEANTE da composicao de cada regiao, poe um inimigo de
## um lado e o jogador parado do outro (a reta entre eles cruza o prop) e mede, quadro a quadro: caminho da malha de
## navegacao (cruza o prop?), velocidade pedida x deslocamento real, distancia minima ao jogador e janelas "preso"
## (tentando andar sem sair do lugar). Nao altera nada do jogo. Roda com tools/diag/run_enemy_stuck.ps1.
## Argumentos (apos "--"): out=<json> [enemy=melee_t1] [seconds=6] [regions=a,b] [axes=h,v]

const REGIONS := ["01_despertar", "02_primeiro_contato", "03_descoberta", "04_travessia", "05_corrupcao", "06_encontro", "d_desafio", "s_santuario"]
const GAPS := [70.0, 90.0, 120.0]  # px de cada lado do prop (varios: a posicao exata cai fora da malha em alguns)
const WINDOW := 60  # quadros (1 s)

var args := {}
var rows: Array = []


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=", true, 1)
		if kv.size() == 2:
			args[kv[0]] = kv[1]
	_run.call_deferred()


func _run() -> void:
	await get_tree().create_timer(0.5).timeout
	var holder := Node.new()
	get_tree().root.add_child(holder)
	get_tree().current_scene = holder
	reparent(get_tree().root)
	var enemy_id := StringName(str(args.get("enemy", "melee_t1")))
	var regions: Array = str(args["regions"]).split(",") if args.has("regions") else REGIONS
	var axes: Array = str(args.get("axes", "h,v")).split(",")
	for region_id: String in regions:
		var spec := RegionComposition.data_for(region_id)
		var blocks: Array = []
		for o: Dictionary in spec.get("objects", []):
			if o.has("block"):
				blocks.append(o)
		if blocks.is_empty():
			continue
		Globals.current_run().world.arrival = ""
		get_tree().change_scene_to_file(WorldMap.region(region_id)["scene"])
		for i in 6:
			await get_tree().process_frame
		while get_tree().current_scene == null or not get_tree().current_scene.is_node_ready():
			await get_tree().process_frame
		for i in 40:
			await get_tree().process_frame
		for o: Dictionary in blocks:
			for axis: String in axes:
				for gap: float in (GAPS if not args.has("gaps") else Array(str(args["gaps"]).split(","))
						.map(func(x: String) -> float: return float(x))):
					await _case(region_id, o, axis, enemy_id, gap, blocks)
	var f := FileAccess.open(str(args.get("out", "user://enemy_stuck.json")), FileAccess.WRITE)
	f.store_string(JSON.stringify({"godot": Engine.get_version_info()["string"], "enemy": str(enemy_id), "cases": rows}, "  "))
	f.close()
	var total := rows.size()
	var ran := 0
	var reached := 0
	var through := 0
	var stuck := 0
	for r: Dictionary in rows:
		if r["skipped"] == "":
			ran += 1
			reached += 1 if r["reached"] else 0
			through += 1 if r["path_crosses_block"] else 0
			stuck += 1 if r["stuck_windows"] > 0 else 0
	print("ENEMY_STUCK_DONE cases=%d ran=%d reached=%d path_through_block=%d with_stuck_window=%d" % [total, ran, reached, through, stuck])
	get_tree().quit()


## Why a point is NOT on the mesh (geometry only, independent of the mesh version): no ground, inside a prop body, inside a
## prop's 14 px margin, on a tile/art collider, within the margin of a collider, or other (distance to the mesh).
func _why(scene: Node, map: RID, p: Vector2, blocks: Array) -> String:
	if _on_mesh(map, p):
		return "na_malha"
	var ground := scene.get("ground") as TileMapLayer
	if ground != null and ground.get_cell_source_id(ground.local_to_map(ground.to_local(p))) == -1:
		return "sem_chao"
	for b: Dictionary in blocks:
		var base := Vector2(float(b["pos"][0]), float(b["pos"][1]))
		var half := Vector2(float(b["block"][0]), float(b["block"][1])) * 0.5
		var rect := Rect2(base + Vector2(-half.x, -half.y * 2.0), half * 2.0)
		if rect.has_point(p):
			return "corpo_do_prop:%s" % b.get("name", "?")
		if rect.grow(14.0).has_point(p):
			return "margem_do_prop:%s" % b.get("name", "?")
	var space := (scene as Node2D).get_world_2d().direct_space_state
	var q := PhysicsPointQueryParameters2D.new()
	q.position = p
	q.collision_mask = 6159
	if not space.intersect_point(q, 1).is_empty():
		return "colisor_de_tile_ou_barreira"
	var circle := CircleShape2D.new()
	circle.radius = 14.0
	var sq := PhysicsShapeQueryParameters2D.new()
	sq.shape = circle
	sq.transform = Transform2D(0.0, p)
	sq.collision_mask = 6159
	if not space.intersect_shape(sq, 1).is_empty():
		return "margem_de_colisor"
	return "outro(dist_malha=%.1f)" % NavigationServer2D.map_get_closest_point(map, p).distance_to(p)


## Physical reachability with the REAL body shape (8 px grid, mask 6159 + the diag wall): is there ANY collision-free route
## from start to within 40 px of the goal? Independent of the navigation mesh and of the AI. Returns {found, length}.
func _physical_path(scene: Node, enemy: CharacterBody2D, player: Node2D, start: Vector2, goal: Vector2) -> Dictionary:
	var space := (scene as Node2D).get_world_2d().direct_space_state
	var body := enemy.get_node("HitBox") as CollisionShape2D
	var sq := PhysicsShapeQueryParameters2D.new()
	sq.shape = body.shape
	sq.collision_mask = 6159
	sq.exclude = [enemy.get_rid(), player.get_rid()]
	var step := 8.0
	var box := Rect2(start, Vector2.ZERO).expand(goal).grow(220.0)
	var free := {}
	var queue: Array[Vector2i] = [Vector2i(roundi((start.x - box.position.x) / step), roundi((start.y - box.position.y) / step))]
	var seen := {queue[0]: 0}
	var found := false
	var length := 0.0
	var head := 0
	while head < queue.size():
		var c := queue[head]
		head += 1
		var pos := box.position + Vector2(c) * step
		if pos.distance_to(goal) <= 40.0:
			found = true
			length = float(seen[c]) * step
			break
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)]:
			var n := c + d
			if seen.has(n):
				continue
			var np := box.position + Vector2(n) * step
			if not box.has_point(np):
				continue
			if not free.has(n):
				sq.transform = Transform2D(body.rotation, np + body.position)
				free[n] = space.intersect_shape(sq, 1).is_empty()
			if free[n]:
				seen[n] = seen[c] + 1
				queue.append(n)
	return {"found": found, "length": length}


func _on_mesh(map: RID, p: Vector2) -> bool:
	return NavigationServer2D.map_get_closest_point(map, p).distance_to(p) < 2.0


func _case(region_id: String, o: Dictionary, axis: String, enemy_id: StringName, gap: float, blocks_of_region: Array = []) -> void:
	var scene := get_tree().current_scene
	var player := Globals.player as Node2D
	var base := Vector2(float(o["pos"][0]), float(o["pos"][1]))
	var half := Vector2(float(o["block"][0]), float(o["block"][1])) * 0.5
	var center := base + Vector2(0.0, -half.y)  # o corpo do bloco fica acima do pe
	var offset := Vector2(gap + half.x, 0.0) if axis == "h" else Vector2(0.0, gap + half.y)
	var start := center - offset
	var goal := center + offset
	var lateral := float(args.get("lateral", "0"))  # shooter scenario: the player is NOT aligned with the enemy across the prop
	if lateral != 0.0:
		goal += (Vector2(0.0, 1.0) if axis == "h" else Vector2(1.0, 0.0)) * lateral
	var row := {"region": region_id, "prop": str(o.get("name", "?")), "axis": axis, "gap": gap, "skipped": "", "reached": false,
		"path_crosses_block": false, "spawn_overlap": "", "path_len": 0.0, "min_dist": -1.0, "stuck_windows": 0, "frames": 0, "final_dist": -1.0}
	rows.append(row)
	var map := scene.get_viewport().world_2d.navigation_map
	if not _on_mesh(map, start) or not _on_mesh(map, goal):
		row["skipped"] = "fora da malha"
		row["skip_detail"] = "inicio=%s goal=%s" % [_why(scene, map, start, blocks_of_region), _why(scene, map, goal, blocks_of_region)]
		return
	for e in get_tree().get_nodes_in_group("enemies"):
		(e as Node).free()
	player.global_position = goal
	player.set_physics_process(false)
	var enemy := EnemyCatalog.spawn(enemy_id, scene, start) as CharacterBody2D
	if enemy == null:
		row["skipped"] = "sem inimigo"
		return
	enemy.set("tracking_distance", 600.0)
	if args.get("unstick", "1") == "0":
		enemy.unstick.enabled = false
	if args.get("wall", "0") == "1":
		# obstaculo DINAMICO que a malha nao conhece: parede larga (90 px) a 45 px do inimigo, na reta ate o jogador
		var dir := (goal - start).normalized()
		var wall := StaticBody2D.new()
		wall.collision_layer = 8
		wall.collision_mask = 0
		var ws := CollisionShape2D.new()
		var rect_shape := RectangleShape2D.new()
		rect_shape.size = Vector2(12.0, 90.0) if absf(dir.x) > absf(dir.y) else Vector2(90.0, 12.0)
		ws.shape = rect_shape
		wall.add_child(ws)
		scene.add_child(wall)
		wall.global_position = start + dir * 45.0
		row["wall"] = true
		wall.set_meta(&"diag_wall", true)
	for i in 3:
		await get_tree().physics_frame
	var hit := KinematicCollision2D.new()
	if enemy.test_move(enemy.global_transform, Vector2.ZERO, hit):
		var c := hit.get_collider() as Node
		row["spawn_overlap"] = "%s/%s" % [c.get_parent().name if c != null and c.get_parent() != null else "?", c.name if c != null else "?"]
	if args.get("classify", "0") == "1":
		var phys := _physical_path(scene, enemy, player, start, goal)
		row["phys_path"] = phys["found"]
		row["phys_len"] = phys["length"]
		row["samples"] = []
	var path := NavigationServer2D.map_get_path(map, start, goal, true)
	var rect := Rect2(base + Vector2(-half.x, -half.y * 2.0), half * 2.0)
	for k in path.size() - 1:
		row["path_len"] += path[k].distance_to(path[k + 1])
		for t in 8:
			if rect.grow(1.0).has_point(path[k].lerp(path[k + 1], t / 8.0)):
				row["path_crosses_block"] = true
	if args.has("trace") and str(args["trace"]) == "%s:%s" % [row["prop"], axis]:
		await get_tree().physics_frame
		for dv: Vector2 in [Vector2(3, 0), Vector2(-3, 0), Vector2(0, 3), Vector2(0, -3)]:
			var k := KinematicCollision2D.new()
			if enemy.test_move(enemy.global_transform, dv, k):
				var col := k.get_collider()
				print("CONTACT dir=", dv, " collider=", col, " class=", col.get_class() if col != null else "", " layer=", (col as CollisionObject2D).collision_layer if col is CollisionObject2D else -1, " at=", k.get_position())
	if args.has("trace") and str(args["trace"]) == "%s:%s" % [row["prop"], axis]:
		var g := scene.get("ground") as TileMapLayer
		print("TILESET physics_layers=", g.tile_set.get_physics_layers_count(), " nav_layers=", g.tile_set.get_navigation_layers_count())
		var around := g.local_to_map(g.to_local(enemy.global_position + Vector2(8, 0)))
		for dx in range(-1, 3):
			for dy in range(-2, 2):
				var c := around + Vector2i(dx, dy)
				var d := g.get_cell_tile_data(c)
				var n := d.get_collision_polygons_count(0) if d != null and g.tile_set.get_physics_layers_count() > 0 else -1
				print("TILE ", c, " used=", d != null, " polys=", n, " nav=", d.get_navigation_polygon(0) != null if d != null else false)
	var seconds := float(args.get("seconds", "6"))
	var frames := int(seconds * 60.0)
	var min_dist := 1e9
	var win_start := enemy.global_position
	var win_dist := start.distance_to(goal)
	var was_attacking := false
	var prev_pos := enemy.global_position
	var after_attack_pos := Vector2.ZERO
	var after_attack_f := -1
	for f in frames:
		await get_tree().physics_frame
		if not is_instance_valid(enemy) or enemy.is_queued_for_deletion():
			break
		row["frames"] = f + 1
		var d := enemy.global_position.distance_to(player.global_position)
		if enemy.has_method("is_seeing_player"):  # shooter (eye): success = firing position, not the player's body
			var attacking: bool = enemy.get("is_attacking") == true
			if not row.has("saw") and enemy.is_seeing_player():
				row["saw"] = true
				row["saw_at"] = f
				var ray := enemy.get("player_trace_ray") as RayCast2D
				var shp := enemy.get("player_trace_shape") as ShapeCast2D
				var col: Object = ray.get_collider() if ray != null and ray.is_colliding() else (shp.get_collider(0) if shp != null and shp.is_colliding() else null)
				row["saw_collider"] = (col as Node).name if col is Node else ""
			if attacking and not was_attacking:
				row["attacks"] = int(row.get("attacks", 0)) + 1
			if attacking and enemy.global_position.distance_to(prev_pos) > 1.0:
				row["moved_while_attacking"] = int(row.get("moved_while_attacking", 0)) + 1
			if was_attacking and not attacking:
				after_attack_pos = enemy.global_position
				after_attack_f = f
				if args.get("move_after", "0") == "1" and not row.has("moved_player"):
					row["moved_player"] = f
					row["pos_at_first_attack_end"] = [snappedf(enemy.global_position.x, 0.1), snappedf(enemy.global_position.y, 0.1)]
					player.global_position = start + (start - goal) * 0.8  # fixture: the player walks away (behind the enemy)
					row["travel_before_first_attack"] = snappedf(enemy.global_position.distance_to(start), 0.1)
			if row.has("moved_player") and f == int(row["moved_player"]) + 180:  # 3 s after the player moved away
				row["travel_after_player_moved"] = snappedf(enemy.global_position.distance_to(Vector2(row["pos_at_first_attack_end"][0], row["pos_at_first_attack_end"][1])), 0.1)
				row["attacks_after_player_moved"] = int(row.get("attacks", 0))
			if after_attack_f >= 0 and f - after_attack_f == 90:  # 1.5 s after an attack ended
				if enemy.global_position.distance_to(after_attack_pos) >= 6.0 or attacking or enemy.is_seeing_player():
					row["resumed"] = int(row.get("resumed", 0)) + 1
				else:
					row["not_resumed"] = int(row.get("not_resumed", 0)) + 1
				after_attack_f = -1
			was_attacking = attacking
			prev_pos = enemy.global_position
		if row.has("samples") and f % 30 == 0:
			row["samples"].append([snappedf(enemy.global_position.x, 0.1), snappedf(enemy.global_position.y, 0.1), snappedf(d, 0.1), enemy.unstick.recoveries, enemy.get("is_attacking") == true])
		min_dist = minf(min_dist, d)
		if d <= 40.0:
			row["reached"] = true
			break
		if args.has("trace") and str(args["trace"]) == "%s:%s" % [row["prop"], axis] and f % 30 == 0:
			var agent := enemy.get_node("NavigationAgent2D") as NavigationAgent2D
			print("TRACE f=", f, " pos=", enemy.global_position, " vel=", enemy.velocity, " next=", agent.get_next_path_position(),
				" target=", agent.target_position, " finished=", agent.is_navigation_finished(), " reachable=", agent.is_target_reachable(),
				" anim=", (enemy.get_node("AnimationPlayer") as AnimationPlayer).current_animation, " floor_slide=", enemy.get_slide_collision_count())
		if (f + 1) % WINDOW == 0:
			var moved := enemy.global_position.distance_to(win_start)
			var wanted := float(enemy.get("speed")) * 0.25  # 25 % do que a velocidade pediria em 1 s
			if moved < wanted and d > 36.0 and enemy.get("is_attacking") != true:
				row["stuck_windows"] += 1
			win_start = enemy.global_position
	row["min_dist"] = snappedf(min_dist, 0.1)
	if row.has("samples") and row["samples"].size() >= 5:
		var smp: Array = row["samples"]
		var a: Array = smp[smp.size() - 5]  # 2 s before the end
		var z: Array = smp[smp.size() - 1]
		row["disp_last_2s"] = snappedf(Vector2(a[0], a[1]).distance_to(Vector2(z[0], z[1])), 0.1)
		row["dist_gain_last_2s"] = snappedf(float(a[2]) - float(z[2]), 0.1)
		row["recoveries"] = z[3]
	row["final_dist"] = snappedf(enemy.global_position.distance_to(player.global_position), 0.1) if is_instance_valid(enemy) else -1.0
	row["path_len"] = snappedf(row["path_len"], 0.1)
	if is_instance_valid(enemy) and "unstick" in enemy:
		row["plans"] = enemy.unstick.plans
		row["plan_failures"] = enemy.unstick.plan_failures
		row["recoveries"] = enemy.unstick.recoveries
	if is_instance_valid(enemy):
		enemy.free()
	for n in scene.get_children():
		if n.has_meta(&"diag_wall"):
			n.free()
	print("CASE ", JSON.stringify(row))
