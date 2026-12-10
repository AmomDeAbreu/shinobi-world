extends Node
## Combate do estudante: vida, chakra, soco, chute, técnica de treino,
## contra-ataque e reação a golpes. Os números vêm de data/combat.json e
## data/jutsus.json. Nada aqui grava a ficha: o treino não altera o save.

signal changed
signal message(text: String, color: Color)
signal defeated

const EFFECTS := preload("res://scripts/jutsu_effects.gd")

var player: CharacterBody3D
var cfg: Dictionary
var max_hp := 100.0
var hp := 100.0
var max_chakra := 100.0
var chakra := 100.0
var chakra_regen := 5.0
## Técnica emprestada durante o treino (vazia fora dele).
var technique: Dictionary = {}
var tech_cd := 0.0
var in_duel := false
## Alvo do treino (rival) e onde criar os efeitos.
var target: Node3D
var effects_root: Node

var action := ""           # "punch", "kick", "cast", "recovery", "stun", ""
var action_time := 0.0
var action_resolved := false
var counter_time := 0.0
var down := false
const BUFFER := 0.18
var buffered := ""
var buffer_time := 0.0
var pending_cast_dir := Vector3.FORWARD
## Contadores para testes e para o retorno.
var stats := {"punch_hits": 0, "kick_hits": 0, "counters": 0, "evades": 0, "jutsu_casts": 0, "jutsu_hits": 0, "no_chakra": 0, "on_cooldown": 0, "dash_misses": 0, "chains": 0}


func _ready() -> void:
	player = get_parent()
	cfg = GameState.combat.get("player", {})
	max_hp = float(cfg.get("max_hp", 100))
	max_chakra = float(cfg.get("max_chakra", 100))
	chakra_regen = float(cfg.get("chakra_regen", 5.0))
	reset_vitals()


func reset_vitals() -> void:
	hp = max_hp
	chakra = max_chakra
	tech_cd = 0.0
	down = false
	action = ""
	action_time = 0.0
	counter_time = 0.0
	if player and player.avatar:
		player.avatar.play_pose("", 0)
	changed.emit()


func is_down() -> bool:
	return down


func _physics_process(delta: float) -> void:
	tech_cd = maxf(tech_cd - delta, 0.0)
	counter_time = maxf(counter_time - delta, 0.0)
	if in_duel and not down:
		chakra = minf(max_chakra, chakra + chakra_regen * delta)
	_advance_action(delta)
	if down or not player.input_enabled:
		return
	buffer_time = maxf(buffer_time - delta, 0.0)
	# Guarda por um instante o golpe apertado no fim da esquiva ou do golpe
	# anterior, para que o contra-ataque não se perca.
	for a in ["punch", "kick", "jutsu"]:
		if (_pressed(a) if a != "jutsu" else Input.is_action_just_pressed(a)) and not (a == "kick" and action == "punch" and action_resolved):
			if action != "" or not player.can_act():
				buffered = a
				buffer_time = BUFFER
			else:
				buffered = a
				buffer_time = 0.001
	# Encadear: soco que já acertou ou errou pode virar chute sem esperar.
	if action == "punch" and action_resolved and _pressed("kick"):
		action = ""
		player.move_lock = 0.0
		_start_melee("kick", true)
		stats["chains"] += 1
	elif action == "" and player.can_act() and buffered != "" and buffer_time > 0.0:
		var a := buffered
		buffered = ""
		buffer_time = 0.0
		if a == "jutsu":
			try_cast()
		else:
			_start_melee(a)
	changed.emit()


func _pressed(a: String) -> bool:
	if not Input.is_action_just_pressed(a):
		return false
	# O clique que só prendeu o mouse não conta como golpe.
	return not (player.click_is_capture() and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT if a == "punch" else MOUSE_BUTTON_RIGHT))


# ----------------------------------------------------------- golpes

func _soft_lock() -> void:
	if target and is_instance_valid(target) and in_duel:
		var d := target.global_position - player.global_position
		d.y = 0
		if d.length() < float(cfg.get("soft_lock_range", 4.0)):
			player.face_point(target.global_position)


func _start_melee(kind: String, chained := false) -> void:
	var m: Dictionary = cfg.get(kind, {})
	_soft_lock()
	action = kind
	action_resolved = false
	action_time = float(m.get("windup", 0.12)) + float(m.get("recover", 0.22))
	if chained:
		# Chute encadeado sai um pouco mais rápido.
		action_time -= float(m.get("windup", 0.2)) * 0.4
	player.move_lock = action_time
	player.avatar.play_pose(kind + "_windup", float(m.get("windup", 0.12)) * (0.6 if chained else 1.0))


func _advance_action(delta: float) -> void:
	if action == "":
		return
	action_time -= delta
	if action in ["punch", "kick"]:
		var m: Dictionary = cfg.get(action, {})
		if not action_resolved and action_time <= float(m.get("recover", 0.22)):
			action_resolved = true
			player.avatar.play_pose(action, float(m.get("recover", 0.22)))
			_resolve_melee(action, m)
	elif action == "cast":
		if not action_resolved and action_time <= 0.2:
			action_resolved = true
			_release_technique()
	if action_time <= 0.0:
		action = ""


func _resolve_melee(kind: String, m: Dictionary) -> void:
	if not (target and is_instance_valid(target) and in_duel):
		return
	var to := target.global_position - player.global_position
	to.y = 0
	var dist := to.length()
	if dist > float(m.get("range", 1.5)) + 0.3:
		return
	var ang := rad_to_deg(player.facing().angle_to(to.normalized())) if dist > 0.01 else 0.0
	if ang > float(m.get("arc_deg", 100)) * 0.5:
		return
	var dmg := float(m.get("damage", 5))
	var is_counter: bool = counter_time > 0.0 or (target.has_method("is_open") and target.is_open())
	if is_counter:
		dmg *= float(cfg.get("counter_multiplier", 1.5))
	var hit: bool = target.take_hit({"damage": dmg, "from": player.global_position,
		"knockback": float(m.get("knockback", 2.0)), "stun": float(m.get("stun", 0.3)), "kind": kind})
	if hit:
		stats[kind + "_hits"] += 1
		if is_counter:
			stats["counters"] += 1
			counter_time = 0.0
			message.emit("Contra-ataque! %d" % int(dmg), Color(1, 0.85, 0.3))


# ------------------------------------------------------- técnica

func technique_label() -> String:
	if technique.is_empty():
		return ""
	return "%s · %s" % [GameState.nature_info(technique["nature"]).get("jp", ""), technique["name"]]


## Usa a técnica de treino. Devolve "ok", "none", "cooldown", "chakra" ou "busy".
func try_cast() -> String:
	if technique.is_empty() or not in_duel:
		message.emit("Técnicas de treino só no duelo com o rival", Color(0.85, 0.85, 0.85))
		return "none"
	if action != "" or not player.can_act():
		return "busy"
	if tech_cd > 0.0:
		stats["on_cooldown"] += 1
		message.emit("Recarga: %.1f s" % tech_cd, Color(0.7, 0.8, 1))
		return "cooldown"
	var cost := float(technique.get("chakra_cost", 20))
	if chakra < cost:
		stats["no_chakra"] += 1
		message.emit("Chakra insuficiente (%d de %d)" % [int(chakra), int(cost)], Color(0.6, 0.75, 1))
		return "chakra"
	chakra -= cost
	tech_cd = float(technique.get("cooldown", 3.0))
	stats["jutsu_casts"] += 1
	_soft_lock()
	pending_cast_dir = player.facing()
	action = "cast"
	action_resolved = false
	action_time = float(technique.get("cast_time", 0.15)) + 0.2
	player.move_lock = action_time
	player.avatar.play_pose("seal", float(technique.get("cast_time", 0.15)))
	changed.emit()
	return "ok"


func _release_technique() -> void:
	player.avatar.play_pose("cast", 0.3)
	var t := technique
	var origin := player.global_position
	var dir := pending_cast_dir
	var root := effects_root if effects_root else player.get_parent()
	match t.get("kind", ""):
		"projectile":
			var aim := dir
			if target and is_instance_valid(target):
				var to := target.global_position - origin
				to.y = 0
				# Mira onde o rival está agora: se ele se mover, pode errar.
				if to.length() > 0.1 and rad_to_deg(dir.angle_to(to.normalized())) < 35.0:
					aim = to.normalized()
			var p := EFFECTS.Projectile.new()
			p.setup("player", origin + aim * 0.6 + Vector3(0, float(t.get("height", 0.75)), 0), aim * float(t.get("speed", 13)),
				float(t.get("range", 14)), float(t.get("radius", 0.38)), Color.html(GameState.nature_info("katon").get("color", "ff7a2e")),
				{"damage": float(t.get("damage", 20)), "knockback": 3.0, "stun": 0.45, "kind": "katon"}, [target] if target else [])
			p.hit.connect(func(_n): _jutsu_hit())
			root.add_child(p)
		"gust":
			var g := EFFECTS.Gust.new()
			g.setup(origin, dir, float(t.get("range", 4.2)), Color.html(GameState.nature_info("futon").get("color", "9fe3c8")))
			root.add_child(g)
			if target and is_instance_valid(target):
				var to := target.global_position - origin
				to.y = 0
				if to.length() <= float(t.get("range", 4.2)) + 0.3 and (to.length() < 0.5 or rad_to_deg(dir.angle_to(to.normalized())) <= float(t.get("arc_deg", 80)) * 0.5):
					var push := to.normalized() if to.length() > 0.05 else dir
					if target.take_hit({"damage": float(t.get("damage", 6)), "from": origin, "knockback": float(t.get("knockback", 10)),
							"stun": float(t.get("stun", 0.6)), "kind": "futon", "push_dir": push}):
						_jutsu_hit()
		"dash":
			var spd := float(t.get("distance", 7)) / float(t.get("duration", 0.3))
			player.start_dash(dir * spd, float(t.get("duration", 0.3)), "raiton")
			_dash_hit_done = false
			var trail := EFFECTS.Sparks.new()
			trail.setup(player, float(t.get("duration", 0.3)) + 0.15, Color.html(GameState.nature_info("raiton").get("color", "8fd0ff")))
			root.add_child(trail)
		"wall":
			var w := EFFECTS.EarthWall.new()
			var pos := origin + dir * float(t.get("distance", 1.6))
			w.setup(pos, dir, float(t.get("width", 2.6)), float(t.get("height", 1.7)), float(t.get("thickness", 0.5)), float(t.get("duration", 6)))
			root.add_child(w)
		"wave":
			var wv := EFFECTS.Wave.new()
			wv.setup(origin + dir * 0.5, dir, float(t.get("speed", 9)), float(t.get("range", 8)), float(t.get("width", 2.6)),
				Color.html(GameState.nature_info("suiton").get("color", "4aa3ff")),
				{"damage": float(t.get("damage", 6)), "knockback": 0.0, "stun": 0.2, "kind": "suiton",
				 "slow": float(t.get("slow", 0.45)), "slow_time": float(t.get("slow_time", 2.5))}, [target] if target else [])
			wv.hit.connect(func(_n): _jutsu_hit())
			root.add_child(wv)


func _jutsu_hit() -> void:
	stats["jutsu_hits"] += 1


var _dash_hit_done := false


func _process(_delta: float) -> void:
	# Investida Elétrica: acerta o rival que estiver no caminho.
	if player.dash_kind == "raiton" and not _dash_hit_done and target and is_instance_valid(target):
		var d := target.global_position - player.global_position
		d.y = 0
		if d.length() <= float(technique.get("hit_radius", 0.95)):
			_dash_hit_done = true
			if target.take_hit({"damage": float(technique.get("damage", 16)), "from": player.global_position,
					"knockback": 2.5, "stun": float(technique.get("stun", 0.5)), "kind": "raiton"}):
				_jutsu_hit()
			# Para junto do alvo em vez de atravessá-lo.
			player.dash_time = minf(player.dash_time, 0.03)


func on_dash_end(kind: String) -> void:
	if kind == "raiton" and not _dash_hit_done:
		# Errou: recuperação breve e visível.
		stats["dash_misses"] += 1
		var rec := float(technique.get("miss_recovery", 0.75))
		player.move_lock = maxf(player.move_lock, rec)
		player.velocity.x = 0.0
		player.velocity.z = 0.0
		action = "recovery"
		action_time = rec
		player.avatar.play_pose("hit", rec)
		message.emit("Investida errou: recuperação", Color(0.7, 0.85, 1))
	_dash_hit_done = true


# --------------------------------------------------------- defesa

## Golpe recebido do rival. Devolve true se acertou.
func take_hit(info: Dictionary) -> bool:
	if down or not in_duel:
		return false
	if player.is_invulnerable():
		stats["evades"] += 1
		counter_time = float(cfg.get("counter_window", 1.2))
		message.emit("Esquiva! Contra-ataque liberado", Color(0.6, 1, 0.7))
		return false
	hp = maxf(0.0, hp - float(info.get("damage", 5)))
	var from: Vector3 = info.get("from", player.global_position)
	var push := player.global_position - from
	push.y = 0
	push = push.normalized() * float(info.get("knockback", 3.0)) if push.length() > 0.01 else Vector3.ZERO
	action = ""
	if player.dash_kind == "raiton":
		_dash_hit_done = true
	player.knockback(push, float(info.get("stun", cfg.get("hit_stun", 0.35))))
	player.avatar.play_pose("hit", 0.3)
	changed.emit()
	if hp <= 0.0:
		down = true
		player.avatar.play_pose("down", 999.0)
		defeated.emit()
	return true
