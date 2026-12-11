extends SceneTree
## Camera visibility screenshot tool.
## Run under Xvfb: xvfb-run -a godot --path . -s res://tests/screenshot_camera.gd -- --zoom=0.85 --w=1280 --h=720 --mode=center --out=/tmp/cam.png
## Modes: center (player at forest center), north (player just behind/north of a tree), south (player just in front/south of a tree).
## NOTE: player access must happen in physics frames, not _initialize
## (group registration is not visible to get_first_node_in_group yet there).

var _frames := 0
var _zoom := 0.85
var _w := 1280
var _h := 720
var _mode := "center"
var _out := "/tmp/cam.png"
var _wait := 150
var _map: Node = null


func _parse_args() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--zoom="):
			_zoom = float(a.trim_prefix("--zoom="))
		elif a.begins_with("--w="):
			_w = int(a.trim_prefix("--w="))
		elif a.begins_with("--h="):
			_h = int(a.trim_prefix("--h="))
		elif a.begins_with("--mode="):
			_mode = a.trim_prefix("--mode=")
		elif a.begins_with("--out="):
			_out = a.trim_prefix("--out=")


func _initialize() -> void:
	_parse_args()
	GameSettings.camera_zoom = _zoom
	# Window size comes from Godot's --resolution CLI flag (root.size
	# set here is ignored: the window is sized by project settings
	# before _initialize runs). Run e.g.:
	# xvfb-run -a -s "-screen 0 1920x1200x24" godot --resolution 1920x1080 \
	#   --path . -s res://tests/screenshot_camera.gd -- --zoom=0.85 \
	#   --w=1920 --h=1080 --mode=center --out=/tmp/cam.png
	var scene: PackedScene = load("res://scenes/world/forest_map.tscn")
	_map = scene.instantiate()
	root.add_child(_map)
	current_scene = _map
	physics_frame.connect(_on_physics_frame)


func _on_physics_frame() -> void:
	_frames += 1
	if _frames == 5:
		var p = get_first_node_in_group("player")
		if p == null:
			print("ERROR: no player in group at frame 5")
			quit(1)
			return
		if _mode == "center":
			p.global_position = Vector2(1040, 784)
		elif _mode == "north" or _mode == "south":
			var best: Vector2 = _map.tree_positions[0]
			var best_d := 1e9
			for tp in _map.tree_positions:
				var d: float = tp.distance_to(Vector2(1040, 784))
				if d < best_d:
					best_d = d
					best = tp
			if _mode == "north":
				p.global_position = best + Vector2(0, -18)
			else:
				p.global_position = best + Vector2(0, 42)
			print("TREE_AT=%s PLAYER_AT=%s" % [str(best), str(p.global_position)])
		p.velocity = Vector2.ZERO
	if _frames == _wait:
		var p = get_first_node_in_group("player")
		var cam: Camera2D = p.get_node("Camera2D")
		var vis: Vector2 = get_root().get_visible_rect().size
		var world_vis := vis / _zoom
		var scale := minf(float(_w) / 1280.0, float(_h) / 720.0)
		print("RES=%dx%d ZOOM=%.2f LOGICAL_VIEW=%s WORLD_VISIBLE=%.0fx%.0f tiles=%.1fx%.1f ARI_SCREEN_H=%.1fpx CAM_POS=%s PLAYER_POS=%s CAM_ROT=%.2f" % [
			_w, _h, _zoom, str(vis), world_vis.x, world_vis.y,
			world_vis.x / 32.0, world_vis.y / 32.0,
			48.0 * _zoom * scale, str(cam.global_position), str(p.global_position), cam.rotation])
		var img := root.get_texture().get_image()
		img.save_png(_out)
		print("SCREENSHOT_SAVED %s size=%s" % [_out, str(img.get_size())])
		quit(0)
