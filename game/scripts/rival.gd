extends CharacterBody3D
## Rival de treino da Academia. Sinaliza cada ataque antes de golpear:
## ‑ perto: círculo vermelho no chão + "!" vermelho, braço recolhido;
## ‑ à distância: "!" violeta e linha de mira, mãos acima da cabeça.
## Depois do golpe corpo a corpo fica "Aberto!" (janela de contra-ataque).

signal defeated
signal hp_changed

const EFFECTS := preload("res://scripts/jutsu_effects.gd")

var cfg: Dictionary
var player: CharacterBody3D
var effects_root: Node
var avatar: StudentAvatar
var post := Vector3.ZERO
var post_yaw := 0.0

var max_hp := 120.0
var hp := 120.0
var fighting := false
var state := "idle"   # idle, wait, move, melee_windup, melee_recover, ranged_windup, ranged_recover, stagger, down, cheer
var state_time := 0.0
var melee_cd := 0.0
var ranged_cd := 0.0
var armor_time := 0.0
var slow_time := 0.0
var slow_factor := 1.0
var strafe_sign := 1.0
var strafe_timer := 0.0
var locked_yaw := 0.0
var aim_point := Vector3.ZERO
var rng := RandomNumberGenerator.new()
var knock := Vector3.ZERO
## Contadores para testes.
var stats := {"melee_attacks": 0, "melee_hits": 0, "ranged_attacks": 0, "projectile_hits": 0, "projectiles_blocked": 0}

var visual: Node3D
var ring: MeshInstance3D
var ring_mat: StandardMaterial3D
var aim_line: MeshInstance3D
var alert: Label3D
var name_tag: Label3D


func _init() -> void:
	collision_layer = 16
	collision_mask = 1 | 2 | 8
	floor_snap_length = 0.3


func _ready() -> void:
	cfg = GameState.combat.get("rival", {})
	max_hp = float(cfg.get("max_hp", 120))
	hp = max_hp
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.3
	cap.height = 1.5
	cs.shape = cap
	cs.position.y = 0.75
	add_child(cs)
	visual = Node3D.new()
	visual.name = "Visual"
	add_child(visual)
	avatar = StudentAvatar.new()
	avatar.name = "Avatar"
	avatar.current = {"hair": "topknot", "skin": "pele_clara", "outfit": "roxa_menta"}
	visual.add_child(avatar)
	avatar.override_colors({"Jacket": "8c2f39", "Sash": "2d2a32", "Sash_Light": "5a5560"})
	_build_telegraphs()
	go_to_post()


func _build_telegraphs() -> void:
	ring = MeshInstance3D.new()
	var cm := CylinderMesh.new()
	var r := float(cfg.get("melee", {}).get("range", 1.8))
	cm.top_radius = r
	cm.bottom_radius = r
	cm.height = 0.02
	cm.radial_segments = 32
	ring.mesh = cm
	ring_mat = EFFECTS._mat(Color(1, 0.15, 0.1), 0.35, 1.0)
	ring.material_override = ring_mat
	ring.position.y = 0.03
	ring.visible = false
	add_child(ring)
	aim_line = MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.12, 0.02, 1.0)
	aim_line.mesh = bm
	aim_line.material_override = EFFECTS._mat(Color(0.75, 0.35, 1), 0.55, 1.5)
	aim_line.visible = false
	add_child(aim_line)
	alert = Label3D.new()
	alert.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	alert.font_size = 120
	alert.outline_size = 24
	alert.pixel_size = 0.004
	alert.position.y = 1.75
	alert.no_depth_test = true
	alert.visible = false
	add_child(alert)
	name_tag = Label3D.new()
	name_tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	name_tag.text = cfg.get("name", "Rival de treino")
	name_tag.font_size = 48
	name_tag.outline_size = 12
	name_tag.pixel_size = 0.004
	name_tag.position.y = 1.5
	name_tag.modulate = Color(1, 0.85, 0.8)
	add_child(name_tag)


func go_to_post() -> void:
	global_position = post
	visual.rotation.y = post_yaw
	velocity = Vector3.ZERO
	knock = Vector3.ZERO


## Começa (ou recomeça) o duelo com vida cheia.
func begin_fight(p: CharacterBody3D, seed_value := -1) -> void:
	player = p
	if seed_value >= 0:
		rng.seed = seed_value
	else:
		rng.randomize()
	hp = max_hp
	fighting = true
	melee_cd = 0.0
	ranged_cd = 1.0
	slow_time = 0.0
	armor_time = 0.0
	_set_state("wait", float(cfg.get("start_delay", 1.4)))
	avatar.play_pose("", 0)
	name_tag.visible = false
	hp_changed.emit()


func end_fight(won_by_rival: bool) -> void:
	fighting = false
	_hide_telegraphs()
	if state != "down":
		_set_state("cheer" if won_by_rival else "idle", 0)
		avatar.play_pose("victory" if won_by_rival else "", 2.5 if won_by_rival else 0.0)
	name_tag.visible = true


func reset_after_duel() -> void:
	hp = max_hp
	state = "idle"
	avatar.play_pose("", 0)
	go_to_post()
	hp_changed.emit()


func is_open() -> bool:
	return state == "melee_recover" or state == "ranged_recover"


func is_telegraphing() -> bool:
	return state == "melee_windup" or state == "ranged_windup"


func _set_state(s: String, t: float) -> void:
	state = s
	state_time = t


func _hide_telegraphs() -> void:
	ring.visible = false
	aim_line.visible = false
	alert.visible = false


# ---------------------------------------------------------------- IA

func _physics_process(delta: float) -> void:
	melee_cd = maxf(melee_cd - delta, 0.0)
	ranged_cd = maxf(ranged_cd - delta, 0.0)
	armor_time = maxf(armor_time - delta, 0.0)
	slow_time = maxf(slow_time - delta, 0.0)
	if slow_time <= 0.0:
		slow_factor = 1.0
	state_time -= delta
	var want := Vector3.ZERO
	if fighting and player and is_instance_valid(player):
		want = _think(delta)
	var h := Vector2(velocity.x, velocity.z)
	var target := Vector2(want.x, want.z)
	h = h.move_toward(target, 20.0 * delta)
	knock = knock.move_toward(Vector3.ZERO, 9.0 * delta)
	velocity.x = h.x + knock.x
	velocity.z = h.y + knock.z
	velocity.y = -0.1 if is_on_floor() else velocity.y - 24.4 * delta
	move_and_slide()
	avatar.set_motion(h.length())
	avatar.set_base_pose("")
	if global_position.y < -5.0:
		go_to_post()


func _to_player() -> Vector3:
	var d := player.global_position - global_position
	d.y = 0
	return d


func _face(d: Vector3, delta: float, rate := 10.0) -> void:
	if d.length() > 0.05:
		visual.rotation.y = lerp_angle(visual.rotation.y, atan2(d.x, d.z), clampf(rate * delta, 0, 1))


func facing() -> Vector3:
	return Vector3(sin(visual.rotation.y), 0, cos(visual.rotation.y))


func _think(delta: float) -> Vector3:
	var d := _to_player()
	var dist := d.length()
	var m: Dictionary = cfg.get("melee", {})
	var r: Dictionary = cfg.get("ranged", {})
	var spd := float(cfg.get("move_speed", 3.2)) * slow_factor
	match state:
		"wait":
			_face(d, delta)
			if state_time <= 0.0:
				_set_state("move", 0)
			return Vector3.ZERO
		"stagger", "cheer":
			if state_time <= 0.0 and state == "stagger":
				_set_state("move", 0)
			return Vector3.ZERO
		"down":
			return Vector3.ZERO
		"melee_windup":
			var total := float(m.get("telegraph", 0.7))
			var elapsed := total - state_time
			# Acompanha o aluno no início; depois trava a direção do golpe.
			if elapsed < float(m.get("track_until", 0.55)):
				_face(d, delta, 8.0)
				locked_yaw = visual.rotation.y
			else:
				visual.rotation.y = locked_yaw
			ring_mat.albedo_color.a = 0.2 + 0.4 * clampf(elapsed / total, 0, 1)
			if state_time <= 0.0:
				_melee_strike(m)
			return Vector3.ZERO
		"melee_recover", "ranged_recover":
			if state_time <= 0.0:
				alert.visible = false
				_set_state("move", 0)
			return Vector3.ZERO
		"ranged_windup":
			_face(d, delta, 6.0)
			aim_point = player.global_position
			_update_aim_line()
			if state_time <= 0.0:
				_ranged_fire(r)
			return Vector3.ZERO
		"move":
			_face(d, delta)
			# Decide o ataque.
			if dist <= float(m.get("range", 1.8)) - 0.15 and melee_cd <= 0.0:
				_start_melee(m)
				return Vector3.ZERO
			if dist >= float(r.get("min_distance", 4.0)) and ranged_cd <= 0.0 and rng.randf() < float(r.get("chance_per_second", 0.9)) * delta:
				_start_ranged(r)
				return Vector3.ZERO
			strafe_timer -= delta
			if strafe_timer <= 0.0:
				strafe_timer = rng.randf_range(0.8, 1.8)
				strafe_sign = -strafe_sign if rng.randf() < 0.6 else strafe_sign
			var keep := float(cfg.get("keep_distance", 1.35))
			var fwd := d.normalized() if dist > 0.01 else Vector3.ZERO
			var side := fwd.cross(Vector3.UP) * strafe_sign
			if dist > keep + 0.2:
				return (fwd + side * 0.25).normalized() * spd
			return side * spd * 0.5
	return Vector3.ZERO


func _start_melee(m: Dictionary) -> void:
	stats["melee_attacks"] += 1
	_set_state("melee_windup", float(m.get("telegraph", 0.7)))
	ring.visible = true
	alert.text = "!"
	alert.modulate = Color(1, 0.2, 0.15)
	alert.visible = true
	avatar.play_pose("melee_windup", float(m.get("telegraph", 0.7)))


func _melee_strike(m: Dictionary) -> void:
	ring.visible = false
	avatar.play_pose("punch", 0.35)
	melee_cd = float(m.get("cooldown", 1.1))
	_set_state("melee_recover", float(m.get("recover", 0.85)))
	alert.text = "Aberto!"
	alert.modulate = Color(0.55, 0.85, 1)
	var d := _to_player()
	var in_range := d.length() <= float(m.get("range", 1.8)) + 0.3
	var ang := rad_to_deg(facing().angle_to(d.normalized())) if d.length() > 0.01 else 0.0
	if in_range and ang <= float(m.get("arc_deg", 80)) * 0.5 and player.global_position.y - global_position.y < 0.9:
		if player.take_hit({"damage": float(m.get("damage", 12)), "from": global_position,
				"knockback": float(m.get("knockback", 5.0)), "stun": float(m.get("stun", 0.35)), "kind": "melee"}):
			stats["melee_hits"] += 1


func _start_ranged(r: Dictionary) -> void:
	stats["ranged_attacks"] += 1
	_set_state("ranged_windup", float(r.get("telegraph", 0.8)))
	alert.text = "!"
	alert.modulate = Color(0.8, 0.4, 1)
	alert.visible = true
	aim_line.visible = true
	avatar.play_pose("ranged_windup", float(r.get("telegraph", 0.8)))


func _update_aim_line() -> void:
	var d := aim_point - global_position
	d.y = 0
	var l := minf(d.length(), float(cfg.get("ranged", {}).get("range", 14.0)))
	if l < 0.1:
		return
	aim_line.scale = Vector3(1, 1, l)
	aim_line.rotation = Vector3(0, atan2(d.x, d.z), 0)
	aim_line.position = d.normalized() * l * 0.5 + Vector3(0, 0.04, 0)


func _ranged_fire(r: Dictionary) -> void:
	aim_line.visible = false
	alert.visible = false
	avatar.play_pose("cast", 0.35)
	ranged_cd = float(r.get("cooldown", 2.6))
	_set_state("ranged_recover", float(r.get("recover", 0.5)))
	var d := aim_point - global_position
	d.y = 0
	d = d.normalized() if d.length() > 0.01 else facing()
	var p := EFFECTS.Projectile.new()
	p.setup("rival", global_position + d * 0.6 + Vector3(0, float(r.get("height", 0.5)), 0), d * float(r.get("speed", 10)),
		float(r.get("range", 14)), float(r.get("radius", 0.22)), Color(0.75, 0.35, 1),
		{"damage": float(r.get("damage", 10)), "knockback": 3.0, "stun": 0.3, "kind": "ranged"}, [player])
	p.hit.connect(func(_n): stats["projectile_hits"] += 1)
	p.blocked.connect(func(c): if c is Node and (c as Node).is_in_group("earth_wall"): stats["projectiles_blocked"] += 1)
	(effects_root if effects_root else get_parent()).add_child(p)


# ------------------------------------------------------------ dano

func take_hit(info: Dictionary) -> bool:
	if not fighting or state == "down":
		return false
	hp = maxf(0.0, hp - float(info.get("damage", 5)))
	hp_changed.emit()
	var from: Vector3 = info.get("from", global_position)
	var push: Vector3 = info.get("push_dir", global_position - from)
	push.y = 0
	if push.length() > 0.01:
		knock = push.normalized() * float(info.get("knockback", 2.0))
	if info.has("slow"):
		slow_factor = float(info["slow"])
		slow_time = float(info.get("slow_time", 2.5))
		EFFECTS.combat_message(get_tree(), "Rival lento!", Color(0.5, 0.75, 1))
	if hp <= 0.0:
		_hide_telegraphs()
		_set_state("down", 0)
		avatar.play_pose("down", 999.0)
		fighting = false
		defeated.emit()
		return true
	# Golpe interrompe o rival, exceto logo depois de outro atordoamento.
	if armor_time <= 0.0 and float(info.get("stun", 0.3)) > 0.0:
		_hide_telegraphs()
		_set_state("stagger", float(info.get("stun", 0.3)))
		armor_time = float(cfg.get("stagger_armor", 1.0)) + float(info.get("stun", 0.3))
		avatar.play_pose("hit", float(info.get("stun", 0.3)))
	else:
		avatar.play_pose("hit", 0.15)
	return true


func is_slowed() -> bool:
	return slow_time > 0.0
