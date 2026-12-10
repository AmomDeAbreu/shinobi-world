class_name StudentAvatar
extends Node3D
## Estudante modular. Mesma implementação na prévia do criador e no jogador.
## Carrega student.glb, liga Idle/Run em loop, duplica os materiais por
## instância e aplica cabelo, pele e roupa (docs/INTEGRACAO.md).

const STUDENT_GLB := "res://assets/characters/student.glb"
const HAIR_TOPKNOT_GLB := "res://assets/characters/hair_topknot.glb"
const APPEARANCE_JSON := "res://data/appearance.json"
const HEAD_BONE := "Head"
const ATTACHMENT_NAME := "HairAttachment"

static var _catalog: Dictionary = {}

var model: Node3D
var skeleton: Skeleton3D
var anim: AnimationPlayer
var idle_anim := ""
var run_anim := ""
var is_placeholder := true
var hair_swept: MeshInstance3D
var hair_attachment: BoneAttachment3D
var current := {}
## nome da superfície -> materiais duplicados desta instância
var _mats: Dictionary = {}
var _placeholder_skin: StandardMaterial3D
var _placeholder_jacket: StandardMaterial3D


static func catalog() -> Dictionary:
	if _catalog.is_empty():
		var parsed = JSON.parse_string(FileAccess.get_file_as_string(APPEARANCE_JSON))
		_catalog = parsed if parsed is Dictionary else {}
	return _catalog


static func default_appearance() -> Dictionary:
	return (catalog().get("default", {"hair": "swept", "skin": "pele_media", "outfit": "verde_laranja"}) as Dictionary).duplicate()


## Completa uma aparência com os padrões e descarta IDs desconhecidos.
static func sanitize(app: Dictionary) -> Dictionary:
	var out := default_appearance()
	for key in ["hair", "skin", "outfit"]:
		var v = app.get(key, "")
		for opt in catalog().get(key, []):
			if opt["id"] == v:
				out[key] = v
	return out


static func option(kind: String, id: String) -> Dictionary:
	for opt in catalog().get(kind, []):
		if opt["id"] == id:
			return opt
	return {}


func _ready() -> void:
	if ResourceLoader.exists(STUDENT_GLB):
		_build_from_glb()
	else:
		_build_placeholder()
	apply(current if not current.is_empty() else default_appearance())


# ------------------------------------------------------------ montagem

func _build_from_glb() -> void:
	model = (load(STUDENT_GLB) as PackedScene).instantiate()
	model.name = "Student"
	add_child(model)
	is_placeholder = false
	var skels := model.find_children("*", "Skeleton3D", true, false)
	skeleton = skels[0] if skels.size() > 0 else null
	hair_swept = model.find_child("Hair_Swept", true, false) as MeshInstance3D
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		_duplicate_materials(mi)
	var players := model.find_children("*", "AnimationPlayer", true, false)
	if players.size() > 0:
		anim = players[0]
		for a in anim.get_animation_list():
			var low := String(a).to_lower()
			if idle_anim == "" and low.contains("idle"):
				idle_anim = a
			elif run_anim == "" and low.contains("run"):
				run_anim = a
		for a in [idle_anim, run_anim]:
			if a != "":
				anim.get_animation(a).loop_mode = Animation.LOOP_LINEAR
		if idle_anim != "":
			anim.play(idle_anim)
		# A animação avança em _process para que as poses provisórias
		# (golpes, salto, esquiva) possam ser aplicadas por cima dela.
		anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	else:
		push_warning("student.glb sem AnimationPlayer")


## Cada instância recebe cópias próprias: recolorir uma não altera as outras.
func _duplicate_materials(mi: MeshInstance3D) -> void:
	if mi.mesh == null:
		return
	for i in mi.mesh.get_surface_count():
		var src := mi.mesh.surface_get_material(i)
		if src == null:
			continue
		var dup: Material = src.duplicate()
		mi.set_surface_override_material(i, dup)
		var key := src.resource_name
		if not _mats.has(key):
			_mats[key] = []
		_mats[key].append(dup)


func _build_placeholder() -> void:
	is_placeholder = true
	_placeholder_skin = StandardMaterial3D.new()
	_placeholder_jacket = StandardMaterial3D.new()
	var body := MeshInstance3D.new()
	var cap := CapsuleMesh.new()
	cap.radius = 0.26
	cap.height = 0.95
	body.mesh = cap
	body.position.y = 0.5
	body.material_override = _placeholder_jacket
	add_child(body)
	var head := MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = 0.3
	sph.height = 0.58
	head.mesh = sph
	head.position.y = 1.22
	head.material_override = _placeholder_skin
	add_child(head)


# ----------------------------------------------------------- aparência

func apply(app: Dictionary) -> void:
	current = sanitize(app)
	if not is_inside_tree():
		return
	set_hair(current["hair"])
	_apply_colors()


func _apply_colors() -> void:
	var skin := Color.html(option("skin", current["skin"]).get("color", "d59373"))
	var outfit: Dictionary = option("outfit", current["outfit"]).get("colors", {})
	if is_placeholder:
		_placeholder_skin.albedo_color = skin
		_placeholder_jacket.albedo_color = Color.html(outfit.get("Jacket", "397573"))
		return
	_set_color("Skin", skin)
	_set_color("Cheek", skin.darkened(0.14))
	for surface in outfit:
		_set_color(surface, Color.html(outfit[surface]))


func _set_color(surface: String, c: Color) -> void:
	for m in _mats.get(surface, []):
		if is_instance_valid(m) and m is BaseMaterial3D:
			m.albedo_color = c


## Troca o penteado. Valida esqueleto, osso Head e a malha do coque antes
## de esconder a franja; mantém um único BoneAttachment3D.
func set_hair(style: String) -> bool:
	if is_placeholder:
		return false
	if style == "topknot":
		if skeleton == null or skeleton.find_bone(HEAD_BONE) < 0:
			push_warning("Coque indisponível: Skeleton3D ou osso Head ausente")
			return _show_swept()
		if not ResourceLoader.exists(HAIR_TOPKNOT_GLB):
			push_warning("Coque indisponível: %s ausente" % HAIR_TOPKNOT_GLB)
			return _show_swept()
		if hair_attachment == null:
			hair_attachment = BoneAttachment3D.new()
			hair_attachment.name = ATTACHMENT_NAME
			skeleton.add_child(hair_attachment)
			hair_attachment.bone_name = HEAD_BONE
		if _topknot_count() == 0:
			var piece: Node3D = (load(HAIR_TOPKNOT_GLB) as PackedScene).instantiate()
			piece.transform = Transform3D.IDENTITY
			if piece.find_children("*", "MeshInstance3D", true, false).is_empty() and not piece is MeshInstance3D:
				piece.free()
				push_warning("Coque indisponível: hair_topknot.glb sem malha")
				return _show_swept()
			hair_attachment.add_child(piece)
			for mi in piece.find_children("*", "MeshInstance3D", true, false):
				_duplicate_materials(mi)
		if hair_swept:
			hair_swept.visible = false
		return true
	return _show_swept()


func _show_swept() -> bool:
	if hair_attachment:
		for c in hair_attachment.get_children():
			for mi in c.find_children("*", "MeshInstance3D", true, false):
				for i in mi.get_surface_override_material_count():
					var m = mi.get_surface_override_material(i)
					for key in _mats:
						_mats[key].erase(m)
			hair_attachment.remove_child(c)
			c.free()
	if hair_swept:
		hair_swept.visible = true
	return true


func _topknot_count() -> int:
	if hair_attachment == null:
		return 0
	var n := 0
	for c in hair_attachment.get_children():
		n += c.find_children("Hair_Topknot*", "MeshInstance3D", true, false).size()
		if c is MeshInstance3D and String(c.name).begins_with("Hair_Topknot"):
			n += 1
	return n


## Quantos penteados estão visíveis (deve ser sempre 1 no modelo real).
func visible_hairstyle_count() -> int:
	var n := _topknot_count()
	if hair_swept and hair_swept.visible:
		n += 1
	return n


func attachment_count() -> int:
	return 0 if skeleton == null else skeleton.find_children("*", "BoneAttachment3D", true, false).size()


## Retrato do que está de fato aplicado nos materiais (para testes).
func snapshot() -> Dictionary:
	var out := {"hair": "topknot" if _topknot_count() > 0 else "swept"}
	for key in ["Skin", "Jacket", "Sash"]:
		var arr: Array = _mats.get(key, [])
		out[key] = (arr[0] as BaseMaterial3D).albedo_color.to_html(false) if arr.size() > 0 else ""
	return out


func materials_for(surface: String) -> Array:
	return _mats.get(surface, [])


# ----------------------------------------------------------- animação

## Velocidade para a qual o ciclo Run foi animado (passada do GLB atual).
const RUN_CLIP_SPEED := 5.2

func set_motion(speed: float, _run_speed := 0.0) -> void:
	if anim == null:
		return
	if speed > 0.3 and run_anim != "":
		if anim.current_animation != run_anim:
			anim.play(run_anim, 0.15)
		# Sem SprintNinja no GLB: a corrida rápida usa o mesmo Run acelerado.
		anim.speed_scale = clampf(speed / RUN_CLIP_SPEED, 0.6, 1.6)
	elif idle_anim != "":
		if anim.current_animation != idle_anim:
			anim.play(idle_anim, 0.2)
		anim.speed_scale = 1.0


# ------------------------------------------------- poses provisórias
# Enquanto o Lote 1 de animações (Codex 2) não chega, golpes, salto,
# esquiva e reações são poses procedurais aplicadas sobre Idle/Run.
# Cada pose aponta o eixo do osso (raiz → ponta) para uma direção no
# espaço do modelo: +Z frente, +X lado esquerdo do personagem, +Y cima.

const POSES := {
	"punch_windup": {"UpperArm_R": Vector3(-0.7, -0.2, -0.6), "Forearm_R": Vector3(0.1, 0.3, 1), "Spine": Vector3(0.12, 1, 0)},
	"punch": {"UpperArm_R": Vector3(-0.05, 0.05, 1), "Forearm_R": Vector3(0.05, 0.05, 1), "Spine": Vector3(-0.15, 1, 0.1),
		"UpperArm_L": Vector3(0.5, -0.4, -0.4)},
	"kick_windup": {"Thigh_R": Vector3(0, -0.4, 0.9), "Shin_R": Vector3(0, -1, -0.8), "UpperArm_L": Vector3(0.8, -0.2, 0.3), "UpperArm_R": Vector3(-0.8, -0.2, -0.3)},
	"kick": {"Thigh_R": Vector3(0, 0.25, 1), "Shin_R": Vector3(0, 0.2, 1), "Foot_R": Vector3(0, 0.6, 1), "Spine": Vector3(0, 1, -0.35),
		"UpperArm_L": Vector3(0.9, 0.1, 0), "UpperArm_R": Vector3(-0.9, 0.1, 0)},
	"seal": {"UpperArm_L": Vector3(0.25, -0.2, 1), "Forearm_L": Vector3(-0.6, 0.5, 0.6), "UpperArm_R": Vector3(-0.25, -0.2, 1), "Forearm_R": Vector3(0.6, 0.5, 0.6)},
	"cast": {"UpperArm_L": Vector3(0.2, 0.15, 1), "Forearm_L": Vector3(-0.15, 0.15, 1), "UpperArm_R": Vector3(-0.2, 0.15, 1), "Forearm_R": Vector3(0.15, 0.15, 1), "Spine": Vector3(0, 1, 0.2)},
	"dash": {"Spine": Vector3(0, 1, 0.9), "Head": Vector3(0, 1, 0.3), "UpperArm_L": Vector3(0.3, -0.3, -1), "UpperArm_R": Vector3(-0.3, -0.3, -1),
		"Thigh_L": Vector3(0, -0.6, 0.8), "Shin_L": Vector3(0, -1, -0.2), "Thigh_R": Vector3(0, -1, -0.5), "Shin_R": Vector3(0, -0.6, -1)},
	"dodge": {"Spine": Vector3(0, 1, 0.5), "Thigh_L": Vector3(0, -0.5, 0.85), "Shin_L": Vector3(0, -1, -0.4), "Thigh_R": Vector3(0, -0.5, 0.85), "Shin_R": Vector3(0, -1, -0.4),
		"UpperArm_L": Vector3(0.4, -0.5, 0.8), "UpperArm_R": Vector3(-0.4, -0.5, 0.8)},
	"air": {"Thigh_L": Vector3(0, -0.55, 0.85), "Shin_L": Vector3(0, -1, -0.25), "Thigh_R": Vector3(0, -1, 0.1), "Shin_R": Vector3(0, -0.7, -0.8),
		"UpperArm_L": Vector3(0.9, 0.1, -0.1), "UpperArm_R": Vector3(-0.9, 0.1, -0.1)},
	"hit": {"Spine": Vector3(0, 1, -0.55), "Head": Vector3(0, 1, -0.6), "UpperArm_L": Vector3(0.7, -0.4, 0.5), "UpperArm_R": Vector3(-0.7, -0.4, 0.5)},
	"down": {"Spine": Vector3(0, 0.6, 1), "Head": Vector3(0, 0.3, 1), "Thigh_L": Vector3(0, -0.3, 1), "Shin_L": Vector3(0, -1, 0), "Thigh_R": Vector3(0, -0.3, 1), "Shin_R": Vector3(0, -1, 0),
		"UpperArm_L": Vector3(0.2, -1, 0.5), "UpperArm_R": Vector3(-0.2, -1, 0.5)},
	"victory": {"UpperArm_R": Vector3(-0.25, 1, 0.1), "Forearm_R": Vector3(-0.1, 1, 0), "UpperArm_L": Vector3(0.5, -0.8, 0.1)},
	"melee_windup": {"UpperArm_R": Vector3(-0.5, 0.7, -0.6), "Forearm_R": Vector3(0, 1, 0.4), "Spine": Vector3(0.15, 1, -0.2), "UpperArm_L": Vector3(0.4, 0.1, 1)},
	"ranged_windup": {"UpperArm_L": Vector3(0.35, 1, -0.2), "Forearm_L": Vector3(-0.4, 1, 0), "UpperArm_R": Vector3(-0.35, 1, -0.2), "Forearm_R": Vector3(0.4, 1, 0)},
}
const POSE_BONE_ORDER := ["Spine", "Head", "UpperArm_L", "Forearm_L", "UpperArm_R", "Forearm_R", "Thigh_L", "Shin_L", "Foot_L", "Thigh_R", "Shin_R", "Foot_R"]

## Pose de ação (temporária) e pose de base (contínua, ex.: no ar).
var action_pose := ""
var action_time := 0.0
var base_pose := ""
var _weights := {}  # nome da pose -> peso atual 0..1
var pose_blend_speed := 14.0


## Mostra uma pose por "duration" segundos (golpes, reações).
func play_pose(pose_name: String, duration: float) -> void:
	action_pose = pose_name
	action_time = duration


func set_base_pose(pose_name: String) -> void:
	base_pose = pose_name


func current_pose() -> String:
	return action_pose if action_time > 0.0 else base_pose


func _process(delta: float) -> void:
	if anim == null:
		return
	anim.advance(delta)
	if action_time > 0.0:
		action_time -= delta
	var active := current_pose()
	for n in _weights.keys():
		if n != active:
			_weights[n] = maxf(0.0, _weights[n] - pose_blend_speed * delta)
			if _weights[n] <= 0.0:
				_weights.erase(n)
	if active != "":
		_weights[active] = minf(1.0, _weights.get(active, 0.0) + pose_blend_speed * delta * 1.5)
	for n in _weights:
		_apply_pose(POSES.get(n, {}), _weights[n])


func _apply_pose(pose: Dictionary, weight: float) -> void:
	if skeleton == null or pose.is_empty() or weight <= 0.0:
		return
	for bone in POSE_BONE_ORDER:
		if not pose.has(bone):
			continue
		var idx := skeleton.find_bone(bone)
		if idx < 0:
			continue
		var parent := skeleton.get_bone_parent(idx)
		var pg: Basis = skeleton.get_bone_global_pose(parent).basis.orthonormalized() if parent >= 0 else Basis.IDENTITY
		var cur_local: Quaternion = skeleton.get_bone_pose_rotation(idx)
		var cur_global: Basis = pg * Basis(cur_local)
		var y := cur_global.y.normalized()
		var target: Vector3 = (pose[bone] as Vector3).normalized()
		if y.dot(target) > 0.9999:
			continue
		var q := Quaternion(y, target) if y.dot(target) > -0.999 else Quaternion(cur_global.x.normalized(), PI)
		var desired: Basis = Basis(q) * cur_global
		var local_q := (pg.inverse() * desired).get_rotation_quaternion()
		skeleton.set_bone_pose_rotation(idx, cur_local.slerp(local_q, weight))


## Recolore superfícies desta instância (ex.: rival de treino).
func override_colors(colors: Dictionary) -> void:
	for surface in colors:
		_set_color(surface, Color.html(colors[surface]))
