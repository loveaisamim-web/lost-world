extends Resource
class_name QuestData
## Data for one quest. Lives in res://resources/quests/*.tres.
## Objectives are dictionaries with a "type" key:
##   gather  {item, count}  — gather that many (player.gathered counts)
##   talk    {npc}          — talk to an NPC (nara / bram / pip)
##   kill    {kind, count}  — defeat that many enemies of a kind
##   collect {item}         — pick up a special item (Sun Relic)
##   deliver {item, count, npc} — hand items to an NPC in dialogue
##   find    {target}       — interact with a world object (crate)
##   build   {building}     — construct a building (Phase 5)
##   cook    {item, count}  — cook food at a campfire (Phase 5)
## Rewards: {xp, gold, item, item_count}. Prerequisites: quest ids that
## must be COMPLETED first. auto_start quests begin on New Game.

@export var id: String = ""
@export var display_name: String = ""
@export var description: String = ""
@export var objectives: Array[Dictionary] = []
@export var rewards: Dictionary = {}
@export var prerequisites: Array[String] = []
@export var auto_start: bool = false
