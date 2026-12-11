extends SceneTree
## Renders the forest map with the player fighting a boar next to a wolf
## pack, HUD showing live bars. Saves a PNG.
## Run under Xvfb (not headless): xvfb-run -a godot --path . -s res://tests/screenshot_phase3.gd

var _frames := 0


func _initialize() -> void:
	var scene: PackedScene = load("res://scenes/world/forest_map.tscn")
	var map = scene.instantiate()
	root.add_child(map)
	current_scene = map
	physics_frame.connect(_on_physics_frame)


func _on_physics_frame() -> void:
	_frames += 1
	if _frames == 30:
		var p = get_first_node_in_group("player")
		# Stand in the forest core next to a boar, with a wolf nearby.
		var boar: Enemy = null
		var wolf: Enemy = null
		for e in current_scene.enemies:
			if e.kind == "boar" and boar == null:
				boar = e
			if e.kind == "wolf" and wolf == null:
				wolf = e
		if boar != null:
			p.global_position = boar.global_position + Vector2(-70, 20)
			p.velocity = Vector2.ZERO
		if wolf != null:
			wolf.global_position = p.global_position + Vector2(120, -40)
		# Some gear + food so the hotbar and stats show values.
		p.inventory.add("wood", 7)
		p.inventory.add("berries", 3)
		p.inventory.add("leather", 2)
		p.inventory.add("wood", 4)
		p.crafting.craft("wooden_sword")
		p.survival.hunger = 82
		p.survival.thirst = 64
		p.survival.stamina = 75.0
		p.survival.add_xp(45)
	if _frames == 90:
		var img := root.get_texture().get_image()
		img.save_png("/tmp/lostworld_phase3_shot.png")
		print("SCREENSHOT_SAVED size=%s" % str(img.get_size()))
		quit(0)
