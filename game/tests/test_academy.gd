extends "res://tests/test_m1.gd"
## Etapa 2 · Fechar a primeira sessão da Academia (docs/ROADMAP.md).
##   godot --headless --path game res://tests/test_academy.tscn
## Menu (Novo jogo, Continuar, sem ficha, confirmação), percurso completo com
## controles normais de ficha nova até Genin, recargas antes da compra, depois
## da compra e após o exame, fichas antigas que já entregaram o pergaminho,
## idempotência e falha de gravação. Save separado: user://teste_academia.json.

const MENU := preload("res://scenes/main_menu.tscn")
const CREATOR_SCENE := preload("res://scenes/character_creator.tscn")
const SAVE := "user://teste_academia.json"
const FIX_V1 := "res://tests/fixtures/ficha_v1_pergaminho_entregue.json"
const FIX_R1 := "res://tests/fixtures/ficha_rodada1_pergaminho_entregue.json"
const FLUXO := "fluxo_de_chakra"
## Caminho do quadro até o círculo do exame (lado leste, perto da entrada).
const TO_CIRCLE := [Vector3(3.3, 0, 2.2), Vector3(4.1, 0, 3.3)]


func _ready() -> void:
	GameState.save_path = SAVE
	GameState.delete_save()
	GameState.rng.seed = 20261210
	await _menu_without_save()
	await _full_run()
	await _menu_with_save()
	await _origin_rules()
	await _old_save(FIX_R1, "rodada 1")
	await _old_save(FIX_V1, "versão 1")
	await _save_failures()
	GameState.delete_save()
	print("\n==== %d verificações, %d falhas ====" % [checks, failures])
	print("RESULTADO: " + ("PASSOU" if failures == 0 else "FALHOU"))
	get_tree().quit(1 if failures > 0 else 0)


# ------------------------------------------------------------------ menu

func _open_menu() -> Control:
	var m: Control = MENU.instantiate()
	m.change_scenes = false
	m.allow_quit = false
	add_child(m)
	await get_tree().process_frame
	await get_tree().process_frame
	return m


func _key(code: Key) -> void:
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.physical_keycode = code
	ev.pressed = true
	Input.parse_input_event(ev)
	await get_tree().process_frame
	var up := ev.duplicate()
	up.pressed = false
	Input.parse_input_event(up)
	await get_tree().process_frame
	await get_tree().process_frame


func _focused() -> Control:
	return get_viewport().gui_get_focus_owner()


func _menu_without_save() -> void:
	print("\n-- Menu sem ficha")
	_check(ProjectSettings.get_setting("application/run/main_scene") == "res://scenes/main_menu.tscn", "cena inicial do projeto é o menu")
	GameState.delete_save()
	GameState.reload_from_disk()
	var m := await _open_menu()
	_check(m.page == "main" and m.singleplayer_button.visible and m.quit_button.visible, "menu mostra Singleplayer e Sair")
	_check(_focused() == m.singleplayer_button, "foco do teclado começa em Singleplayer")
	await _key(KEY_ENTER)
	_check(m.page == "singleplayer" and m.new_button.is_visible_in_tree() and m.continue_button.is_visible_in_tree(), "Enter abre Novo jogo e Continuar")
	_check(m.continue_button.disabled, "sem ficha: Continuar desabilitado")
	_check(m.summary_label.text.contains("Nenhuma ficha"), "sem ficha: resumo explica (\"%s\")" % m.summary_label.text)
	_check(_focused() == m.new_button, "sem ficha: foco vai para Novo jogo")
	await _key(KEY_DOWN)
	_check(_focused() != m.continue_button, "teclado pula o Continuar desabilitado")
	m.continue_game()
	_check(m.last_target == "", "Continuar sem ficha não troca de cena")
	await _key(KEY_ESCAPE)
	_check(m.page == "main", "Esc volta ao menu principal")
	m.singleplayer_button.pressed.emit()
	m.new_button.pressed.emit()
	_check(m.page == "singleplayer" and m.last_target == "res://scenes/character_creator.tscn", "sem ficha: Novo jogo vai direto ao criador (sem confirmação)")
	_check(not FileAccess.file_exists(SAVE), "Novo jogo sozinho não grava nada")
	m.queue_free()
	await _frames(2)


# --------------------------------------------- percurso completo até Genin

func _create_via_creator(hair: String, skin: String, outfit: String, char_name: String) -> bool:
	var cr: Node = CREATOR_SCENE.instantiate()
	cr.change_scene_on_confirm = false
	add_child(cr)
	await _frames(3)
	cr.option_buttons["hair"][hair].pressed.emit()
	cr.option_buttons["skin"][skin].pressed.emit()
	cr.option_buttons["outfit"][outfit].pressed.emit()
	cr.name_edit.text = char_name
	cr.enter_button.pressed.emit()
	var ok := not GameState.needs_character_creation()
	cr.queue_free()
	await _frames(2)
	return ok


func _origin() -> Dictionary:
	return GameState.profile["origin"].duplicate()


func _disk() -> Dictionary:
	var d = JSON.parse_string(FileAccess.get_file_as_string(SAVE))
	return d if d is Dictionary else {}


func _origin_ok(o: Dictionary) -> bool:
	return GameState.village_ids().has(o.get("village", "")) and GameState.clans_of(o["village"]).has(o.get("clan", "")) \
		and GameState.nature_ids().has(o.get("nature", "")) and GameState.is_origin_complete({"origin": o})


func _press(action: String) -> void:
	Input.action_press(action)
	await get_tree().process_frame
	await get_tree().process_frame
	Input.action_release(action)
	await get_tree().process_frame


func _hud() -> CanvasLayer:
	return main.get_node("HUD")


func _circle() -> Node:
	return main.get_node("GeninExamCircle")


func _do_mission() -> void:
	_check(await _walk_to(BOARD_SPOT, true), "andou até o quadro")
	await _press_interact()
	_check(await _walk_path(TO_SCROLL), "andou até o pergaminho")
	await _press_interact()
	await _frames(3)
	_check(await _walk_path(TO_BOARD), "voltou ao quadro")
	await _press_interact()


func _full_run() -> void:
	print("\n-- Ficha nova pelo menu até Genin (controles normais)")
	GameState.delete_save()
	GameState.reload_from_disk()
	var m := await _open_menu()
	await _key(KEY_ENTER)        # Singleplayer
	await _key(KEY_ENTER)        # Novo jogo (foco já está nele)
	_check(m.last_target == "res://scenes/character_creator.tscn", "teclado: Singleplayer → Novo jogo → criador")
	m.queue_free()
	await _frames(2)
	_check(GameState.nature_id() == "" and GameState.profile["origin"]["village"] == "", "antes de confirmar: origem ainda vazia")
	_check(await _create_via_creator("topknot", "pele_morena", "roxa_menta", "Hana"), "criador confirma a ficha")
	var origin := _origin()
	_check(_origin_ok(origin), "origem sorteada na confirmação: %s" % str(origin))
	_check(_disk().get("origin", {}) == origin, "origem gravada no arquivo")
	_check(GameState.profile["learned_techniques"].is_empty(), "potencial de linhagem não ensina técnica (nenhuma aprendida)")
	_check(GameState.rank_name() == "Estudante da Academia" and _p("training_points") == 0, "começa Estudante, 0 pontos")
	await _load_main()
	await _frames(10)
	_check(_hud().toast.visible and _hud().toast.text.contains("origem"), "pátio anuncia a origem sorteada")
	_check(_hud().sheet.text.contains(GameState.clan_label(origin["clan"])) and _hud().sheet.text.contains("Aldeia"), "ficha na tela mostra aldeia e clã")
	_check(not _hud().tech_card.visible, "cartão de técnica escondido antes da missão")
	_check(_circle().light_state() == "idle", "círculo apagado antes de ter a técnica")

	await _do_mission()
	_check(_p("xp") == 100 and _p("training_points") == 1 and _p("level") == 2, "entrega: 100 XP, 1 ponto, nível 2")
	await _frames(2)
	var card: String = _hud().tech_text.text
	_check(_hud().tech_card.visible and card.contains("Fluxo de Chakra") and card.contains("Custo: 1") and card.contains("Efeito"),
		"Fluxo de Chakra disponível com custo e efeito na tela")
	_check(not _hud().learn_button.disabled and _hud().learn_button.text.contains("[T]"), "botão Aprender habilitado (T)")
	_check(_hud().objective.text.contains("aperte T"), "objetivo da Academia: aprender com T")

	print("\n-- Exame antes de aprender")
	_check(await _walk_path(TO_CIRCLE), "andou até o círculo (%s)" % _pos())
	_check(_circle().player_inside() and player.current_prompt().contains("aprenda"), "dica no círculo: \"%s\"" % player.current_prompt())
	await _press("jutsu")
	_check(not GameState.is_genin() and _circle().last_result == "no_technique", "R sem a técnica não promove")

	print("\n-- Recarga 1: antes da compra")
	await _reload()
	_check(_origin() == origin and _p("training_points") == 1 and not GameState.has_learned(FLUXO), "origem, 1 ponto e técnica não aprendida mantidos")
	_check(GameState.academy_step() == "learn" and _hud().tech_card.visible, "cartão volta a aparecer após recarregar")

	print("\n-- Comprar Fluxo de Chakra com T")
	await _press("learn_technique")
	_check(GameState.has_learned(FLUXO) and _p("training_points") == 0, "T aprende Fluxo de Chakra e debita 1 ponto")
	_check(_disk()["learned_techniques"].has(FLUXO) and int(_disk()["training_points"]) == 0, "compra gravada no disco")
	_check(not _hud().tech_card.visible, "cartão some depois da compra")
	_check(_hud().sheet.text.contains("Técnicas: Fluxo de Chakra"), "ficha na tela lista a técnica")
	for i in 3:
		await _press("learn_technique")
	_hud().learn_button.pressed.emit()
	_check(not GameState.learn_technique(FLUXO), "learn_technique recusa a recompra")
	_check(_p("training_points") == 0 and GameState.profile["learned_techniques"].count(FLUXO) == 1, "recompra impossível: 0 pontos, técnica uma vez")

	print("\n-- Recarga 2: depois da compra")
	await _reload()
	_check(_origin() == origin and GameState.has_learned(FLUXO) and _p("training_points") == 0 and _p("xp") == 100, "origem, técnica e saldo mantidos")
	_check(GameState.academy_step() == "exam" and _circle().light_state() == "ready", "círculo aceso esperando o exame")
	await _frames(20)
	_check(_circle().light_energy() > 0.5, "luz do círculo ligada (%.2f)" % _circle().light_energy())
	_check(_hud().objective.text.contains("círculo"), "objetivo aponta o círculo")

	print("\n-- R fora do círculo")
	await _press("jutsu")
	_check(not GameState.is_genin() and _circle().last_result == "outside", "R longe do círculo não promove")

	print("\n-- Exame Genin no círculo")
	_check(await _walk_to(Vector3(4.1, 0, 3.3), true), "entrou no círculo andando (%s)" % _pos())
	_check(player.current_prompt().begins_with("[R]"), "dica: \"%s\"" % player.current_prompt())
	await _press("jutsu")
	_check(GameState.is_genin() and GameState.rank_name() == "Genin", "R no círculo: graduação Genin")
	_check(_disk()["rank"] == "genin", "Genin gravado no disco")
	_check(_hud().announce_label.visible and _hud().announce_label.text.contains("GENIN"), "anúncio GENIN na tela")
	_check(_hud().sheet.text.contains("Graduação: Genin"), "HUD mostra a graduação Genin")
	_check(_circle().light_state() == "genin", "círculo fica dourado")
	_check(_p("training_points") == 0 and _p("xp") == 100, "exame não mexe no saldo")
	for i in 3:
		await _press("jutsu")
	_check(not GameState.take_genin_exam() and _circle().last_result == "already", "segundo exame recusado")
	await _press("learn_technique")
	_check(_p("training_points") == 0 and _p("xp") == 100 and GameState.is_genin(), "repetir R e T não muda nada")

	print("\n-- Recarga 3: após o exame")
	await _reload()
	_check(GameState.is_genin() and _origin() == origin and GameState.has_learned(FLUXO), "Genin, origem e técnica mantidos")
	_check(_p("xp") == 100 and _p("training_points") == 0 and _p("level") == 2 and int(GameState.profile["missions_completed"]["D"]) == 1,
		"saldo coerente: 100 XP, 0 ponto, nível 2, 1 missão D")
	_check(_hud().sheet.text.contains("Genin") and not _hud().announce_label.visible, "HUD mostra Genin sem repetir o anúncio")
	player.global_position = BOARD_SPOT + Vector3(0, 0.05, 0)
	await _frames(10)
	await _press_interact()
	_check(_p("xp") == 100 and not GameState.deliver_mission(MID), "pergaminho não paga de novo")

	print("\n-- Duelo não ativa o exame")
	# Promove outra vez numa cópia de estudante para testar R durante a luta.
	var p := GameState.profile.duplicate(true)
	p["rank"] = "student"
	GameState._commit(p)
	main.duel.start_duel()
	player.global_position = Vector3(4.1, 0.08, 3.3)
	await _frames(5)
	await _press("jutsu")
	_check(not GameState.is_genin(), "R dentro do círculo durante o duelo não faz o exame")
	main.duel.leave_duel()
	await _frames(5)
	_check(GameState.take_genin_exam(), "fora do duelo o exame volta a valer")
	main.queue_free()
	await _frames(2)


# ----------------------------------------------------------- menu com ficha

func _menu_with_save() -> void:
	print("\n-- Menu com ficha")
	GameState.reload_from_disk()
	var before := FileAccess.get_file_as_string(SAVE)
	var m := await _open_menu()
	m.singleplayer_button.pressed.emit()
	_check(not m.continue_button.disabled and _focused() == m.continue_button, "Continuar habilitado e com foco")
	_check(m.summary_label.text.contains("Hana") and m.summary_label.text.contains("Genin") and m.summary_label.text.contains("Nível 2"),
		"resumo: \"%s\"" % m.summary_label.text.replace("\n", " "))
	await _key(KEY_ENTER)
	_check(m.last_target == "res://scenes/main.tscn", "Continuar vai direto ao pátio")
	m.last_target = ""
	await _key(KEY_UP)
	_check(_focused() == m.new_button, "↑ seleciona Novo jogo")
	await _key(KEY_ENTER)
	_check(m.page == "confirm" and m.last_target == "", "Novo jogo com ficha pede confirmação")
	_check(m.confirm_label.text.contains("Hana") and m.confirm_label.text.contains(".bak"), "confirmação mostra a ficha e o .bak")
	_check(_focused() == m.confirm_no, "foco começa em Cancelar")
	await _key(KEY_ENTER)
	_check(m.page == "singleplayer" and FileAccess.get_file_as_string(SAVE) == before and GameState.is_genin(), "Cancelar mantém a ficha")
	m.new_button.pressed.emit()
	await _key(KEY_ESCAPE)
	_check(m.page == "singleplayer", "Esc na confirmação também cancela")
	m.new_button.pressed.emit()
	m.confirm_yes.pressed.emit()
	_check(m.last_target == "res://scenes/character_creator.tscn" and GameState.pending_new_game, "Sim: abre o criador com ficha nova em memória")
	_check(FileAccess.get_file_as_string(SAVE) == before, "disco intacto até confirmar no criador")
	m.queue_free()
	await _frames(2)

	print("\n-- Voltar do criador sem confirmar")
	var cr: Node = CREATOR_SCENE.instantiate()
	cr.change_scene_on_confirm = false
	add_child(cr)
	await _frames(3)
	_check(_p("xp") == 0, "criador mostra ficha nova")
	cr.back_button.pressed.emit()
	_check(GameState.is_genin() and GameState.profile["name"] == "Hana" and not GameState.pending_new_game, "voltar ao menu recupera a ficha anterior")
	cr.queue_free()
	await _frames(2)
	m = await _open_menu()
	m.singleplayer_button.pressed.emit()
	_check(not m.continue_button.disabled and m.summary_label.text.contains("Genin"), "Continuar segue disponível")

	print("\n-- Novo jogo confirmado sobrescreve com .bak")
	m.new_button.pressed.emit()
	m.confirm_yes.pressed.emit()
	m.queue_free()
	await _frames(2)
	_check(await _create_via_creator("swept", "pele_clara", "verde_laranja", "Ren"), "novo estudante confirmado")
	var d := _disk()
	_check(d["name"] == "Ren" and int(d["xp"]) == 0 and d["rank"] == "student" and d["learned_techniques"].is_empty(), "ficha nova no disco: Ren, 0 XP, Estudante")
	_check(_origin_ok(d["origin"]), "ficha nova recebe origem própria")
	var bak = JSON.parse_string(FileAccess.get_file_as_string(GameState.backup_path()))
	_check(bak is Dictionary and bak["name"] == "Hana" and bak["rank"] == "genin", "ficha anterior (Hana, Genin) no .bak")
	var keep = JSON.parse_string(FileAccess.get_file_as_string(GameState.replaced_backup_path()))
	_check(keep is Dictionary and keep["name"] == "Hana", "cópia fixa em .novo_jogo.bak")

	print("\n-- Ficha com aparência não confirmada volta ao criador")
	var raw := GameState.profile.duplicate(true)
	raw["appearance_confirmed"] = false
	GameState._commit(raw)
	GameState.reload_from_disk()
	m = await _open_menu()
	m.singleplayer_button.pressed.emit()
	_check(not m.continue_button.disabled and m.summary_label.text.contains("aparência a confirmar"), "Continuar habilitado, avisa da aparência")
	m.continue_button.pressed.emit()
	_check(m.last_target == "res://scenes/character_creator.tscn", "Continuar abre o criador")
	m.queue_free()
	await _frames(2)


# ------------------------------------------------------------ regras da origem

func _origin_rules() -> void:
	print("\n-- Sorteio de aldeia, clã e potencial")
	var villages := {}
	var clans := {}
	var pots := {}
	var natures := {}
	var eligible := true
	for i in 800:
		var p := {"origin": {}}
		GameState.draw_missing_origin(p)
		var o: Dictionary = p["origin"]
		villages[o["village"]] = true
		clans[o["clan"]] = true
		pots[o["bloodline_potential"]] = true
		natures[o["nature"]] = true
		if not GameState.clans_of(o["village"]).has(o["clan"]):
			eligible = false
		var line: String = GameState.clan_info(o["clan"]).get("bloodline", "")
		if o["bloodline_potential"] != "nenhum" and o["bloodline_potential"] != line:
			eligible = false
	_check(villages.size() == 2 and clans.size() == 6 and natures.size() == 5, "sorteio alcança 2 aldeias, 6 clãs e 5 naturezas")
	_check(eligible, "clã sempre elegível na aldeia; potencial só do clã sorteado")
	_check(pots.has("nenhum") and pots.has("sharingan") and pots.has("byakugan"), "potencial com e sem linhagem (%s)" % ", ".join(pots.keys()))
	var keep := {"origin": {"village": "suna", "clan": "", "nature": "doton", "bloodline_potential": ""}}
	GameState.draw_missing_origin(keep)
	_check(keep["origin"]["village"] == "suna" and GameState.clans_of("suna").has(keep["origin"]["clan"]) and keep["origin"]["nature"] == "doton",
		"aldeia e natureza existentes são mantidas; clã sorteado na mesma aldeia")
	var by_clan := {"origin": {"village": "", "clan": "uchiha", "nature": "katon", "bloodline_potential": "sharingan"}}
	GameState.draw_missing_origin(by_clan)
	_check(by_clan["origin"]["village"] == "konoha" and by_clan["origin"]["bloodline_potential"] == "sharingan", "clã conhecido define a aldeia")
	var full := {"origin": {"village": "konoha", "clan": "nara", "nature": "suiton", "bloodline_potential": "nenhum"}}
	var copy := full.duplicate(true)
	GameState.draw_missing_origin(full)
	_check(full == copy, "origem completa não é sorteada de novo")


# ------------------------------------------------------------ fichas antigas

func _install_fixture(path: String) -> void:
	GameState.delete_save()
	DirAccess.make_dir_recursive_absolute(SAVE.get_base_dir())
	var f := FileAccess.open(SAVE, FileAccess.WRITE)
	f.store_string(FileAccess.get_file_as_string(path))
	f.close()


func _old_save(fixture: String, label: String) -> void:
	print("\n-- Ficha antiga (%s) que já entregou o pergaminho" % label)
	_install_fixture(fixture)
	var raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(fixture))
	GameState.reload_from_disk()
	var m := await _open_menu()
	m.singleplayer_button.pressed.emit()
	_check(not m.continue_button.disabled and m.summary_label.text.contains("Nível 2"), "%s: Continuar habilitado (\"%s\")" % [label, m.summary_label.text.replace("\n", " ")])
	m.continue_button.pressed.emit()
	var unconfirmed := int(raw["save_version"]) < 2
	_check(m.last_target.ends_with("character_creator.tscn" if unconfirmed else "main.tscn"),
		"%s: Continuar abre %s" % [label, "o criador (aparência a confirmar)" if unconfirmed else "o pátio"])
	m.queue_free()
	await _frames(2)
	if unconfirmed:
		_check(GameState.nature_id() == "", "%s: origem só sai ao confirmar a aparência" % label)
		_check(await _create_via_creator("swept", "pele_media", "verde_laranja", ""), "%s: aparência confirmada" % label)
	else:
		_check(_disk()["origin"]["village"] != "", "%s: aldeia e clã gravados ao abrir" % label)
		_check(GameState.nature_id() == raw["origin"]["nature"], "%s: natureza existente mantida (%s)" % [label, raw["origin"]["nature"]])
		_check(GameState.profile["appearance"] == raw["appearance"] and GameState.profile["name"] == raw["name"], "%s: aparência e nome mantidos" % label)
	var origin := _origin()
	_check(_origin_ok(origin), "%s: recebeu origem completa %s" % [label, str(origin)])
	_check(_p("xp") == 100 and _p("training_points") == 1 and _p("level") == 2 and int(GameState.profile["missions_completed"]["D"]) == 1
		and GameState.get_mission_state(MID) == "completed", "%s: 100 XP, 1 ponto, nível 2, missão entregue" % label)
	for i in 3:
		GameState.reload_from_disk()
	_check(_origin() == origin and _p("training_points") == 1, "%s: recarregar 3× não sorteia de novo" % label)
	await _load_main()
	await _frames(10)
	_check(_scroll() == null, "%s: pergaminho não reaparece" % label)
	_check(await _walk_to(BOARD_SPOT, true), "%s: andou até o quadro" % label)
	for i in 2:
		await _press_interact()
	_check(_p("xp") == 100 and _p("training_points") == 1 and not GameState.deliver_mission(MID), "%s: sem recompensa repetida" % label)
	_check(_hud().tech_card.visible, "%s: Fluxo de Chakra disponível na tela" % label)
	await _press("learn_technique")
	_check(GameState.has_learned(FLUXO) and _p("training_points") == 0, "%s: comprou Fluxo de Chakra" % label)
	_check(await _walk_path(TO_CIRCLE), "%s: andou até o círculo" % label)
	await _press("jutsu")
	_check(GameState.is_genin(), "%s: exame Genin aprovado" % label)
	await _reload()
	_check(GameState.is_genin() and _origin() == origin and _p("training_points") == 0 and _p("xp") == 100 and GameState.has_learned(FLUXO),
		"%s: após reabrir, Genin com origem, técnica e saldo coerentes" % label)
	main.queue_free()
	await _frames(2)


# ------------------------------------------------------------ falhas de gravação

func _save_failures() -> void:
	print("\n-- Falha de gravação na compra e no exame")
	_install_fixture(FIX_R1)
	GameState.reload_from_disk()
	await _load_main()
	await _frames(5)
	GameState._fail_next_save = true
	await _press("learn_technique")
	_check(not GameState.has_learned(FLUXO) and _p("training_points") == 1, "falha na compra: memória sem débito")
	_check(int(_disk()["training_points"]) == 1 and _disk()["learned_techniques"].is_empty(), "falha na compra: disco sem débito")
	_check(_hud().tech_card.visible, "falha na compra: técnica segue disponível")
	await _press("learn_technique")
	_check(GameState.has_learned(FLUXO) and _p("training_points") == 0, "nova tentativa compra uma vez")
	player.global_position = Vector3(4.1, 0.08, 3.3)
	await _frames(10)
	GameState._fail_next_save = true
	await _press("jutsu")
	_check(not GameState.is_genin() and _disk()["rank"] == "student" and _circle().last_result == "save_failed", "falha no exame: continua Estudante (memória e disco)")
	await _press("jutsu")
	_check(GameState.is_genin() and _disk()["rank"] == "genin", "nova tentativa promove")
	main.queue_free()
	await _frames(2)

	print("\n-- Falha ao gravar um Novo jogo")
	GameState.reload_from_disk()
	var before := FileAccess.get_file_as_string(SAVE)
	GameState.begin_new_game()
	var cr: Node = CREATOR_SCENE.instantiate()
	cr.change_scene_on_confirm = false
	add_child(cr)
	await _frames(3)
	GameState._fail_next_save = true
	_check(not cr.confirm() and cr.error_label.text != "", "falha no criador: avisa e não entra")
	_check(FileAccess.get_file_as_string(SAVE) == before, "falha no criador: ficha anterior intacta no disco")
	cr.back_to_menu()
	_check(GameState.is_genin(), "voltar ao menu recupera a ficha anterior")
	cr.queue_free()
	await _frames(2)
