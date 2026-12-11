extends Area2D
class_name ItemPickup
## A dropped resource on the ground. Auto-collects when the player walks
## over it (body_entered). No enemy drops in Phase 2 — pickups come from
## depleted resource nodes (one bonus item each).

var item_id: String = ""
var amount: int = 1

var _collected := false


static func new_pickup(p_item_id: String, p_amount: int = 1) -> ItemPickup:
	var p := ItemPickup.new()
	p.item_id = p_item_id
	p.amount = p_amount
	return p


func _ready() -> void:
	add_to_group("item_pickups")
	collision_layer = 0
	collision_mask = 2  # player is on layer 2
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 20.0
	shape.shape = circle
	add_child(shape)
	var spr := Sprite2D.new()
	var def: ItemData = null
	var player = get_tree().get_first_node_in_group("player")
	if player != null and player.inventory != null:
		def = player.inventory.get_def(item_id)
	if def != null and def.icon != null:
		spr.texture = def.icon
		spr.scale = Vector2(1.5, 1.5)
	add_child(spr)
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node2D) -> void:
	if _collected:
		return
	if not body.is_in_group("player"):
		return
	var player: Player = body as Player
	if player == null or player.inventory == null:
		return
	_collected = true
	var added: int = player.inventory.add(item_id, amount)
	if added > 0:
		player.record_gathered(item_id, added)
		var def: ItemData = player.inventory.get_def(item_id)
		var label: String = def.display_name if def != null else item_id
		var ft := FloatingText.new()
		ft.text = "+%d %s" % [added, label]
		ft.position = global_position + Vector2(-24, -24)
		get_parent().add_child(ft)
	queue_free()
