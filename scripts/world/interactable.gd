extends StaticBody2D
class_name Interactable
## Phase 4 world interactables: Bram's lost crate and the Sun Relic.
## The player interacts with E / GATHER nearby (priority below NPCs,
## above resource nodes — see Player.try_interact).

const SPRITES := {
	"crate": "res://assets/sprites/crate.png",
	"relic": "res://assets/sprites/items/icon_sun_relic.png",
}

var kind: String = "crate"
var collected := false

@onready var sprite: Sprite2D = $Sprite2D


func _ready() -> void:
	add_to_group("interactables")
	if SPRITES.has(kind):
		sprite.texture = load(SPRITES[kind])
		if kind == "relic":
			sprite.scale = Vector2(1.5, 1.5)


func setup(p_kind: String) -> void:
	kind = p_kind
	if is_inside_tree():
		_ready()


## Interact. Returns true when something happened.
func interact(player: Player) -> bool:
	if collected:
		return false
	if kind == "crate":
		collected = true
		visible = false
		if player.quests != null:
			player.quests.register_found("crate")
		_show_text(player, "Found Bram's Lost Crate! Take word back to Bram.")
		return true
	if kind == "relic":
		var q = player.quests
		var skeletons: int = int(q.kills.get("skeleton", 0)) if q != null else 0
		if skeletons < 2:
			_show_text(player, "Two skeleton guardians still stand watch. Defeat them first.")
			return true
		collected = true
		visible = false
		player.inventory.add("sun_relic", 1)
		if q != null:
			q.register_collect("sun_relic")
		_show_text(player, "Sun Relic 1/3 — the Heart of the Island stirs...")
		return true
	return false


func _show_text(player: Player, text: String) -> void:
	var ft := FloatingText.new()
	ft.text = text
	ft.position = global_position + Vector2(-80, -30)
	get_parent().add_child(ft)
