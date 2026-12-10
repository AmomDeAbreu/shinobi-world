extends CharacterBody3D
## Estudante em terceira pessoa. A cápsula se move; o modelo (Visual) gira
## para a direção do movimento. Frente do modelo = +Z, como no INTEGRACAO.md.
## Entrada (teclas) → física (velocidade, salto, deslocamentos) → pose (avatar).

# Valores da rodada 1A (docs/ROADMAP.md): hipóteses para o Amom experimentar.
@export_group("Locomoção")
@export var walk_speed := 4.0
@export var run_speed := 8.0
@export var acceleration := 32.0
@export var braking := 40.0
@export var air_acceleration := 14.0
@export var turn_speed := 14.0
@export_group("Salto")
## 7,33 m/s com 24,4 m/s² → ápice ≈ 1,10 m e ≈ 0,60 s no ar.
@export var jump_velocity := 7.33
@export var gravity := 24.4
@export_group("Esquiva")
@export var dodge_distance := 3.2
@export var dodge_duration := 0.26
@export var dodge_cooldown := 0.55
@export var dodge_invulnerable := 0.3
@export_group("Câmera")
@export var mouse_sensitivity := 0.0035
@export var key_turn_speed := 2.4
@export var respawn_point := Vector3(0, 0.08, 3.8)

@onready var visual: Node3D = $Visual
@onready var cam_yaw: Node3D = $CameraYaw
@onready var cam_pitch: Node3D = $CameraYaw/CameraPitch
@onready var spring: SpringArm3D = $CameraYaw/CameraPitch/SpringArm3D
@onready var camera: Camera3D = $CameraYaw/CameraPitch/SpringArm3D/Camera3D

signal jumped
signal landed
signal dodged

var avatar: StudentAvatar
var combat: Node
var interactables: Array[Node] = []
var input_enabled := true

## Bloqueia o deslocamento por entrada (golpes, recuperação, atordoamento).
var move_lock := 0.0
## Multiplicador de velocidade (ex.: lentidão).
var move_scale := 1.0
## Deslocamento forçado (esquiva, investida): direção × velocidade.
var dash_velocity := Vector3.ZERO
var dash_time := 0.0
var dash_kind := ""
var dodge_cd := 0.0
var invulnerable_time := 0.0
var _was_on_floor := true
var _ignore_click_until := 0
## Medições para os testes e para o retorno ao Amom.
var jump_start_y := 0.0
var jump_apex := 0.0
var jump_start_time := 0
var last_jump_height := 0.0
var last_jump_airtime := 0.0
var airborne := false
var last_dodge_clip := ""


func _ready() -> void:
	spring.add_excluded_object(get_rid())
	avatar = StudentAvatar.new()
	avatar.name = "Avatar"
	avatar.current = StudentAvatar.sanitize(GameState.profile.get("appearance", {}))
	visual.add_child(avatar)
	combat = preload("res://scripts/player_combat.gd").new()
	combat.name = "Combat"
	add_child(combat)


func apply_appearance(app: Dictionary) -> void:
	avatar.apply(app)


# -------------------------------------------------------------- entrada

func _unhandled_input(event: InputEvent) -> void:
	if not input_enabled:
		return
	if event is InputEventMouseButton and event.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		# O clique que prende o mouse não vira soco nem chute.
		_ignore_click_until = Engine.get_physics_frames() + 3
	elif event.is_action_pressed("release_mouse"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		cam_yaw.rotate_y(-event.relative.x * mouse_sensitivity)
		cam_pitch.rotation.x = clampf(cam_pitch.rotation.x - event.relative.y * mouse_sensitivity, -1.2, 0.35)


func click_is_capture() -> bool:
	return Engine.get_physics_frames() <= _ignore_click_until


func _process(delta: float) -> void:
	if not input_enabled:
		return
	var turn := Input.get_axis("cam_left", "cam_right")
	if turn != 0.0:
		cam_yaw.rotate_y(-turn * key_turn_speed * delta)
	if Input.is_action_just_pressed("interact"):
		interact()


## Direção de entrada no plano, relativa à câmera (comprimento ≤ 1).
func input_direction() -> Vector3:
	if not input_enabled:
		return Vector3.ZERO
	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var dir := cam_yaw.global_basis * Vector3(input.x, 0, input.y)
	dir.y = 0
	return dir.normalized() * minf(input.length(), 1.0)


func can_act() -> bool:
	return input_enabled and move_lock <= 0.0 and dash_time <= 0.0 and not combat.is_down()


func _physics_process(delta: float) -> void:
	move_lock = maxf(move_lock - delta, 0.0)
	dodge_cd = maxf(dodge_cd - delta, 0.0)
	invulnerable_time = maxf(invulnerable_time - delta, 0.0)
	var dir := input_direction()
	var on_floor := is_on_floor()

	# Esquiva: livre, ou cancelando o resto de um golpe depois do contato.
	if input_enabled and Input.is_action_just_pressed("dodge") and on_floor and dodge_cd <= 0.0 and (can_act() or (dash_time <= 0.0 and combat.cancel_for_dodge())):
		_start_dodge(dir)

	# Vetor horizontal tratado como um todo: diagonal não soma velocidade.
	var h := Vector2(velocity.x, velocity.z)
	if dash_time > 0.0:
		dash_time -= delta
		h = Vector2(dash_velocity.x, dash_velocity.z)
		if dash_time <= 0.0:
			_end_dash()
			h = Vector2(velocity.x, velocity.z)
	else:
		if move_lock > 0.0:
			dir = Vector3.ZERO
		var running := Input.is_action_pressed("run") and input_enabled
		var speed := (run_speed if running else walk_speed) * move_scale
		var target := Vector2(dir.x, dir.z) * speed
		if on_floor:
			var stopping := target.length_squared() < 0.0001 or h.length() > target.length() + 0.01
			h = h.move_toward(target, (braking if stopping else acceleration) * delta)
		elif target.length_squared() > 0.0001:
			# No ar: mantém o impulso de saída e permite corrigir a trajetória.
			h = h.move_toward(target.normalized() * maxf(target.length(), h.length()), air_acceleration * delta)
	velocity.x = h.x
	velocity.z = h.y

	if on_floor:
		if input_enabled and Input.is_action_just_pressed("jump") and can_act():
			velocity.y = jump_velocity
			jump_start_y = global_position.y
			jump_apex = global_position.y
			jump_start_time = Time.get_ticks_usec()
			airborne = true
			jumped.emit()
		else:
			velocity.y = -0.1
	else:
		velocity.y -= gravity * delta
	move_and_slide()

	if airborne:
		jump_apex = maxf(jump_apex, global_position.y)
	var now_floor := is_on_floor()
	if now_floor and not _was_on_floor and airborne and velocity.y <= 0.0:
		airborne = false
		last_jump_height = jump_apex - jump_start_y
		last_jump_airtime = float(Time.get_ticks_usec() - jump_start_time) / 1e6
		landed.emit()
	_was_on_floor = now_floor

	var face := dir if dash_time <= 0.0 else Vector3.ZERO
	if face.length() > 0.05 and move_lock <= 0.0:
		var want := atan2(face.x, face.z)
		visual.rotation.y = lerp_angle(visual.rotation.y, want, clampf(turn_speed * delta, 0, 1))
	_update_animation(now_floor)

	if global_position.y < -5.0:
		respawn()


func _start_dodge(dir: Vector3) -> void:
	if dir.length() < 0.1:
		dir = -facing()  # sem direção: passo para trás
	start_dash(dir.normalized() * (dodge_distance / dodge_duration), dodge_duration, "dodge")
	# DodgeL/DodgeR da V02 (no lugar): lado pela direção em relação ao corpo.
	# +X do modelo é o lado esquerdo do personagem. Para frente/trás não há
	# clipe próprio: usa o lado para onde a direção pende (DodgeL se reto).
	var left := visual.global_basis.x.normalized()
	var clip := "DodgeL" if dir.dot(left) >= -0.05 else "DodgeR"
	last_dodge_clip = clip
	var spd := float(GameState.combat.get("player", {}).get("dodge_clip_speed", 2.0))
	avatar.play_action(clip, 0.0, spd, dodge_duration + 0.05, "dodge")
	invulnerable_time = dodge_invulnerable
	dodge_cd = dodge_cooldown
	dodged.emit()


## Deslocamento forçado em linha reta (esquiva, Investida Elétrica).
func start_dash(vel: Vector3, duration: float, kind: String) -> void:
	vel.y = 0
	dash_velocity = vel
	dash_time = duration
	dash_kind = kind
	# A esquiva escolhe seu clipe em _start_dodge; a Investida usa o clipe
	# iniciado no cast (RaitonLunge). Pose procedural só no modelo de reserva.
	if kind != "dodge" and not avatar.has_clip("RaitonLunge"):
		avatar.play_pose("dash", duration + 0.05)


func _end_dash() -> void:
	var kind := dash_kind
	dash_kind = ""
	dash_time = 0.0
	# Sai do deslocamento com pouca velocidade para não escorregar.
	velocity.x = dash_velocity.x * 0.25
	velocity.z = dash_velocity.z * 0.25
	if combat.has_method("on_dash_end"):
		combat.on_dash_end(kind)


func is_dashing() -> bool:
	return dash_time > 0.0


func is_invulnerable() -> bool:
	return invulnerable_time > 0.0


func facing() -> Vector3:
	return Vector3(sin(visual.rotation.y), 0, cos(visual.rotation.y))


func face_point(p: Vector3) -> void:
	var d := p - global_position
	if Vector2(d.x, d.z).length() > 0.05:
		visual.rotation.y = atan2(d.x, d.z)


## Empurrão recebido (golpe do rival).
func knockback(push: Vector3, stun: float) -> void:
	_end_dash_silently()
	velocity.x = push.x
	velocity.z = push.z
	move_lock = maxf(move_lock, stun)


func _end_dash_silently() -> void:
	dash_time = 0.0
	dash_kind = ""


func _update_animation(on_floor: bool) -> void:
	avatar.guard = combat.in_duel
	avatar.set_airborne(not on_floor)
	avatar.set_motion(Vector2(velocity.x, velocity.z).length() if dash_time <= 0.0 else 0.0, run_speed)


func respawn() -> void:
	global_position = respawn_point
	velocity = Vector3.ZERO
	_end_dash_silently()


func face_direction(yaw: float) -> void:
	visual.rotation.y = yaw


# ------------------------------------------------------------ interação

func add_interactable(n: Node) -> void:
	if not interactables.has(n):
		interactables.append(n)


func remove_interactable(n: Node) -> void:
	interactables.erase(n)


func current_interactable() -> Node:
	var best: Node = null
	var best_d := INF
	for n in interactables:
		if not is_instance_valid(n) or n.is_queued_for_deletion():
			continue
		if n.has_method("is_available") and not n.is_available():
			continue
		var d: float = global_position.distance_squared_to(n.global_position)
		if d < best_d:
			best_d = d
			best = n
	return best


func current_prompt() -> String:
	var n := current_interactable()
	return n.get_prompt() if n else ""


func interact() -> void:
	var n := current_interactable()
	if n:
		n.interact(self)


# --------------------------------------------------------------- combate

func take_hit(info: Dictionary) -> bool:
	return combat.take_hit(info)
