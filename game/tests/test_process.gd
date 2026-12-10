extends "res://tests/test_m1.gd"
## Teste em processos separados. Rode na ordem:
##   godot --headless --path game res://tests/test_process.tscn -- --save=user://teste_processo.json --phase=jogar
##   godot --headless --path game res://tests/test_process.tscn -- --save=user://teste_processo.json --phase=conferir
## A fase "conferir" abre um processo novo e lê a ficha do disco no início, como o jogo.
## Etapa 2 (Academia), com outro save:
##   ... -- --save=user://teste_processo_genin.json --phase=genin
##   ... -- --save=user://teste_processo_genin.json --phase=conferir_genin
## "genin" abre a cena inicial do projeto (menu), faz Novo jogo → criador → missão
## → compra de Fluxo de Chakra → exame no círculo. "conferir_genin" reabre o jogo
## em processo novo e confere Continuar, origem, técnica, saldo e graduação.

const CREATOR := preload("res://scenes/character_creator.tscn")
const EXPECTED := {"hair": "topknot", "Skin": "6e4330", "Jacket": "7f74b0", "Sash": "7fc4a6"}
const CIRCLE := Vector3(4.1, 0, 3.3)


func _ready() -> void:
	var phase := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--phase="):
			phase = a.trim_prefix("--phase=")
	print("Fase: %s · save: %s" % [phase, GameState.save_path])
	if phase == "jogar":
		await _play()
	elif phase == "conferir":
		await _verify()
	elif phase == "genin":
		await _play_genin()
	elif phase == "conferir_genin":
		await _verify_genin()
	else:
		_check(false, "use --phase=jogar ou --phase=conferir")
	print("\n==== %d verificações, %d falhas ====" % [checks, failures])
	print("RESULTADO: " + ("PASSOU" if failures == 0 else "FALHOU"))
	get_tree().quit(1 if failures > 0 else 0)


func _play() -> void:
	GameState.delete_save()
	_check(load("res://scripts/boot.gd").target_scene().ends_with("character_creator.tscn"), "primeira abertura mostra o criador")
	var cr := CREATOR.instantiate()
	cr.change_scene_on_confirm = false
	add_child(cr)
	await _frames(3)
	cr.option_buttons["hair"]["topknot"].pressed.emit()
	cr.option_buttons["skin"]["pele_escura"].pressed.emit()
	cr.option_buttons["outfit"]["roxa_menta"].pressed.emit()
	cr.name_edit.text = "Kaito"
	cr.enter_button.pressed.emit()
	_check(not GameState.needs_character_creation(), "botão “Entrar na Academia” confirmou a ficha")
	cr.queue_free()
	await _frames(2)
	await _load_main()
	await _frames(20)
	_check(player.avatar.snapshot() == EXPECTED, "estudante no pátio com coque, pele escura e roupa roxa")
	_check(await _walk_to(BOARD_SPOT, true), "andou até o quadro")
	await _press_interact()
	_check(GameState.get_mission_state(MID) == "active", "aceitou com E")
	_check(await _walk_path(TO_SCROLL), "andou até o pergaminho")
	await _press_interact()
	await _frames(3)
	_check(GameState.get_mission_state(MID) == "collected", "recolheu com E")
	_check(await _walk_path(TO_BOARD), "voltou ao quadro")
	await _press_interact()
	var p := GameState.profile
	_check(int(p["xp"]) == 100 and int(p["training_points"]) == 1 and int(p["level"]) == 2 and int(p["missions_completed"]["D"]) == 1,
		"entrega: 100 XP, 1 ponto, nível 2, 1 missão D")
	await _press_interact()
	_check(int(GameState.profile["xp"]) == 100 and int(GameState.profile["training_points"]) == 1, "entregar de novo no mesmo processo não paga")


func _verify() -> void:
	var p := GameState.profile
	_check(GameState.has_saved_profile, "processo novo encontrou a ficha gravada")
	_check(load("res://scripts/boot.gd").target_scene().ends_with("main.tscn"), "processo novo vai direto ao pátio, sem criador")
	_check(p["name"] == "Kaito", "mesmo estudante (Kaito)")
	_check(int(p["xp"]) == 100 and int(p["training_points"]) == 1 and int(p["level"]) == 2 and int(p["missions_completed"]["D"]) == 1,
		"processo novo: 100 XP, 1 ponto, nível 2, 1 missão D")
	_check(p["unlocked_techniques"].has("fluxo_de_chakra"), "processo novo: Fluxo de Chakra liberado")
	await _load_main()
	await _frames(20)
	_check(player.avatar.snapshot() == EXPECTED, "processo novo: mesma aparência %s" % str(player.avatar.snapshot()))
	_check(player.avatar.visible_hairstyle_count() == 1, "processo novo: um penteado")
	_check(_scroll() == null, "processo novo: pergaminho não reaparece")
	_check(await _walk_to(BOARD_SPOT, true), "andou até o quadro")
	for i in 3:
		await _press_interact()
	_check(not GameState.deliver_mission(MID), "processo novo: entrega repetida recusada")
	var disk = JSON.parse_string(FileAccess.get_file_as_string(GameState.save_path))
	_check(int(GameState.profile["xp"]) == 100 and int(disk["xp"]) == 100 and int(disk["training_points"]) == 1,
		"processo novo: saldo continua 100 XP e 1 ponto (memória e disco)")


# ------------------------------------------------------- etapa 2 · Genin

func _open_start_menu() -> Control:
	var path: String = ProjectSettings.get_setting("application/run/main_scene")
	_check(path == "res://scenes/main_menu.tscn", "cena inicial do jogo é o menu")
	var m: Control = load(path).instantiate()
	m.change_scenes = false
	m.allow_quit = false
	add_child(m)
	await _frames(2)
	return m


func _press_action(action: String) -> void:
	Input.action_press(action)
	await get_tree().process_frame
	await get_tree().process_frame
	Input.action_release(action)
	await get_tree().process_frame


func _play_genin() -> void:
	GameState.delete_save()
	var m := await _open_start_menu()
	m.singleplayer_button.pressed.emit()
	_check(m.continue_button.disabled, "sem ficha: Continuar desabilitado")
	m.new_button.pressed.emit()
	_check(m.last_target.ends_with("character_creator.tscn"), "Novo jogo abre o criador")
	m.queue_free()
	var cr := CREATOR.instantiate()
	cr.change_scene_on_confirm = false
	add_child(cr)
	await _frames(3)
	cr.option_buttons["hair"]["topknot"].pressed.emit()
	cr.option_buttons["skin"]["pele_escura"].pressed.emit()
	cr.option_buttons["outfit"]["roxa_menta"].pressed.emit()
	cr.name_edit.text = "Kaito"
	cr.enter_button.pressed.emit()
	_check(GameState.is_origin_complete(GameState.profile), "origem sorteada: %s" % str(GameState.profile["origin"]))
	cr.queue_free()
	await _frames(2)
	await _load_main()
	await _frames(20)
	_check(await _walk_to(BOARD_SPOT, true), "andou até o quadro")
	await _press_interact()
	_check(await _walk_path(TO_SCROLL), "andou até o pergaminho")
	await _press_interact()
	await _frames(3)
	_check(await _walk_path(TO_BOARD), "voltou ao quadro")
	await _press_interact()
	await _press_action("learn_technique")
	_check(GameState.has_learned("fluxo_de_chakra") and int(GameState.profile["training_points"]) == 0, "T comprou Fluxo de Chakra")
	_check(await _walk_to(Vector3(3.3, 0, 2.2)) and await _walk_to(CIRCLE), "andou até o círculo")
	await _press_action("jutsu")
	_check(GameState.is_genin(), "R no círculo: Genin")
	_check(main.get_node("HUD").announce_label.visible, "anúncio GENIN na tela")
	var origin_file := FileAccess.open(GameState.save_path + ".origem_esperada", FileAccess.WRITE)
	origin_file.store_string(JSON.stringify(GameState.profile["origin"]))
	origin_file.close()


func _verify_genin() -> void:
	var p := GameState.profile
	var expected = JSON.parse_string(FileAccess.get_file_as_string(GameState.save_path + ".origem_esperada"))
	_check(GameState.has_saved_profile and GameState.can_continue(), "processo novo encontrou a ficha")
	var m := await _open_start_menu()
	m.singleplayer_button.pressed.emit()
	_check(not m.continue_button.disabled and m.summary_label.text.contains("Kaito") and m.summary_label.text.contains("Genin"),
		"menu: Continuar com resumo \"%s\"" % m.summary_label.text)
	m.continue_button.pressed.emit()
	_check(m.last_target.ends_with("main.tscn"), "Continuar vai direto ao pátio")
	m.queue_free()
	_check(GameState.is_genin(), "graduação Genin mantida")
	_check(p["origin"] == expected, "origem igual à sorteada no primeiro processo %s" % str(p["origin"]))
	_check(GameState.has_learned("fluxo_de_chakra") and int(p["training_points"]) == 0 and int(p["xp"]) == 100 and int(p["level"]) == 2,
		"técnica aprendida, 0 ponto, 100 XP, nível 2")
	await _load_main()
	await _frames(20)
	_check(player.avatar.snapshot() == EXPECTED, "mesmo estudante no pátio")
	var hud = main.get_node("HUD")
	_check(hud.sheet.text.contains("Graduação: Genin") and not hud.announce_label.visible, "HUD mostra Genin")
	_check(main.get_node("GeninExamCircle").light_state() == "genin", "círculo dourado")
	var before := FileAccess.get_file_as_string(GameState.save_path)
	_check(await _walk_to(Vector3(3.3, 0, 2.2)) and await _walk_to(CIRCLE), "andou até o círculo")
	await _press_action("jutsu")
	await _press_action("learn_technique")
	_check(await _walk_to(BOARD_SPOT, true), "andou até o quadro")
	await _press_interact()
	_check(FileAccess.get_file_as_string(GameState.save_path) == before and GameState.is_genin() and int(GameState.profile["training_points"]) == 0,
		"R, T e E de novo não mudam a ficha")
