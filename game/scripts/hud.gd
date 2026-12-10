extends CanvasLayer
## Ficha, objetivo, dica de interação, teclas e avisos.
## Etapa 2: origem na ficha, cartão da técnica disponível (T aprende),
## próximo passo da Academia e anúncio da graduação Genin.

const CONTROLS := "WASD mover · Shift correr · Espaço pular · Ctrl ou C esquivar · Mouse, Q ou ← → câmera · E interagir · T aprender técnica · R ou 1 no círculo: exame Genin\nDuelo: J ou clique esq. soco · K ou clique dir. chute · R ou 1 técnica · X sair do treino · F6 testar outra natureza · F8 2× apaga o progresso"
const GENIN_COLOR := Color(1.0, 0.82, 0.35)

@export var mission_id := "d_pergaminho_perdido"

var player: Node
var sheet: Label
var objective: Label
var prompt: Label
var toast: Label
var controls: Label
var tech_card: PanelContainer
var tech_text: Label
var learn_button: Button
var announce_label: Label
var announce_time := 0.0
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
	_build_tech_card()
	_build_announce()
	GameState.profile_changed.connect(_refresh)
	GameState.mission_state_changed.connect(_on_mission_state_changed)
	GameState.notify.connect(show_toast)
	GameState.rank_changed.connect(_on_rank_changed)
	_refresh()
	if GameState.origin_to_reveal:
		GameState.origin_to_reveal = false
		show_toast("Sua origem foi sorteada!\n" + GameState.origin_text())


func _build_tech_card() -> void:
	tech_card = PanelContainer.new()
	tech_card.name = "TechniqueCard"
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.06, 0.12, 0.16, 0.82)
	sb.border_color = Color(0.35, 0.85, 1.0)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(8)
	sb.set_content_margin_all(10)
	tech_card.add_theme_stylebox_override("panel", sb)
	tech_card.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT, Control.PRESET_MODE_KEEP_SIZE, 16)
	tech_card.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	tech_card.grow_vertical = Control.GROW_DIRECTION_BOTH
	add_child(tech_card)
	var box := VBoxContainer.new()
	tech_card.add_child(box)
	tech_text = Label.new()
	tech_text.add_theme_font_size_override("font_size", 17)
	tech_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tech_text.custom_minimum_size = Vector2(330, 0)
	box.add_child(tech_text)
	learn_button = Button.new()
	learn_button.name = "LearnButton"
	learn_button.add_theme_font_size_override("font_size", 18)
	learn_button.focus_mode = Control.FOCUS_NONE
	learn_button.pressed.connect(try_learn)
	box.add_child(learn_button)


func _build_announce() -> void:
	announce_label = Label.new()
	announce_label.name = "Announcement"
	announce_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	announce_label.add_theme_font_size_override("font_size", 54)
	announce_label.add_theme_constant_override("outline_size", 14)
	announce_label.add_theme_color_override("font_outline_color", Color(0.1, 0.05, 0, 0.95))
	announce_label.modulate = GENIN_COLOR
	announce_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_KEEP_SIZE)
	announce_label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	announce_label.grow_vertical = Control.GROW_DIRECTION_BOTH
	announce_label.visible = false
	add_child(announce_label)


func _on_rank_changed(rank: String) -> void:
	if rank == GameState.RANK_GENIN:
		announce("GENIN!\nVocê se formou na Academia", 5.0)


## Anúncio grande no centro da tela.
func announce(text: String, seconds := 4.0) -> void:
	announce_label.text = text
	announce_label.visible = true
	announce_label.modulate.a = 1.0
	announce_time = seconds


## T ou clique no cartão: compra a técnica disponível pela única transição.
func try_learn() -> bool:
	var tid := GameState.exam_technique()
	if GameState.academy_step() != "learn":
		return false
	var reason := GameState.learn_block_reason(tid)
	if reason != "":
		show_toast(reason)
		return false
	return GameState.learn_technique(tid)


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
	var learned := []
	for tid in p.get("learned_techniques", []):
		learned.append(GameState.technique_info(tid).get("name", tid))
	sheet.text = "%s\nGraduação: %s\n%s\nNível %d   ·   XP %d\nPontos de treino: %d\nTécnicas: %s\nMissões D concluídas: %d" % [
		p.get("name", "Estudante"), GameState.rank_name() + (" · faixa da Academia" if GameState.is_genin() else ""), GameState.origin_text(), int(p.get("level", 1)), int(p.get("xp", 0)),
		int(p.get("training_points", 0)), ", ".join(learned) if learned.size() > 0 else "nenhuma",
		int(p.get("missions_completed", {}).get("D", 0))]
	sheet.add_theme_color_override("font_color", GENIN_COLOR if GameState.is_genin() else Color(1, 1, 1))
	var m := GameState.get_mission(mission_id)
	objective.text = "Missão D · %s\n%s" % [m.get("title", ""), GameState.get_objective_text(mission_id)]
	var next := next_step_text()
	if next != "":
		objective.text += "\n\nAcademia · %s" % next
	_refresh_tech_card()


## Próximo passo da primeira sessão (missão → técnica → exame → Genin).
func next_step_text() -> String:
	var tname: String = GameState.technique_info(GameState.exam_technique()).get("name", "")
	match GameState.academy_step():
		"learn":
			return "Aprenda %s: aperte T (custa %d ponto)" % [tname, GameState.technique_cost(GameState.exam_technique())]
		"exam":
			return "Exame Genin: vá ao círculo de luz (à direita da entrada)\ne use %s com R" % tname
		"genin":
			return "Graduação Genin conquistada! Novas missões em breve"
	return ""


func _refresh_tech_card() -> void:
	var tid := GameState.exam_technique()
	var t := GameState.technique_info(tid)
	var show := GameState.academy_step() == "learn" and not t.is_empty()
	tech_card.visible = show
	if not show:
		return
	var pts := int(GameState.profile.get("training_points", 0))
	var cost := GameState.technique_cost(tid)
	tech_text.text = "Técnica disponível · %s\n%s (%s)\nCusto: %d ponto de treino (você tem %d)\nEfeito: %s" % [
		"nível %d" % int(t.get("required_level", 2)), t.get("name", tid), t.get("category", ""), cost, pts, t.get("effect", "")]
	var reason := GameState.learn_block_reason(tid)
	learn_button.text = "[T] Aprender por %d ponto" % cost if reason == "" else reason
	learn_button.disabled = reason != ""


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
	if announce_time > 0.0:
		announce_time -= delta
		announce_label.modulate.a = clampf(announce_time, 0.0, 1.0)
		if announce_time <= 0.0:
			announce_label.visible = false
	if Input.is_action_just_pressed("learn_technique"):
		try_learn()
	reset_armed = maxf(reset_armed - delta, 0.0)
	if Input.is_action_just_pressed("reset_save"):
		if reset_armed > 0.0:
			GameState.delete_save()
			get_tree().change_scene_to_file("res://scenes/boot.tscn")
		else:
			reset_armed = 3.0
			show_toast("Aperte F8 de novo para apagar o progresso e criar outro estudante")
