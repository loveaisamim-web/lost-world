extends StaticBody2D
class_name ResourceNode
## A gatherable resource node: tree (Wood), rock (Stone), bush (Berries),
## mushroom (Mushrooms), grass (Fiber). Walk up and press Interact (E or the
## GATHER button). Each hit yields +1 of its resource, shakes, and drops
## leaves (trees). When depleted it hides, drops one bonus pickup, and
## respawns after respawn_delay seconds (60s by spec).

const RESPAWN_DELAY := 60.0
const INTERACT_RANGE := 80.0

const YIELD := {
	"tree": "wood",
	"rock": "stone",
	"bush": "berries",
	"mushroom": "mushrooms",
	"grass": "fiber",
}
const SPRITES := {
	"tree": "res://assets/sprites/tree.png",
	"rock": "res://assets/sprites/rock.png",
	"bush": "res://assets/sprites/bush.png",
	"mushroom": "res://assets/sprites/mushroom.png",
	"grass": "res://assets/sprites/grass.png",
}

var kind: String = "tree"
var active: bool = true
var hits_done: int = 0
var respawn_delay: float = RESPAWN_DELAY

var _respawn_left: float = 0.0
var _shake_tween: Tween = null
var _leaf_tex: Texture2D = preload("res://assets/sprites/leaf.png")

@onready var sprite: Sprite2D = $Sprite2D
@onready var shape: CollisionShape2D = $CollisionShape2D


func _ready() -> void:
	add_to_group("resource_nodes")
	_apply_kind()
	# Camera & World Visibility: soft ground shadow under tall objects
	# (trees, rocks) so they read as standing IN the jungle, not pasted
	# on it. Drawn first, under the sprite.
	if kind == "tree" or kind == "rock":
		var sh := Sprite2D.new()
		sh.name = "Shadow"
		sh.texture = load("res://assets/sprites/shadow.png")
		sh.position = Vector2(0, 16) if kind == "tree" else Vector2(0, 10)
		sh.scale = Vector2(1.3, 1.0) if kind == "tree" else Vector2(1.0, 0.8)
		add_child(sh)
		move_child(sh, 0)


func setup(p_kind: String) -> void:
	kind = p_kind
	if is_inside_tree():
		_apply_kind()


func _apply_kind() -> void:
	if SPRITES.has(kind):
		sprite.texture = load(SPRITES[kind])
	# Big sprite for trees, small centered sprite for the rest.
	if kind == "tree":
		sprite.position = Vector2(0, -8)
		shape.position = Vector2(0, 14)
		shape.shape = _rect(20, 12)
	elif kind == "rock":
		sprite.position = Vector2(0, 0)
		shape.position = Vector2(0, 6)
		shape.shape = _rect(28, 16)
	else:
		sprite.position = Vector2(0, 0)
		shape.position = Vector2(0, 4)
		shape.shape = _rect(22, 12)


func _rect(w: float, h: float) -> RectangleShape2D:
	var r := RectangleShape2D.new()
	r.size = Vector2(w, h)
	return r


func yield_item_id() -> String:
	return YIELD.get(kind, "wood")


func _process(delta: float) -> void:
	if not active and _respawn_left > 0.0:
		_respawn_left -= delta
		if _respawn_left <= 0.0:
			_respawn()


## One gather hit from the player. Returns true if the hit landed.
func hit(player: Player) -> bool:
	if not active:
		return false
	if player == null or player.inventory == null:
		return false
	var needed: int = player.inventory.hits_needed(kind)
	hits_done += 1
	player.inventory.add(yield_item_id(), 1)
	player.record_gathered(yield_item_id(), 1)
	_show_float_text(player, "+1 " + _yield_name())
	_shake()
	if kind == "tree":
		_drop_leaves()
	if hits_done >= needed:
		_deplete(player)
	return true


func _yield_name() -> String:
	var def: ItemData = null
	var p = get_tree().get_first_node_in_group("player")
	if p != null and p.inventory != null:
		def = p.inventory.get_def(yield_item_id())
	return def.display_name if def != null else yield_item_id()


func _show_float_text(_player: Player, text: String) -> void:
	var ft := FloatingText.new()
	ft.text = text
	ft.position = global_position + Vector2(-24, -30)
	get_parent().add_child(ft)


func _shake() -> void:
	if _shake_tween != null and _shake_tween.is_valid():
		_shake_tween.kill()
	sprite.position = Vector2(0, -8) if kind == "tree" else Vector2(0, 0)
	var base: Vector2 = sprite.position
	_shake_tween = create_tween()
	_shake_tween.tween_property(sprite, "position:x", base.x - 4.0, 0.06)
	_shake_tween.tween_property(sprite, "position:x", base.x + 4.0, 0.06)
	_shake_tween.tween_property(sprite, "position:x", base.x, 0.06)


func _drop_leaves() -> void:
	for i in 4:
		var leaf := Sprite2D.new()
		leaf.texture = _leaf_tex
		leaf.position = global_position + Vector2(randf_range(-14, 14), randf_range(-28, -8))
		get_parent().add_child(leaf)
		var tw := leaf.create_tween()
		tw.set_parallel(true)
		tw.tween_property(leaf, "position:y", leaf.position.y + randf_range(30, 50), 0.9)
		tw.tween_property(leaf, "position:x", leaf.position.x + randf_range(-12, 12), 0.9)
		tw.tween_property(leaf, "modulate:a", 0.0, 0.9)
		tw.chain().tween_callback(leaf.queue_free)


func _deplete(player: Player) -> void:
	active = false
	visible = false
	shape.set_deferred("disabled", true)
	# Bonus pickup: one extra of the resource, walk-over to collect.
	var pickup := ItemPickup.new_pickup(yield_item_id(), 1)
	pickup.position = global_position + Vector2(0, 10)
	get_parent().add_child(pickup)
	_respawn_left = respawn_delay


func _respawn() -> void:
	active = true
	hits_done = 0
	visible = true
	shape.set_deferred("disabled", false)


## Test hook: respawn immediately without waiting out the timer.
func force_respawn() -> void:
	_respawn_left = 0.0
	_respawn()
