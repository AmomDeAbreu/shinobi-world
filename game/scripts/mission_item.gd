extends Interactable
## Pergaminho coletável. Existe no mapa enquanto a coleta não aconteceu.

const SCROLL_GLB := "res://assets/props/mission_scroll.glb"

@export var mission_id := "d_pergaminho_perdido"

var model_root: Node3D
var marker: Node3D
var t := 0.0


func _ready() -> void:
	super()
	model_root = Node3D.new()
	add_child(model_root)
	if ResourceLoader.exists(SCROLL_GLB):
		model_root.add_child((load(SCROLL_GLB) as PackedScene).instantiate())
	else:
		var mi := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.045
		cyl.bottom_radius = 0.045
		cyl.height = 0.28
		mi.mesh = cyl
		mi.rotation_degrees.z = 90
		mi.position.y = 0.05
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.93, 0.86, 0.66)
		mi.material_override = m
		model_root.add_child(mi)
	marker = preload("res://scripts/quest_marker.gd").new()
	marker.color = Color(0.35, 0.85, 1.0)
	marker.position.y = 1.1
	marker.beam = true
	add_child(marker)
	GameState.mission_state_changed.connect(_on_mission_state_changed)
	_refresh()


func _on_mission_state_changed(_id: String, _state: String) -> void:
	_refresh()


func _refresh() -> void:
	var s := GameState.get_mission_state(mission_id)
	if s == GameState.STATE_COLLECTED or s == GameState.STATE_COMPLETED:
		queue_free()
		return
	marker.visible = s == GameState.STATE_ACTIVE


func _process(delta: float) -> void:
	t += delta
	model_root.rotation.y = t * 0.8


func get_prompt() -> String:
	if GameState.get_mission_state(mission_id) == GameState.STATE_ACTIVE:
		return "[E] Recolher o pergaminho"
	return "Um pergaminho caído. Veja o quadro de missões primeiro."


func interact(_player: Node) -> void:
	if GameState.collect_mission_item(mission_id):
		GameState.notify.emit("Pergaminho recolhido! Volte ao quadro.")
