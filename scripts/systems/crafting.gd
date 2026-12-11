extends Node
class_name Crafting
## Data-driven crafting. Recipes are defined in res://resources/recipes/*.tres
## (RecipeData), taken from spec section 7 — Phase 2 subset only:
## Wooden Hatchet, Wooden Pickaxe, Stone Hatchet, Torch, Fishing Rod.
## Fishing itself is NOT in this phase; the rod is only craftable.

var recipes: Array[RecipeData] = []

var _inventory: Inventory = null
var _quests: QuestManager = null


func setup(inventory: Inventory) -> void:
	_inventory = inventory
	_load_recipes()


## Quest-gated recipes (Health Potion needs SQ03) stay locked until the
## quest completes. Wired by the player after the QuestManager exists.
func set_quests(quests: QuestManager) -> void:
	_quests = quests


func is_locked(recipe: RecipeData) -> bool:
	if recipe == null or recipe.locked_by == "":
		return false
	if _quests == null:
		return true
	return not _quests.is_complete(recipe.locked_by)


func _load_recipes() -> void:
	var dir := DirAccess.open("res://resources/recipes")
	if dir == null:
		push_warning("Crafting: no resources/recipes/ folder")
		return
	dir.list_dir_begin()
	var fname := dir.get_next()
	while fname != "":
		if fname.ends_with(".tres"):
			var r: RecipeData = load("res://resources/recipes/" + fname)
			if r != null and r.id != "":
				recipes.append(r)
		fname = dir.get_next()
	dir.list_dir_end()
	recipes.sort_custom(func(a: RecipeData, b: RecipeData) -> bool: return a.id < b.id)


func get_recipe(recipe_id: String) -> RecipeData:
	for r in recipes:
		if r.id == recipe_id:
			return r
	return null


func can_craft(recipe: RecipeData) -> bool:
	if recipe == null or _inventory == null:
		return false
	if is_locked(recipe):
		return false
	if _inventory.get_def(recipe.result_id) == null:
		return false
	for item_id in recipe.ingredients:
		if _inventory.count(item_id) < int(recipe.ingredients[item_id]):
			return false
	return true


func missing_ingredients(recipe: RecipeData) -> Dictionary:
	var missing := {}
	if recipe == null or _inventory == null:
		return missing
	for item_id in recipe.ingredients:
		var need: int = int(recipe.ingredients[item_id])
		var have: int = _inventory.count(item_id)
		if have < need:
			missing[item_id] = need - have
	return missing


## Craft one item. Returns true on success. On failure nothing is consumed
## and nothing is added — it fails gracefully, never crashes.
func craft(recipe_id: String) -> bool:
	var recipe := get_recipe(recipe_id)
	if recipe == null:
		push_warning("Crafting.craft: unknown recipe '%s'" % recipe_id)
		return false
	if _inventory == null:
		return false
	if not can_craft(recipe):
		return false
	for item_id in recipe.ingredients:
		if not _inventory.remove(item_id, int(recipe.ingredients[item_id])):
			# Should not happen (can_craft checked), but never half-consume.
			push_warning("Crafting.craft: ingredient vanished mid-craft '%s'" % recipe_id)
			return false
	_inventory.add(recipe.result_id, 1)
	# Auto-equip a newly crafted tool so gathering is faster right away.
	var def: ItemData = _inventory.get_def(recipe.result_id)
	if def != null and def.kind == "tool":
		_inventory.equip(recipe.result_id)
	return true
