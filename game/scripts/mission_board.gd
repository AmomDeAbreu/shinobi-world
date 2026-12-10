extends Interactable
## Área diante do quadro do pátio: aceita e entrega a missão.
## A área é separada do corpo sólido do quadro (montado em main.gd).

@export var mission_id := "d_pergaminho_perdido"

var marker: Node3D


func _ready() -> void:
	super()
	marker = preload("res://scripts/quest_marker.gd").new()
	marker.color = Color(1.0, 0.78, 0.2)
	marker.position = Vector3(0, 1.45, -0.5)
	add_child(marker)
	GameState.mission_state_changed.connect(_on_mission_state_changed)
	GameState.profile_changed.connect(_refresh)
	_refresh()


func _on_mission_state_changed(_id: String, _state: String) -> void:
	_refresh()


func _refresh() -> void:
	var s := GameState.get_mission_state(mission_id)
	marker.visible = s == GameState.STATE_AVAILABLE or s == GameState.STATE_COLLECTED


func get_prompt() -> String:
	var title: String = GameState.get_mission(mission_id).get("title", mission_id)
	match GameState.get_mission_state(mission_id):
		GameState.STATE_AVAILABLE:
			return "[E] Aceitar missão D: %s" % title
		GameState.STATE_ACTIVE:
			return "Quadro: o pergaminho ainda está perdido no pátio"
		GameState.STATE_COLLECTED:
			return "[E] Entregar o pergaminho"
		_:
			return "[E] Ver quadro de missões"


func interact(_player: Node) -> void:
	var title: String = GameState.get_mission(mission_id).get("title", mission_id)
	match GameState.get_mission_state(mission_id):
		GameState.STATE_AVAILABLE:
			if GameState.accept_mission(mission_id):
				GameState.notify.emit("Missão aceita: %s" % title)
		GameState.STATE_ACTIVE:
			GameState.notify.emit("Encontre o pergaminho perto dos postes de treino.")
		GameState.STATE_COLLECTED:
			GameState.deliver_mission(mission_id)
		_:
			# Passa pela mesma transição: ela recusa e não paga de novo.
			if not GameState.deliver_mission(mission_id):
				GameState.notify.emit("“%s” já foi entregue. Novas missões em breve." % title)
