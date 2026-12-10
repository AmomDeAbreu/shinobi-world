extends Node
## Verificações do kit de arte, da aparência, do criador e do save.
##   godot --headless --path game res://tests/test_kit.tscn

const MAIN := preload("res://scenes/main.tscn")
const CREATOR := preload("res://scenes/character_creator.tscn")
const MID := "d_pergaminho_perdido"
const SAVE := "user://teste_kit.json"

var failures := 0
var checks := 0


func _ready() -> void:
	GameState.save_path = SAVE
	await _assets_and_avatar()
	await _hair()
	await _materials()
	await _creator_flow()
	await _old_saves()
	await _save_safety()
	print("\n==== %d verificações, %d falhas ====" % [checks, failures])
	print("RESULTADO: " + ("PASSOU" if failures == 0 else "FALHOU"))
	get_tree().quit(1 if failures > 0 else 0)


# ------------------------------------------------------ modelo e animação

func _assets_and_avatar() -> void:
	print("\n-- Modelos importados")
	for p in ["res://assets/characters/student.glb", "res://assets/characters/hair_topknot.glb",
			"res://assets/environments/academy_court.glb", "res://assets/props/mission_scroll.glb"]:
		_check(ResourceLoader.exists(p), "importado: " + p.get_file())
	GameState.delete_save()
	var main := MAIN.instantiate()
	add_child(main)
	var player: CharacterBody3D = main.get_node("Player")
	await _frames(30)
	var av: StudentAvatar = player.avatar
	_check(not av.is_placeholder, "jogador usa student.glb, não o personagem provisório")
	_check(main.uses_court_glb, "pátio usa academy_court.glb, não o substituto")
	var scroll = main.get_node_or_null("MissionScroll")
	_check(scroll != null and scroll.find_child("MissionScroll", true, false) is MeshInstance3D, "pergaminho usa mission_scroll.glb")
	_check(av.model.scale == Vector3.ONE and av.scale == Vector3.ONE, "escala do modelo (1, 1, 1)")
	_check(av.skeleton != null and av.skeleton.find_bone("Head") >= 0, "Skeleton3D com osso Head")
	_check(av.anim != null, "AnimationPlayer encontrado")
	_check(av.idle_anim == "Idle" and av.run_anim == "Run", "animações Idle e Run presentes (%s, %s)" % [av.idle_anim, av.run_anim])
	if av.anim:
		for a in [av.idle_anim, av.run_anim]:
			if a != "":
				var an := av.anim.get_animation(a)
				_check(an.loop_mode == Animation.LOOP_LINEAR and an.length > 0.3, "%s em loop (%.2f s)" % [a, an.length])
		_check(av.anim.current_animation == "Idle", "parado toca Idle")

	# Pés no chão
	var fl := av.skeleton.get_bone_global_pose(av.skeleton.find_bone("Foot_L"))
	var foot_y := (av.skeleton.global_transform * fl).origin.y - player.global_position.y
	_check(foot_y > 0.0 and foot_y < 0.15, "osso do pé acima do piso e junto dele (%.3f m)" % foot_y)
	var low := INF
	for mi in av.model.find_children("*", "MeshInstance3D", true, false):
		low = minf(low, (mi.global_transform * mi.get_aabb()).position.y)
	_check(absf(low - player.global_position.y) < 0.04, "sola na altura do piso (%.3f m)" % (low - player.global_position.y))
	var top := -INF
	for mi in av.model.find_children("*", "MeshInstance3D", true, false):
		var bb: AABB = mi.global_transform * mi.get_aabb()
		top = maxf(top, bb.end.y)
	_check(absf(top - low - 1.57) < 0.06, "altura ≈ 1,57 m (%.2f m)" % (top - low))

	# Orientação +Z e Run ao correr
	player.global_position = Vector3(-1.5, 0.08, 2.6)
	player.cam_yaw.rotation.y = 0
	await _frames(5)
	Input.action_press("move_right")
	await _frames(45)
	_check(av.anim.current_animation == "Run", "andando toca Run")
	var fwd := av.global_basis.z.normalized()
	_check(fwd.dot(Vector3.RIGHT) > 0.95, "frente visual (+Z do modelo) aponta para onde anda (+X): %.2f" % fwd.dot(Vector3.RIGHT))
	Input.action_release("move_right")
	Input.action_press("move_forward")
	await _frames(45)
	fwd = av.global_basis.z.normalized()
	_check(fwd.dot(Vector3.FORWARD) > 0.95, "frente visual aponta para -Z ao andar para frente: %.2f" % fwd.dot(Vector3.FORWARD))
	Input.action_release("move_forward")
	await _frames(40)
	_check(av.anim.current_animation == "Idle", "volta para Idle ao parar")
	main.queue_free()
	await _frames(2)


# ----------------------------------------------------------------- cabelo

func _hair() -> void:
	print("\n-- Troca de cabelo")
	var av := StudentAvatar.new()
	add_child(av)
	await _frames(2)
	_check(av.visible_hairstyle_count() == 1 and av.hair_swept.visible, "começa com a franja, um penteado")
	for i in 9:
		av.apply({"hair": "topknot" if i % 2 == 0 else "swept"})
	await _frames(1)
	_check(av.visible_hairstyle_count() == 1, "após 9 trocas: exatamente um penteado visível")
	_check(av.attachment_count() == 1, "um único BoneAttachment3D")
	_check(av._topknot_count() == 1 and not av.hair_swept.visible, "coque montado, franja oculta")
	var att := av.hair_attachment
	_check(att.bone_name == "Head" and att.get_parent() == av.skeleton, "BoneAttachment3D no osso Head do Skeleton3D")
	_check(att.get_child_count() == 1 and att.get_child(0).transform.is_equal_approx(Transform3D.IDENTITY), "coque com transformação local identidade")
	var head_y := att.global_position.y - av.global_position.y
	_check(absf(head_y - 0.81) < 0.05, "encaixe na cabeça em repouso (y=%.2f, esperado 0,81)" % head_y)
	av.apply({"hair": "swept"})
	_check(av.visible_hairstyle_count() == 1 and av.hair_swept.visible and av._topknot_count() == 0, "volta à franja sem sobrar coque")
	for i in 20:
		av.apply({"hair": "topknot"})
	_check(av._topknot_count() == 1 and av.attachment_count() == 1, "20 pedidos de coque seguidos: ainda um coque")
	av.queue_free()
	await _frames(1)


# -------------------------------------------------------------- materiais

func _materials() -> void:
	print("\n-- Materiais por personagem")
	var a := StudentAvatar.new()
	var b := StudentAvatar.new()
	a.current = {"hair": "topknot", "skin": "pele_escura", "outfit": "roxa_menta"}
	b.current = {"hair": "swept", "skin": "pele_clara", "outfit": "verde_laranja"}
	add_child(a)
	add_child(b)
	await _frames(2)
	var sa := a.snapshot()
	var sb := b.snapshot()
	_check(sa["Skin"] == "6e4330" and sb["Skin"] == "f0c6a2", "cada instância com sua pele (%s / %s)" % [sa["Skin"], sb["Skin"]])
	_check(sa["Jacket"] == "7f74b0" and sb["Jacket"] == "397573", "cada instância com sua roupa (%s / %s)" % [sa["Jacket"], sb["Jacket"]])
	var skin_mats := a.materials_for("Skin")
	var owners := {}
	for mi in a.model.find_children("*", "MeshInstance3D", true, false):
		for i in mi.get_surface_override_material_count():
			if skin_mats.has(mi.get_surface_override_material(i)):
				owners[mi.name] = true
	_check(owners.has("Body") and owners.has("Face"), "Skin aplicada em Body e Face (%s)" % ", ".join(owners.keys()))
	var all_skin := true
	for m in skin_mats:
		all_skin = all_skin and m.albedo_color.to_html(false) == "6e4330"
	_check(all_skin, "todas as superfícies Skin com a mesma cor")
	var knot_sash := false
	for mi in a.hair_attachment.find_children("*", "MeshInstance3D", true, false):
		for i in mi.get_surface_override_material_count():
			var m = mi.get_surface_override_material(i)
			if a.materials_for("Sash").has(m) and m.albedo_color.to_html(false) == "7fc4a6":
				knot_sash = true
	_check(knot_sash, "faixa do coque (Sash) segue a roupa roxa/menta")
	var fresh: Node = load(StudentAvatar.STUDENT_GLB).instantiate()
	var src_ok := true
	for mi in fresh.find_children("*", "MeshInstance3D", true, false):
		for i in mi.mesh.get_surface_count():
			var m = mi.mesh.surface_get_material(i)
			if m.resource_name == "Skin":
				src_ok = src_ok and m.albedo_color.to_html(false) == "d59373"
	fresh.free()
	_check(src_ok, "material original do GLB não foi alterado")
	a.queue_free()
	b.queue_free()
	await _frames(1)


# ------------------------------------------------------- criador e fluxo

func _creator_flow() -> void:
	print("\n-- Ficha nova e criador")
	GameState.delete_save()
	GameState.reload_from_disk()
	_check(GameState.needs_character_creation(), "ficha nova abre o criador")
	_check(load("res://scripts/boot.gd").target_scene() == "res://scenes/character_creator.tscn", "cena inicial aponta para o criador")
	_check(not FileAccess.file_exists(SAVE), "nada é gravado antes de confirmar")
	var cr := CREATOR.instantiate()
	cr.change_scene_on_confirm = false
	add_child(cr)
	await _frames(3)
	cr.select("hair", "topknot")
	_check(cr.avatar._topknot_count() == 1 and cr.avatar.visible_hairstyle_count() == 1, "prévia troca para coque na hora")
	cr.select("skin", "pele_morena")
	_check(cr.avatar.snapshot()["Skin"] == "a8694a", "prévia troca a pele na hora")
	cr.select("outfit", "roxa_menta")
	_check(cr.avatar.snapshot()["Jacket"] == "7f74b0", "prévia troca a roupa na hora")
	cr.select("hair", "swept")
	cr.select("hair", "topknot")
	_check(cr.avatar.visible_hairstyle_count() == 1, "prévia mantém um penteado após trocas")
	var preview_snap: Dictionary = cr.avatar.snapshot()
	cr.name_edit.text = "Kaito"

	GameState._fail_next_save = true
	_check(not cr.confirm(), "falha de gravação: não confirma")
	_check(not FileAccess.file_exists(SAVE) and GameState.needs_character_creation(), "falha de gravação: ficha continua sem confirmar")
	_check(cr.error_label.text != "", "falha de gravação: mensagem na tela")
	_check(cr.confirm(), "“Entrar na Academia” grava e confirma")
	_check(FileAccess.file_exists(SAVE), "ficha gravada no disco")
	_check(load("res://scripts/boot.gd").target_scene() == "res://scenes/main.tscn", "próxima abertura vai direto ao pátio")
	cr.queue_free()
	await _frames(2)

	var main := MAIN.instantiate()
	add_child(main)
	await _frames(5)
	var court_snap: Dictionary = main.get_node("Player").avatar.snapshot()
	_check(court_snap == preview_snap, "aparência no pátio igual à prévia %s" % str(court_snap))
	main.queue_free()
	await _frames(2)
	GameState.reload_from_disk()
	main = MAIN.instantiate()
	add_child(main)
	await _frames(5)
	var reopen_snap: Dictionary = main.get_node("Player").avatar.snapshot()
	_check(reopen_snap == preview_snap, "aparência ao reabrir igual à prévia")
	_check(GameState.profile["name"] == "Kaito", "nome mantido ao reabrir")
	_check(main.get_node("Player").avatar.visible_hairstyle_count() == 1, "ao reabrir: um penteado")
	main.queue_free()
	await _frames(2)


# ---------------------------------------------------------- ficha antiga

func _write_v1(states: Dictionary, xp: int, pts: int, lvl: int, d: int, techs: Array) -> void:
	GameState.delete_save()
	var v1 := {
		"save_version": 1, "character_id": "estudante_01", "name": "Estudante",
		"origin": {"village": "", "clan": "", "nature": "", "bloodline_potential": ""},
		"appearance": {"hair": "swept", "skin": "", "outfit": ""},
		"level": lvl, "xp": xp, "training_points": pts, "rank": "student",
		"missions_completed": {"D": d, "C": 0, "B": 0, "A": 0, "S": 0},
		"mission_states": states, "unlocked_techniques": techs, "learned_techniques": [],
	}
	DirAccess.make_dir_recursive_absolute(SAVE.get_base_dir())
	var f := FileAccess.open(SAVE, FileAccess.WRITE)
	f.store_string(JSON.stringify(v1, "\t"))
	f.close()
	GameState.reload_from_disk()


func _old_saves() -> void:
	print("\n-- Ficha da versão anterior (M1) com missão entregue")
	_write_v1({MID: "completed"}, 100, 1, 2, 1, ["fluxo_de_chakra"])
	_check(GameState.needs_character_creation(), "ficha antiga abre o criador")
	_check(GameState.has_saved_profile and int(GameState.profile["xp"]) == 100, "progresso antigo carregado (XP 100)")
	var cr := CREATOR.instantiate()
	cr.change_scene_on_confirm = false
	add_child(cr)
	await _frames(3)
	cr.select("hair", "topknot")
	cr.select("skin", "pele_escura")
	_check(cr.confirm(), "confirma aparência na ficha antiga")
	cr.queue_free()
	await _frames(2)
	GameState.reload_from_disk()
	var p := GameState.profile
	_check(int(p["xp"]) == 100 and int(p["training_points"]) == 1 and int(p["level"]) == 2, "confirmação mantém XP 100, 1 ponto, nível 2")
	_check(p["unlocked_techniques"].has("fluxo_de_chakra"), "confirmação mantém Fluxo de Chakra")
	_check(GameState.get_mission_state(MID) == "completed" and int(p["missions_completed"]["D"]) == 1, "confirmação mantém missão entregue e 1 missão D")
	_check(int(p["save_version"]) == 2 and not GameState.needs_character_creation(), "ficha migrada para versão 2 e confirmada")
	_check(p["appearance"]["hair"] == "topknot" and p["appearance"]["skin"] == "pele_escura", "aparência escolhida gravada")
	_check(not GameState.deliver_mission(MID) and int(GameState.profile["xp"]) == 100, "entregar de novo após migrar não paga")

	print("\n-- Ficha da versão anterior com pergaminho recolhido")
	_write_v1({MID: "collected"}, 0, 0, 1, 0, [])
	cr = CREATOR.instantiate()
	cr.change_scene_on_confirm = false
	add_child(cr)
	await _frames(3)
	_check(cr.confirm(), "confirma aparência")
	cr.queue_free()
	await _frames(2)
	_check(GameState.get_mission_state(MID) == "collected", "estado collected mantido")
	_check(GameState.deliver_mission(MID) and int(GameState.profile["xp"]) == 100, "entrega paga 100 XP uma vez")
	_check(not GameState.deliver_mission(MID) and int(GameState.profile["xp"]) == 100, "segunda entrega não paga")


# --------------------------------------------------------------- gravação

func _save_safety() -> void:
	print("\n-- Proteção da gravação")
	_write_v1({MID: "collected"}, 0, 0, 1, 0, [])
	GameState.confirm_appearance({"hair": "swept"})
	GameState._fail_next_save = true
	_check(not GameState.deliver_mission(MID), "falha ao gravar: entrega recusada")
	_check(int(GameState.profile["xp"]) == 0 and GameState.get_mission_state(MID) == "collected", "falha ao gravar: memória sem recompensa")
	GameState.reload_from_disk()
	_check(int(GameState.profile["xp"]) == 0 and GameState.get_mission_state(MID) == "collected", "falha ao gravar: disco sem recompensa")
	_check(GameState.deliver_mission(MID) and int(GameState.profile["xp"]) == 100, "nova tentativa grava e paga uma vez")
	_check(FileAccess.file_exists(GameState.backup_path()), "backup da gravação anterior existe")
	var f := FileAccess.open(SAVE, FileAccess.WRITE)
	f.store_string("{ corrompido")
	f.close()
	GameState.reload_from_disk()
	_check(GameState.has_saved_profile and not GameState.needs_character_creation(), "save corrompido: carrega o backup")
	_check(GameState.get_mission_state(MID) == "collected" and int(GameState.profile["xp"]) == 0,
		"backup é a gravação válida anterior (antes da entrega)")
	_check(GameState.deliver_mission(MID) and int(GameState.profile["xp"]) == 100 and not GameState.deliver_mission(MID),
		"a partir do backup, entrega paga uma vez só")


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
	print(("  OK   " if ok else "  FALHA ") + label)
