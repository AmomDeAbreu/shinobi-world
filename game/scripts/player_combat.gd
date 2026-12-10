extends Node
## Combate do estudante: vida, chakra, soco, chute, técnica de treino,
## contra-ataque e reação a golpes. Os números vêm de data/combat.json e
## data/jutsus.json. Nada aqui grava a ficha: o treino não altera o save.
##
## Tempos do pacote do primeiro duelo (docs/troca_duelo.json), contados desde
## o início do próprio clipe:
## - soco = Duelo_PlantCounter (0,458 s): contato 0,250 · emenda 0,417;
## - chute = Duelo_KickToBlock (0,625 s): contato 0,333;
## - Katon = Duelo_RetreatSeal + Duelo_KatonRelease: projétil sai da boca
##   (osso Head, ponto local 0 · 0,051 · 0,123) no evento "boca".
## O controlador é dono do deslocamento: os clipes tocam no lugar.
##
## O que cancela o quê (o golpe nunca trava além da duração do clipe):
## - soco → chute: K apertado em qualquer instante do soco entra na fila e o
##   chute sai na emenda (0,417 s); K logo depois do fim (buffer) também sai;
## - soco/chute → esquiva: depois do contato, Ctrl/C cancela o resto do clipe;
## - Katon → esquiva/andar: depois da saída do projétil + "lock_after";
## - golpe do rival interrompe qualquer ação (inclusive o selo do Katon).

signal changed
signal message(text: String, color: Color)
signal defeated

const EFFECTS := preload("res://scripts/jutsu_effects.gd")
const EPS := 0.001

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

var action := ""           # "punch", "kick", "cast", "recovery", ""
var action_elapsed := 0.0
var action_length := 0.0
var action_resolved := false
var chain_queued := false
var cast_phase := ""       # Katon: "seal" e depois "release"
var counter_time := 0.0
var down := false
var buffer_window := 0.18
var buffered := ""
var buffer_time := 0.0
var pending_cast_dir := Vector3.FORWARD
## Contadores e registros para testes e para o retorno.
var stats := {"punch_hits": 0, "kick_hits": 0, "counters": 0, "evades": 0, "jutsu_casts": 0, "jutsu_hits": 0, "no_chakra": 0,
	"on_cooldown": 0, "dash_misses": 0, "chains": 0, "hits_taken": 0, "dodge_cancels": 0}
## Instante do contato de cada golpe, contado desde o início do clipe.
var contact_log: Array = []
## Último disparo: origem (boca) e instante desde o início do cast.
var last_release := {}
var last_hit_reaction := ""
## Instante do soco em que o chute emendado começou.
var last_chain_at := -1.0


func _ready() -> void:
	player = get_parent()
	cfg = GameState.combat.get("player", {})
	max_hp = float(cfg.get("max_hp", 100))
	max_chakra = float(cfg.get("max_chakra", 100))
	chakra_regen = float(cfg.get("chakra_regen", 5.0))
	buffer_window = float(cfg.get("input_buffer", 0.18))
	reset_vitals()


func reset_vitals() -> void:
	hp = max_hp
	chakra = max_chakra
	tech_cd = 0.0
	down = false
	action = ""
	action_elapsed = 0.0
	chain_queued = false
	cast_phase = ""
	counter_time = 0.0
	if player and player.avatar:
		player.avatar.stop_action()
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
	var pressed := {"punch": _pressed("punch"), "kick": _pressed("kick"), "jutsu": Input.is_action_just_pressed("jutsu")}
	# Durante o soco, K fica na fila e o chute sai na emenda do clipe.
	if action == "punch" and pressed["kick"]:
		chain_queued = true
		pressed["kick"] = false
	# Guarda por um instante o golpe apertado no fim da esquiva ou do golpe
	# anterior, para que o contra-ataque não se perca.
	for a in ["punch", "kick", "jutsu"]:
		if pressed[a]:
			buffered = a
			buffer_time = buffer_window if (action != "" or not player.can_act()) else 0.001
	if action == "" and player.can_act() and buffered != "" and buffer_time > 0.0:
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


func melee_cfg(kind: String) -> Dictionary:
	return cfg.get(kind, {})


func _start_melee(kind: String, chained := false) -> void:
	var m := melee_cfg(kind)
	_soft_lock()
	action = kind
	action_elapsed = 0.0
	action_resolved = false
	chain_queued = false
	action_length = float(m.get("duration", 0.5))
	# O golpe trava o deslocamento só até o fim do próprio clipe.
	player.move_lock = action_length
	if chained:
		stats["chains"] += 1
	player.avatar.play_action(String(m.get("clip", "")), 0.0, 1.0, action_length, kind + "_windup")


func _advance_action(delta: float) -> void:
	if action == "":
		return
	action_elapsed += delta
	match action:
		"punch", "kick":
			var m := melee_cfg(action)
			if not action_resolved and action_elapsed >= float(m.get("contact", 0.25)) - EPS:
				action_resolved = true
				contact_log.append({"kind": action, "t": action_elapsed})
				if not player.avatar.has_clip(String(m.get("clip", ""))):
					player.avatar.play_pose(action, action_length - action_elapsed)
				_resolve_melee(action, m)
			if action == "punch" and chain_queued and action_elapsed >= float(m.get("chain_from", 0.4167)) - EPS:
				last_chain_at = action_elapsed
				_start_melee("kick", true)
				return
		"cast":
			_advance_cast()
	if action_elapsed >= action_length - EPS:
		action = ""
		cast_phase = ""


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
	var hit: bool = target.take_hit({"damage": dmg, "from": player.global_position, "push_dir": to.normalized() if dist > 0.01 else player.facing(),
		"push_m": float(m.get("push_m", 0.3)), "push_time": float(m.get("push_time", 0.2)), "knockback": 0.0,
		"stun": float(m.get("stun", 0.3)), "hitstop": float(m.get("hitstop", 0.05)), "kind": kind})
	if hit:
		stats[kind + "_hits"] += 1
		player.avatar.hitstop(float(m.get("hitstop", 0.05)))
		if is_counter:
			stats["counters"] += 1
			counter_time = 0.0
			message.emit("Contra-ataque! %d" % int(dmg), Color(1, 0.85, 0.3))


## Esquiva no meio de um golpe: só depois do contato (ou da saída da técnica).
func cancel_for_dodge() -> bool:
	if down:
		return false
	var ok := (action in ["punch", "kick"] and action_resolved) or (action == "cast" and action_resolved)
	if not ok:
		return false
	action = ""
	cast_phase = ""
	chain_queued = false
	player.move_lock = 0.0
	stats["dodge_cancels"] += 1
	return true


# ------------------------------------------------------- técnica

func technique_label() -> String:
	if technique.is_empty():
		return ""
	return "%s · %s" % [GameState.nature_info(technique["nature"]).get("jp", ""), technique["name"]]


## Tempo do início do cast até a técnica sair. Com selo + liberação (Katon),
## vem dos eventos dos clipes; nas outras, de "cast_time".
static func cast_time_of(t: Dictionary) -> float:
	var a: Dictionary = t.get("anim", {})
	if a.has("seal"):
		return (float(a["seal_event"]) - float(a.get("seal_from", 0.0))) + (float(a["release_event"]) - float(a.get("release_from", 0.0)))
	return float(t.get("cast_time", 0.15))


## Usa a técnica de treino. Devolve "ok", "none", "cooldown", "chakra" ou "busy".
func try_cast() -> String:
	if technique.is_empty() or not in_duel:
		# Fora do duelo, R/1 dentro do círculo do exame pertence ao exame Genin.
		if not in_duel and get_tree().get_nodes_in_group("usa_tecnica_fora_do_duelo").any(func(n): return n.player_inside()):
			return "none"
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
	action_elapsed = 0.0
	action_resolved = false
	var ct := cast_time_of(technique)
	action_length = ct + float(technique.get("lock_after", 0.2))
	player.move_lock = action_length
	var a: Dictionary = technique.get("anim", {})
	if a.has("seal"):
		cast_phase = "seal"
		player.avatar.play_action(String(a["seal"]), float(a.get("seal_from", 0.0)), 1.0, action_length, "seal")
	else:
		cast_phase = ""
		var clip := String(a.get("clip", ""))
		# Começa o clipe de modo que o gesto principal coincida com a saída.
		player.avatar.play_action(clip, maxf(0.0, float(a.get("event", 0.0)) - ct), 1.0, action_length, "seal")
	changed.emit()
	return "ok"


func _advance_cast() -> void:
	var a: Dictionary = technique.get("anim", {})
	if cast_phase == "seal" and action_elapsed >= float(a["seal_event"]) - float(a.get("seal_from", 0.0)) - EPS:
		cast_phase = "release"
		player.avatar.play_action(String(a["release"]), float(a.get("release_from", 0.0)), 1.0, action_length - action_elapsed, "cast")
	if not action_resolved and action_elapsed >= cast_time_of(technique) - EPS:
		action_resolved = true
		if not player.avatar.has_clip(String(a.get("release", a.get("clip", "")))):
			player.avatar.play_pose("cast", 0.3)
		_release_technique()


## Ponto de saída da técnica: osso indicado no pacote ou altura fixa.
func cast_origin() -> Vector3:
	var a: Dictionary = technique.get("anim", {})
	if a.has("origin_bone") and player.avatar.skeleton and player.avatar.skeleton.find_bone(String(a["origin_bone"])) >= 0:
		var l: Array = a.get("origin_local", [0, 0, 0])
		return player.avatar.bone_point(String(a["origin_bone"]), Vector3(l[0], l[1], l[2]))
	return player.global_position + pending_cast_dir * 0.6 + Vector3(0, float(technique.get("height", 0.75)), 0)


func _release_technique() -> void:
	var t := technique
	var origin := player.global_position
	var dir := pending_cast_dir
	var root := effects_root if effects_root else player.get_parent()
	match t.get("kind", ""):
		"projectile":
			var start := cast_origin()
			var aim := dir
			if target and is_instance_valid(target):
				var to := target.global_position - origin
				to.y = 0
				# Direção fixada no disparo, onde o rival está agora: se ele
				# se mover, a bola passa pela linha que ele desocupou.
				if to.length() > 0.1 and rad_to_deg(dir.angle_to(to.normalized())) < 35.0:
					var aim_h := float(t.get("anim", {}).get("aim_height", -1.0))
					if aim_h >= 0.0:
						aim = (target.global_position + Vector3(0, aim_h, 0) - start).normalized()
					else:
						aim = to.normalized()
			last_release = {"origin": start, "t": action_elapsed, "aim": aim}
			var info := {"damage": float(t.get("damage", 20)), "knockback": 3.0, "stun": 0.45, "kind": "katon", "hitstop": 0.06}
			if t.has("burn"):
				info["burn"] = t["burn"]
			var p := EFFECTS.Projectile.new()
			p.setup("player", start, aim * float(t.get("speed", 13)),
				float(t.get("range", 14)), float(t.get("radius", 0.38)), Color.html(GameState.nature_info("katon").get("color", "ff7a2e")),
				info, [target] if target else [])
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
					"knockback": 2.5, "stun": float(technique.get("stun", 0.5)), "kind": "raiton", "hitstop": 0.05}):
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
		action_elapsed = 0.0
		action_length = rec
		player.avatar.play_action("SprintStop", 0.0, 1.0, rec, "hit")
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
	stats["hits_taken"] += 1
	var from: Vector3 = info.get("from", player.global_position)
	var push := player.global_position - from
	push.y = 0
	push = push.normalized() * float(info.get("knockback", 3.0)) if push.length() > 0.01 else Vector3.ZERO
	# O golpe interrompe a ação em andamento (inclusive o selo).
	action = ""
	cast_phase = ""
	chain_queued = false
	if player.dash_kind == "raiton":
		_dash_hit_done = true
	var stun := float(info.get("stun", cfg.get("hit_stun", 0.35)))
	player.knockback(push, stun)
	# Reação visível: recuo, impacto congelado e clarão; volta ao controle
	# quando o atordoamento acaba (andar cancela o resto do clipe).
	var r: Dictionary = cfg.get("hit_reaction", {})
	last_hit_reaction = String(r.get("clip", "Duelo_DeflectedRecoil"))
	player.avatar.play_action(last_hit_reaction, float(r.get("from", 0.0)), float(r.get("speed", 1.0)), stun, "hit")
	player.avatar.hitstop(float(r.get("hitstop", 0.06)))
	player.avatar.flash(Color(1, 0.3, 0.25), float(r.get("flash", 0.12)))
	changed.emit()
	if hp <= 0.0:
		down = true
		player.avatar.play_action("TrainingDefeat", 0.0, 1.0, 999.0, "down", true)
		defeated.emit()
	return true
