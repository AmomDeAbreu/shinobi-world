extends Interactable
## Círculo de treino do exame Genin (etapa 2 · docs/ROADMAP.md).
## Dentro do círculo, fora do duelo, a tecla de técnica (R ou 1) usa Fluxo de
## Chakra. A promoção em si fica em GameState.take_genin_exam(); este nó só
## confere a posição, chama a transição e mostra a luz.
## Estados da luz: apagado (falta a técnica), pulsando (pronto para o exame),
## dourado e firme (Genin).

signal exam_passed

const COLOR_IDLE := Color(0.55, 0.62, 0.7)
const COLOR_READY := Color(0.35, 0.85, 1.0)
const COLOR_GENIN := Color(1.0, 0.8, 0.3)

var radius := 1.05
var player: CharacterBody3D
## Duelo de treino do pátio (para não agir durante a luta e para trocar a
## mensagem de combate por uma do exame).
var duel: Node
var ring: MeshInstance3D
var ring_mat: StandardMaterial3D
var disc_mat: StandardMaterial3D
var pillar: MeshInstance3D
var pillar_mat: StandardMaterial3D
var light: OmniLight3D
var t := 0.0
var burst := 0.0
var last_result := ""   # "passed", "no_technique", "already", "save_failed", "outside"


func _ready() -> void:
	super()
	# Para o combate poder ceder a tecla de técnica fora do duelo (ver relatório).
	add_to_group("usa_tecnica_fora_do_duelo")
	var cfg := GameState.exam_config()
	radius = float(cfg.get("circle_radius", radius))
	var shape := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = radius
	cyl.height = 2.0
	shape.shape = cyl
	shape.position.y = 1.0
	add_child(shape)
	_build_visual()
	GameState.profile_changed.connect(_refresh)
	_refresh()


func _build_visual() -> void:
	# Disco no chão
	var disc := MeshInstance3D.new()
	disc.name = "Disc"
	var dm := CylinderMesh.new()
	dm.top_radius = radius
	dm.bottom_radius = radius
	dm.height = 0.02
	disc.mesh = dm
	disc.position.y = 0.015
	disc_mat = StandardMaterial3D.new()
	disc_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	disc_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	disc.material_override = disc_mat
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(disc)
	# Anel luminoso na borda
	ring = MeshInstance3D.new()
	ring.name = "Ring"
	var tm := TorusMesh.new()
	tm.inner_radius = radius - 0.07
	tm.outer_radius = radius + 0.05
	ring.mesh = tm
	ring.position.y = 0.04
	ring.scale.y = 0.35
	ring_mat = StandardMaterial3D.new()
	ring_mat.emission_enabled = true
	ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring.material_override = ring_mat
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ring)
	# Coluna de luz que aparece na ativação
	pillar = MeshInstance3D.new()
	pillar.name = "Pillar"
	var pm := CylinderMesh.new()
	pm.top_radius = radius * 0.8
	pm.bottom_radius = radius * 0.95
	pm.height = 3.2
	pillar.mesh = pm
	pillar.position.y = 1.6
	pillar_mat = StandardMaterial3D.new()
	pillar_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pillar_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pillar_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	pillar.material_override = pillar_mat
	pillar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pillar.visible = false
	add_child(pillar)
	light = OmniLight3D.new()
	light.name = "CircleLight"
	light.position.y = 0.6
	light.omni_range = radius * 3.0
	add_child(light)


## "idle", "ready" ou "genin".
func light_state() -> String:
	match GameState.academy_step():
		"genin":
			return "genin"
		"exam":
			return "ready"
	return "idle"


func _refresh() -> void:
	var c := COLOR_IDLE
	match light_state():
		"ready":
			c = COLOR_READY
		"genin":
			c = COLOR_GENIN
	ring_mat.albedo_color = c
	ring_mat.emission = c
	disc_mat.albedo_color = Color(c, 0.18)


func light_energy() -> float:
	return light.light_energy


func _process(delta: float) -> void:
	t += delta
	var st := light_state()
	var energy := 0.0
	match st:
		"ready":
			energy = 1.2 + 0.8 * (0.5 + 0.5 * sin(t * 3.0))
		"genin":
			energy = 1.6
	if burst > 0.0:
		burst = maxf(burst - delta, 0.0)
		energy += 6.0 * burst
		pillar.visible = burst > 0.0
		pillar_mat.albedo_color = Color(COLOR_GENIN if st == "genin" else COLOR_READY, 0.45 * minf(burst, 1.0))
		pillar.rotation.y += delta * 2.0
	light.light_energy = energy
	light.light_color = COLOR_GENIN if st == "genin" else COLOR_READY
	ring_mat.emission_energy_multiplier = 0.6 + energy
	_check_technique_key()


func _check_technique_key() -> void:
	if player == null or not is_instance_valid(player) or not player.input_enabled:
		return
	if duel and duel.has_method("is_fighting") and duel.is_fighting():
		return
	if Input.is_action_just_pressed("jutsu"):
		use_technique()


func player_inside() -> bool:
	if player == null or not is_instance_valid(player):
		return false
	var d := player.global_position - global_position
	return Vector2(d.x, d.z).length() <= radius


## Tecla de técnica fora do duelo. Dentro do círculo, tenta o exame; fora,
## só explica onde usar a técnica.
func use_technique() -> String:
	var tid := GameState.exam_technique()
	var tname: String = GameState.technique_info(tid).get("name", tid)
	if not player_inside():
		last_result = "outside"
		if GameState.academy_step() == "exam":
			_say("%s: use dentro do círculo de luz para o exame Genin" % tname, COLOR_READY)
		return last_result
	if GameState.is_genin():
		last_result = "already"
		_flash(0.6)
		_say("%s · você já é Genin" % tname, COLOR_GENIN)
		return last_result
	var reason := GameState.exam_block_reason()
	if reason != "":
		last_result = "no_technique"
		_say(reason + " (aperte T quando estiver disponível)", Color(0.85, 0.85, 0.85))
		return last_result
	if not GameState.take_genin_exam():
		last_result = "save_failed"
		_say("Não foi possível salvar o exame. Tente de novo.", Color(1, 0.55, 0.5))
		return last_result
	last_result = "passed"
	_flash(2.2)
	_say("%s no círculo! Exame aprovado" % tname, COLOR_GENIN)
	exam_passed.emit()
	return last_result


func _flash(seconds: float) -> void:
	burst = maxf(burst, seconds)
	pillar.visible = true


func _say(text: String, color: Color) -> void:
	# O combate também reage a R fora do duelo ("técnicas só no duelo"); a
	# mensagem do exame substitui a dele no mesmo quadro.
	if duel and duel.has_method("combat_message"):
		duel.combat_message(text, color)
	else:
		GameState.notify.emit(text)


func get_prompt() -> String:
	var tid := GameState.exam_technique()
	var tname: String = GameState.technique_info(tid).get("name", tid)
	match GameState.academy_step():
		"genin":
			return "Círculo de treino · você já é Genin"
		"exam":
			return "[R] Usar %s · Exame Genin" % tname
		"learn":
			return "Círculo do exame Genin · aprenda %s antes ([T])" % tname
	return "Círculo do exame Genin · conclua a missão D primeiro"


func interact(_player: Node) -> void:
	if GameState.academy_step() == "exam":
		_say("Use a técnica com R (ou 1) dentro do círculo", COLOR_READY)
	else:
		_say(get_prompt(), Color(0.9, 0.9, 0.9))
