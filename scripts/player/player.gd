extends CharacterBody2D
class_name Player
## Ari — Phase 1: 8-direction movement, walk/run, camera follow.
## Phase 2: owns Inventory + Crafting, Interact (E / GATHER button) to
## gather from nearby resource nodes, tracks total gathered counts for
## the MISSION 01: SURVIVE display.
## Phase 3: owns Survival (hunger/thirst/stamina/temperature/HP/XP),
## combat (ATTACK button / F key, hatchet/sword damage, 0.45s cooldown),
## dodge roll (SPACE / DODGE button, 20 stamina, brief invulnerability),
## damage + hurt frames, death + respawn at the beach spawn.

const WALK_SPEED := 140.0
const RUN_SPEED := 240.0
const INTERACT_RANGE := 80.0
const ATTACK_RANGE := 68.0
const ATTACK_COOLDOWN := 0.45
const DODGE_TIME := 0.25
const DODGE_SPEED := 480.0
const HURT_IFRAMES := 0.6
const BARE_HANDS_ATTACK := 5

# Set by HUD (touch joystick / run button).
var joy_vector := Vector2.ZERO
var run_held := false
# Test-only hooks (used by tests/test_play.gd, never by gameplay).
var debug_input := Vector2.ZERO
var debug_run := false

# Phase 2 systems (created in _ready).
var inventory: Inventory = null
var crafting: Crafting = null
# Phase 3 system.
var survival: Survival = null
# Phase 4 system.
var quests: QuestManager = null
# Total gathered per item id, ever (drives the mission display; crafting
# consuming items does not reduce these counts).
var gathered: Dictionary = {}
# Beach spawn — set by the map in _ready.
var spawn_point: Vector2 = Vector2.ZERO

var _facing := "down"
var _walk_phase := 0
var _walk_timer := 0.0
var _textures := {}
var _attack_cd := 0.0
var _dodge_left := 0.0
var _dodge_dir := Vector2.RIGHT
var _hurt_left := 0.0
var _flash_left := 0.0
var _respawn_left := 0.0
var _dead := false

@onready var sprite: Sprite2D = $Sprite2D
@onready var camera: Camera2D = $Camera2D


func _ready() -> void:
	add_to_group("player")
	camera.zoom = Vector2.ONE * GameSettings.camera_zoom
	inventory = Inventory.new()
	add_child(inventory)
	crafting = Crafting.new()
	add_child(crafting)
	crafting.setup(inventory)
	survival = Survival.new()
	add_child(survival)
	survival.setup(inventory)
	survival.died.connect(_on_died)
	quests = QuestManager.new()
	add_child(quests)
	quests.setup(self)
	crafting.set_quests(quests)
	quests.quest_completed.connect(_on_quest_completed)
	inventory.changed.connect(_update_defense)
	if spawn_point == Vector2.ZERO:
		spawn_point = global_position
	for dir in ["down", "up", "left", "right"]:
		for f in [0, 1]:
			_textures["%s_%d" % [dir, f]] = load(
				"res://assets/sprites/player/ari_%s_%d.png" % [dir, f]
			)
	_update_sprite()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey:
		var k := event as InputEventKey
		if k.pressed and not k.echo:
			if k.keycode == KEY_E:
				try_interact()
			elif k.keycode == KEY_F:
				try_attack()
			elif k.keycode == KEY_SPACE:
				try_dodge()


func _physics_process(delta: float) -> void:
	_attack_cd = maxf(0.0, _attack_cd - delta)
	_hurt_left = maxf(0.0, _hurt_left - delta)
	if _flash_left > 0.0:
		_flash_left -= delta
		if _flash_left <= 0.0:
			sprite.modulate = Color.WHITE
	if _dead:
		if _respawn_left > 0.0:
			_respawn_left -= delta
			if _respawn_left <= 0.0:
				_respawn()
		return

	var dir := Vector2.ZERO
	if debug_input != Vector2.ZERO:
		dir = debug_input
	else:
		if Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT):
			dir.x -= 1.0
		if Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT):
			dir.x += 1.0
		if Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP):
			dir.y -= 1.0
		if Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN):
			dir.y += 1.0
		if joy_vector.length() > 0.15:
			dir = joy_vector
	dir = dir.limit_length(1.0)

	# Dodge roll: fast, invulnerable, fixed direction.
	if _dodge_left > 0.0:
		_dodge_left -= delta
		velocity = _dodge_dir * DODGE_SPEED
		move_and_slide()
		return

	var want_run := debug_run or run_held or Input.is_physical_key_pressed(KEY_SHIFT)
	var running := false
	if want_run and dir.length() > 0.1:
		running = survival.drain_run(delta)
	var speed := RUN_SPEED if running else WALK_SPEED
	velocity = dir * speed
	move_and_slide()

	if dir.length() > 0.1:
		if absf(dir.x) > absf(dir.y):
			_facing = "right" if dir.x > 0.0 else "left"
		else:
			_facing = "down" if dir.y > 0.0 else "up"
		_walk_timer += delta
		if _walk_timer > 0.18:
			_walk_timer = 0.0
			_walk_phase = 1 - _walk_phase
	else:
		_walk_phase = 0
		_walk_timer = 0.0
	_update_sprite()


func _update_sprite() -> void:
	var key := "%s_%d" % [_facing, _walk_phase]
	if _textures.has(key):
		sprite.texture = _textures[key]


func set_camera_limits(rect: Rect2) -> void:
	camera.limit_left = int(rect.position.x)
	camera.limit_top = int(rect.position.y)
	camera.limit_right = int(rect.end.x)
	camera.limit_bottom = int(rect.end.y)


## Defense = base 5 + equipped shield's defense (spec section 7).
func _update_defense() -> void:
	if survival == null or inventory == null:
		return
	var bonus := 0
	if inventory.equipped_tool_id != "":
		var def: ItemData = inventory.get_def(inventory.equipped_tool_id)
		if def != null:
			bonus = def.defense
	survival.base_defense = 5 + bonus


## Attack value of the equipped weapon (bare hands 5, hatchet 10/18,
## wooden sword 15 — spec sections 3 and 7).
func attack_value() -> int:
	if inventory == null:
		return BARE_HANDS_ATTACK
	if inventory.equipped_tool_id == "":
		return BARE_HANDS_ATTACK
	var def: ItemData = inventory.get_def(inventory.equipped_tool_id)
	if def == null or def.attack <= 0:
		return BARE_HANDS_ATTACK
	return def.attack


func _facing_vector() -> Vector2:
	match _facing:
		"up":
			return Vector2.UP
		"left":
			return Vector2.LEFT
		"right":
			return Vector2.RIGHT
		_:
			return Vector2.DOWN


## Attack: hit every enemy in range in front of the player. 0.45s
## cooldown, costs 10 stamina. Returns true when the swing happened.
func try_attack() -> bool:
	if _dead or _attack_cd > 0.0:
		return false
	if survival == null or not survival.spend_stamina(Survival.ATTACK_COST):
		return false
	_attack_cd = ATTACK_COOLDOWN
	_show_slash()
	var fwd := _facing_vector()
	var dmg := attack_value()
	for n in get_tree().get_nodes_in_group("enemies"):
		var e := n as Enemy
		if e == null or e.is_dead():
			continue
		var to: Vector2 = e.global_position - global_position
		var dist := to.length()
		if dist > ATTACK_RANGE:
			continue
		# In front (90-degree arc) or very close.
		if dist < 36.0 or to.normalized().dot(fwd) > 0.0:
			var killed: bool = e.take_damage(float(dmg), global_position)
			_show_damage_number(e.global_position, dmg, killed)
	return true


func try_dodge() -> bool:
	if _dead or _dodge_left > 0.0:
		return false
	if survival == null or not survival.spend_stamina(Survival.DODGE_COST):
		return false
	_dodge_dir = _facing_vector()
	var dir := joy_vector if joy_vector.length() > 0.15 else debug_input
	if dir.length() > 0.1:
		_dodge_dir = dir.normalized()
	_dodge_left = DODGE_TIME
	return true


func _show_slash() -> void:
	var poly := Polygon2D.new()
	var fwd := _facing_vector()
	var pts := PackedVector2Array()
	pts.append(Vector2.ZERO)
	for i in range(7):
		var a := -0.9 + i * 0.3
		pts.append(fwd.rotated(a) * 52.0)
	poly.polygon = pts
	poly.color = Color(1, 1, 1, 0.75)
	poly.position = Vector2.ZERO
	add_child(poly)
	var tw := poly.create_tween()
	tw.tween_property(poly, "modulate:a", 0.0, 0.18)
	tw.tween_callback(poly.queue_free)


func _show_damage_number(pos: Vector2, dmg: int, killed: bool) -> void:
	var ft := FloatingText.new()
	ft.text = ("-%d!" % dmg) if killed else ("-%d" % dmg)
	ft.position = pos + Vector2(-12, -30)
	get_parent().add_child(ft)


## Incoming damage from an enemy. Returns the HP actually lost.
func take_damage(amount: float) -> float:
	if _dead or _dodge_left > 0.0 or _hurt_left > 0.0:
		return 0.0
	_hurt_left = HURT_IFRAMES
	_flash_left = 0.15
	sprite.modulate = Color(1.0, 0.4, 0.4)
	return survival.take_damage(amount)


func add_xp(amount: int) -> void:
	if survival != null:
		survival.add_xp(amount)


func register_kill(kind: String) -> void:
	if quests != null:
		quests.register_kill(kind)


func _on_quest_completed(quest_id: String) -> void:
	var q: QuestData = quests.get_quest(quest_id)
	var ft := FloatingText.new()
	ft.text = "Quest complete: %s!" % (q.display_name if q != null else quest_id)
	ft.position = global_position + Vector2(-70, -44)
	get_parent().add_child(ft)


## Camera & World Visibility: the player now lives under the Obstacles
## Y-sort layer, so get_parent() is Obstacles, not the ForestMap.
## Climb ancestors to find the map (the node that owns reset_enemies).
func _map() -> Node:
	var n: Node = get_parent()
	while n != null and not n.has_method("reset_enemies"):
		n = n.get_parent()
	return n


func _hud():
	var map = _map()
	if map == null:
		return null
	return map.get_node_or_null("HUD")


## Record gathered items (called by resource nodes and pickups).
func record_gathered(item_id: String, amount: int = 1) -> void:
	gathered[item_id] = int(gathered.get(item_id, 0)) + amount
	if quests != null:
		quests.check_now()


func gathered_count(item_id: String) -> int:
	return int(gathered.get(item_id, 0))


## Eat one food item (berries, mushrooms). Returns true when eaten.
func eat_item(item_id: String) -> bool:
	if survival == null:
		return false
	var ok: bool = survival.eat(item_id)
	if ok:
		var ft := FloatingText.new()
		ft.text = "Yum!"
		ft.position = global_position + Vector2(-16, -36)
		get_parent().add_child(ft)
	return ok


## True when a river water cell is within drinking reach.
func _near_water() -> bool:
	var map = _map()
	if map == null or not ("water_cells" in map):
		return false
	for cell in map.water_cells:
		var center := Vector2((int(cell.x) + 0.5) * 32.0, (int(cell.y) + 0.5) * 32.0)
		if global_position.distance_to(center) <= 64.0:
			return true
	return false


## Interact priority (Phase 4): talk to an NPC first, then a world
## interactable (crate / relic), then gather a resource node, then drink
## from the river. Returns true if something happened. E key, GATHER
## button, tests.
func try_interact() -> bool:
	# 1. NPCs.
	var best_npc: NPC = null
	var best_d := INTERACT_RANGE
	for node in get_tree().get_nodes_in_group("npcs"):
		var n := node as NPC
		if n == null:
			continue
		var d: float = global_position.distance_to(n.global_position)
		if d < best_d:
			best_d = d
			best_npc = n
	if best_npc != null:
		var hud = _hud()
		if hud != null and hud.has_method("open_dialogue"):
			hud.open_dialogue(best_npc)
			return true
	# 2. World interactables (crate / relic).
	var best_i: Interactable = null
	best_d = INTERACT_RANGE
	for node in get_tree().get_nodes_in_group("interactables"):
		var it := node as Interactable
		if it == null or it.collected:
			continue
		var d: float = global_position.distance_to(it.global_position)
		if d < best_d:
			best_d = d
			best_i = it
	if best_i != null:
		return best_i.interact(self)
	# 3. Resource nodes.
	var best: ResourceNode = null
	best_d = INTERACT_RANGE
	for node in get_tree().get_nodes_in_group("resource_nodes"):
		var n := node as ResourceNode
		if n == null or not n.active:
			continue
		var d: float = global_position.distance_to(n.global_position)
		if d < best_d:
			best_d = d
			best = n
	if best != null:
		return best.hit(self)
	if survival != null and _near_water() and survival.drink():
		var ft := FloatingText.new()
		ft.text = "+30 Thirst"
		ft.position = global_position + Vector2(-24, -30)
		get_parent().add_child(ft)
		return true
	return false


func _on_died() -> void:
	_dead = true
	_respawn_left = 1.2
	visible = false
	var ft := FloatingText.new()
	ft.text = "You died..."
	ft.position = global_position + Vector2(-30, -30)
	get_parent().add_child(ft)


func _respawn() -> void:
	_dead = false
	visible = true
	global_position = spawn_point
	velocity = Vector2.ZERO
	survival.respawn()
	_hurt_left = 0.0
	sprite.modulate = Color.WHITE
	var map = _map()
	if map != null and map.has_method("reset_enemies"):
		map.reset_enemies()
