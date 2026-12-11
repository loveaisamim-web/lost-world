extends StaticBody2D
class_name NPC
## Phase 4 NPC. Stands in the world; the player talks by pressing
## Interact (E / GATHER) nearby. Dialogue lives in DialogueUI (HUD).
## known = the player has spoken to them (shows a gold dot on the minimap).

const SPRITES := {
	"nara": "res://assets/sprites/nara.png",
	"bram": "res://assets/sprites/bram.png",
	"pip": "res://assets/sprites/pip.png",
}
const NAMES := {
	"nara": "Elder Nara",
	"bram": "Bram the Trader",
	"pip": "Pip",
}

var npc_id: String = "nara"
var display_name: String = "Elder Nara"
var known := false
# Pip only: walks to the hidden grove after being fed.
var walking_to: Vector2 = Vector2.INF
var walk_speed := 90.0

@onready var sprite: Sprite2D = $Sprite2D


func _ready() -> void:
	add_to_group("npcs")
	# Camera & World Visibility: soft ground shadow under the NPC.
	var sh := Sprite2D.new()
	sh.name = "Shadow"
	sh.texture = load("res://assets/sprites/shadow.png")
	sh.position = Vector2(0, 16)
	add_child(sh)
	move_child(sh, 0)
	display_name = NAMES.get(npc_id, npc_id.capitalize())
	if SPRITES.has(npc_id):
		sprite.texture = load(SPRITES[npc_id])


func setup(p_id: String) -> void:
	npc_id = p_id
	if is_inside_tree():
		_ready()


func _process(delta: float) -> void:
	if walking_to == Vector2.INF:
		return
	var to: Vector2 = walking_to - global_position
	if to.length() < 8.0:
		walking_to = Vector2.INF
		_on_arrived()
		return
	var dir := to.normalized()
	global_position += dir * walk_speed * delta
	sprite.flip_h = dir.x < 0.0


func _on_arrived() -> void:
	# Pip reached the hidden grove: treasure appears.
	# (NPCs live under the map's Obstacles node, so reach the map
	# through the current scene, not the direct parent.)
	var map = get_tree().current_scene
	if map != null and map.has_method("spawn_pip_treasure"):
		map.spawn_pip_treasure(global_position)
	var ft := FloatingText.new()
	ft.text = "Pip found treasure!"
	ft.position = global_position + Vector2(-40, -30)
	get_parent().add_child(ft)
