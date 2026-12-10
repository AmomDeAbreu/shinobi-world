extends Node
## Cena inicial: abre o criador até a aparência ser confirmada; depois, o pátio.

const CREATOR := "res://scenes/character_creator.tscn"
const COURT := "res://scenes/main.tscn"


func _ready() -> void:
	get_tree().change_scene_to_file.call_deferred(target_scene())


static func target_scene() -> String:
	return CREATOR if GameState.needs_character_creation() else COURT
