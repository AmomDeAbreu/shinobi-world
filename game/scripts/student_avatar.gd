class_name StudentAvatar
extends Node3D
## Estudante modular. Mesma implementação na prévia do criador, no jogador e
## no rival de treino.
##
## Modelo padrão: estudante V02 do pacote do primeiro duelo
## (estudante_v02_duelo.glb, esqueleto AcademiaV02Rig). A V02 não traz Idle
## nem Run: esses clipes (e salto, reação, vitória, derrota, técnicas) vêm do
## rival vermelho, que usa StudentRig com as mesmas juntas da V02, e são
## convertidos por AnimRetarget (ver scripts/anim_retarget.gd).
## Se a V02 faltar, volta para student.glb (rodada 1) com poses procedurais.
##
## Aparência: duplica os materiais por instância e aplica cabelo, pele e roupa
## (docs/INTEGRACAO.md). As chaves do catálogo (Skin, Jacket, Sash...) são
## ligadas às superfícies da V02 por V02_SURFACES.

const V02_GLB := "res://assets/characters/estudante_v02_duelo.glb"
## Modelo da rodada 1, usado como reserva se a V02 não estiver no projeto.
const STUDENT_GLB := "res://assets/characters/student.glb"
const RIVAL_GLB := "res://assets/characters/rival_vermelho_duelo.glb"
const HAIR_TOPKNOT_GLB := "res://assets/characters/hair_topknot.glb"
const APPEARANCE_JSON := "res://data/appearance.json"
const HEAD_BONE := "Head"
const ATTACHMENT_NAME := "HairAttachment"

## Clipes que a V02 recebe do rival (StudentRig com as mesmas juntas).
const BORROWED_CLIPS := ["Idle", "Run", "SprintNinja", "WalkFast", "JumpStart", "JumpAir", "JumpLand",
	"HitReact", "TrainingDefeat", "TrainingVictory", "EnterGuard", "SprintStop",
	"FutonPalms", "RaitonLunge", "DotonWall", "SuitonWave"]
const LOOP_CLIPS := ["Idle", "Run", "SprintNinja", "WalkFast", "CombatGuard"]
const GUARD_CLIP := "CombatGuard"
const AIR_CLIP := "JumpAir"
const SPRINT_CLIP := "SprintNinja"

## Coque (hair_topknot.glb, feito para a cabeça de student.glb) encaixado na
## cabeça da V02. Ponto de partida: a escala que leva a caixa de Hair_Swept
## (student.glb) à caixa de Cabelo (V02), medidas a partir do osso Head
## (0,653 · 0,712 · 0,722); aumentada até cobrir o alto da cabeça nas
## capturas de frente e de lado (provisório até o coque próprio da V02).
const TOPKNOT_SCALE_V02 := Vector3(0.74, 0.82, 0.78)
const TOPKNOT_OFFSET_V02 := Vector3(0, 0.0, -0.025)

## Chave do catálogo → superfícies da V02. "main" recebe a cor escolhida;
## "shades" mantêm a mesma relação de tom com a principal que tinham no GLB;
## "tint" multiplica uma textura pintada (rosto) pela razão nova/original.
const V02_SURFACES := {
	"Skin": {"main": "Pele", "shades": ["Orelha"], "tint": ["Rosto"]},
	"Jacket": {"main": "Jaqueta", "shades": ["Pala", "Gola", "Debrum", "Lateral", "Gola_luz", "Vinco", "Virado", "Costura"]},
	"Sash": {"main": "Faixa", "shades": ["Faixa_sombra", "No"]},
	"Sash_Light": {"main": "Tecido_ocre", "shades": []},
}

static var _catalog: Dictionary = {}
## Clipes convertidos uma vez por processo: caminho do esqueleto → {nome: Animation}
static var _borrowed_cache: Dictionary = {}

## Antes de entrar na árvore: caminho do GLB (vazio = V02, ou student.glb).
var model_path := ""
## true: mantém cores e cabelo do próprio GLB (rival).
var own_look := false
## "v02", "rival", "student" ou "placeholder"
var model_kind := "placeholder"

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
## nome da superfície -> cor original do GLB
var _orig_color: Dictionary = {}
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
	var path := model_path
	if path == "" or not ResourceLoader.exists(path):
		path = V02_GLB if ResourceLoader.exists(V02_GLB) else STUDENT_GLB
	if ResourceLoader.exists(path):
		_build_from_glb(path)
	else:
		_build_placeholder()
	apply(current if not current.is_empty() else default_appearance())


# ------------------------------------------------------------ montagem

func _build_from_glb(path: String) -> void:
	model = (load(path) as PackedScene).instantiate()
	model.name = "Student"
	add_child(model)
	is_placeholder = false
	var skels := model.find_children("*", "Skeleton3D", true, false)
	skeleton = skels[0] if skels.size() > 0 else null
	if path == RIVAL_GLB:
		model_kind = "rival"
	elif path == V02_GLB and skeleton and skeleton.find_bone("Hand_L") >= 0:
		model_kind = "v02"
	else:
		model_kind = "student"
	hair_swept = model.find_child("Hair_Swept", true, false) as MeshInstance3D
	if hair_swept == null:
		hair_swept = model.find_child("Cabelo", true, false) as MeshInstance3D
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		_duplicate_materials(mi)
	if model_kind == "v02":
		for key in V02_SURFACES:
			var main_mats: Array = _mats.get(V02_SURFACES[key]["main"], [])
			_mats[key] = main_mats.duplicate()
	var players := model.find_children("*", "AnimationPlayer", true, false)
	if players.size() > 0:
		anim = players[0]
		if model_kind == "v02":
			_borrow_clips()
		for a in anim.get_animation_list():
			if String(a) == "Idle":
				idle_anim = a
			elif String(a) == "Run":
				run_anim = a
		for a in anim.get_animation_list():
			var low := String(a).to_lower()
			if idle_anim == "" and low.contains("idle"):
				idle_anim = a
			elif run_anim == "" and low.begins_with("run"):
				run_anim = a
		for a in LOOP_CLIPS + [idle_anim, run_anim]:
			if a != "" and anim.has_animation(a):
				anim.get_animation(a).loop_mode = Animation.LOOP_LINEAR
		if idle_anim != "":
			anim.play(idle_anim)
		# A animação avança em _process: permite congelar a pose (impacto)
		# e aplicar as poses procedurais de reserva por cima.
		anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	else:
		push_warning("%s sem AnimationPlayer" % path.get_file())


## Traz do rival os clipes que faltam na V02 (Idle, Run, salto...).
func _borrow_clips() -> void:
	if skeleton == null or not ResourceLoader.exists(RIVAL_GLB):
		push_warning("V02 sem Idle/Run: rival_vermelho_duelo.glb ausente")
		return
	var dst_prefix := String(anim.get_node(anim.root_node).get_path_to(skeleton))
	if not _borrowed_cache.has(dst_prefix):
		var clips := {}
		var src: Node = (load(RIVAL_GLB) as PackedScene).instantiate()
		var src_sk: Skeleton3D = src.find_children("*", "Skeleton3D", true, false)[0]
		var src_ap: AnimationPlayer = src.find_children("*", "AnimationPlayer", true, false)[0]
		var src_prefix := String(src.get_path_to(src_sk))
		for c in BORROWED_CLIPS:
			if src_ap.has_animation(c):
				clips[c] = AnimRetarget.retarget(src_ap.get_animation(c), src_sk, src_prefix, skeleton, dst_prefix)
		src.free()
		_borrowed_cache[dst_prefix] = clips
	# Biblioteca própria desta instância: não altera o recurso importado.
	var lib := AnimationLibrary.new()
	var old := anim.get_animation_library("")
	if old:
		for n in old.get_animation_list():
			lib.add_animation(n, old.get_animation(n))
		anim.remove_animation_library("")
	var cached: Dictionary = _borrowed_cache[dst_prefix]
	for n in cached:
		if not lib.has_animation(n):
			lib.add_animation(n, cached[n])
	anim.add_animation_library("", lib)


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
		if src is BaseMaterial3D and not _orig_color.has(key):
			_orig_color[key] = (src as BaseMaterial3D).albedo_color


func _build_placeholder() -> void:
	is_placeholder = true
	model_kind = "placeholder"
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
	if not is_inside_tree() or own_look:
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
	if model_kind != "v02" or not V02_SURFACES.has(surface):
		return
	var spec: Dictionary = V02_SURFACES[surface]
	var base: Color = _orig_color.get(spec["main"], c)
	for s in spec.get("shades", []):
		var o: Color = _orig_color.get(s, base)
		_set_raw(s, Color(_ratio(c.r, o.r, base.r), _ratio(c.g, o.g, base.g), _ratio(c.b, o.b, base.b), o.a))
	for s in spec.get("tint", []):
		_set_raw(s, Color(_ratio(c.r, 1.0, base.r), _ratio(c.g, 1.0, base.g), _ratio(c.b, 1.0, base.b)))


static func _ratio(new_main: float, orig: float, orig_main: float) -> float:
	return clampf(new_main * orig / maxf(orig_main, 0.001), 0.0, 1.0)


func _set_raw(surface: String, c: Color) -> void:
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
			piece.transform = topknot_fit()
			if piece.find_children("*", "MeshInstance3D", true, false).is_empty() and not piece is MeshInstance3D:
				piece.free()
				push_warning("Coque indisponível: hair_topknot.glb sem malha")
				return _show_swept()
			hair_attachment.add_child(piece)
			for mi in piece.find_children("*", "MeshInstance3D", true, false):
				_duplicate_materials(mi)
			if model_kind == "v02" and _orig_color.has("Cabelo"):
				# Coque com a mesma cor do cabelo da V02.
				_set_raw("Hair", _orig_color["Cabelo"])
		if hair_swept:
			hair_swept.visible = false
		return true
	return _show_swept()


## Encaixe local do coque no osso Head deste modelo.
func topknot_fit() -> Transform3D:
	return Transform3D(Basis.from_scale(TOPKNOT_SCALE_V02), TOPKNOT_OFFSET_V02) if model_kind == "v02" else Transform3D.IDENTITY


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


## Recolore superfícies desta instância (ex.: rival de treino na reserva).
func override_colors(colors: Dictionary) -> void:
	for surface in colors:
		_set_color(surface, Color.html(colors[surface]))


# ----------------------------------------------------------- animação
# Locomoção (Idle/guarda, Run, SprintNinja, no ar) é escolhida por
# set_motion(). Ações (golpes, esquiva, técnicas, reações) tocam um clipe uma
# vez por play_action(); durante "hold" a locomoção não as substitui, depois
# disso andar já cancela o resto do clipe. O controlador continua dono do
# deslocamento: nenhum clipe aplica root motion.

## Velocidade para a qual o ciclo Run de student.glb foi animado.
const RUN_CLIP_SPEED := 5.2
## Clipes da V02/rival (StudentRig ajustado): passada medida em m/s.
const CLIP_SPEED := {"Run": 4.0, "SprintNinja": 6.6}
## A partir desta velocidade a corrida usa SprintNinja.
const SPRINT_FROM := 6.0
const ACTION_BLEND := 0.06

## Em duelo: CombatGuard no lugar do Idle.
var guard := false
var airborne := false
var action_clip := ""
var action_hold := 0.0
var action_keep := false
var _last_speed := 0.0
var _hitstop := 0.0
var _flash_time := 0.0
var _flash_mat: StandardMaterial3D
## Contadores para testes.
var hitstops := 0
var flashes := 0


func has_clip(n: String) -> bool:
	return anim != null and n != "" and anim.has_animation(n)


func clip_length(n: String) -> float:
	return anim.get_animation(n).length if has_clip(n) else 0.0


## Toca um clipe de ação uma vez. "from" pula o começo do clipe; "hold" é o
## tempo em que a locomoção não o substitui (padrão: até o fim do clipe);
## "keep" segura o último quadro (derrota). Sem o clipe, usa a pose
## procedural "fallback_pose" (modelo de reserva).
func play_action(clip: String, from := 0.0, speed := 1.0, hold := -1.0, fallback_pose := "", keep := false) -> bool:
	if not has_clip(clip):
		if fallback_pose != "":
			play_pose(fallback_pose, hold if hold > 0.0 else 0.3)
		return false
	var length := anim.get_animation(clip).length
	from = clampf(from, 0.0, length)
	anim.speed_scale = 1.0
	anim.play(clip, ACTION_BLEND, speed)
	anim.seek(from, true)
	action_clip = clip
	action_keep = keep
	action_hold = hold if hold >= 0.0 else (length - from) / maxf(speed, 0.01)
	action_pose = ""
	action_time = 0.0
	return true


func stop_action() -> void:
	action_clip = ""
	action_hold = 0.0
	action_keep = false
	action_pose = ""
	action_time = 0.0
	_play_locomotion(0.12)


func current_clip() -> String:
	return String(anim.current_animation) if anim else ""


func set_motion(speed: float, _run_speed := 0.0) -> void:
	_last_speed = speed
	if anim == null:
		return
	if action_clip != "":
		if action_hold > 0.0 or action_keep or speed <= 0.3:
			return
		action_clip = ""  # andar cancela o resto do clipe de ação
	_play_locomotion(0.15)


func set_airborne(on: bool) -> void:
	if on != airborne:
		airborne = on
		if action_clip == "":
			_play_locomotion(0.1)
	if not has_clip(AIR_CLIP):
		set_base_pose("air" if on else "")


## Compatível com a rodada 1: "air" liga a pose no ar.
func set_base_pose(pose_name: String) -> void:
	base_pose = pose_name


func _play_locomotion(blend: float) -> void:
	if anim == null:
		return
	var clip := ""
	var scale := 1.0
	if airborne and has_clip(AIR_CLIP):
		clip = AIR_CLIP
	elif _last_speed > 0.3 and run_anim != "":
		clip = run_anim
		var natural: float = CLIP_SPEED.get("Run", RUN_CLIP_SPEED) if model_kind != "student" else RUN_CLIP_SPEED
		if _last_speed >= SPRINT_FROM and has_clip(SPRINT_CLIP) and model_kind != "student":
			clip = SPRINT_CLIP
			natural = CLIP_SPEED[SPRINT_CLIP]
		scale = clampf(_last_speed / natural, 0.6, 1.6)
	else:
		clip = GUARD_CLIP if guard and has_clip(GUARD_CLIP) else idle_anim
	if clip == "":
		return
	if anim.current_animation != clip:
		anim.play(clip, blend)
	anim.speed_scale = scale


## Congela a pose por um instante no impacto (só o visual; a física segue).
func hitstop(t: float) -> void:
	if t > 0.0:
		_hitstop = maxf(_hitstop, t)
		hitstops += 1


## Clarão breve sobre o corpo (golpe recebido, queimadura).
func flash(c: Color, t: float) -> void:
	if model == null:
		return
	if _flash_mat == null:
		_flash_mat = StandardMaterial3D.new()
		_flash_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_flash_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_flash_mat.albedo_color = Color(c, 0.55)
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		mi.material_overlay = _flash_mat
	_flash_time = t
	flashes += 1


func is_flashing() -> bool:
	return _flash_time > 0.0


## Ponto no espaço de um osso, em coordenadas globais (pose atual).
func bone_point(bone: String, local: Vector3) -> Vector3:
	if skeleton == null or skeleton.find_bone(bone) < 0:
		return global_position + local
	return skeleton.global_transform * (skeleton.get_bone_global_pose(skeleton.find_bone(bone)) * local)


func _process(delta: float) -> void:
	if _flash_time > 0.0:
		_flash_time -= delta
		if _flash_time <= 0.0 and model:
			for mi in model.find_children("*", "MeshInstance3D", true, false):
				mi.material_overlay = null
	if anim == null:
		return
	if _hitstop > 0.0:
		_hitstop -= delta
		return
	anim.advance(delta)
	action_hold = maxf(action_hold - delta, 0.0)
	if action_clip != "" and not action_keep and (not anim.is_playing() or anim.current_animation != action_clip):
		action_clip = ""
		_play_locomotion(0.15)
	_process_poses(delta)


# ------------------------------------------------- poses de reserva
# Só usadas quando o modelo não tem o clipe (student.glb da rodada 1).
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


## Mostra uma pose procedural por "duration" segundos (reserva).
func play_pose(pose_name: String, duration: float) -> void:
	action_pose = pose_name
	action_time = duration


func current_pose() -> String:
	return action_pose if action_time > 0.0 else base_pose


func _process_poses(delta: float) -> void:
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
