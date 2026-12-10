extends CanvasLayer
## Ficha, objetivo, dica de interação, teclas e avisos.

const CONTROLS := "WASD mover · Shift correr · Espaço pular · Ctrl ou C esquivar · Mouse, Q ou ← → câmera · E interagir\nDuelo: J ou clique esq. soco · K ou clique dir. chute · R ou 1 técnica · X sair do treino · F6 testar outra natureza · F8 2× apaga o progresso"

@export var mission_id := "d_pergaminho_perdido"

var player: Node
var sheet: Label
var objective: Label
var prompt: Label
var toast: Label
var controls: Label
var toast_time := 0.0
var reset_armed := 0.0


func _ready() -> void:
	sheet = _panel_label(Vector2(16, 16), HORIZONTAL_ALIGNMENT_LEFT, 18)
	objective = _panel_label(Vector2(-16, 16), HORIZONTAL_ALIGNMENT_RIGHT, 18)
	objective.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_KEEP_SIZE, 16)
	objective.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	prompt = _panel_label(Vector2.ZERO, HORIZONTAL_ALIGNMENT_CENTER, 24)
	prompt.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_KEEP_SIZE, 110)
	prompt.grow_horizontal = Control.GROW_DIRECTION_BOTH
	prompt.grow_vertical = Control.GROW_DIRECTION_BEGIN
	toast = _panel_label(Vector2.ZERO, HORIZONTAL_ALIGNMENT_CENTER, 26)
	toast.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP, Control.PRESET_MODE_KEEP_SIZE, 200)
	toast.grow_horizontal = Control.GROW_DIRECTION_BOTH
	toast.modulate = Color(1, 0.92, 0.6)
	controls = _panel_label(Vector2.ZERO, HORIZONTAL_ALIGNMENT_CENTER, 15)
	controls.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_KEEP_SIZE, 14)
	controls.grow_horizontal = Control.GROW_DIRECTION_BOTH
	controls.grow_vertical = Control.GROW_DIRECTION_BEGIN
	controls.text = CONTROLS
	toast.visible = false
	GameState.profile_changed.connect(_refresh)
	GameState.mission_state_changed.connect(_on_mission_state_changed)
	GameState.notify.connect(show_toast)
	_refresh()


func _panel_label(pos: Vector2, align: HorizontalAlignment, size: int) -> Label:
	var l := Label.new()
	l.position = pos
	l.horizontal_alignment = align
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	l.add_theme_constant_override("outline_size", 6)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.06, 0.05, 0.55)
	sb.set_corner_radius_all(6)
	sb.set_content_margin_all(8)
	l.add_theme_stylebox_override("normal", sb)
	add_child(l)
	return l


func _on_mission_state_changed(_id: String, _state: String) -> void:
	_refresh()


func _refresh() -> void:
	var p := GameState.profile
	var nature := GameState.nature_label(GameState.nature_id())
	sheet.text = "%s\nGraduação: %s\nNatureza: %s\nNível %d   ·   XP %d\nPontos de treino: %d\nMissões D concluídas: %d" % [
		p.get("name", "Estudante"), GameState.rank_name(), nature if nature != "" else "a sortear", int(p.get("level", 1)), int(p.get("xp", 0)),
		int(p.get("training_points", 0)), int(p.get("missions_completed", {}).get("D", 0))]
	var m := GameState.get_mission(mission_id)
	objective.text = "Missão D · %s\n%s" % [m.get("title", ""), GameState.get_objective_text(mission_id)]


func show_toast(text: String) -> void:
	if toast.visible and toast_time > 2.0:
		toast.text += "\n" + text
	else:
		toast.text = text
	toast.visible = true
	toast_time = 3.5


func _process(delta: float) -> void:
	var t := ""
	if player and is_instance_valid(player):
		t = player.current_prompt()
	prompt.text = t
	prompt.visible = t != ""
	if toast_time > 0.0:
		toast_time -= delta
		if toast_time <= 0.0:
			toast.visible = false
	reset_armed = maxf(reset_armed - delta, 0.0)
	if Input.is_action_just_pressed("reset_save"):
		if reset_armed > 0.0:
			GameState.delete_save()
			get_tree().change_scene_to_file("res://scenes/boot.tscn")
		else:
			reset_armed = 3.0
			show_toast("Aperte F8 de novo para apagar o progresso e criar outro estudante")
