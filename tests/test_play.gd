extends SceneTree
## Headless play-test for LOST WORLD Phase 1.
## Run: godot --headless --path . -s res://tests/test_play.gd
## Drives the real engine: loads the map, moves the player via the
## test hooks, checks collision, camera, joystick, pause and menu flow.
## Prints TEST <name>: PASS/FAIL lines, exits 0 on all-pass, 1 otherwise.

var _phase := 0
var _frames := 0
var _results := {}
var _start_pos := Vector2.ZERO
var _run_dist := 0.0
var _map: Node = null


func _initialize() -> void:
	physics_frame.connect(_on_physics_frame)
	_load_map()


func _load_map() -> void:
	var scene: PackedScene = load("res://scenes/world/forest_map.tscn")
	_map = scene.instantiate()
	root.add_child(_map)
	# Make it the current scene so change_scene_to_file() frees it later
	# (otherwise the old node keeps the name "ForestMap" and the new
	# scene root gets auto-renamed).
	current_scene = _map


func _player():
	return get_first_node_in_group("player")


func _record(name: String, ok: bool, detail: String) -> void:
	_results[name] = ok
	print("TEST %s: %s (%s)" % [name, "PASS" if ok else "FAIL", detail])


func _on_physics_frame() -> void:
	_frames += 1
	var p = _player()
	match _phase:
		0:
			# Let _ready() run and physics settle.
			if _frames >= 5:
				if p == null:
					_record("map_loads_player", false, "no player in group")
					_finish()
					return
				_record("map_loads_player", true, "player at %s" % str(p.global_position))
				_record("map_has_trees", _map.tree_positions.size() >= 50,
					"%d trees, %d rocks" % [_map.tree_positions.size(), _map.rock_positions.size()])
				_record("map_ground_cells", _map.ground.get_used_cells().size() > 2000,
					"%d ground cells" % _map.ground.get_used_cells().size())
				_start_pos = p.global_position
				p.debug_input = Vector2.RIGHT
				_phase = 1
				_frames = 0
		1:
			if _frames >= 36:
				var moved: float = p.global_position.x - _start_pos.x
				_record("move_right", moved > 60.0, "moved +%.1f px in 36 frames" % moved)
				_start_pos = p.global_position
				p.debug_input = Vector2.LEFT
				_phase = 2
				_frames = 0
		2:
			if _frames >= 36:
				var moved: float = _start_pos.x - p.global_position.x
				_record("move_left", moved > 60.0, "moved -%.1f px in 36 frames" % moved)
				_start_pos = p.global_position
				p.debug_input = Vector2.UP
				_phase = 3
				_frames = 0
		3:
			if _frames >= 36:
				var moved: float = _start_pos.y - p.global_position.y
				_record("move_up", moved > 60.0, "moved -%.1f px in 36 frames" % moved)
				_start_pos = p.global_position
				p.debug_input = Vector2.DOWN
				_phase = 4
				_frames = 0
		4:
			if _frames >= 36:
				var moved: float = p.global_position.y - _start_pos.y
				_record("move_down", moved > 60.0, "moved +%.1f px in 36 frames" % moved)
				# Diagonal: 8-direction movement.
				_start_pos = p.global_position
				p.debug_input = Vector2(1, 1).normalized()
				_phase = 5
				_frames = 0
		5:
			if _frames >= 36:
				var dx: float = p.global_position.x - _start_pos.x
				var dy: float = p.global_position.y - _start_pos.y
				_record("move_diagonal", dx > 40.0 and dy > 40.0,
					"moved (%.1f, %.1f) px" % [dx, dy])
				_start_pos = p.global_position
				p.debug_input = Vector2.RIGHT
				p.debug_run = true
				_phase = 6
				_frames = 0
		6:
			if _frames >= 36:
				_run_dist = p.global_position.x - _start_pos.x
				_record("run_faster_than_walk", _run_dist > 120.0,
					"ran +%.1f px in 36 frames (walk was ~84)" % _run_dist)
				p.debug_run = false
				# Tree collision: stand left of a tree, push right into it.
				var tree: Vector2 = _map.tree_positions[0]
				p.global_position = tree + Vector2(-45, 14)
				p.velocity = Vector2.ZERO
				p.debug_input = Vector2.RIGHT
				_phase = 7
				_frames = 0
		7:
			if _frames >= 60:
				var tree: Vector2 = _map.tree_positions[0]
				var blocked: bool = p.global_position.x < tree.x - 15.0
				_record("tree_collision_blocks", blocked,
					"player x=%.1f, tree x=%.1f" % [p.global_position.x, tree.x])
				# Map edge: push left into the west wall.
				p.global_position = Vector2(30, 700)
				p.velocity = Vector2.ZERO
				p.debug_input = Vector2.LEFT
				_phase = 8
				_frames = 0
		8:
			if _frames >= 60:
				var inside: bool = p.global_position.x >= 5.0 and p.global_position.x < 40.0
				_record("map_edge_blocks", inside,
					"player x=%.1f after pushing left 60 frames" % p.global_position.x)
				p.debug_input = Vector2.ZERO
				# Move player to map CENTER for the camera test: at the
				# beach spawn the camera is legitimately clamped by the
				# map edge (limit_bottom), which is not a follow failure.
				p.global_position = Vector2(1024, 768)
				p.velocity = Vector2.ZERO
				_phase = 9
				_frames = 0
		9:
			# Camera follows the player (smoothing, so allow 150px lag).
			# Player was teleported here, so give the smoothed camera
			# 90 frames to catch up before measuring.
			if _frames >= 90:
				var cam: Camera2D = p.get_node("Camera2D")
				var dist: float = cam.get_screen_center_position().distance_to(p.global_position)
				_record("camera_follows_player", dist < 150.0,
					"camera-player distance %.1f px" % dist)
				# Joystick: simulate a full-right drag, HUD must move player.
				var hud = _map.get_node("HUD")
				var joy = hud.get_node("Joystick")
				joy._update_knob(joy.size / 2.0 + Vector2(70, 0))
				_record("joystick_output", joy.output_vector.x > 0.9,
					"output=%s" % str(joy.output_vector))
				_start_pos = p.global_position
				_phase = 10
				_frames = 0
		10:
			if _frames >= 36:
				var moved: float = p.global_position.x - _start_pos.x
				_record("joystick_moves_player", moved > 40.0,
					"moved +%.1f px via joystick" % moved)
				var hud = _map.get_node("HUD")
				hud.get_node("Joystick")._reset()
				# Pause on/off.
				hud._on_pause_pressed()
				var paused_ok: bool = paused and hud.get_node("PausePanel").visible
				hud._on_resume_pressed()
				var resumed_ok: bool = not paused and not hud.get_node("PausePanel").visible
				_record("pause_resume", paused_ok and resumed_ok,
					"paused=%s resumed=%s" % [str(paused_ok), str(resumed_ok)])
				_phase = 11
				_frames = 0
		11:
			# Menu flow: go to menu, press PLAY, land back on the map.
			change_scene_to_file("res://scenes/main/main_menu.tscn")
			_phase = 12
			_frames = 0
		12:
			if _frames >= 10:
				var is_menu: bool = current_scene != null and current_scene.name == "MainMenu"
				_record("menu_loads", is_menu,
					"current scene=%s" % (current_scene.name if current_scene else "none"))
				if is_menu:
					current_scene._on_new_game_pressed()
				_phase = 13
				_frames = 0
		13:
			if _frames >= 10:
				var back_on_map: bool = current_scene != null and current_scene.name == "ForestMap"
				var p2 = _player()
				_record("menu_play_starts_map", back_on_map and p2 != null,
					"current scene=%s" % (current_scene.name if current_scene else "none"))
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
