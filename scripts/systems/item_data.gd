extends Resource
class_name ItemData
## Data for one item. Lives in res://resources/items/*.tres.
## kind: "resource" (gatherable material) or "tool" (crafted, equippable).

@export var id: String = ""
@export var display_name: String = ""
@export var description: String = ""
@export var icon: Texture2D = null
@export var max_stack: int = 99
@export var kind: String = "resource"
## Attack value from spec section 7 (stored even though combat is Phase 3).
@export var attack: int = 0
## Defense value (shields / armor, Phase 3+).
@export var defense: int = 0
## Food values (Phase 3 survival): restored when eaten. 0 = not food.
@export var hunger_restore: int = 0
@export var thirst_restore: int = 0
@export var heal: int = 0
