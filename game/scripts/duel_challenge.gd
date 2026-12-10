extends Interactable
## Área junto ao rival: E desafia para o duelo de treino ou pede revanche.

var duel: Node


func is_available() -> bool:
	return duel != null and duel.state == "idle"


func get_prompt() -> String:
	if not is_available():
		return ""
	var tech := GameState.training_technique(duel.active_nature())
	var label := "%s: %s" % [GameState.nature_info(tech.get("nature", "")).get("jp", ""), tech.get("name", "")]
	if duel.last_result != "":
		return "[E] Revanche contra o rival  ·  técnica de treino %s" % label
	return "[E] Desafiar o rival (duelo de treino)  ·  técnica de treino %s" % label


func interact(_player: Node) -> void:
	if is_available():
		duel.start_duel()
