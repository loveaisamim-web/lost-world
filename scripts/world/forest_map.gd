extends Node2D
## Phase 1 Forest Map — TileMap ground + obstacle bodies.
## 64x48 tiles of 32px. Beach south, clearing center, river east with
## 2 bridges, trees/rocks with collision, map-edge walls.
## No enemies, no NPCs, no quests, no gathering in Phase 1.

const TILE := 32
const MAP_W := 64
const MAP_H := 48
const SPAWN := Vector2i(32, 45)

# Tile ids in assets/tiles/tiles.png: 0 grass, 1 grass2, 2 dirt, 3 sand, 4 water.
const T_GRASS := 0
const T_GRASS2 := 1
const T_DIRT := 2
const T_SAND := 3
const T_WATER := 4

var tree_positions: Array[Vector2] = []
var rock_positions: Array[Vector2] = []
var water_cells: Array[Vector2i] = []
## Phase 2: every tree/rock is a gatherable ResourceNode, plus bushes,
## mushrooms and grass. Decorative-only obstacles no longer exist.
var resource_nodes: Array[ResourceNode] = []
var _placed_cells: Array[Vector2i] = []  # every node cell, for spacing
## Phase 3: enemies on the map.
var enemies: Array[Enemy] = []
## Phase 4: NPCs + world interactables.
var npcs: Array[NPC] = []
var interactables: Array[Interactable] = []

@onready var ground: TileMapLayer = $Ground
@onready var decor: Node2D = $Decor
## Camera & World Visibility: Obstacles is the Y-sort layer — the player,
## trees, rocks, enemies, NPCs and interactables are all direct children
## of it, so Godot draws them back-to-front by their Y (foot) position.
## Ground tiles and the Decor undergrowth draw underneath, in tree order.
@onready var obstacles: Node2D = $Obstacles
@onready var player: CharacterBody2D = $Obstacles/Player
var _hut: Sprite2D = null

var _tree_tex: Texture2D = preload("res://assets/sprites/tree.png")
var _rock_tex: Texture2D = preload("res://assets/sprites/rock.png")
# (Phase 2: tree/rock textures are loaded by ResourceNode itself; these
# preloads stay so the textures are in the import cache for the map.)


func _ready() -> void:
	_build_tileset()
	_paint_ground()
	_spawn_obstacles()
	_spawn_gatherables()
	_build_walls()
	_spawn_enemies()
	_spawn_npcs()
	_spawn_interactables()
	_spawn_decor()
	player.position = Vector2((SPAWN.x + 0.5) * TILE, (SPAWN.y + 0.5) * TILE)
	player.spawn_point = player.position
	player.set_camera_limits(Rect2(0, 0, MAP_W * TILE, MAP_H * TILE))
	# Phase 4: NEW GAME opens with the shipwreck scene (player hidden
	# until the overlay reveals him). Direct map loads skip it.
	if GameSettings.play_shipwreck_intro:
		GameSettings.play_shipwreck_intro = false
		play_shipwreck_intro()


## Phase 4 shipwreck scene (also callable directly, for tests).
func play_shipwreck_intro() -> void:
	player.visible = false
	get_tree().paused = true
	var intro := CanvasLayer.new()
	intro.set_script(load("res://scripts/world/shipwreck_intro.gd"))
	add_child(intro)


func _build_tileset() -> void:
	var ts := TileSet.new()
	ts.tile_size = Vector2i(TILE, TILE)
	var source := TileSetAtlasSource.new()
	source.texture = load("res://assets/tiles/tiles.png")
	source.texture_region_size = Vector2i(TILE, TILE)
	ts.add_source(source)
	for i in 5:
		source.create_tile(Vector2i(i, 0))
	ground.tile_set = ts


func _is_path(x: int, y: int) -> bool:
	# Vertical path spawn -> clearing, horizontal path across clearing.
	if x >= 31 and x <= 32 and y >= 24 and y <= 45:
		return true
	if y >= 23 and y <= 24 and x >= 20 and x <= 44:
		return true
	return false


func _is_clearing(x: int, y: int) -> bool:
	return x >= 26 and x <= 38 and y >= 19 and y <= 28


func _is_river(x: int, y: int) -> bool:
	return x >= 50 and x <= 51


func _is_bridge(x: int, y: int) -> bool:
	return _is_river(x, y) and (y == 12 or y == 32)


func _paint_ground() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1234
	for y in MAP_H:
		for x in MAP_W:
			var tile := T_GRASS
			if _is_bridge(x, y):
				tile = T_DIRT
			elif _is_river(x, y):
				tile = T_WATER
				water_cells.append(Vector2i(x, y))
			elif y >= 42:
				tile = T_SAND
			elif _is_path(x, y) or _is_clearing(x, y):
				tile = T_DIRT
			elif rng.randf() < 0.15:
				tile = T_GRASS2
			ground.set_cell(Vector2i(x, y), 0, Vector2i(tile, 0))


func _blocked_for_obstacle(x: int, y: int) -> bool:
	if x < 2 or x > MAP_W - 3 or y < 2 or y > MAP_H - 3:
		return true
	if y >= 42:
		return true  # beach stays open
	if _is_path(x, y) or _is_clearing(x, y):
		return true
	if x >= 48 and x <= 53:
		return true  # river banks stay open
	if x >= 29 and x <= 35 and y >= 42 and y <= 47:
		return true  # spawn area
	return false


func _spawn_obstacles() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 99
	var placed: Array[Vector2i] = []
	var tries := 0
	# Camera & World Visibility: denser forest core (90 -> 120 trees)
	# so the jungle reads deep from the wider 0.85 zoom.
	while tree_positions.size() < 120 and tries < 1200:
		tries += 1
		var cell := Vector2i(rng.randi_range(2, MAP_W - 3), rng.randi_range(2, MAP_H - 7))
		if _blocked_for_obstacle(cell.x, cell.y):
			continue
		if _too_close(cell, placed):
			continue
		placed.append(cell)
		_add_tree(cell)
	tries = 0
	while rock_positions.size() < 25 and tries < 300:
		tries += 1
		var cell := Vector2i(rng.randi_range(2, MAP_W - 3), rng.randi_range(2, MAP_H - 7))
		if _blocked_for_obstacle(cell.x, cell.y):
			continue
		if _too_close(cell, placed):
			continue
		placed.append(cell)
		_add_rock(cell)
	# Water is solid except at bridges.
	for cell in water_cells:
		_add_solid_rect(
			Vector2((cell.x + 0.5) * TILE, (cell.y + 0.5) * TILE),
			Vector2(TILE, TILE)
		)
	# Remember tree/rock cells so gatherables keep the same spacing.
	_placed_cells = placed


## Two nodes must never sit within 1 cell of each other, or GATHER
## (nearest node in range) becomes ambiguous — the player cannot tell
## which node they are about to hit. 2-cell spacing keeps every node
## clearly the nearest one when the player stands next to it.
func _too_close(cell: Vector2i, placed: Array[Vector2i]) -> bool:
	for p in placed:
		if abs(p.x - cell.x) < 2 and abs(p.y - cell.y) < 2:
			return true
	return false


func _add_tree(cell: Vector2i) -> void:
	var pos := Vector2((cell.x + 0.5) * TILE, (cell.y + 0.5) * TILE)
	tree_positions.append(pos)
	_add_node(cell, "tree")


func _add_rock(cell: Vector2i) -> void:
	var pos := Vector2((cell.x + 0.5) * TILE, (cell.y + 0.5) * TILE)
	rock_positions.append(pos)
	_add_node(cell, "rock")


func _add_node(cell: Vector2i, kind: String) -> void:
	var pos := Vector2((cell.x + 0.5) * TILE, (cell.y + 0.5) * TILE)
	var node := ResourceNode.new()
	node.kind = kind
	node.position = pos
	var spr := Sprite2D.new()
	spr.name = "Sprite2D"
	node.add_child(spr)
	var shape := CollisionShape2D.new()
	shape.name = "CollisionShape2D"
	shape.shape = RectangleShape2D.new()
	node.add_child(shape)
	obstacles.add_child(node)
	resource_nodes.append(node)


## Phase 2 gatherables: berry bushes, mushrooms, grass tufts (Fiber).
## Same 2-cell spacing as trees/rocks, so GATHER is never ambiguous.
func _spawn_gatherables() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var placed: Array[Vector2i] = _placed_cells.duplicate()
	for kind in ["bush", "mushroom", "grass"]:
		var want := 20 if kind == "bush" else (14 if kind == "mushroom" else 40)
		var placed_count := 0
		var tries := 0
		while placed_count < want and tries < 800:
			tries += 1
			var cell := Vector2i(rng.randi_range(2, MAP_W - 3), rng.randi_range(2, MAP_H - 7))
			if _blocked_for_obstacle(cell.x, cell.y):
				continue
			if _too_close(cell, placed):
				continue
			placed.append(cell)
			_add_node(cell, kind)
			placed_count += 1


func _add_solid_rect(pos: Vector2, size: Vector2) -> void:
	var body := StaticBody2D.new()
	body.position = pos
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = size
	shape.shape = rect
	body.add_child(shape)
	obstacles.add_child(body)


func _build_walls() -> void:
	var w := MAP_W * TILE
	var h := MAP_H * TILE
	_add_solid_rect(Vector2(w / 2, -16), Vector2(w + 64, 32))   # top
	_add_solid_rect(Vector2(w / 2, h + 16), Vector2(w + 64, 32))  # bottom
	_add_solid_rect(Vector2(-16, h / 2), Vector2(32, h + 64))  # left
	_add_solid_rect(Vector2(w + 16, h / 2), Vector2(32, h + 64))  # right


## Phase 3 enemies — fixed, deterministic spots (spec section 5):
## 3 boars in the forest core, a wolf pack of 3 in the north forest,
## 2 skeletons at the old ruin (north-east, east of the river).
func _spawn_enemies() -> void:
	var spots := [
		["boar", Vector2i(30, 30)], ["boar", Vector2i(36, 28)], ["boar", Vector2i(28, 34)],
		["wolf", Vector2i(30, 10)], ["wolf", Vector2i(33, 12)], ["wolf", Vector2i(28, 12)],
		["skeleton", Vector2i(55, 8)], ["skeleton", Vector2i(57, 10)],
	]
	for spot in spots:
		_add_enemy(str(spot[0]), spot[1])


func _add_enemy(kind: String, cell: Vector2i) -> void:
	var pos := Vector2((cell.x + 0.5) * TILE, (cell.y + 0.5) * TILE)
	var e := Enemy.new()
	e.setup(kind, pos)
	e.position = pos
	var spr := Sprite2D.new()
	spr.name = "Sprite2D"
	e.add_child(spr)
	var shape := CollisionShape2D.new()
	shape.name = "CollisionShape2D"
	var rect := RectangleShape2D.new()
	rect.size = Vector2(22, 26) if kind == "skeleton" else Vector2(26, 18)
	shape.shape = rect
	shape.position = Vector2(0, 4)
	e.add_child(shape)
	e.collision_layer = 4
	e.collision_mask = 1
	obstacles.add_child(e)
	enemies.append(e)


## Player death: clear the field and respawn all enemies at home.
func reset_enemies() -> void:
	for e in enemies:
		if is_instance_valid(e):
			e.queue_free()
	enemies.clear()
	_spawn_enemies()


## Phase 4 NPCs (spec section 1.6): Elder Nara at her hut on the
## clearing's north edge, Bram the Trader in the clearing, Pip the
## forest creature in the west forest.
func _spawn_npcs() -> void:
	# Nara's hut (decor + solid base so the player walks around it).
	var hut := Sprite2D.new()
	hut.texture = load("res://assets/sprites/hut.png")
	hut.position = Vector2(31.5 * TILE, 17.5 * TILE)
	# No z_index override: the hut sorts by Y like everything else in
	# the Obstacles layer (a z_index of 1 would pin it above the player
	# even when Ari stands in front of it).
	_hut = hut
	obstacles.add_child(hut)
	_add_solid_rect(Vector2(31.5 * TILE, 19.2 * TILE), Vector2(64, 20))
	_add_npc("nara", Vector2i(34, 20))
	_add_npc("bram", Vector2i(36, 24))
	_add_npc("pip", Vector2i(20, 30))


func _add_npc(npc_id: String, cell: Vector2i) -> void:
	var pos := Vector2((cell.x + 0.5) * TILE, (cell.y + 0.5) * TILE)
	var n := NPC.new()
	n.setup(npc_id)
	n.position = pos
	var spr := Sprite2D.new()
	spr.name = "Sprite2D"
	n.add_child(spr)
	var shape := CollisionShape2D.new()
	shape.name = "CollisionShape2D"
	var rect := RectangleShape2D.new()
	rect.size = Vector2(22, 26) if npc_id != "pip" else Vector2(18, 16)
	shape.shape = rect
	shape.position = Vector2(0, 6)
	n.add_child(shape)
	n.collision_layer = 1
	n.collision_mask = 0
	obstacles.add_child(n)
	npcs.append(n)


## Phase 4 interactables: Bram's lost crate (west forest) and the Sun
## Relic at the old ruin (north-east, beside the skeletons).
func _spawn_interactables() -> void:
	_add_interactable("crate", Vector2i(12, 20))
	_add_interactable("relic", Vector2i(56, 9))


func _add_interactable(kind: String, cell: Vector2i) -> void:
	var pos := Vector2((cell.x + 0.5) * TILE, (cell.y + 0.5) * TILE)
	var it := Interactable.new()
	it.setup(kind)
	it.position = pos
	var spr := Sprite2D.new()
	spr.name = "Sprite2D"
	it.add_child(spr)
	var shape := CollisionShape2D.new()
	shape.name = "CollisionShape2D"
	var rect := RectangleShape2D.new()
	rect.size = Vector2(26, 20)
	shape.shape = rect
	shape.position = Vector2(0, 4)
	it.add_child(shape)
	it.collision_layer = 1
	it.collision_mask = 0
	obstacles.add_child(it)
	interactables.append(it)


## Pip's hidden grove: treasure appears where Pip stops (2 leather + 1 torch).
func spawn_pip_treasure(at: Vector2) -> void:
	for item_id in ["leather", "leather", "torch"]:
		var pk := ItemPickup.new_pickup(item_id, 1)
		pk.position = at + Vector2(randf_range(-20, 20), randf_range(-10, 14))
		obstacles.add_child(pk)


## Camera & World Visibility: ground-level undergrowth (non-colliding)
## so the jungle looks dense and layered from the wider zoom: grass
## tufts, fallen leaves, wildflowers, small mushrooms and ferns.
## Drawn in the Decor layer, under the Y-sorted world, never blocking
## movement or gathering.
func _spawn_decor() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	var occupied: Dictionary = {}
	for n in resource_nodes:
		occupied[Vector2i(int(n.position.x / TILE), int(n.position.y / TILE))] = true
	var textures := [
		load("res://assets/sprites/grass.png"),
		load("res://assets/sprites/leaf.png"),
		load("res://assets/sprites/flower.png"),
		load("res://assets/sprites/mushroom.png"),
		load("res://assets/sprites/bush.png"),
	]
	var placed := 0
	var tries := 0
	while placed < 90 and tries < 600:
		tries += 1
		var cell := Vector2i(rng.randi_range(2, MAP_W - 3), rng.randi_range(2, MAP_H - 7))
		if _blocked_for_obstacle(cell.x, cell.y):
			continue
		if occupied.has(cell):
			continue
		occupied[cell] = true
		var spr := Sprite2D.new()
		spr.texture = textures[rng.randi_range(0, textures.size() - 1)]
		spr.position = Vector2((cell.x + 0.5) * TILE + rng.randf_range(-8, 8),
			(cell.y + 0.5) * TILE + rng.randf_range(-8, 8))
		spr.scale = Vector2.ONE * rng.randf_range(0.5, 0.8)
		spr.rotation = rng.randf_range(0.0, TAU)
		spr.modulate = Color(1, 1, 1, rng.randf_range(0.7, 1.0))
		decor.add_child(spr)
		placed += 1


## Camera & World Visibility: when Ari walks behind (north of) a tall
## tree or the hut, fade its canopy so he stays visible through it
## instead of being hidden. Fades back in as soon as he steps away.
func _process(_delta: float) -> void:
	if player == null:
		return
	for n in resource_nodes:
		if n.kind != "tree" or not n.active:
			continue
		var behind := player.global_position.y < n.global_position.y + 8.0 \
			and player.global_position.distance_to(n.global_position) < 90.0
		var target := 0.45 if behind else 1.0
		var a: float = n.sprite.modulate.a
		n.sprite.modulate.a = move_toward(a, target, 0.08)
	if _hut != null:
		var hut_behind := player.global_position.y < _hut.global_position.y + 20.0 \
			and player.global_position.distance_to(_hut.global_position) < 130.0
		var hut_target := 0.5 if hut_behind else 1.0
		var ha: float = _hut.modulate.a
		_hut.modulate.a = move_toward(ha, hut_target, 0.08)
