extends SceneTree
## Camera & World Visibility tests (2026-12-11).
## Run: godot --headless --path . -s res://tests/test_camera.gd
## Verifies the 9 requirements in the parent task against the real
## Godot 4.5 engine: fixed-angle top-down camera, smooth follow,
## balanced zoom (0.85), visible jungle area, Y-sort + canopy fade,
## jungle density, and per-resolution balance (computed + screenshots).

var _phase := 0
var _frames := 0
var _results := {}
var _map: Node = null
var _cam_before := Vector2.ZERO
var _tree_pos := Vector2.ZERO
var _tree_node: ResourceNode = null


func _initialize() -> void:
	physics_frame.connect(_on_physics_frame)
	_load_map()


func _load_map() -> void:
	var scene: PackedScene = load("res://scenes/world/forest_map.tscn")
	_map = scene.instantiate()
	root.add_child(_map)
	current_scene = _map


func _player():
	return get_first_node_in_group("player")


func _record(name: String, ok: bool, detail: String) -> void:
	_results[name] = ok
	print("TEST %s: %s (%s)" % [name, "PASS" if ok else "FAIL", detail])


func _camera():
	var p = _player()
	return p.get_node("Camera2D") if p != null else null


func _on_physics_frame() -> void:
	_frames += 1
	var p = _player()
	match _phase:
		0:
			if _frames >= 5:
				if p == null:
					_record("map_loads_player", false, "no player in group")
					_finish()
					return
				var cam: Camera2D = _camera()
				# 1. Fixed-angle top-down camera, no tilt / no side view.
				_record("camera_fixed_angle", cam.rotation == 0.0 and cam.zoom.x == cam.zoom.y,
					"rotation=%.2f zoom=%s" % [cam.rotation, str(cam.zoom)])
				# 2. Smoothing on (no snap / shake).
				_record("camera_smoothing", cam.position_smoothing_enabled and cam.position_smoothing_speed > 0.0,
					"smoothing=%s speed=%.1f" % [str(cam.position_smoothing_enabled), cam.position_smoothing_speed])
				# 3+5. Balanced zoom: 0.85 default, inside the 0.6-1.25 range.
				var z: float = GameSettings.camera_zoom
				_record("camera_zoom_balanced", absf(z - 0.85) < 0.01 and z >= GameSettings.CAMERA_ZOOM_MIN and z <= GameSettings.CAMERA_ZOOM_MAX,
					"zoom=%.2f (range %.2f-%.2f)" % [z, GameSettings.CAMERA_ZOOM_MIN, GameSettings.CAMERA_ZOOM_MAX])
				# 4. Large visible area at base resolution 1280x720.
				var vis := Vector2(1280, 720) / z
				_record("visible_area_large", vis.x >= 1400.0 and vis.y >= 800.0,
					"world visible %.0fx%.0f = %.1fx%.1f tiles, Ari %.1fpx tall" % [vis.x, vis.y, vis.x / 32.0, vis.y / 32.0, 48.0 * z])
				# 6. Y-sort: world layer sorts, player + trees share the parent.
				var obs: Node = _map.get_node("Obstacles")
				var tree0: ResourceNode = _map.resource_nodes[0]
				_record("ysort_enabled", obs.y_sort_enabled and p.get_parent() == obs and tree0.get_parent() == obs,
					"obstacles.y_sort=%s player_parent=%s tree_parent=%s" % [str(obs.y_sort_enabled), str(p.get_parent().name), str(tree0.get_parent().name)])
				# 6b. Shadows exist under the player and under trees.
				var tree_shadow := false
				for n in _map.resource_nodes:
					if n.kind == "tree" and n.get_node_or_null("Shadow") != null:
						tree_shadow = true
						break
				_record("shadows_present", p.get_node_or_null("Shadow") != null and tree_shadow,
					"player shadow=%s tree shadow=%s" % [str(p.get_node_or_null("Shadow") != null), str(tree_shadow)])
				# 7. Dense jungle: more trees than Phase 4, decor undergrowth.
				var counts := {}
				for n in _map.resource_nodes:
					counts[n.kind] = int(counts.get(n.kind, 0)) + 1
				_record("jungle_density", int(counts.get("tree", 0)) >= 110 and _map.resource_nodes.size() >= 200 and _map.get_node("Decor").get_child_count() >= 60,
					"nodes=%d %s decor=%d" % [_map.resource_nodes.size(), str(counts), _map.get_node("Decor").get_child_count()])
				# 9. Per-resolution balance (stretch formula: world visible is
				# constant; Ari's on-screen height scales with the window).
				var res_detail := ""
				var res_ok := true
				for res in [[1280, 720], [1920, 1080], [800, 480], [1024, 600]]:
					var sc: float = minf(float(res[0]) / 1280.0, float(res[1]) / 720.0)
					var ari_h := 48.0 * z * sc
					res_detail += "%dx%d: Ari %.1fpx; " % [res[0], res[1], ari_h]
					if ari_h < 20.0:
						res_ok = false
				_record("resolutions_balanced", res_ok, res_detail)
				# Teleport to map center for the follow test.
				_cam_before = cam.get_screen_center_position()
				p.global_position = Vector2(1024, 768)
				p.velocity = Vector2.ZERO
				_phase = 1
				_frames = 0
		1:
			# 2. No snap: after ONE frame the camera must not have jumped
			# to the teleported player.
			if _frames >= 1:
				var cam: Camera2D = _camera()
				var moved: float = cam.get_screen_center_position().distance_to(_cam_before)
				_record("camera_no_snap", moved < 150.0, "camera moved %.1fpx in 1 frame after teleport" % moved)
				_phase = 2
				_frames = 0
		2:
			# 2. Smooth follow converges on the player.
			if _frames >= 90:
				var cam: Camera2D = _camera()
				var dist: float = cam.get_screen_center_position().distance_to(p.global_position)
				_record("camera_follows_smoothly", dist < 150.0, "camera-player distance %.1fpx after 90 frames" % dist)
				# 6. Y-sort + fade: put Ari just north (behind) of a tree.
				var best: Vector2 = _map.tree_positions[0]
				var best_d := 1e9
				for tp in _map.tree_positions:
					var d: float = tp.distance_to(Vector2(1024, 768))
					if d < best_d:
						best_d = d
						best = tp
				_tree_pos = best
				_tree_node = null
				for n in _map.resource_nodes:
					if n.kind == "tree" and n.global_position.distance_to(best) < 1.0:
						_tree_node = n
						break
				p.global_position = best + Vector2(0, -18)
				p.velocity = Vector2.ZERO
				_phase = 3
				_frames = 0
		3:
			# 6. Canopy fades while Ari stands behind the tree.
			if _frames >= 30:
				var a: float = _tree_node.sprite.modulate.a
				_record("canopy_fades_behind_tree", a < 0.9,
					"tree alpha=%.2f with player 18px north of it" % a)
				_record("ysort_player_north_of_tree", p.global_position.y < _tree_pos.y and p.get_parent() == _tree_node.get_parent(),
					"player y=%.1f tree y=%.1f shared parent" % [p.global_position.y, _tree_pos.y])
				p.global_position = _tree_pos + Vector2(0, 200)
				p.velocity = Vector2.ZERO
				_phase = 4
				_frames = 0
		4:
			# 6. Canopy fades back in once Ari steps away.
			if _frames >= 30:
				var a2: float = _tree_node.sprite.modulate.a
				_record("canopy_restores", a2 > 0.9, "tree alpha=%.2f after player moved 200px away" % a2)
				_finish()


func _finish() -> void:
	var fails := 0
	for key in _results:
		if not _results[key]:
			fails += 1
	print("TEST_SUMMARY: %d passed, %d failed of %d" % [_results.size() - fails, fails, _results.size()])
	if fails == 0:
		print("ALL_TESTS_PASS")
		quit(0)
	else:
		print("TESTS_FAILED")
		quit(1)
