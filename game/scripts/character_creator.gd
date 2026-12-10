extends Node3D
## Criador do estudante: prévia 3D giratória, rosto em destaque e
## “Entrar na Academia”. Cada escolha aparece na hora no mesmo StudentAvatar
## usado pelo jogador.

const COURT := "res://scenes/main.tscn"
const MENU := "res://scenes/main_menu.tscn"

var avatar: StudentAvatar
var turntable: Node3D
var camera: Camera3D
var face_mount: Node3D
var face_camera: Camera3D
var selection := {}
var name_edit: LineEdit
var error_label: Label
var enter_button: Button
var back_button: Button
var option_buttons := {}  # kind -> {id: Button}
var dragging := false
var panel_width := 400.0
## Os testes desligam a troca automática de cena.
var change_scene_on_confirm := true


func _ready() -> void:
	selection = StudentAvatar.sanitize(GameState.profile.get("appearance", {}))
	_build_stage()
	_build_ui()
	_refresh_buttons()
	enter_button.grab_focus.call_deferred()


# ---------------------------------------------------------------- palco

func _build_stage() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.88, 0.91, 0.86)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.85, 0.85, 0.9)
	env.ambient_light_energy = 0.6
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-35, 25, 0)
	key.light_energy = 0.9
	key.shadow_enabled = true
	add_child(key)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-15, -150, 0)
	fill.light_energy = 0.35
	add_child(fill)

	var disc := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.75
	cyl.bottom_radius = 0.8
	cyl.height = 0.06
	disc.mesh = cyl
	disc.position.y = -0.03
	var dm := StandardMaterial3D.new()
	dm.albedo_color = Color(0.62, 0.45, 0.32)
	disc.material_override = dm
	add_child(disc)

	turntable = Node3D.new()
	turntable.name = "Turntable"
	add_child(turntable)
	avatar = StudentAvatar.new()
	avatar.name = "PreviewAvatar"
	avatar.current = selection.duplicate()
	turntable.add_child(avatar)

	camera = Camera3D.new()
	camera.fov = 32
	camera.position = Vector3(0, 0.95, 4.1)
	add_child(camera)
	camera.look_at(Vector3(0, 0.78, 0))
	camera.h_offset = -0.45
	camera.current = true

	# Rosto: câmera presa ao giradiscos, sempre de frente para o estudante.
	face_mount = Node3D.new()
	face_mount.name = "FaceMount"
	turntable.add_child(face_mount)
	face_mount.look_at_from_position(Vector3(0, 1.31, 1.6), Vector3(0, 1.27, 0))


# --------------------------------------------------------------- interface

func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)

	var panel := PanelContainer.new()
	panel.position = Vector2(20, 20)
	panel.custom_minimum_size = Vector2(panel_width - 40, 0)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.13, 0.17, 0.16, 0.88)
	sb.set_corner_radius_all(10)
	sb.set_content_margin_all(18)
	panel.add_theme_stylebox_override("panel", sb)
	layer.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	panel.add_child(box)

	box.add_child(_label("Criar estudante", 30))
	if GameState.has_saved_profile and int(GameState.profile.get("xp", 0)) > 0:
		box.add_child(_label("Seu progresso será mantido: nível %d, %d XP, %d ponto(s)." % [
			int(GameState.profile["level"]), int(GameState.profile["xp"]), int(GameState.profile["training_points"])], 15, Color(0.75, 0.95, 0.8)))

	box.add_child(_label("Nome", 18))
	name_edit = LineEdit.new()
	name_edit.max_length = 24
	name_edit.placeholder_text = "Estudante"
	var current_name: String = GameState.profile.get("name", "Estudante")
	if current_name != "Estudante":
		name_edit.text = current_name
	box.add_child(name_edit)

	for kind in ["hair", "skin", "outfit"]:
		box.add_child(_label({"hair": "Cabelo", "skin": "Tom de pele", "outfit": "Roupa"}[kind], 18))
		var row: Container = HFlowContainer.new() if kind != "outfit" else VBoxContainer.new()
		row.add_theme_constant_override("h_separation", 8)
		row.add_theme_constant_override("v_separation", 6)
		box.add_child(row)
		option_buttons[kind] = {}
		for opt in StudentAvatar.catalog().get(kind, []):
			var b := Button.new()
			b.text = opt["label"]
			b.toggle_mode = true
			b.custom_minimum_size = Vector2(0 if kind == "outfit" else 150, 38)
			b.add_theme_font_size_override("font_size", 17)
			if kind == "skin":
				b.icon = _swatch(Color.html(opt["color"]))
			elif kind == "outfit":
				b.icon = _swatch(Color.html(opt["colors"]["Jacket"]), Color.html(opt["colors"]["Sash"]))
				b.alignment = HORIZONTAL_ALIGNMENT_LEFT
			var on := StyleBoxFlat.new()
			on.bg_color = Color(0.2, 0.3, 0.28)
			on.set_border_width_all(3)
			on.border_color = Color(1.0, 0.75, 0.35)
			on.set_corner_radius_all(6)
			on.content_margin_left = 8
			on.content_margin_right = 8
			b.add_theme_stylebox_override("pressed", on)
			b.add_theme_stylebox_override("hover_pressed", on)
			b.pressed.connect(select.bind(kind, opt["id"]))
			row.add_child(b)
			option_buttons[kind][opt["id"]] = b

	box.add_child(_label("Arraste a prévia ou use ← → para girar", 14, Color(0.8, 0.85, 0.85)))
	var rot := HBoxContainer.new()
	box.add_child(rot)
	for pair in [["⟲ Girar", -0.6], ["Frente", 0.0], ["Girar ⟳", 0.6]]:
		var b := Button.new()
		b.text = pair[0]
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var amount: float = pair[1]
		if amount == 0.0:
			b.pressed.connect(func(): turntable.rotation.y = 0.0)
		else:
			b.pressed.connect(func(): turntable.rotation.y += amount)
		rot.add_child(b)

	enter_button = Button.new()
	enter_button.text = "Entrar na Academia"
	enter_button.custom_minimum_size = Vector2(0, 52)
	enter_button.add_theme_font_size_override("font_size", 22)
	enter_button.pressed.connect(_on_enter_pressed)
	box.add_child(enter_button)
	back_button = Button.new()
	back_button.text = "Voltar ao menu (Esc)"
	back_button.add_theme_font_size_override("font_size", 16)
	back_button.pressed.connect(back_to_menu)
	box.add_child(back_button)
	box.add_child(_label("Tab ou ↑ ↓ escolhem · Enter confirma · Esc volta ao menu", 13, Color(0.8, 0.85, 0.85)))
	error_label = _label("", 15, Color(1, 0.55, 0.5))
	error_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(error_label)

	# Rosto em destaque, canto superior direito.
	var frame := PanelContainer.new()
	var fsb := StyleBoxFlat.new()
	fsb.bg_color = Color(0.13, 0.17, 0.16, 0.9)
	fsb.set_corner_radius_all(10)
	fsb.set_content_margin_all(6)
	frame.add_theme_stylebox_override("panel", fsb)
	frame.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	frame.position = Vector2(-20 - 312, 20)
	layer.add_child(frame)
	var fbox := VBoxContainer.new()
	frame.add_child(fbox)
	var svc := SubViewportContainer.new()
	svc.stretch = true
	svc.custom_minimum_size = Vector2(300, 300)
	fbox.add_child(svc)
	var sv := SubViewport.new()
	sv.msaa_3d = Viewport.MSAA_4X
	svc.add_child(sv)
	# A SubViewport compartilha o mundo 3D da cena. A câmera do rosto segue
	# o FaceMount, preso ao giradiscos, e fica sempre de frente para o rosto.
	face_camera = Camera3D.new()
	face_camera.fov = 30
	sv.add_child(face_camera)
	face_camera.current = true
	var follow := RemoteTransform3D.new()
	face_mount.add_child(follow)
	follow.remote_path = follow.get_path_to(face_camera)
	fbox.add_child(_label("Rosto", 15, Color(0.85, 0.9, 0.88)))


func _label(t: String, size: int, color := Color(0.95, 0.95, 0.92)) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = panel_width - 80
	return l


func _swatch(a: Color, b: Variant = null) -> ImageTexture:
	var img := Image.create(28, 28, false, Image.FORMAT_RGBA8)
	img.fill(a)
	if b != null:
		img.fill_rect(Rect2i(0, 18, 28, 10), b)
	return ImageTexture.create_from_image(img)


# ----------------------------------------------------------------- ações

## Aplica uma opção na prévia imediatamente.
func select(kind: String, id: String) -> void:
	selection[kind] = id
	selection = StudentAvatar.sanitize(selection)
	avatar.apply(selection)
	_refresh_buttons()


func _refresh_buttons() -> void:
	for kind in option_buttons:
		for id in option_buttons[kind]:
			option_buttons[kind][id].set_pressed_no_signal(selection.get(kind) == id)


func _on_enter_pressed() -> void:
	confirm()


## Grava a ficha; só entra no pátio se a gravação deu certo.
func confirm() -> bool:
	enter_button.disabled = true
	if not GameState.confirm_appearance(selection, name_edit.text):
		error_label.text = "Não foi possível salvar o estudante (%s). Tente de novo." % GameState.last_save_error
		enter_button.disabled = false
		return false
	if change_scene_on_confirm:
		get_tree().change_scene_to_file.call_deferred(COURT)
	return true


## Desiste da criação: a ficha do disco (se houver) continua como estava.
func back_to_menu() -> void:
	GameState.cancel_new_game()
	if change_scene_on_confirm:
		get_tree().change_scene_to_file.call_deferred(MENU)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		back_to_menu()
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		dragging = event.pressed and event.position.x > panel_width
	elif event is InputEventMouseMotion and dragging:
		turntable.rotation.y += event.relative.x * 0.01


func _process(delta: float) -> void:
	if name_edit and name_edit.has_focus():
		return
	var turn := Input.get_axis("cam_left", "cam_right")
	if turn != 0.0:
		turntable.rotation.y += turn * 2.0 * delta
