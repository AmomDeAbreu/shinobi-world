extends Node3D
## Duelo de treino solo no pátio da Academia (rodada 1B/1C).
## Entrar, lutar e sair não grava nada: missão D, aparência e saldo ficam
## como estavam. A técnica da natureza é só emprestada durante o duelo.

signal duel_started
signal duel_finished(result: String)

const RIVAL_SCRIPT := preload("res://scripts/rival.gd")

var player: CharacterBody3D
var rival: CharacterBody3D
var area: Area3D
var hud: CanvasLayer
var state := "idle"   # idle, fight, result
var result_timer := 0.0
var last_result := ""
var wins := 0
var losses := 0
## Modo de teste (F6): experimenta outra natureza só neste treino.
var nature_override := ""
var seed_value := -1

# Interface do duelo
var rival_bar: ProgressBar
var hp_bar: ProgressBar
var chakra_bar: ProgressBar
var tech_label: Label
## Indicador de queimadura do Katon sob a vida do rival.
var burn_label: Label
var banner: Label
var combat_text: Label
var combat_text_time := 0.0
var panel_root: Control


func setup(p: CharacterBody3D) -> void:
	player = p
	add_to_group("duel_messages")
	var cfg: Dictionary = GameState.combat.get("arena", {})
	var post_arr: Array = cfg.get("rival_post", [-2.4, 0, 3.6])
	rival = RIVAL_SCRIPT.new()
	rival.name = "Rival"
	rival.post = Vector3(post_arr[0], post_arr[1], post_arr[2])
	rival.post_yaw = deg_to_rad(float(cfg.get("rival_facing_deg", 90)))
	rival.effects_root = self
	add_child(rival)
	rival.defeated.connect(_on_rival_defeated)
	rival.hp_changed.connect(_refresh_bars)
	area = preload("res://scripts/duel_challenge.gd").new()
	area.duel = self
	var cs := CollisionShape3D.new()
	var sph := SphereShape3D.new()
	sph.radius = 1.7
	cs.shape = sph
	cs.position.y = 0.8
	area.add_child(cs)
	rival.add_child(area)
	player.combat.defeated.connect(_on_player_defeated)
	player.combat.message.connect(combat_message)
	player.combat.changed.connect(_refresh_bars)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--natureza="):
			nature_override = a.trim_prefix("--natureza=")
	_build_hud()


func active_nature() -> String:
	return nature_override if GameState.nature_ids().has(nature_override) else GameState.nature_id()


func is_fighting() -> bool:
	return state == "fight"


func start_duel() -> bool:
	if state == "fight":
		return false
	_clear_effects()
	state = "fight"
	last_result = ""
	var c = player.combat
	c.reset_vitals()
	c.technique = GameState.training_technique(active_nature())
	c.target = rival
	c.effects_root = self
	c.in_duel = true
	player.input_enabled = true
	rival.reset_after_duel()
	rival.begin_fight(player, seed_value)
	banner.visible = false
	panel_root.visible = true
	_refresh_bars()
	combat_message("Duelo de treino! Técnica de treino: %s" % c.technique_label(), Color(1, 0.92, 0.6))
	duel_started.emit()
	return true


func leave_duel() -> void:
	if state != "fight":
		return
	_finish("left")


func _on_rival_defeated() -> void:
	if state == "fight":
		wins += 1
		_finish("won")


func _on_player_defeated() -> void:
	if state == "fight":
		losses += 1
		_finish("lost")


func _finish(result: String) -> void:
	state = "result"
	last_result = result
	result_timer = 2.2
	rival.end_fight(result == "lost")
	var c = player.combat
	c.in_duel = false
	# A técnica emprestada não vira técnica aprendida.
	c.technique = {}
	c.target = null
	match result:
		"won":
			_show_banner("Vitória!\n[E] junto ao rival: revanche", Color(1, 0.88, 0.4))
		"lost":
			_show_banner("Derrota\n[E] junto ao rival: revanche", Color(1, 0.55, 0.5))
		_:
			_show_banner("Treino encerrado", Color(0.9, 0.9, 0.9))
	duel_finished.emit(result)


func _show_banner(t: String, col: Color) -> void:
	banner.text = t
	banner.modulate = col
	banner.visible = true


func _clear_effects() -> void:
	for n in get_children():
		if n is JutsuFx.Projectile or n is JutsuFx.EarthWall or n is JutsuFx.Wave or n is JutsuFx.Gust or n is JutsuFx.Sparks:
			n.queue_free()


func _physics_process(delta: float) -> void:
	if state == "result":
		result_timer -= delta
		if result_timer <= 0.0:
			state = "idle"
			player.combat.reset_vitals()
			rival.reset_after_duel()
			_clear_effects()
			panel_root.visible = false
			banner.visible = false


func _process(delta: float) -> void:
	if player and player.input_enabled:
		if state == "fight" and Input.is_action_just_pressed("leave_training"):
			leave_duel()
		elif state == "idle" and Input.is_action_just_pressed("test_nature"):
			cycle_test_nature()
	if combat_text_time > 0.0:
		combat_text_time -= delta
		if combat_text_time <= 0.0:
			combat_text.visible = false
	if state == "fight":
		_refresh_tech()
	_refresh_burn()


func _refresh_burn() -> void:
	if burn_label == null:
		return
	var on: bool = state == "fight" and rival.is_burning()
	burn_label.visible = on
	if on:
		burn_label.text = "Queimando · %.1f s · %d de dano por tick" % [rival.burn_left, int(rival.burn_damage)]


func cycle_test_nature() -> void:
	var ids := GameState.nature_ids()
	var cur := active_nature()
	var i := (ids.find(cur) + 1) % ids.size()
	nature_override = ids[i]
	var own := GameState.nature_id()
	combat_message("Teste: treino com %s%s (a ficha não muda)" % [GameState.nature_label(nature_override),
		" · sua natureza" if nature_override == own else ""], Color(0.8, 0.9, 1))


func combat_message(text: String, color: Color) -> void:
	combat_text.text = text
	combat_text.modulate = color
	combat_text.visible = true
	combat_text_time = 1.6


# ----------------------------------------------------------- interface

func _build_hud() -> void:
	hud = CanvasLayer.new()
	hud.name = "DuelHUD"
	hud.layer = 2
	add_child(hud)
	panel_root = Control.new()
	panel_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	panel_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel_root.visible = false
	hud.add_child(panel_root)
	# Vida do rival no topo, centralizada
	var rbox := _box(panel_root, Control.PRESET_CENTER_TOP, Vector2(-220, 16), Vector2(440, 0))
	_label(rbox, GameState.combat.get("rival", {}).get("name", "Rival de treino"), 18)
	rival_bar = _bar(rbox, Color(0.85, 0.25, 0.25), Vector2(420, 18))
	burn_label = _label(rbox, "", 15)
	burn_label.modulate = Color(1, 0.62, 0.25)
	burn_label.visible = false
	# Jogador embaixo à esquerda
	var pbox := _box(panel_root, Control.PRESET_BOTTOM_LEFT, Vector2(16, -190), Vector2(300, 0))
	_label(pbox, "Vida", 15)
	hp_bar = _bar(pbox, Color(0.35, 0.85, 0.4), Vector2(280, 16))
	_label(pbox, "Chakra", 15)
	chakra_bar = _bar(pbox, Color(0.3, 0.6, 1.0), Vector2(280, 16))
	# Técnica de treino embaixo à direita
	var tbox := _box(panel_root, Control.PRESET_BOTTOM_RIGHT, Vector2(-376, -190), Vector2(360, 0))
	tech_label = _label(tbox, "", 16)
	tech_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tech_label.custom_minimum_size = Vector2(340, 0)
	banner = Label.new()
	banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner.add_theme_font_size_override("font_size", 46)
	banner.add_theme_constant_override("outline_size", 12)
	banner.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	banner.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_KEEP_SIZE)
	banner.grow_horizontal = Control.GROW_DIRECTION_BOTH
	banner.grow_vertical = Control.GROW_DIRECTION_BOTH
	banner.visible = false
	hud.add_child(banner)
	combat_text = Label.new()
	combat_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	combat_text.add_theme_font_size_override("font_size", 26)
	combat_text.add_theme_constant_override("outline_size", 8)
	combat_text.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	combat_text.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP, Control.PRESET_MODE_KEEP_SIZE, 96)
	combat_text.grow_horizontal = Control.GROW_DIRECTION_BOTH
	combat_text.visible = false
	hud.add_child(combat_text)


func _box(parent: Control, preset: int, offset: Vector2, size: Vector2) -> VBoxContainer:
	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.06, 0.05, 0.6)
	sb.set_corner_radius_all(6)
	sb.set_content_margin_all(8)
	panel.add_theme_stylebox_override("panel", sb)
	panel.set_anchors_preset(preset)
	panel.position = Vector2.ZERO
	panel.offset_left = offset.x
	panel.offset_top = offset.y
	panel.offset_right = offset.x + size.x
	panel.offset_bottom = offset.y + 10
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(panel)
	var v := VBoxContainer.new()
	panel.add_child(v)
	return v


func _label(parent: Control, t: String, size: int) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_constant_override("outline_size", 5)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	parent.add_child(l)
	return l


func _bar(parent: Control, col: Color, size: Vector2) -> ProgressBar:
	var b := ProgressBar.new()
	b.custom_minimum_size = size
	b.show_percentage = false
	var fg := StyleBoxFlat.new()
	fg.bg_color = col
	fg.set_corner_radius_all(3)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0, 0, 0, 0.5)
	bg.set_corner_radius_all(3)
	b.add_theme_stylebox_override("fill", fg)
	b.add_theme_stylebox_override("background", bg)
	parent.add_child(b)
	return b


func _refresh_bars() -> void:
	if rival_bar == null:
		return
	rival_bar.max_value = rival.max_hp
	rival_bar.value = rival.hp
	var c = player.combat
	hp_bar.max_value = c.max_hp
	hp_bar.value = c.hp
	chakra_bar.max_value = c.max_chakra
	chakra_bar.value = c.chakra


func _refresh_tech() -> void:
	var c = player.combat
	var t: Dictionary = c.technique
	if t.is_empty():
		tech_label.text = ""
		return
	var cd := "pronta" if c.tech_cd <= 0.0 else "recarga %.1f s" % c.tech_cd
	if c.tech_cd <= 0.0 and c.chakra < float(t.get("chakra_cost", 20)):
		cd = "chakra insuficiente"
	var dodge := "pronta" if player.dodge_cd <= 0.0 else "%.1f s" % player.dodge_cd
	tech_label.text = "Técnica de treino\n%s  [R]  ·  %d chakra\n%s\nEsquiva [Ctrl/C]: %s%s" % [
		c.technique_label(), int(t.get("chakra_cost", 20)), cd, dodge,
		"\nContra-ataque liberado!" if c.counter_time > 0.0 else ""]
