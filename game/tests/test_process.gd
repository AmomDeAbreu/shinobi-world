extends "res://tests/test_m1.gd"
## Teste em processos separados. Rode na ordem:
##   godot --headless --path game res://tests/test_process.tscn -- --save=user://teste_processo.json --phase=jogar
##   godot --headless --path game res://tests/test_process.tscn -- --save=user://teste_processo.json --phase=conferir
## A fase "conferir" abre um processo novo e lê a ficha do disco no início, como o jogo.

const CREATOR := preload("res://scenes/character_creator.tscn")
const EXPECTED := {"hair": "topknot", "Skin": "6e4330", "Jacket": "7f74b0", "Sash": "7fc4a6"}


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
