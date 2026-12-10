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
	await _duel_package_models()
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
			StudentAvatar.V02_GLB, StudentAvatar.RIVAL_GLB,
			"res://assets/environments/academy_court.glb", "res://assets/props/mission_scroll.glb"]:
		_check(ResourceLoader.exists(p), "importado: " + p.get_file())
	GameState.delete_save()
	var main := MAIN.instantiate()
	add_child(main)
	var player: CharacterBody3D = main.get_node("Player")
	await _frames(30)
	var av: StudentAvatar = player.avatar
	_check(not av.is_placeholder and av.model_kind == "v02", "jogador usa a V02 (estudante_v02_duelo.glb), não o personagem provisório")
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


# ------------------------------------------- pacote do primeiro duelo

const V02_OWN := ["CombatGuard", "DodgeL", "DodgeR", "Duelo_TrackApproach", "Duelo_DiagonalPlant", "Duelo_PlantCounter",
	"Duelo_KickToBlock", "Duelo_DeflectedRecoil", "Duelo_RetreatSeal", "Duelo_KatonRelease", "Duelo_TurnPursuit"]
const RIVAL_OWN := ["Idle", "Run", "CombatGuard", "EnterGuard", "RivalMelee", "RivalRanged", "HitReact", "TrainingDefeat",
	"TrainingVictory", "JumpAir", "SprintNinja", "Duelo_BurstApproach", "Duelo_TelegraphOverrun", "Duelo_CounterImpact",
	"Duelo_CatchKick", "Duelo_ParryPress", "Duelo_ReadKaton", "Duelo_EvadeFire", "Duelo_Reorient"]


func _clips_of(path: String) -> Array:
	var n: Node = load(path).instantiate()
	var ap: AnimationPlayer = n.find_children("*", "AnimationPlayer", true, false)[0]
	var out := Array(ap.get_animation_list())
	n.free()
	return out


func _duel_package_models() -> void:
	print("\n-- Modelos do primeiro duelo e compatibilidade de Idle/Run")
	var v02 := _clips_of(StudentAvatar.V02_GLB)
	var missing := V02_OWN.filter(func(c): return not v02.has(c))
	_check(missing.is_empty(), "estudante_v02_duelo.glb traz guarda, esquivas e os 8 Duelo_* %s" % ("" if missing.is_empty() else str(missing)))
	_check(not v02.has("Idle") and not v02.has("Run"), "V02 não traz Idle nem Run (por isso vêm do rival)")
	var rv := _clips_of(StudentAvatar.RIVAL_GLB)
	missing = RIVAL_OWN.filter(func(c): return not rv.has(c))
	_check(missing.is_empty(), "rival_vermelho_duelo.glb traz Idle, Run, ataques, reações e os 8 Duelo_* %s" % ("" if missing.is_empty() else str(missing)))
	for actor in [["estudante", V02_OWN.slice(3)], ["rival", RIVAL_OWN.slice(11)]]:
		var ok := true
		for c in actor[1]:
			ok = ok and ResourceLoader.exists("res://assets/animations/primeiro_duelo/%s/%s.res" % [actor[0], c])
		_check(ok, "clipes separados do pacote presentes (%s)" % actor[0])

	# Esqueletos: mesmos nomes e juntas no mesmo lugar, eixos locais diferentes.
	var a: Node = load(StudentAvatar.V02_GLB).instantiate()
	var b: Node = load(StudentAvatar.RIVAL_GLB).instantiate()
	var c: Node = load(StudentAvatar.STUDENT_GLB).instantiate()
	var ska: Skeleton3D = a.find_children("*", "Skeleton3D", true, false)[0]
	var skb: Skeleton3D = b.find_children("*", "Skeleton3D", true, false)[0]
	var skc: Skeleton3D = c.find_children("*", "Skeleton3D", true, false)[0]
	var ra := AnimRetarget.rest_globals(ska)
	var rb := AnimRetarget.rest_globals(skb)
	var rc := AnimRetarget.rest_globals(skc)
	var same_names := true
	var worst := 0.0
	var worst_c := 0.0
	var max_rot := 0.0
	for bn in rb:
		same_names = same_names and ra.has(bn)
		if ra.has(bn):
			worst = maxf(worst, (ra[bn] as Transform3D).origin.distance_to((rb[bn] as Transform3D).origin))
			max_rot = maxf(max_rot, rad_to_deg((ra[bn] as Transform3D).basis.get_rotation_quaternion().angle_to((rb[bn] as Transform3D).basis.get_rotation_quaternion())))
		if rc.has(bn):
			worst_c = maxf(worst_c, (ra[bn] as Transform3D).origin.distance_to((rc[bn] as Transform3D).origin))
	_check(same_names and ska.get_bone_count() == 15 and skb.get_bone_count() == 13, "V02 (15 ossos) contém os 13 ossos do rival (StudentRig) com os mesmos nomes")
	_check(worst < 0.001, "juntas em repouso V02 × rival no mesmo lugar (desvio %.4f m)" % worst)
	_check(worst_c > 0.2, "student.glb tem outra proporção (juntas a até %.2f m): Idle/Run dele não servem na V02" % worst_c)
	_check(max_rot > 30.0, "eixos locais diferem (até %.0f°): cópia direta das trilhas daria pose errada; usa AnimRetarget" % max_rot)
	a.free()
	b.free()
	c.free()

	# Idle/Run convertidos tocam na V02 com a mesma pose do rival.
	var av := StudentAvatar.new()
	add_child(av)
	var rival_av := StudentAvatar.new()
	rival_av.model_path = StudentAvatar.RIVAL_GLB
	rival_av.own_look = true
	add_child(rival_av)
	await _frames(2)
	_check(av.model_kind == "v02" and av.has_clip("Idle") and av.has_clip("Run") and av.has_clip("JumpAir") and av.has_clip("HitReact"),
		"V02 recebe Idle, Run, JumpAir e HitReact do rival")
	var dev := 0.0
	for clip in ["Idle", "Run", "SprintNinja"]:
		for t in [0.1, 0.3, 0.5]:
			av.anim.play(clip)
			av.anim.seek(t, true)
			rival_av.anim.play(clip)
			rival_av.anim.seek(t, true)
			for bn in ["Foot_L", "Foot_R", "Hand_L", "Head"]:
				var src_bn: String = "Forearm_L" if bn == "Hand_L" else bn
				var pt: Vector3 = (ra[bn] as Transform3D).origin + (ra[bn] as Transform3D).basis * Vector3(0.02, 0.06, 0.03)
				var p1: Vector3 = rival_av.skeleton.get_bone_global_pose(rival_av.skeleton.find_bone(src_bn)) * ((rb[src_bn] as Transform3D).affine_inverse() * pt)
				var p2: Vector3 = av.skeleton.get_bone_global_pose(av.skeleton.find_bone(bn)) * ((ra[bn] as Transform3D).affine_inverse() * pt)
				dev = maxf(dev, p1.distance_to(p2))
	_check(dev < 0.002, "Idle/Run/SprintNinja na V02 reproduzem a pose do rival (desvio %.4f m em pés, mão e cabeça)" % dev)
	av.anim.play("Idle")
	av.anim.seek(0.4, true)
	var low := INF
	for bn in ["Foot_L", "Foot_R"]:
		low = minf(low, av.skeleton.get_bone_global_pose(av.skeleton.find_bone(bn)).origin.y)
	_check(low > 0.05 and low < 0.15, "V02 em Idle: pés junto ao chão (osso do pé a %.3f m)" % low)
	_check(rival_av.model_kind == "rival" and rival_av.materials_for("Jaqueta").size() > 0 and rival_av.materials_for("Jaqueta")[0].albedo_color.r > rival_av.materials_for("Jaqueta")[0].albedo_color.b,
		"rival mantém a jaqueta vermelha do próprio GLB")
	av.queue_free()
	rival_av.queue_free()
	await _frames(1)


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
	# Na V02 o coque (feito para student.glb) recebe um encaixe próprio; em
	# student.glb continua a transformação identidade do INTEGRACAO.md.
	_check(att.get_child_count() == 1 and att.get_child(0).transform.is_equal_approx(av.topknot_fit()), "coque com o encaixe do modelo (%s)" % av.model_kind)
	for i in 3:
		await get_tree().process_frame  # BoneAttachment3D segue o osso após a atualização do esqueleto
	var head_y := att.global_position.y - av.global_position.y
	var rest_y := av.skeleton.get_bone_global_rest(av.skeleton.find_bone("Head")).origin.y
	_check(absf(head_y - rest_y) < 0.06, "encaixe na cabeça (y=%.2f, osso Head em repouso %.2f)" % [head_y, rest_y])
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
	_check(sa["Jacket"] == "7f74b0" and sb["Jacket"] == "226965", "cada instância com sua roupa (%s / %s)" % [sa["Jacket"], sb["Jacket"]])
	var skin_mats := a.materials_for("Skin")
	var owners := {}
	for mi in a.model.find_children("*", "MeshInstance3D", true, false):
		for i in mi.get_surface_override_material_count():
			if skin_mats.has(mi.get_surface_override_material(i)):
				owners[mi.name] = true
	_check(owners.has("Face") and (owners.has("Body") or owners.has("Bracos")), "Skin aplicada no rosto e no corpo (%s)" % ", ".join(owners.keys()))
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
	# Tons derivados e rosto pintado acompanham a escolha (V02)
	var pala: Array = a.materials_for("Pala")
	_check(pala.size() > 0 and pala[0].albedo_color.to_html(false) != "405c5e" and pala[0].albedo_color.b > pala[0].albedo_color.g,
		"tom derivado da jaqueta (Pala) acompanha a roupa roxa (%s)" % (pala[0].albedo_color.to_html(false) if pala.size() > 0 else "-"))
	var rosto: Array = a.materials_for("Rosto")
	_check(rosto.size() > 0 and rosto[0].albedo_color.r < 0.6, "rosto pintado escurece com a pele escura (×%.2f)" % (rosto[0].albedo_color.r if rosto.size() > 0 else -1.0))
	var hair_ok := a.materials_for("Hair").size() > 0
	for m in a.materials_for("Hair"):
		hair_ok = hair_ok and m.albedo_color.is_equal_approx(a._orig_color.get("Cabelo", m.albedo_color))
	_check(hair_ok, "coque com a cor do cabelo da V02")
	var fresh: Node = load(StudentAvatar.V02_GLB).instantiate()
	var src_ok := true
	for mi in fresh.find_children("*", "MeshInstance3D", true, false):
		for i in mi.mesh.get_surface_count():
			var m = mi.mesh.surface_get_material(i)
			if m and m.resource_name == "Pele":
				src_ok = src_ok and m.albedo_color.to_html(false) == "ecc6a3"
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
