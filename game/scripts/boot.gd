extends Node
## Roteador: abre o criador até a aparência ser confirmada; depois, o pátio.
## A cena inicial do jogo é o menu (scenes/main_menu.tscn); Continuar e F8 usam
## este roteador.

const CREATOR := "res://scenes/character_creator.tscn"
const COURT := "res://scenes/main.tscn"


func _ready() -> void:
	get_tree().change_scene_to_file.call_deferred(target_scene())


static func target_scene() -> String:
	return CREATOR if GameState.needs_character_creation() else COURT
