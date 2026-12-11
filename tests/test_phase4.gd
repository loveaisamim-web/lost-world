extends SceneTree
## Headless play-test for LOST WORLD Phase 4: NPCs, dialogue, quests,
## story (opening cinematic + shipwreck scene).
## Run: godot --headless --path . -s res://tests/test_phase4.gd

var _phase := 0
var _frames := 0
var _results := {}
var _map: Node = null
var _treasure_before := 0


func _initialize() -> void:
	physics_frame.connect(_on_physics_frame)
	_load_map()


func _load_map() -> void:
	var scene: PackedScene = load("res://scenes/world/forest_map.tscn")
	_map = scene.instantiate()
	root.add_child(_map)
	current_scene = _map


func _reload_map() -> void:
	if _map != null:
		_map.queue_free()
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


func _npc(npc_id: String) -> NPC:
	for n in _map.npcs:
		if n.npc_id == npc_id:
			return n
	return null


func _interactable(kind: String) -> Interactable:
	for it in _map.interactables:
		if it.kind == kind:
			return it
	return null


func _teleport_near(pos: Vector2) -> void:
	var p = _player()
	p.global_position = pos + Vector2(-40, 0)
	p.velocity = Vector2.ZERO


func _click_choice(prefix: String) -> bool:
	var dlg = _hud()._dialogue_ui
	for child in dlg._choices_box.get_children():
		if child is Button and (child as Button).text.begins_with(prefix):
			(child as Button).pressed.emit()
			return true
	return false


func _on_physics_frame() -> void:
	_frames += 1
	var p = _player()
	match _phase:
		0:
			if _frames >= 5:
				var npc_kinds := []
				for n in _map.npcs:
					npc_kinds.append(n.npc_id)
				_record("npcs_spawned", _map.npcs.size() == 3 and npc_kinds.has("nara") and npc_kinds.has("bram") and npc_kinds.has("pip"),
					"npcs=%s" % str(npc_kinds))
				_record("interactables_spawned", _map.interactables.size() == 2,
					"interactables=%d (crate + relic)" % _map.interactables.size())
				_record("quests_loaded", p.quests.quests.size() == 8,
					"%d quests" % p.quests.quests.size())
				_record("mq01_auto_active", p.quests.is_active("mq01"),
					"mq01 state=%s" % p.quests.state.get("mq01", "?"))
				_record("mq02_locked_until_mq01", p.quests.state.get("mq02", "?") == "locked",
					"mq02 state=%s" % p.quests.state.get("mq02", "?"))
				_phase = 1
				_frames = 0
		1:
			if _frames >= 3:
				# MQ01: gather 5 wood + 3 stone (via the real record path).
				p.record_gathered("wood", 5)
				p.record_gathered("stone", 3)
				var done: bool = p.quests.is_complete("mq01")
				var hatchet: bool = p.inventory.count("wooden_hatchet") >= 1
				_record("mq01_completes_on_gather", done and hatchet and p.survival.xp >= 50,
					"mq01 done=%s hatchet=%s xp=%d" % [str(done), str(hatchet), p.survival.xp])
				_record("mq02_mq04_activate_after_mq01", p.quests.is_active("mq02") and p.quests.is_active("mq04"),
					"mq02=%s mq04=%s" % [p.quests.state.get("mq02", "?"), p.quests.state.get("mq04", "?")])
				_phase = 2
				_frames = 0
		2:
			if _frames >= 3:
				# Talk to Nara: dialogue opens, MQ04 completes, journal works.
				_teleport_near(_npc("nara").global_position)
				var talked: bool = p.try_interact()
				var dlg_open: bool = _hud()._dialogue_ui.is_open()
				_hud()._dialogue_ui.close()
				_record("talk_nara_opens_dialogue", talked and dlg_open and p.quests.talked.get("nara", false),
					"interact=%s dialogue open=%s talked=%s" % [str(talked), str(dlg_open), str(p.quests.talked.get("nara", false))])
				_record("mq04_completes_on_talk", p.quests.is_complete("mq04"),
					"mq04 state=%s xp=%d" % [p.quests.state.get("mq04", "?"), p.survival.xp])
				_hud().open_quest_journal()
				var journal_open: bool = _hud()._quest_journal_ui.is_open()
				var entries: int = _hud()._quest_journal_ui._list.get_child_count()
				_hud()._quest_journal_ui.close()
				_record("quest_journal_lists_quests", journal_open and entries >= 2,
					"journal open=%s entries=%d" % [str(journal_open), entries])
				_phase = 3
				_frames = 0
		3:
			if _frames >= 3:
				# Bram's trade: buy berries for 5 gold.
				p.survival.gold = 20
				_teleport_near(_npc("bram").global_position)
				p.try_interact()
				var trade_ok: bool = _click_choice("Trade (buy / sell)")
				var buy_ok: bool = _click_choice("Buy Berries")
				_hud()._dialogue_ui.close()
				_record("bram_trade_buy_berries", trade_ok and buy_ok and p.survival.gold == 15 and p.inventory.count("berries") == 1,
					"trade=%s buy=%s gold=%d berries=%d" % [str(trade_ok), str(buy_ok), p.survival.gold, p.inventory.count("berries")])
				_phase = 4
				_frames = 0
		4:
			if _frames >= 3:
				# SQ01: accept, find the crate, report back to Bram (+50 gold).
				var accepted: bool = p.quests.accept_quest("sq01")
				var crate := _interactable("crate")
				_teleport_near(crate.global_position)
				var found: bool = p.try_interact()
				var found_ok: bool = p.quests.found.get("crate", false) and crate.collected
				_teleport_near(_npc("bram").global_position)
				p.try_interact()
				_hud()._dialogue_ui.close()
				_record("sq01_crate_found_and_reported", accepted and found and found_ok and p.quests.is_complete("sq01") and p.survival.gold == 65,
					"accepted=%s found=%s done=%s gold=%d (15+50)" % [str(accepted), str(found_ok), str(p.quests.is_complete("sq01")), p.survival.gold])
				_phase = 5
				_frames = 0
		5:
			if _frames >= 3:
				# SQ02: feed Pip 5 berries; Pip walks to the grove, treasure appears.
				var accepted2: bool = p.quests.accept_quest("sq02")
				p.inventory.add("berries", 5)
				var pip := _npc("pip")
				_teleport_near(pip.global_position)
				p.try_interact()
				var fed: bool = _click_choice("Give 5 Berries to Pip")
				var walking: bool = pip.walking_to != Vector2.INF
				var sq02_done: bool = p.quests.is_complete("sq02")
				# Shortcut the walk: put the grove 10px away, wait for arrival.
				pip.walking_to = pip.global_position + Vector2(10, 0)
				_phase = 6
				_frames = 0
				_treasure_before = p.inventory.count("leather") + p.inventory.count("torch")
				_record("sq02_feed_pip", accepted2 and fed and walking and sq02_done,
					"accepted=%s fed=%s walking=%s done=%s" % [str(accepted2), str(fed), str(walking), str(sq02_done)])
		6:
			if _frames >= 15:
				# Treasure = pickups still on the ground + any the player
				# already walked over and collected on arrival.
				var treasure := 0
				for pk in get_nodes_in_group("item_pickups"):
					if pk.item_id == "leather" or pk.item_id == "torch":
						treasure += 1
				treasure += (p.inventory.count("leather") + p.inventory.count("torch")) - _treasure_before
				_record("pip_treasure_appears", treasure >= 3,
					"%d treasure pickups (ground + collected)" % treasure)
				_phase = 7
				_frames = 0
		7:
			if _frames >= 3:
				# SQ03: mushrooms to Nara unlocks the Health Potion recipe.
				var accepted3: bool = p.quests.accept_quest("sq03")
				p.inventory.add("mushrooms", 5)
				_teleport_near(_npc("nara").global_position)
				p.try_interact()
				var delivered: bool = _click_choice("Give 5 Mushrooms to Nara")
				_hud()._dialogue_ui.close()
				var potion_recipe = p.crafting.get_recipe("health_potion")
				var unlocked: bool = potion_recipe != null and not p.crafting.is_locked(potion_recipe)
				p.inventory.add("mushrooms", 2)
				p.inventory.add("berries", 1)
				var crafted: bool = p.crafting.craft("health_potion")
				_record("sq03_unlocks_health_potion", accepted3 and delivered and p.quests.is_complete("sq03") and unlocked and crafted,
					"accepted=%s delivered=%s done=%s unlocked=%s crafted=%s" % [str(accepted3), str(delivered), str(p.quests.is_complete("sq03")), str(unlocked), str(crafted)])
				# The potion heals when eaten.
				p.survival.hp = 50
				var ate: bool = p.eat_item("health_potion")
				_record("health_potion_heals", ate and p.survival.hp == 100,
					"ate=%s hp=%d" % [str(ate), p.survival.hp])
				_phase = 8
				_frames = 0
		8:
			if _frames >= 3:
				# MQ05: the relic is blocked until 2 skeletons are defeated.
				var relic := _interactable("relic")
				_teleport_near(relic.global_position)
				var blocked: bool = p.try_interact()
				var still_there: bool = not relic.collected and p.inventory.count("sun_relic") == 0
				_record("relic_blocked_before_skeletons", blocked and still_there,
					"interact=%s collected=%s" % [str(blocked), str(relic.collected)])
				for e in _map.enemies:
					if e.kind == "skeleton" and not e.is_dead():
						e.take_damage(200.0, p.global_position)
				_phase = 9
				_frames = 0
		9:
			if _frames >= 10:
				var relic := _interactable("relic")
				_teleport_near(relic.global_position)
				p.try_interact()
				_record("mq05_relic_after_skeletons", relic.collected and p.inventory.count("sun_relic") == 1 and p.quests.is_complete("mq05"),
					"collected=%s relic=%d mq05=%s" % [str(relic.collected), p.inventory.count("sun_relic"), p.quests.state.get("mq05", "?")])
				# MQ02/MQ03 cannot complete yet (building is Phase 5) —
				# MQ02 stays active with 0 progress; MQ03 stays locked
				# behind MQ02. Honestly unfinished until Phase 5.
				_record("mq02_mq03_wait_for_building", p.quests.is_active("mq02") and p.quests.state.get("mq03", "?") == "locked"
					and not p.quests.objective_done(p.quests.get_quest("mq02"), 0),
					"mq02=%s mq03=%s (building is Phase 5)" % [p.quests.state.get("mq02", "?"), p.quests.state.get("mq03", "?")])
				_phase = 10
				_frames = 0
		10:
			if _frames >= 3:
				# Opening cinematic: loads, skips to the main menu.
				var intro_scene: PackedScene = load("res://scenes/main/intro_cutscene.tscn")
				var intro = intro_scene.instantiate()
				root.add_child(intro)
				intro._finish()
				_phase = 11
				_frames = 0
		11:
			if _frames >= 5:
				var is_menu: bool = current_scene != null and current_scene.name == "MainMenu"
				var seen: bool = FileAccess.file_exists("user://intro_seen.cfg")
				_record("intro_cutscene_skips_to_menu", is_menu and seen,
					"scene=%s seen_flag=%s" % [current_scene.name if current_scene != null else "?", str(seen)])
				# Shipwreck scene: playing it pauses the map with Ari hidden.
				# The intro test changed the scene (freeing the old map),
				# so load a FRESH map for this check.
				_load_map()
				_map.play_shipwreck_intro()
				var p2 = _player()
				var hidden: bool = not p2.visible
				var paused_now: bool = paused
				var overlay = null
				for child in _map.get_children():
					if child is CanvasLayer and child.get_script() != null and str(child.get_script().resource_path).ends_with("shipwreck_intro.gd"):
						overlay = child
				var overlay_ok: bool = overlay != null
				if overlay != null:
					overlay._finish()
				var revealed: bool = p2.visible and not paused
				_record("shipwreck_scene_hides_then_reveals", hidden and paused_now and overlay_ok and revealed,
					"hidden=%s paused=%s overlay=%s revealed=%s" % [str(hidden), str(paused_now), str(overlay_ok), str(revealed)])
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
