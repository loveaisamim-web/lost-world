extends Resource
class_name RecipeData
## Data for one crafting recipe. Lives in res://resources/recipes/*.tres.
## ingredients: { item_id: count, ... }. result_id must exist in resources/items/.

@export var id: String = ""
@export var display_name: String = ""
@export var description: String = ""
@export var result_id: String = ""
@export var ingredients: Dictionary = {}
## Quest id that must be COMPLETED before this recipe unlocks
## ("" = always available). Health Potion needs SQ03 Herbal Help.
@export var locked_by: String = ""
