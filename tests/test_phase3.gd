extends SceneTree
## Headless play-test for LOST WORLD Phase 3: survival, combat, enemies,
## health. Run: godot --headless --path . -s res://tests/test_phase3.gd
## Prints TEST <name>: PASS/FAIL lines, exits 0 on all-pass, 1 otherwise.

var _phase := 0
var _frames := 0
var _results := {}
var _map: Node = null
var _boar: Enemy = null
var _wolf1: Enemy = null
var _wolf2: Enemy = null
var _wolf3: Enemy = null
var _skel: Enemy = null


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


func _enemy(kind: String, index: int = 0) -> Enemy:
	var found := 0
	for e in _map.enemies:
		if e.kind == kind and not e.is_dead():
			if found == index:
				return e
			found += 1
	return null


func _teleport_enemy(e: Enemy, offset: Vector2) -> void:
	var p = _player()
	e.global_position = p.global_position + offset
	e.velocity = Vector2.ZERO


func _on_physics_frame() -> void:
	_frames += 1
	var p = _player()
	match _phase:
		0:
			if _frames >= 5:
				var counts := {}
				for e in _map.enemies:
					counts[e.kind] = int(counts.get(e.kind, 0)) + 1
				_record("enemies_spawned", _map.enemies.size() == 8
					and int(counts.get("boar", 0)) == 3
					and int(counts.get("wolf", 0)) == 3
					and int(counts.get("skeleton", 0)) == 2,
					"enemies=%d %s" % [_map.enemies.size(), str(counts)])
				var s = p.survival
				_record("survival_starts_full", s.hp == 100 and s.hunger == 100 and s.thirst == 100 and s.stamina == 100.0,
					"hp=%d hunger=%d thirst=%d stamina=%d" % [s.hp, s.hunger, s.thirst, int(s.stamina)])
				_boar = _enemy("boar")
				_wolf1 = _enemy("wolf", 0)
				_wolf2 = _enemy("wolf", 1)
				_wolf3 = _enemy("wolf", 2)
				_skel = _enemy("skeleton", 0)
				_phase = 1
				_frames = 0
		1:
			if _frames >= 3:
				# Hunger -1 per 60s tick (force the timer to fire).
				p.survival.hunger = 50
				p.survival._hunger_left = 0.05
				p.survival.thirst = 50
				p.survival._thirst_left = 0.05
				_phase = 2
				_frames = 0
		2:
			if _frames >= 10:
				_record("hunger_drains_over_time", p.survival.hunger == 49,
					"hunger=%d (was 50)" % p.survival.hunger)
				_record("thirst_drains_over_time", p.survival.thirst == 49,
					"thirst=%d (was 50)" % p.survival.thirst)
				# Starving drains HP.
				p.survival.hunger = 0
				p.survival.thirst = 100
				p.survival.hp = 80
				p.survival._starve_left = 0.05
				_phase = 3
				_frames = 0
		3:
			if _frames >= 10:
				_record("starving_drains_hp", p.survival.hp < 80,
					"hp=%d (was 80, hunger 0)" % p.survival.hp)
				# Eat berries: +10 hunger, -1 berry.
				p.survival.hunger = 50
				p.survival.thirst = 50
				p.survival.hp = 80
				p.inventory.add("berries", 2)
				var ate: bool = p.eat_item("berries")
				_record("eat_berries_restores", ate and p.survival.hunger == 60 and p.inventory.count("berries") == 1,
					"ate=%s hunger=%d berries=%d" % [str(ate), p.survival.hunger, p.inventory.count("berries")])
				# Eating fails when already full.
				p.survival.hunger = 100
				p.survival.thirst = 100
				p.survival.hp = 100
				var before: int = p.inventory.count("berries")
				var ate_full: bool = p.eat_item("berries")
				_record("eat_fails_when_full", not ate_full and p.inventory.count("berries") == before,
					"ate_full=%s berries still %d" % [str(ate_full), before])
				_phase = 4
				_frames = 0
		4:
			if _frames >= 3:
				# Drink at the river: +30 thirst.
				p.survival.thirst = 50
				p.global_position = Vector2(50.5 * 32.0, 20.5 * 32.0) + Vector2(-40, 0)
				p.velocity = Vector2.ZERO
				var drank: bool = p.try_interact()
				_record("drink_at_river", drank and p.survival.thirst == 80,
					"drank=%s thirst=%d" % [str(drank), p.survival.thirst])
				# Running drains stamina.
				p.survival.stamina = 100.0
				p.debug_input = Vector2.RIGHT
				p.debug_run = true
				_phase = 5
				_frames = 0
		5:
			if _frames >= 36:
				p.debug_input = Vector2.ZERO
				p.debug_run = false
				_record("run_drains_stamina", p.survival.stamina < 100.0,
					"stamina=%.1f after 36 run frames" % p.survival.stamina)
				# Attack cooldown: first swing ok, immediate second refused.
				p.survival.stamina = 100.0
				var first: bool = p.try_attack()
				var second: bool = p.try_attack()
				_record("attack_cooldown", first and not second,
					"first=%s second=%s" % [str(first), str(second)])
				_phase = 6
				_frames = 0
		6:
			if _frames >= 30:
				# Bare-hands attack (5 dmg) hits the boar in front.
				# Player faces right after the phase-5 run test, so the
				# boar goes to the right, inside the attack arc.
				_teleport_enemy(_boar, Vector2(40, 0))
				_boar.state = Enemy.State.PATROL
				var hp_before: int = _boar._hp
				p.survival.stamina = 100.0
				p.try_attack()
				_record("attack_hits_boar", _boar._hp == hp_before - 5,
					"boar hp %d -> %d (bare hands 5)" % [hp_before, _boar._hp])
				_phase = 7
				_frames = 0
		7:
			if _frames >= 30:
				# Kill the boar: drops leather, grants 20 XP.
				_boar._hp = 5
				_teleport_enemy(_boar, Vector2(40, 0))
				p.survival.stamina = 100.0
				var xp_before: int = p.survival.xp
				p.try_attack()
				var leather := 0
				for pk in get_nodes_in_group("item_pickups"):
					if pk.item_id == "leather":
						leather += 1
				_record("kill_boar_drops_leather_xp", _boar.is_dead() and leather >= 1 and p.survival.xp == xp_before + 20,
					"dead=%s leather pickups=%d xp %d -> %d" % [str(_boar.is_dead()), leather, xp_before, p.survival.xp])
				_phase = 8
				_frames = 0
		8:
			if _frames >= 3:
				# Wolf pack: player in sight of wolf 1 calls the pack.
				p.global_position = _wolf1.global_position + Vector2(0, 100)
				p.velocity = Vector2.ZERO
				_phase = 9
				_frames = 0
		9:
			if _frames >= 10:
				# Pack called: all three wolves engaged (CHASE=1 or
				# ATTACK=2 — a wolf that patrolled close may already be
				# attacking; the point is none is still PATROL).
				var engaged := func(e: Enemy) -> bool: return e.state == Enemy.State.CHASE or e.state == Enemy.State.ATTACK
				var pack: bool = engaged.call(_wolf1) and engaged.call(_wolf2) and engaged.call(_wolf3)
				_record("wolf_pack_called", pack,
					"wolf states: %d/%d/%d (0=PATROL 1=CHASE 2=ATTACK)" % [_wolf1.state, _wolf2.state, _wolf3.state])
				# Boar flees below 20% HP.
				var boar2 := _enemy("boar")
				boar2._hp = 5
				boar2.take_damage(1.0, p.global_position)
				_record("boar_flees_low_hp", boar2.state == Enemy.State.FLEE,
					"boar state=%d (4=FLEE) at hp %d/30" % [boar2.state, boar2._hp])
				_phase = 10
				_frames = 0
		10:
			if _frames >= 3:
				# Skeleton in range attacks the player (12 dmg - 5 def = 7).
				p.survival.hp = 100
				p._hurt_left = 0.0
				_teleport_enemy(_skel, Vector2(0, 40))
				_skel.state = Enemy.State.ATTACK
				_skel._attack_cd = 0.0
				_phase = 11
				_frames = 0
		11:
			if _frames >= 90:
				_record("skeleton_attacks_player", p.survival.hp < 100,
					"player hp=%d after 90 frames next to skeleton" % p.survival.hp)
				# Dodge: costs 20 stamina, grants invulnerability.
				p.survival.stamina = 100.0
				p.survival.hp = 100
				var dodged: bool = p.try_dodge()
				var dmg_during_dodge: float = p.take_damage(50.0)
				_record("dodge_costs_stamina_invulnerable", dodged and p.survival.stamina == 80.0 and dmg_during_dodge == 0.0,
					"dodged=%s stamina=%.0f dmg taken=%.0f" % [str(dodged), p.survival.stamina, dmg_during_dodge])
				_phase = 12
				_frames = 0
		12:
			if _frames >= 30:
				# Wooden Sword recipe (Phase 3): 4 wood -> attack 15.
				p.inventory.add("wood", 4)
				var crafted: bool = p.crafting.craft("wooden_sword")
				_record("craft_wooden_sword", crafted and p.attack_value() == 15,
					"crafted=%s attack=%d" % [str(crafted), p.attack_value()])
				# Wooden Shield: defense 5 + 8 = 13, damage reduced.
				p.inventory.add("wood", 5)
				p.crafting.craft("wooden_shield")
				var def_ok: bool = p.survival.base_defense == 13
				p.survival.hp = 100
				p._hurt_left = 0.0
				p.take_damage(20.0)
				_record("shield_reduces_damage", def_ok and p.survival.hp == 93,
					"defense=%d hp after 20 dmg=%d (expect 93)" % [p.survival.base_defense, p.survival.hp])
				_phase = 13
				_frames = 0
		13:
			if _frames >= 3:
				# Death + respawn at the beach spawn, half HP/food/water.
				p.survival.hp = 5
				p._hurt_left = 0.0
				p.take_damage(100.0)
				var died: bool = p._dead and not p.visible
				_record("player_death", died, "dead=%s visible=%s" % [str(p._dead), str(p.visible)])
				_phase = 14
				_frames = 0
		14:
			if _frames >= 100:
				var back: bool = not p._dead and p.visible \
					and p.global_position == p.spawn_point \
					and p.survival.hp == 50
				_record("player_respawn_at_spawn", back,
					"alive=%s pos=%s hp=%d" % [str(not p._dead), str(p.global_position), p.survival.hp])
				# HUD: attack enabled, dodge button exists, bars live.
				var hud = _hud()
				_record("attack_button_enabled", not hud._attack_button.disabled,
					"ATTACK disabled=%s" % str(hud._attack_button.disabled))
				var has_dodge := false
				for child in hud.get_children():
					if child is Button and child.name == "DodgeButton":
						has_dodge = true
				_record("dodge_button_present", has_dodge, "DODGE button in HUD")
				p.survival.hp = 60
				_phase = 15
				_frames = 0
		15:
			if _frames >= 5:
				var hud = _hud()
				_record("hud_bars_live", hud._hp_label.text.contains("60"),
					"health label: '%s'" % hud._hp_label.text)
				_record("hud_status_shows_level", hud._status_label.text.contains("Lv 1"),
					"status: '%s'" % hud._status_label.text)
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
