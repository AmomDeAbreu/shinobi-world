class_name Interactable
extends Area3D
## Base para áreas de interação: registra-se no jogador ao entrar e sair.


func _ready() -> void:
	collision_layer = 4
	collision_mask = 2
	monitorable = false
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)


func _on_body_entered(body: Node) -> void:
	if body.has_method("add_interactable"):
		body.add_interactable(self)


func _on_body_exited(body: Node) -> void:
	if body.has_method("remove_interactable"):
		body.remove_interactable(self)


func _exit_tree() -> void:
	for body in get_overlapping_bodies():
		if body.has_method("remove_interactable"):
			body.remove_interactable(self)


func get_prompt() -> String:
	return ""


func interact(_player: Node) -> void:
	pass
