extends Control
## Menu inicial: Singleplayer → Novo jogo / Continuar, e Sair.
## Novo jogo com ficha existente pede confirmação; a ficha anterior só é
## substituída quando o criador confirmar (e fica em .bak). Continuar abre o
## pátio, ou o criador se a aparência ainda não foi confirmada.
## Mouse e teclado: ↑ ↓ (ou Tab) escolhem, Enter confirma, Esc volta.

signal scene_requested(path: String)

const CREATOR := "res://scenes/character_creator.tscn"
const BOOT := preload("res://scripts/boot.gd")

## Os testes desligam a troca de cena e a saída do jogo.
var change_scenes := true
var allow_quit := true
var last_target := ""
var page := ""   # "main", "singleplayer", "confirm"

var main_box: VBoxContainer
var sp_box: VBoxContainer
var confirm_box: VBoxContainer
var singleplayer_button: Button
var quit_button: Button
var new_button: Button
var continue_button: Button
var back_button: Button
var summary_label: Label
var confirm_label: Label
var confirm_yes: Button
var confirm_no: Button
var help_label: Label


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	# Voltou do criador sem confirmar: a ficha do disco continua valendo.
	if GameState.pending_new_game:
		GameState.cancel_new_game()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_build()
	show_page("main")


# -------------------------------------------------------------- interface

func _build() -> void:
	var bg := TextureRect.new()
	var grad := Gradient.new()
	grad.set_color(0, Color(0.13, 0.2, 0.22))
	grad.set_color(1, Color(0.42, 0.27, 0.18))
	var gt := GradientTexture2D.new()
	gt.gradient = grad
	gt.fill_from = Vector2(0, 0)
	gt.fill_to = Vector2(0, 1)
	bg.texture = gt
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_SCALE
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 18)
	center.add_child(col)
	var title := _label("Shinobi World", 72, Color(1.0, 0.9, 0.7))
	title.add_theme_constant_override("outline_size", 14)
	title.add_theme_color_override("font_outline_color", Color(0.1, 0.05, 0.02))
	col.add_child(title)
	col.add_child(_label("Academia ninja · versão local", 20, Color(0.85, 0.9, 0.88)))

	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.1, 0.1, 0.82)
	sb.set_corner_radius_all(12)
	sb.set_content_margin_all(22)
	panel.add_theme_stylebox_override("panel", sb)
	panel.custom_minimum_size = Vector2(460, 0)
	col.add_child(panel)
	var pages := VBoxContainer.new()
	panel.add_child(pages)

	main_box = _page(pages)
	singleplayer_button = _button(main_box, "Singleplayer", open_singleplayer)
	quit_button = _button(main_box, "Sair", quit_game)

	sp_box = _page(pages)
	sp_box.add_child(_label("Singleplayer", 26, Color(1, 0.88, 0.6)))
	new_button = _button(sp_box, "Novo jogo", new_game)
	continue_button = _button(sp_box, "Continuar", continue_game)
	summary_label = _label("", 16, Color(0.8, 0.92, 0.85))
	summary_label.custom_minimum_size = Vector2(410, 0)
	summary_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sp_box.add_child(summary_label)
	back_button = _button(sp_box, "Voltar", back)

	confirm_box = _page(pages)
	confirm_label = _label("", 18, Color(1, 0.85, 0.75))
	confirm_label.custom_minimum_size = Vector2(410, 0)
	confirm_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	confirm_box.add_child(confirm_label)
	confirm_yes = _button(confirm_box, "Sim, começar de novo", confirm_new_game)
	confirm_no = _button(confirm_box, "Cancelar", back)

	help_label = _label("↑ ↓ ou Tab escolher · Enter confirmar · Esc voltar · ou use o mouse", 16, Color(0.85, 0.85, 0.82))
	help_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_KEEP_SIZE, 24)
	help_label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	help_label.grow_vertical = Control.GROW_DIRECTION_BEGIN
	add_child(help_label)


func _page(parent: Control) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	parent.add_child(v)
	return v


func _button(parent: Control, text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(410, 54)
	b.add_theme_font_size_override("font_size", 24)
	b.focus_mode = Control.FOCUS_ALL
	b.pressed.connect(cb)
	parent.add_child(b)
	return b


func _label(t: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = t
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


func show_page(p: String) -> void:
	page = p
	main_box.visible = p == "main"
	sp_box.visible = p == "singleplayer"
	confirm_box.visible = p == "confirm"
	match p:
		"main":
			singleplayer_button.grab_focus()
		"singleplayer":
			_refresh_singleplayer()
			(continue_button if not continue_button.disabled else new_button).grab_focus()
		"confirm":
			confirm_no.grab_focus()


func _refresh_singleplayer() -> void:
	var ok := GameState.can_continue()
	continue_button.disabled = not ok
	# Botão desabilitado não recebe foco pelo teclado.
	continue_button.focus_mode = Control.FOCUS_ALL if ok else Control.FOCUS_NONE
	if ok:
		summary_label.text = "Ficha salva: " + GameState.profile_summary()
	else:
		summary_label.text = "Nenhuma ficha salva. Comece um Novo jogo."


# ----------------------------------------------------------------- ações

func open_singleplayer() -> void:
	show_page("singleplayer")


## Novo jogo: com ficha existente, pede confirmação antes de sobrescrever.
func new_game() -> void:
	if GameState.can_continue():
		confirm_label.text = "Já existe uma ficha:\n%s\n\nComeçar de novo substitui essa ficha quando você confirmar o novo estudante no criador. A anterior fica guardada como cópia de segurança (.bak)." % GameState.profile_summary()
		show_page("confirm")
		return
	_start_new_game()


func confirm_new_game() -> void:
	_start_new_game()


func _start_new_game() -> void:
	GameState.begin_new_game()
	_go(CREATOR)


func continue_game() -> void:
	if not GameState.can_continue():
		return
	_go(BOOT.target_scene())


func back() -> void:
	match page:
		"confirm":
			show_page("singleplayer")
		"singleplayer":
			show_page("main")


func quit_game() -> void:
	if allow_quit:
		get_tree().quit()


func _go(path: String) -> void:
	last_target = path
	scene_requested.emit(path)
	if change_scenes:
		get_tree().change_scene_to_file.call_deferred(path)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		back()
		get_viewport().set_input_as_handled()
