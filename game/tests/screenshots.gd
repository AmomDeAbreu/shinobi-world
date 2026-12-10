extends Node
## Capturas do estudante real (precisa de janela/GPU):
##   godot --path game res://tests/screenshots.tscn -- --out=/caminho
## O criador é aberto como no jogo; no pátio, o estudante corre com as
## ações de teclado (move_forward + run).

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
	await _shot("1_criador_franja_verde")
	cr.select("hair", "topknot")
	cr.select("skin", "pele_morena")
	cr.select("outfit", "roxa_menta")
	await _wait(10)
	await _shot("2_criador_coque_roxa")
	cr.turntable.rotation.y = 2.6
	await _wait(10)
	await _shot("3_criador_coque_girado")
	cr.turntable.rotation.y = 0
	# Rosto em close com a câmera principal
	cr.camera.h_offset = 0
	cr.camera.fov = 20
	cr.camera.look_at_from_position(Vector3(0, 1.15, 2.2), Vector3(0, 1.1, 0))
	cr.select("hair", "swept")
	cr.select("skin", "pele_media")
	cr.select("outfit", "verde_laranja")
	await _wait(10)
	await _shot("4_rosto_franja")
	cr.select("hair", "topknot")
	await _wait(10)
	await _shot("5_rosto_coque")
	cr.select("hair", "swept")
	cr.confirm()
	cr.queue_free()
	await _wait(3)

	var main := MAIN.instantiate()
	add_child(main)
	var p: CharacterBody3D = main.get_node("Player")
	await _wait(20)
	GameState.accept_mission("d_pergaminho_perdido")
	GameState.collect_mission_item("d_pergaminho_perdido")
	# Corre do nascimento em direção ao quadro, visto por trás.
	var to_board := Vector3(3.3, 0, 1.05) - p.global_position
	p.cam_yaw.rotation.y = atan2(-to_board.x, -to_board.z)
	await _wait(2)
	Input.action_press("move_forward")
	Input.action_press("run")
	await _wait(22)
	await _shot("6_patio_correndo_ao_quadro")
	await _wait(9)
	await _shot("7_patio_correndo_ao_quadro_b")
	Input.action_release("move_forward")
	Input.action_release("run")
	await _wait(40)
	GameState.deliver_mission("d_pergaminho_perdido")
	p.cam_yaw.rotation.y += PI * 0.8
	await _wait(20)
	await _shot("8_entrega_frente")
	get_tree().quit()


func _wait(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _shot(n: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out.path_join(n + ".png"))
	print("captura: ", n)
