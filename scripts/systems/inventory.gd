extends Node
class_name Inventory
## Data-driven inventory. Items are defined in res://resources/items/*.tres
## (ItemData). Stacks cap at the item's max_stack (99 for Phase 2 items).
## Tools can be equipped; the equipped tool speeds up gathering.
## No save/load in Phase 2 — inventory lives for the session only.

signal changed

var items: Dictionary = {}  # item_id -> count
var equipped_tool_id: String = ""

var _defs: Dictionary = {}  # item_id -> ItemData


func _ready() -> void:
	_load_defs()


func _load_defs() -> void:
	var dir := DirAccess.open("res://resources/items")
	if dir == null:
		push_warning("Inventory: no resources/items/ folder")
		return
	dir.list_dir_begin()
	var fname := dir.get_next()
	while fname != "":
		if fname.ends_with(".tres"):
			var def: ItemData = load("res://resources/items/" + fname)
			if def != null and def.id != "":
				_defs[def.id] = def
		fname = dir.get_next()
	dir.list_dir_end()


func get_def(item_id: String) -> ItemData:
	return _defs.get(item_id, null)


func has_def(item_id: String) -> bool:
	return _defs.has(item_id)


## Add up to max_stack. Returns the amount actually added.
func add(item_id: String, amount: int = 1) -> int:
	var def: ItemData = get_def(item_id)
	if def == null:
		push_warning("Inventory.add: unknown item '%s'" % item_id)
		return 0
	if amount <= 0:
		return 0
	var current: int = items.get(item_id, 0)
	var room: int = def.max_stack - current
	var to_add: int = mini(amount, room)
	if to_add > 0:
		items[item_id] = current + to_add
		changed.emit()
	return to_add


## Remove items. Returns false (and removes nothing) when not enough held.
func remove(item_id: String, amount: int = 1) -> bool:
	var current: int = items.get(item_id, 0)
	if amount <= 0 or current < amount:
		return false
	var left: int = current - amount
	if left <= 0:
		items.erase(item_id)
	else:
		items[item_id] = left
	if equipped_tool_id == item_id and not items.has(item_id):
		equipped_tool_id = ""
	changed.emit()
	return true


func count(item_id: String) -> int:
	return items.get(item_id, 0)


func total_count() -> int:
	var total := 0
	for v in items.values():
		total += v
	return total


func clear() -> void:
	items.clear()
	equipped_tool_id = ""
	changed.emit()


## Equip a tool the player owns (pass "" to unequip). Returns success.
func equip(item_id: String) -> bool:
	if item_id == "":
		equipped_tool_id = ""
		changed.emit()
		return true
	var def: ItemData = get_def(item_id)
	if def == null or def.kind != "tool":
		return false
	if count(item_id) <= 0:
		return false
	equipped_tool_id = item_id
	changed.emit()
	return true


func equipped_name() -> String:
	if equipped_tool_id == "":
		return "Bare Hands"
	var def: ItemData = get_def(equipped_tool_id)
	return def.display_name if def != null else equipped_tool_id


## Hits needed to deplete a node of this kind with the equipped tool.
## Bare hands are slower; the right tool is faster (spec: hatchet -> trees,
## pickaxe -> rocks). Bush/mushroom/grass are always quick.
func hits_needed(node_kind: String) -> int:
	match node_kind:
		"tree":
			if equipped_tool_id == "wooden_hatchet" or equipped_tool_id == "stone_hatchet":
				return 2
			return 3
		"rock":
			if equipped_tool_id == "wooden_pickaxe":
				return 2
			return 3
		"bush":
			return 2
		"mushroom", "grass":
			return 1
	return 3
