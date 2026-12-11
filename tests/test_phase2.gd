extends SceneTree
## Headless play-test for LOST WORLD Phase 2: gathering, inventory,
## crafting, tools, plus the opening-sequence menu/HUD additions.
## Run: godot --headless --path . -s res://tests/test_phase2.gd
## Prints TEST <name>: PASS/FAIL lines, exits 0 on all-pass, 1 otherwise.
## Phase 1 regression stays in tests/test_play.gd (17 tests) — run both.

var _phase := 0
var _frames := 0
var _results := {}
var _map: Node = null
var _depleted_tree: ResourceNode = null
var _pickup_item := ""
var _pickup_before := 0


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


func _hud():
	return _map.get_node("HUD")


func _record(name: String, ok: bool, detail: String) -> void:
	_results[name] = ok
	print("TEST %s: %s (%s)" % [name, "PASS" if ok else "FAIL", detail])


## First active node of this kind that has never been hit (deterministic
## for the tool-speed / respawn tests).
func _find_fresh_node(kind: String) -> ResourceNode:
	for n in _map.resource_nodes:
		if n.kind == kind and n.active and n.hits_done == 0:
			return n
	return null


## Stand 22px from the node (was 40px): the map guarantees at least
## 2 cells (64px) between any two nodes, so at 22px the intended node
## is provably the nearest one for try_interact. At 40px the denser
## Camera-update jungle (120 trees, 40 grass) put a grass node closer
## than the target tree and gather_wood gathered fiber instead.
func _teleport_near(node: ResourceNode) -> void:
	var p = _player()
	p.global_position = node.global_position + Vector2(-20, 10)
	p.velocity = Vector2.ZERO
	p.debug_input = Vector2.ZERO


func _on_physics_frame() -> void:
	_frames += 1
	var p = _player()
	match _phase:
		0:
			if _frames >= 5:
				var counts := {}
				for n in _map.resource_nodes:
					counts[n.kind] = int(counts.get(n.kind, 0)) + 1
				var ok: bool = _map.resource_nodes.size() >= 100 \
					and int(counts.get("tree", 0)) >= 50 \
					and int(counts.get("rock", 0)) >= 20 \
					and int(counts.get("bush", 0)) >= 10 \
					and int(counts.get("mushroom", 0)) >= 8 \
					and int(counts.get("grass", 0)) >= 15
				_record("nodes_spawned", ok, "nodes=%d %s" % [_map.resource_nodes.size(), str(counts)])
				_record("inventory_starts_empty", p.inventory.total_count() == 0,
					"total=%d" % p.inventory.total_count())
				_record("crafting_recipes_loaded", p.crafting.recipes.size() == 8,
					"%d recipes (5 Phase 2 + 2 Phase 3 weapons + 1 Phase 4 potion)" % p.crafting.recipes.size())
				var tree := _find_fresh_node("tree")
				_teleport_near(tree)
				_phase = 1
				_frames = 0
		1:
			if _frames >= 5:
				var hit: bool = p.try_interact()
				_record("gather_wood", hit and p.inventory.count("wood") == 1 and p.gathered_count("wood") == 1,
					"hit=%s wood=%d" % [str(hit), p.inventory.count("wood")])
				var rock := _find_fresh_node("rock")
				_teleport_near(rock)
				_phase = 2
				_frames = 0
		2:
			if _frames >= 5:
				# Direct hit on the fresh rock: tests the node's stone
				# yield deterministically. Nearest-node selection is
				# already covered by gather_wood (try_interact) in phase 1.
				var rock2 := _find_fresh_node("rock")
				_teleport_near(rock2)
				rock2.hit(p)
				_record("gather_stone", p.inventory.count("stone") == 1,
					"stone=%d" % p.inventory.count("stone"))
				var bush := _find_fresh_node("bush")
				_teleport_near(bush)
				_phase = 3
				_frames = 0
		3:
			if _frames >= 5:
				var bush2 := _find_fresh_node("bush")
				bush2.hit(p)
				bush2.hit(p)
				_record("gather_berries_bush_2_hits", p.inventory.count("berries") == 2,
					"berries=%d (bush needs 2 hits)" % p.inventory.count("berries"))
				var grass := _find_fresh_node("grass")
				_teleport_near(grass)
				_phase = 4
				_frames = 0
		4:
			if _frames >= 5:
				var grass2 := _find_fresh_node("grass")
				grass2.hit(p)
				_record("gather_fiber_grass_1_hit", p.inventory.count("fiber") == 1,
					"fiber=%d (grass needs 1 hit)" % p.inventory.count("fiber"))
				# Stacking: cap at max_stack 99, remove works.
				p.inventory.add("wood", 150)
				var capped: bool = p.inventory.count("wood") == 99
				p.inventory.remove("wood", 5)
				var after_remove: int = p.inventory.count("wood")
				_record("inventory_stacking_cap_99", capped and after_remove == 94,
					"after +150 wood=%d (cap 99), after -5 wood=%d" % [99 if capped else -1, after_remove])
				_record("inventory_unknown_item_rejected", p.inventory.add("no_such_item", 1) == 0,
					"add(unknown) returned 0")
				_phase = 5
				_frames = 0
		5:
			if _frames >= 3:
				# Craft Wooden Hatchet with EXACT ingredients.
				p.inventory.clear()
				p.inventory.add("wood", 3)
				p.inventory.add("fiber", 1)
				var ok: bool = p.crafting.craft("wooden_hatchet")
				var consumed: bool = p.inventory.count("wood") == 0 and p.inventory.count("fiber") == 0
				var got: bool = p.inventory.count("wooden_hatchet") == 1
				var equipped: bool = p.inventory.equipped_tool_id == "wooden_hatchet"
				var atk: int = p.inventory.get_def("wooden_hatchet").attack
				_record("craft_wooden_hatchet_exact", ok and consumed and got and equipped and atk == 10,
					"ok=%s wood=0 fiber=0 hatchet=1 equipped=%s attack=%d" % [str(ok), str(equipped), atk])
				_phase = 6
				_frames = 0
		6:
			if _frames >= 3:
				# Craft FAILS gracefully with missing ingredients.
				p.inventory.clear()
				var before: int = p.inventory.total_count()
				var ok: bool = p.crafting.craft("stone_hatchet")
				var no_item: bool = p.inventory.count("stone_hatchet") == 0
				var untouched: bool = p.inventory.total_count() == before
				var unknown_ok: bool = not p.crafting.craft("no_such_recipe")
				_record("craft_fails_gracefully_missing", (not ok) and no_item and untouched and unknown_ok,
					"craft(empty)=%s hatchet=%d total=%d unknown_recipe_ok=%s" % [str(ok), p.inventory.count("stone_hatchet"), p.inventory.total_count(), str(unknown_ok)])
				# Craft pickaxe + torch with exact ingredients.
				p.inventory.add("wood", 3)
				p.inventory.add("stone", 2)
				var pick_ok: bool = p.crafting.craft("wooden_pickaxe")
				p.inventory.add("wood", 1)
				p.inventory.add("fiber", 1)
				var torch_ok: bool = p.crafting.craft("torch")
				_record("craft_pickaxe_and_torch", pick_ok and torch_ok and p.inventory.count("wooden_pickaxe") == 1 and p.inventory.count("torch") == 1,
					"pickaxe=%s torch=%s" % [str(pick_ok), str(torch_ok)])
				_phase = 7
				_frames = 0
		7:
			if _frames >= 3:
				# Hatchet: fresh tree in 2 hits instead of 3 (direct hits
				# on a tracked node — deterministic, no nearest-node race).
				# Phase 6 cleared the inventory, so re-craft the hatchet
				# first — equip() alone fails when the tool is not owned.
				p.inventory.add("wood", 3)
				p.inventory.add("fiber", 1)
				p.crafting.craft("wooden_hatchet")
				p.inventory.equip("wooden_hatchet")
				var tree := _find_fresh_node("tree")
				tree.hit(p)
				var after1: bool = tree.active and tree.hits_done == 1
				tree.hit(p)
				var depleted: bool = not tree.active and tree.hits_done == 2
				_record("hatchet_faster_trees_2_hits", after1 and depleted,
					"after 1 hit active=%s, after 2 hits depleted=%s" % [str(after1), str(depleted)])
				# Pickaxe: fresh rock in 2 hits instead of 3.
				p.inventory.equip("wooden_pickaxe")
				var rock := _find_fresh_node("rock")
				rock.hit(p)
				rock.hit(p)
				_record("pickaxe_faster_rocks_2_hits", not rock.active and rock.hits_done == 2,
					"rock depleted after 2 hits with pickaxe")
				# Depleted nodes drop bonus pickups.
				var pickups := get_nodes_in_group("item_pickups")
				_record("depleted_node_drops_pickup", pickups.size() >= 1,
					"%d pickups on the map" % pickups.size())
				if pickups.size() >= 1:
					var pk = pickups[0]
					_pickup_item = pk.item_id
					_pickup_before = p.inventory.count(_pickup_item)
					p.global_position = pk.global_position
					p.velocity = Vector2.ZERO
				_phase = 8
				_frames = 0
		8:
			if _frames >= 10:
				# Walk-over pickup collected: count rose by exactly 1.
				var after: int = p.inventory.count(_pickup_item)
				_record("pickup_walkover_collects", after == _pickup_before + 1,
					"%s %d -> %d after walking over the pickup" % [_pickup_item, _pickup_before, after])
				_phase = 9
				_frames = 0
		9:
			if _frames >= 3:
				# Respawn: short timer, the SAME tracked node comes back.
				_depleted_tree = _find_fresh_node("tree")
				_depleted_tree.respawn_delay = 0.3
				p.inventory.equip("wooden_hatchet")
				_depleted_tree.hit(p)
				_depleted_tree.hit(p)
				_record("node_depletes_before_respawn", not _depleted_tree.active,
					"tracked tree depleted, respawn in 0.3s")
				_phase = 10
				_frames = 0
		10:
			if _frames >= 30:
				_record("node_respawns_after_timer", _depleted_tree.active and _depleted_tree.hits_done == 0,
					"same tree active=%s hits reset to %d" % [str(_depleted_tree.active), _depleted_tree.hits_done])
				_phase = 11
				_frames = 0
		11:
			if _frames >= 3:
				# Inventory UI opens (pauses world) and closes (resumes).
				var hud = _hud()
				hud.open_inventory()
				var open_ok: bool = hud._inventory_ui.is_open() and paused
				hud.close_inventory()
				var close_ok: bool = not hud._inventory_ui.is_open() and not paused
				_record("inventory_ui_open_close_pauses", open_ok and close_ok,
					"open visible+paused=%s, close hidden+unpaused=%s" % [str(open_ok), str(close_ok)])
				# Craft buttons greyed out when ingredients missing.
				p.inventory.clear()
				hud.open_inventory()
				var btn = hud._inventory_ui._craft_buttons.get("wooden_hatchet", null)
				var greyed: bool = btn != null and btn.disabled
				p.inventory.add("wood", 3)
				p.inventory.add("fiber", 1)
				var enabled: bool = btn != null and not btn.disabled
				hud.close_inventory()
				_record("craft_button_greyed_without_ingredients", greyed and enabled,
					"disabled when empty=%s, enabled with ingredients=%s" % [str(greyed), str(enabled)])
				# Hotbar shows the equipped tool in slot 0.
				p.crafting.craft("wooden_hatchet")
				var slot0 = hud._hotbar_slots[0]
				var hotbar_ok: bool = slot0.get_meta("item_id", "") == "wooden_hatchet" and (slot0.get_node("Icon") as TextureRect).texture != null
				_record("hotbar_shows_equipped_tool", hotbar_ok,
					"slot0 item=%s" % str(slot0.get_meta("item_id", "")))
				# Mission display follows gathered counts.
				var hud_mission: String = hud._mission_wood.text
				_record("mission_display_tracks_wood", hud_mission.contains(str(p.gathered_count("wood"))),
					"mission line: '%s' (gathered wood=%d)" % [hud_mission, p.gathered_count("wood")])
				# Attack button is enabled from Phase 3 (combat live).
				_record("attack_button_enabled_phase3", not hud._attack_button.disabled,
					"ATTACK disabled=%s (combat is Phase 3)" % str(hud._attack_button.disabled))
				# Minimap present.
				var found_mm := false
				for child in hud.get_children():
					if child is Minimap:
						found_mm = true
				_record("minimap_present", found_mm,
					"Minimap control exists in HUD")
				# Inventory badge shows total count.
				var badge: String = hud._badge_label.text
				_record("inventory_badge_count", badge == str(p.inventory.total_count()) and badge != "",
					"badge='%s' total=%d" % [badge, p.inventory.total_count()])
				_phase = 12
				_frames = 0
		12:
			# Menu: NEW GAME works, CONTINUE/LOAD GAME disabled, SETTINGS
			# and CREDITS open and close.
			change_scene_to_file("res://scenes/main/main_menu.tscn")
			_phase = 13
			_frames = 0
		13:
			if _frames >= 10:
				var menu = current_scene
				var is_menu: bool = menu != null and menu.name == "MainMenu"
				var new_ok: bool = is_menu and not menu.get_node("VBox/NewGameButton").disabled
				var cont_disabled: bool = is_menu and menu.get_node("VBox/ContinueButton").disabled
				var load_disabled: bool = is_menu and menu.get_node("VBox/LoadButton").disabled
				_record("menu_new_game_enabled", new_ok, "NEW GAME enabled")
				_record("menu_continue_load_disabled", cont_disabled and load_disabled,
					"CONTINUE disabled=%s, LOAD GAME disabled=%s (no save yet, Phase 6)" % [str(cont_disabled), str(load_disabled)])
				if is_menu:
					menu._on_settings_pressed()
					var settings_open: bool = menu.get_node("SettingsPanel").visible and not menu.get_node("VBox").visible
					_record("menu_settings_opens", settings_open, "Settings panel visible")
					var s_vbox = menu.settings_panel.get_child(0)
					(s_vbox.get_child(s_vbox.get_child_count() - 1) as Button).pressed.emit()
					var settings_closed: bool = not menu.get_node("SettingsPanel").visible and menu.get_node("VBox").visible
					_record("menu_settings_closes", settings_closed, "Back returns to menu")
					menu._on_credits_pressed()
					var credits_open: bool = menu.get_node("CreditsPanel").visible
					_record("menu_credits_opens", credits_open, "Credits panel visible")
					var c_vbox = menu.credits_panel.get_child(0)
					(c_vbox.get_child(c_vbox.get_child_count() - 1) as Button).pressed.emit()
					var credits_closed: bool = not menu.get_node("CreditsPanel").visible and menu.get_node("VBox").visible
					_record("menu_credits_closes", credits_closed, "Back returns to menu")
					_record("menu_animated_background", menu._clouds.size() == 6,
						"%d drifting clouds" % menu._clouds.size())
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
