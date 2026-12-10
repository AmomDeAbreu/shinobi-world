extends Node3D
## Pátio da Academia (M1). Liga a arte do Codex a colisões, luz, câmera,
## missão e interface. Coordenadas do INTEGRACAO.md (metros, Y para cima).

const COURT_GLB := "res://assets/environments/academy_court.glb"
const SCROLL_SCENE := preload("res://scenes/mission_scroll.tscn")
const MISSION_ID := "d_pergaminho_perdido"

const SPAWN := Vector3(0, 0.08, 3.8)
const SCROLL_POS := Vector3(-2.58, 0.04, -0.28)
const COURT_SIZE := Vector2(14, 11)
## Quadro: X 2.24–4.36, Z 0.32–0.84.
const BOARD_MIN := Vector3(2.24, 0.0, 0.32)
const BOARD_MAX := Vector3(4.36, 2.3, 0.84)
## Limites invisíveis: bloqueiam o jogador, mas não puxam a câmera.
const BOUNDS_LAYER := 8
const SOLID_GROUPS := ["academy", "fence", "garden", "noticeboard"]

@onready var player: CharacterBody3D = $Player
@onready var hud: CanvasLayer = $HUD

var uses_court_glb := false
var duel: Node3D
var exam: Area3D


func _ready() -> void:
	_build_environment()
	_build_floor_and_bounds()
	if ResourceLoader.exists(COURT_GLB):
		_load_court()
	else:
		_build_placeholder_court()
	_add_box_collider("BoardSolid", BOARD_MIN, BOARD_MAX)
	_spawn_scroll_if_needed()
	player.respawn_point = SPAWN
	player.global_position = SPAWN
	player.face_direction(PI)  # olhar para o prédio (Z negativo)
	hud.player = player
	duel = preload("res://scripts/training_duel.gd").new()
	duel.name = "TrainingDuel"
	add_child(duel)
	duel.setup(player)
	_build_exam_circle()


## Círculo do exame Genin (etapa 2). Posição em data/progression.json.
func _build_exam_circle() -> void:
	var cfg := GameState.exam_config()
	var pos: Array = cfg.get("circle_position", [4.1, 0.0, 3.3])
	exam = preload("res://scripts/genin_exam.gd").new()
	exam.name = "GeninExamCircle"
	exam.position = Vector3(pos[0], pos[1], pos[2])
	exam.player = player
	exam.duel = duel
	add_child(exam)


func _spawn_scroll_if_needed() -> void:
	var s := GameState.get_mission_state(MISSION_ID)
	if s == GameState.STATE_AVAILABLE or s == GameState.STATE_ACTIVE:
		var scroll: Node3D = SCROLL_SCENE.instantiate()
		scroll.name = "MissionScroll"
		scroll.position = SCROLL_POS
		add_child(scroll)


# -------------------------------------------------------------- cenário

func _build_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.22, 0.45, 0.85)
	sm.sky_horizon_color = Color(0.72, 0.82, 0.92)
	sm.ground_horizon_color = Color(0.72, 0.6, 0.45)
	sm.ground_bottom_color = Color(0.45, 0.33, 0.22)
	sky.sky_material = sm
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.62, 0.66, 0.75)
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, -35, 0)
	sun.light_color = Color(1.0, 0.93, 0.82)
	sun.light_energy = 0.8
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 40.0
	add_child(sun)


func _build_floor_and_bounds() -> void:
	var hx := COURT_SIZE.x / 2.0
	var hz := COURT_SIZE.y / 2.0
	# Piso simples 14 × 11 m com topo em Y = 0.
	_add_box_collider("Floor", Vector3(-hx - 1, -0.5, -hz - 1), Vector3(hx + 1, 0.0, hz + 1))
	# Limites invisíveis: mantém o estudante no pátio mesmo pela entrada sul.
	_add_box_collider("BoundN", Vector3(-hx - 1, 0, -hz - 0.5), Vector3(hx + 1, 4, -hz), null, BOUNDS_LAYER)
	_add_box_collider("BoundS", Vector3(-hx - 1, 0, hz), Vector3(hx + 1, 4, hz + 0.5), null, BOUNDS_LAYER)
	_add_box_collider("BoundW", Vector3(-hx - 0.5, 0, -hz), Vector3(-hx, 4, hz), null, BOUNDS_LAYER)
	_add_box_collider("BoundE", Vector3(hx, 0, -hz), Vector3(hx + 0.5, 4, hz), null, BOUNDS_LAYER)


func _add_box_collider(n: String, a: Vector3, b: Vector3, color: Variant = null, layer := 1) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = n
	body.collision_layer = layer
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = (b - a).abs()
	shape.shape = box
	body.add_child(shape)
	body.position = (a + b) / 2.0
	if color != null:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = box.size
		mi.mesh = bm
		var m := StandardMaterial3D.new()
		m.albedo_color = color
		mi.material_override = m
		body.add_child(mi)
	add_child(body)
	return body


func _load_court() -> void:
	var court: Node3D = (load(COURT_GLB) as PackedScene).instantiate()
	court.name = "AcademyCourt"
	add_child(court)
	uses_court_glb = true
	var made := 0
	for mi in court.find_children("*", "MeshInstance3D", true, false):
		if _needs_collision(mi as MeshInstance3D, court):
			(mi as MeshInstance3D).create_trimesh_collision()
			made += 1
	print("[Pátio] academy_court.glb carregado; colisões trimesh: %d" % made)


## Academy, Fence, Garden e Noticeboard viram sólidos. Do conjunto Courtyard
## só entram peças altas (postes, pedras); o chão fica com o piso em caixa.
func _needs_collision(mi: MeshInstance3D, root: Node) -> bool:
	var n: Node = mi
	var is_courtyard := false
	while n and n != root:
		var low := String(n.name).to_lower()
		for g in SOLID_GROUPS:
			if low.contains(g):
				return true
		if low.contains("courtyard"):
			is_courtyard = true
		n = n.get_parent()
	if is_courtyard and mi.mesh:
		var aabb: AABB = mi.global_transform * mi.get_aabb()
		return aabb.size.y > 0.3
	return false


func _build_placeholder_court() -> void:
	# Substituto até academy_court.glb chegar, na paleta da arte de referência.
	var sand := Color(0.78, 0.52, 0.3)
	var wall := Color(0.93, 0.86, 0.7)
	var roof := Color(0.72, 0.24, 0.16)
	var wood := Color(0.5, 0.33, 0.2)
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = COURT_SIZE
	mi.mesh = pm
	var m := StandardMaterial3D.new()
	m.albedo_color = sand
	mi.material_override = m
	add_child(mi)
	_add_box_collider("Academy", Vector3(-5, 0, -5.5), Vector3(5, 3.2, -3.4), wall)
	_add_box_collider("AcademyRoof", Vector3(-5.4, 3.2, -5.8), Vector3(5.4, 3.7, -3.0), roof)
	_add_box_collider("AcademySteps", Vector3(-1.2, 0, -3.4), Vector3(1.2, 0.25, -2.9), Color(0.7, 0.68, 0.64))
	_add_box_collider("BoardPanel", BOARD_MIN + Vector3(0, 0.6, 0.12), BOARD_MAX - Vector3(0, 0.3, 0.12), Color(0.24, 0.36, 0.3))
	_add_box_collider("BoardPostL", Vector3(2.24, 0, 0.5), Vector3(2.4, 2.1, 0.66), wood)
	_add_box_collider("BoardPostR", Vector3(4.2, 0, 0.5), Vector3(4.36, 2.1, 0.66), wood)
	_add_box_collider("BoardRoof", Vector3(2.1, 2.1, 0.25), Vector3(4.5, 2.3, 0.95), Color(0.22, 0.3, 0.45))
	for p in [Vector3(-4.2, 0, -1.4), Vector3(-3.4, 0, -1.6), Vector3(-4.6, 0, 0.2)]:
		_add_box_collider("TrainingPost", p + Vector3(-0.13, 0, -0.13), p + Vector3(0.13, 1.3, 0.13), wood)
	for x in [-6.6, 6.6]:
		_add_box_collider("Fence", Vector3(x - 0.08, 0, -3.2), Vector3(x + 0.08, 0.9, 5.3), wood)
	_add_box_collider("Fence", Vector3(-6.6, 0, 5.2), Vector3(-1.5, 0.9, 5.36), wood)
	_add_box_collider("Fence", Vector3(1.5, 0, 5.2), Vector3(6.6, 0.9, 5.36), wood)
	_add_box_collider("Tree", Vector3(-6.2, 0, -2.6), Vector3(-5.8, 2.2, -2.2), wood)
	var crown := _add_box_collider("TreeCrown", Vector3(-6.9, 2.0, -3.3), Vector3(-5.1, 3.6, -1.5), Color(0.3, 0.5, 0.26))
	crown.collision_layer = 0
