extends Node
## Capturas de conferência visual (precisa de janela/GPU, ou xvfb):
##   godot --path game res://tests/screenshots.tscn -- --out=/caminho
## Criador com as duas roupas, corrida no pátio e o duelo visto pela câmera
## normal do jogo: os dois em guarda, contato do soco, reação do rival, chute.

const MAIN := preload("res://scenes/main.tscn")
const CREATOR := preload("res://scenes/character_creator.tscn")
var out := "user://capturas"


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.trim_prefix("--out=")
	DirAccess.make_dir_recursive_absolute(out)
	GameState.save_path = "user://captura.json"
	GameState.delete_save()

	var cr := CREATOR.instantiate()
	cr.change_scene_on_confirm = false
	add_child(cr)
	await _wait(20)
	await _shot("01_criador_franja_verde")
	cr.select("hair", "topknot")
	cr.select("skin", "pele_morena")
	cr.select("outfit", "roxa_menta")
	await _wait(10)
	await _shot("02_criador_coque_roxa")
	cr.select("skin", "pele_escura")
	cr.select("outfit", "verde_laranja")
	cr.turntable.rotation.y = 2.6
	await _wait(10)
	await _shot("03_criador_pele_escura_girado")
	cr.turntable.rotation.y = 0
	cr.select("hair", "swept")
	cr.select("skin", "pele_media")
	cr.confirm()
	cr.queue_free()
	await _wait(3)

	var main := MAIN.instantiate()
	add_child(main)
	var p: CharacterBody3D = main.get_node("Player")
	var duel = main.duel
	var rival = duel.rival
	await _wait(20)
	# Corrida pelo pátio (locomoção), vista por trás.
	p.cam_yaw.rotation.y = PI * 0.15
	Input.action_press("move_forward")
	Input.action_press("run")
	await _wait(24)
	await _shot("04_patio_correndo")
	Input.action_release("move_forward")
	Input.action_release("run")
	await _wait(30)

	# Duelo: posiciona os dois e olha pela câmera normal, por trás do estudante.
	duel.start_duel()
	await _wait(60)
	rival.melee_cd = 99.0
	rival.ranged_cd = 99.0
	p.global_position = Vector3(0, 0.05, 3.0)
	p.velocity = Vector3.ZERO
	rival.global_position = Vector3(1.15, 0.05, 3.0)
	rival.velocity = Vector3.ZERO
	rival.ai_velocity = Vector2.ZERO
	rival.state = "move"
	p.face_point(rival.global_position)
	p.cam_yaw.rotation.y = atan2(-(1.15), 0.0) + 0.5
	await _wait(25)
	await _shot("05_duelo_os_dois_em_guarda")
	rival.state = "stagger"
	rival.state_time = 3.0
	Input.action_press("punch")
	await _wait(2)
	Input.action_release("punch")
	await _wait(int(0.25 * 60) - 2)
	await _shot("06_soco_contato")
	await _wait(8)
	await _shot("07_rival_reage_ao_soco")
	await _wait(25)
	rival.global_position = p.global_position + (rival.global_position - p.global_position).normalized() * 1.15
	Input.action_press("kick")
	await _wait(2)
	Input.action_release("kick")
	await _wait(int(0.333 * 60))
	await _shot("08_chute_contato")
	await _wait(18)
	await _shot("09_chute_recuo")
	get_tree().quit()


func _wait(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _shot(n: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out.path_join(n + ".png"))
	print("captura: ", n)
