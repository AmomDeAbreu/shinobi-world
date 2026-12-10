extends Node
## Teste de ponta a ponta do M1 em modo headless:
##   godot --headless --path game res://tests/test_m1.tscn
## Usa um save separado (user://teste_m1.json) e anda com o estudante usando
## as mesmas ações de teclado do jogo (move_*, interact), com física real.

const MAIN := preload("res://scenes/main.tscn")
const MID := "d_pergaminho_perdido"
const BOARD_SPOT := Vector3(3.3, 0, 1.35)
const SCROLL_SPOT := Vector3(-2.58, 0, -0.28)
const WAYPOINT := Vector3(1.6, 0, 1.7)
## Percurso no cenário real: lajotas do caminho central e contorno dos postes.
const TILE_POINT := Vector3(-0.2, 0, 1.7)
const POSTS := [Vector3(-3.33, 0, -0.05), Vector3(-3.33, 0, 0.47), Vector3(-3.33, 0, 0.98)]
const TO_SCROLL := [Vector3(1.6, 0, 1.7), Vector3(-0.2, 0, 1.7), Vector3(-3.95, 0, 1.65), Vector3(-3.95, 0, -0.62), Vector3(-2.9, 0, -0.66), Vector3(-2.58, 0, -0.28)]
const TO_BOARD := [Vector3(-2.2, 0, 1.6), Vector3(-0.2, 0, 1.7), Vector3(1.6, 0, 1.7), Vector3(3.3, 0, 1.35)]

var main: Node
var player: CharacterBody3D
var failures := 0
var min_post_dist := INF
var tile_frames := 0
var checks := 0


func _ready() -> void:
	GameState.save_path = "user://teste_m1.json"
	GameState.delete_save()
	await _run()
	print("\n==== %d verificações, %d falhas ====" % [checks, failures])
	print("RESULTADO: " + ("PASSOU" if failures == 0 else "FALHOU"))
	get_tree().quit(1 if failures > 0 else 0)


func _run() -> void:
	await _load_main()

	print("\n-- Nascimento e piso")
	await _frames(40)
	_check(player.is_on_floor(), "estudante apoiado no piso após nascer (y=%.3f)" % player.global_position.y)
	_check(player.global_position.distance_to(Vector3(0, 0, 3.8)) < 0.2, "nasceu em (0, 0.08, 3.8)")
	_check(_scroll() != null, "pergaminho existe enquanto a coleta não ocorreu")
	_check(_p("xp") == 0 and _p("training_points") == 0 and _p("level") == 1, "ficha nova: nível 1, XP 0, 0 pontos")
	_check(GameState.rank_name() == "Estudante da Academia", "graduação Estudante")

	print("\n-- Pergaminho antes de aceitar")
	player.global_position = SCROLL_SPOT + Vector3(0, 0.05, 0.6)
	await _frames(10)
	_check(player.current_prompt().contains("quadro"), "dica manda ir ao quadro: \"%s\"" % player.current_prompt())
	await _press_interact()
	_check(GameState.get_mission_state(MID) == "available", "não coleta sem missão aceita")
	player.respawn()
	await _frames(10)

	print("\n-- Andar até o quadro e aceitar")
	_check(await _walk_to(TILE_POINT + Vector3(0.2, 0, 0.6), true) and await _walk_to(BOARD_SPOT, true),
		"chegou ao quadro pelas lajotas andando com WASD + Shift (%s)" % _pos())
	_check(tile_frames > 15, "caminhou sobre as lajotas do caminho central (%d quadros)" % tile_frames)
	_check(player.current_prompt().begins_with("[E] Aceitar"), "dica no quadro: \"%s\"" % player.current_prompt())
	await _press_interact()
	_check(GameState.get_mission_state(MID) == "active", "missão aceita (estado active)")
	_check(GameState.get_objective_text(MID).contains("Encontre"), "objetivo mudou para procurar o pergaminho")
	await _press_interact()
	_check(GameState.get_mission_state(MID) == "active" and _p("xp") == 0, "interagir sem o pergaminho não entrega nem paga")
	_check(not GameState.deliver_mission(MID), "deliver_mission recusa antes da coleta")

	print("\n-- Recolher o pergaminho")
	min_post_dist = INF
	_check(await _walk_path(TO_SCROLL), "chegou ao pergaminho contornando os postes (%s)" % _pos())
	_check(min_post_dist < 0.75, "passou junto aos postes de treino (menor distância %.2f m)" % min_post_dist)
	_check(player.current_prompt().contains("Recolher"), "dica: \"%s\"" % player.current_prompt())
	await _press_interact()
	await _frames(3)
	_check(GameState.get_mission_state(MID) == "collected", "pergaminho recolhido (estado collected)")
	_check(_scroll() == null, "pergaminho saiu do mapa")
	_check(GameState.get_objective_text(MID).contains("Volte ao quadro"), "objetivo mudou para voltar ao quadro")
	_check(_p("xp") == 0, "coleta não paga XP")

	print("\n-- Fechar e continuar antes da entrega")
	await _reload()
	_check(GameState.get_mission_state(MID) == "collected", "estado collected preservado após recarregar")
	_check(_scroll() == null, "pergaminho não reaparece após recarregar")

	print("\n-- Voltar e entregar")
	_check(await _walk_path(TO_BOARD), "voltou ao quadro andando (%s)" % _pos())
	_check(player.current_prompt().contains("Entregar"), "dica: \"%s\"" % player.current_prompt())
	await _press_interact()
	_check(GameState.get_mission_state(MID) == "completed", "missão concluída")
	_check(_p("xp") == 100, "primeira entrega: XP = 100 (obtido %d)" % _p("xp"))
	_check(_p("training_points") == 1, "primeira entrega: pontos de treino = 1 (obtido %d)" % _p("training_points"))
	_check(int(GameState.profile["missions_completed"]["D"]) == 1, "missões D concluídas = 1")
	_check(_p("level") == 2, "nível 2 aos 100 XP")
	_check(GameState.profile["unlocked_techniques"].has("fluxo_de_chakra"), "Fluxo de Chakra liberado")

	print("\n-- Interagir de novo")
	for i in 3:
		await _press_interact()
	_check(not GameState.deliver_mission(MID), "deliver_mission recusa a segunda entrega")
	_check(_p("xp") == 100 and _p("training_points") == 1 and int(GameState.profile["missions_completed"]["D"]) == 1,
		"após 4 tentativas extras: XP 100, 1 ponto, 1 missão D")

	print("\n-- Arquivo salvo e recarga depois da entrega")
	var disk = JSON.parse_string(FileAccess.get_file_as_string(GameState.save_path))
	_check(disk is Dictionary and int(disk["xp"]) == 100 and int(disk["training_points"]) == 1, "arquivo em disco: XP 100, 1 ponto")
	await _reload()
	_check(_p("xp") == 100 and _p("training_points") == 1 and _p("level") == 2, "após recarregar: XP 100, 1 ponto, nível 2")
	player.global_position = BOARD_SPOT + Vector3(0, 0.05, 0)
	await _frames(10)
	await _press_interact()
	_check(_p("xp") == 100 and _p("training_points") == 1, "interagir após recarregar mantém o saldo")

	print("\n-- Colisões")
	player.global_position = Vector3(3.3, 0.05, 2.4)
	await _push(Vector3(0, 0, -1), 2.0)
	_check(player.global_position.z > 0.84 + 0.2, "não atravessa o quadro (z=%.2f)" % player.global_position.z)
	player.global_position = Vector3(0, 0.05, 0)
	await _push(Vector3(0, 0, -1), 4.0)
	_check(player.global_position.z > -3.4, "não atravessa o prédio (z=%.2f)" % player.global_position.z)
	player.global_position = Vector3(-3.33, 0.08, 2.0)
	await _push(Vector3(0, 0, -1), 2.0)
	_check(player.global_position.z > 0.98 + 0.25, "não atravessa o poste de treino (z=%.2f)" % player.global_position.z)
	player.global_position = Vector3(0, 0.05, 3.8)
	await _push(Vector3(0, 0, 1), 3.0)
	_check(player.global_position.z < 5.5, "não sai pela entrada sul (z=%.2f)" % player.global_position.z)
	player.global_position = Vector3(0, 0.05, 0)
	await _push(Vector3(1, 0, 0), 4.0)
	_check(player.global_position.x < 7.0, "não atravessa a cerca leste (x=%.2f)" % player.global_position.x)
	_check(player.global_position.y > -0.05, "não afunda no piso (y=%.3f)" % player.global_position.y)

	if main.uses_court_glb:
		print("(cenário: academy_court.glb)")
	else:
		print("(cenário: substituto em caixas, academy_court.glb ausente)")


# --------------------------------------------------------------- apoio

func _load_main() -> void:
	main = MAIN.instantiate()
	add_child(main)
	player = main.get_node("Player")
	await _frames(5)


func _reload() -> void:
	main.queue_free()
	await get_tree().process_frame
	GameState.reload_from_disk()
	await _load_main()


func _scroll() -> Node:
	var s = main.get_node_or_null("MissionScroll")
	return s if s and not s.is_queued_for_deletion() else null


func _p(k: String) -> int:
	return int(GameState.profile[k])


func _pos() -> String:
	return "%.2f, %.2f" % [player.global_position.x, player.global_position.z]


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _press_interact() -> void:
	Input.action_press("interact")
	await get_tree().process_frame
	await get_tree().process_frame
	Input.action_release("interact")
	await get_tree().process_frame


func _set_move(d: Vector3) -> void:
	# Câmera em yaw 0: frente = -Z, direita = +X.
	Input.action_press("move_right", maxf(d.x, 0)) if d.x > 0 else Input.action_release("move_right")
	Input.action_press("move_left", maxf(-d.x, 0)) if d.x < 0 else Input.action_release("move_left")
	Input.action_press("move_back", maxf(d.z, 0)) if d.z > 0 else Input.action_release("move_back")
	Input.action_press("move_forward", maxf(-d.z, 0)) if d.z < 0 else Input.action_release("move_forward")


func _release_all() -> void:
	for a in ["move_right", "move_left", "move_back", "move_forward", "run"]:
		Input.action_release(a)


func _walk_to(target: Vector3, run := false) -> bool:
	player.cam_yaw.rotation.y = 0
	if run:
		Input.action_press("run")
	var ok := false
	for i in 60 * 12:
		var d := target - player.global_position
		d.y = 0
		if d.length() < 0.25:
			ok = true
			break
		_set_move(d.normalized())
		await get_tree().physics_frame
		_track()
	_release_all()
	await _frames(20)
	return ok


func _walk_path(points: Array) -> bool:
	for i in points.size():
		if not await _walk_to(points[i], i % 2 == 0):
			return false
	return true


func _track() -> void:
	var p := player.global_position
	for post in POSTS:
		min_post_dist = minf(min_post_dist, Vector2(p.x - post.x, p.z - post.z).length())
	if p.x > -0.9 and p.x < 0.5 and p.z > -0.9 and p.z < 4.9:
		tile_frames += 1


func _push(d: Vector3, seconds: float) -> void:
	player.cam_yaw.rotation.y = 0
	await _frames(2)
	_set_move(d)
	await _frames(int(seconds * 60))
	_release_all()
	await _frames(5)


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
	print(("  OK   " if ok else "  FALHA ") + label)
