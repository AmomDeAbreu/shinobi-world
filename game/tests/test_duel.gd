extends Node
## Rodada 1: movimento, salto, duelo de treino e técnicas das cinco naturezas.
##   godot --headless --path game res://tests/test_duel.tscn
## Usa as ações de teclado do jogo (move_*, run, jump, dodge, punch, kick,
## jutsu, interact, leave_training) com a física real do pátio.

const MAIN := preload("res://scenes/main.tscn")
const MID := "d_pergaminho_perdido"
const SAVE := "user://teste_duelo.json"
const DT := 1.0 / 60.0

var main: Node
var player: CharacterBody3D
var duel: Node
var rival: CharacterBody3D
var failures := 0
var checks := 0
var measured := {}


func _ready() -> void:
	GameState.save_path = SAVE
	await _origin_draw()
	await _movement()
	await _duel_katon()
	await _package_duel()
	await _natures()
	await _results_and_rematch()
	await _save_untouched()
	print("\n-- Valores medidos")
	for k in measured:
		print("  %s: %s" % [k, measured[k]])
	print("\n==== %d verificações, %d falhas ====" % [checks, failures])
	print("RESULTADO: " + ("PASSOU" if failures == 0 else "FALHOU"))
	get_tree().quit(1 if failures > 0 else 0)


# ------------------------------------------------------ ficha e natureza

func _origin_draw() -> void:
	print("\n-- Sorteio da natureza")
	GameState.delete_save()
	_check(GameState.nature_id() == "", "ficha nova ainda sem natureza antes do criador")
	_check(GameState.confirm_appearance({"hair": "topknot", "skin": "pele_morena", "outfit": "roxa_menta"}, "Kaito"), "criador confirma e grava")
	var n1 := GameState.nature_id()
	_check(GameState.nature_ids().has(n1), "natureza sorteada na confirmação: %s" % n1)
	var disk := _disk()
	_check(disk.get("origin", {}).get("nature", "") == n1, "natureza gravada no arquivo")
	GameState.confirm_appearance({"hair": "swept", "skin": "pele_morena", "outfit": "roxa_menta"}, "Kaito")
	_check(GameState.nature_id() == n1, "reconfirmar a aparência não sorteia de novo")
	GameState.reload_from_disk()
	_check(GameState.nature_id() == n1, "recarregar mantém a natureza (%s)" % n1)

	var seen := {}
	for i in 400:
		var p := {"origin": {}}
		GameState.draw_missing_origin(p)
		seen[p["origin"]["nature"]] = true
	_check(seen.size() == 5, "sorteio alcança as cinco naturezas (%s)" % ", ".join(seen.keys()))

	# Ficha da entrega anterior: confirmada, com missão concluída, sem natureza.
	var old := {"save_version": 2, "character_id": "estudante_01", "name": "Antigo", "appearance_confirmed": true,
		"appearance": {"hair": "topknot", "skin": "pele_escura", "outfit": "verde_laranja"},
		"origin": {"village": "", "clan": "", "nature": "", "bloodline_potential": ""},
		"level": 2, "xp": 100, "training_points": 1, "rank": "student",
		"missions_completed": {"D": 1, "C": 0, "B": 0, "A": 0, "S": 0},
		"mission_states": {MID: "completed"}, "unlocked_techniques": ["fluxo_de_chakra"], "learned_techniques": []}
	_write(old)
	GameState.reload_from_disk()
	var n2 := GameState.nature_id()
	_check(GameState.nature_ids().has(n2), "ficha anterior recebe natureza uma vez (%s)" % n2)
	_check(_disk().get("origin", {}).get("nature", "") == n2, "natureza da ficha anterior gravada")
	_check(_p("xp") == 100 and _p("training_points") == 1 and _p("level") == 2, "ficha anterior mantém 100 XP, 1 ponto, nível 2")
	_check(GameState.get_mission_state(MID) == "completed", "ficha anterior mantém a missão D concluída")
	_check(GameState.profile["appearance"]["skin"] == "pele_escura" and GameState.profile["name"] == "Antigo", "ficha anterior mantém aparência e nome")
	for i in 3:
		GameState.reload_from_disk()
	_check(GameState.nature_id() == n2, "recarregar 3 vezes não troca a natureza")
	_check(not GameState.deliver_mission(MID) and _p("xp") == 100, "pergaminho não paga de novo na ficha anterior")
	# Ficha da versão 1 (sem criador): natureza entra quando confirmar.
	var v1 := old.duplicate(true)
	v1.erase("appearance")
	v1.erase("appearance_confirmed")
	v1.erase("origin")
	v1["save_version"] = 1
	_write(v1)
	GameState.reload_from_disk()
	_check(GameState.needs_character_creation(), "ficha versão 1 ainda passa pelo criador")
	GameState.confirm_appearance({"hair": "swept"}, "")
	_check(GameState.nature_ids().has(GameState.nature_id()) and _p("xp") == 100, "ficha versão 1: natureza sorteada e 100 XP mantidos")


# ------------------------------------------------------ movimento

func _movement() -> void:
	print("\n-- Velocidade, frenagem e salto")
	_fresh_profile("katon")
	await _load_main()
	for spec in [["eixo X andando", Vector2(1, 0), false, 4.0], ["eixo Z andando", Vector2(0, -1), false, 4.0],
			["diagonal andando", Vector2(1, -1), false, 4.0], ["eixo X correndo", Vector2(1, 0), true, 8.0],
			["eixo Z correndo", Vector2(0, -1), true, 8.0], ["diagonal correndo", Vector2(-1, -1), true, 8.0]]:
		_place(Vector3(0, 0.05, 3.0) if spec[1].y == 0 else Vector3(0, 0.05, 4.8))
		if spec[1].x < 0:
			_place(Vector3(1.5, 0.05, 4.8))
		await _frames(5)
		var v := await _measure_speed(spec[1], spec[2], 0.6)
		measured["velocidade " + spec[0]] = "%.2f m/s" % v
		_check(absf(v - spec[3]) < 0.08, "%s estabiliza em %.2f m/s (alvo %.1f)" % [spec[0], v, spec[3]])

	# Aceleração e frenagem de 8 m/s
	_place(Vector3(-4.0, 0.05, 3.0))
	await _frames(5)
	Input.action_press("run")
	_set_move(Vector2(1, 0))
	var t0 := 0
	while Vector2(player.velocity.x, player.velocity.z).length() < 7.99 and t0 < 120:
		await _frames(1)
		t0 += 1
	measured["0 → 8 m/s"] = "%.2f s" % (t0 * DT)
	_check(t0 * DT < 0.3, "arranca de 0 a 8 m/s em %.2f s" % (t0 * DT))
	_release_all()
	var x0 := player.global_position.x
	var t1 := 0
	await _frames(1)
	while Vector2(player.velocity.x, player.velocity.z).length() > 0.01 and t1 < 120:
		await _frames(1)
		t1 += 1
	var brake := player.global_position.x - x0
	measured["frenagem de 8 m/s"] = "%.2f m em %.2f s" % [brake, (t1 + 1) * DT]
	_check(brake > 0.6 and brake < 1.0, "freia de 8 m/s em %.2f m (esperado ≈ 0,8 m)" % brake)

	# Salto parado
	_place(Vector3(0, 0.05, 3.0))
	await _frames(10)
	var j := await _jump_and_measure()
	measured["salto parado"] = "ápice %.2f m, %.2f s no ar" % [j[0], j[1]]
	_check(absf(j[0] - 1.1) < 0.07, "salto parado: ápice %.2f m (alvo 1,10)" % j[0])
	_check(absf(j[1] - 0.6) < 0.05, "salto parado: %.2f s no ar (alvo 0,60)" % j[1])
	_check(player.is_on_floor() and player.global_position.y < 0.1, "pousa nas lajotas (y=%.3f)" % player.global_position.y)

	# Espaço segurado: um salto só
	Input.action_press("jump")
	var jumps := 0
	var was_floor := true
	for i in 90:
		await _frames(1)
		if was_floor and player.velocity.y > 1.0:
			jumps += 1
		was_floor = player.is_on_floor()
	Input.action_release("jump")
	await _frames(5)
	_check(jumps == 1, "Espaço segurado 1,5 s: %d salto(s)" % jumps)

	# Segundo toque no ar não salta de novo
	await _tap("jump")
	await _frames(12)
	var vy_before := player.velocity.y
	await _tap("jump")
	_check(player.velocity.y <= vy_before, "segundo toque no ar não dá novo impulso")
	await _until_floor()
	await _frames(3)
	await _tap("jump")
	await _frames(2)
	_check(player.velocity.y > 5.0, "depois de pousar, novo toque salta de novo")
	await _until_floor()

	# Salto correndo preserva o impulso e permite corrigir no ar
	_place(Vector3(-4.0, 0.05, 3.0))
	await _frames(5)
	Input.action_press("run")
	_set_move(Vector2(1, 0))
	await _frames(25)
	await _tap("jump")
	await _frames(6)
	var hs := Vector2(player.velocity.x, player.velocity.z).length()
	measured["velocidade horizontal no ar (correndo)"] = "%.2f m/s" % hs
	_check(hs > 7.8, "salto correndo mantém %.2f m/s no ar" % hs)
	_set_move(Vector2(0, -1))
	await _frames(10)
	_check(player.velocity.z < -1.0, "corrige a trajetória no ar (vz=%.2f)" % player.velocity.z)
	_release_all()
	await _until_floor()
	measured["distância de um salto correndo"] = "≈ %.1f m" % (8.0 * 0.6)
	# Salto andando
	_place(Vector3(-3.0, 0.05, 3.0))
	await _frames(5)
	_set_move(Vector2(1, 0))
	await _frames(20)
	var j2 := await _jump_and_measure(false)
	_release_all()
	_check(absf(j2[0] - 1.1) < 0.07, "salto andando: ápice %.2f m" % j2[0])

	print("\n-- Saltos em colisões e limites")
	# Cerca leste e entrada sul correndo e saltando
	for spec in [["cerca leste", Vector3(3.0, 0.05, 3.0), Vector2(1, 0)], ["entrada sul", Vector3(0, 0.05, 3.0), Vector2(0, 1)],
			["cerca oeste", Vector3(-1.0, 0.05, 3.0), Vector2(-1, 0)]]:
		_place(spec[1])
		await _frames(5)
		Input.action_press("run")
		_set_move(spec[2])
		for i in 6:
			await _frames(12)
			await _tap("jump")
		_release_all()
		await _until_floor()
		var p := player.global_position
		_check(absf(p.x) < 7.0 and p.z < 5.6 and p.z > -5.6 and p.y > -0.05, "correndo e saltando contra a %s fica no pátio (%.2f, %.2f)" % [spec[0], p.x, p.z])
	# Sob o beiral do prédio e encostado nele
	_place(Vector3(0, 0.05, -1.5))
	await _frames(5)
	Input.action_press("run")
	_set_move(Vector2(0, -1))
	await _frames(30)
	var stuck_frames := 0
	for i in 4:
		await _tap("jump")
		await _frames(30)
	_release_all()
	await _until_floor()
	_check(player.global_position.z > -3.6 and player.is_on_floor(), "salto junto ao prédio pousa e não atravessa (z=%.2f)" % player.global_position.z)
	_set_move(Vector2(0, 1))
	await _frames(30)
	_release_all()
	_check(player.global_position.z > -1.5, "sai de junto do prédio sem travar (z=%.2f)" % player.global_position.z)
	# Colisão lateral no quadro durante o salto
	_place(Vector3(1.4, 0.05, 0.55))
	await _frames(5)
	_set_move(Vector2(1, 0))
	await _tap("jump")
	await _frames(40)
	_release_all()
	await _until_floor()
	_check(player.global_position.x < 2.3, "salto lateral contra o quadro não atravessa (x=%.2f)" % player.global_position.x)
	_check(player.global_position.y < 0.1, "não fica preso sobre o quadro (y=%.2f)" % player.global_position.y)

	print("\n-- Correr, frear no quadro e aceitar com E")
	_place(Vector3(0, 0.05, 3.8))
	await _frames(5)
	Input.action_press("run")
	var stopped_ok := false
	for i in 300:
		var d := Vector3(3.3, 0, 1.4) - player.global_position
		d.y = 0
		if d.length() < 1.0:
			break
		_set_move(Vector2(d.x, d.z).normalized())
		await _frames(1)
	_release_all()
	await _frames(20)
	_check(player.current_prompt().begins_with("[E] Aceitar"), "solta o Shift perto do quadro, para e vê \"%s\"" % player.current_prompt())
	await _tap("interact")
	_check(GameState.get_mission_state(MID) == "active", "aceita a missão com E depois de correr")
	_set_move(Vector2(0, 1))
	await _tap("jump")
	await _frames(5)
	_check(GameState.get_mission_state(MID) == "active", "Espaço não interage com o quadro")
	_release_all()
	await _until_floor()


# ------------------------------------------------------ duelo Katon

func _duel_katon() -> void:
	print("\n-- Duelo de treino com Katon")
	_fresh_profile("katon")
	await _load_main()
	var before := FileAccess.get_file_as_string(SAVE)
	_place(rival.global_position + Vector3(1.4, 0, 0))
	await _frames(10)
	_check(player.current_prompt().contains("Desafiar o rival"), "dica junto ao rival: \"%s\"" % player.current_prompt())
	_check(player.current_prompt().contains("Bola de Fogo"), "dica mostra a técnica de treino da natureza")
	await _tap("interact")
	_check(duel.state == "fight", "E começa o duelo")
	_check(player.combat.technique.get("id", "") == "katon_bola_de_fogo", "técnica emprestada: Bola de Fogo (Katon)")
	_check(duel.panel_root.visible and duel.tech_label.text.contains("Técnica de treino"), "interface mostra vida, chakra e \"Técnica de treino\"")
	_check(not GameState.profile["learned_techniques"].has("katon_bola_de_fogo"), "técnica emprestada não está na ficha")
	await _frames(100)  # espera o "Comecem!" do rival

	# O rival sinaliza o golpe; esquiva lateral e contra-ataque
	await _setup_fight(Vector3(0, 0.05, 3.0), Vector3(1.2, 0.05, 3.0))
	rival.melee_cd = 0.0
	rival.ranged_cd = 99.0
	await _wait_state("melee_windup", 120)
	_check(rival.state == "melee_windup", "rival sinaliza golpe de perto")
	_check(rival.ring.visible and rival.alert.visible and rival.alert.text == "!", "sinal visível: círculo vermelho e \"!\"")
	measured["aviso do golpe do rival"] = "%.2f s" % float(GameState.combat["rival"]["melee"]["telegraph"])
	await _frames(int((float(GameState.combat["rival"]["melee"]["telegraph"]) - 0.25) / DT))
	_set_move(Vector2(0, 1))
	await _tap("dodge")
	await _frames(6)
	_release_all()
	var hp_before: float = player.combat.hp
	await _wait_state("melee_recover", 40)
	_check(player.combat.hp == hp_before, "esquiva lateral evita o golpe (vida %d)" % int(player.combat.hp))
	_check(rival.is_open() and rival.alert.text == "Aberto!", "rival fica \"Aberto!\" depois de errar")
	await _approach_rival(1.1)
	var rhp: float = rival.hp
	await _tap("punch")
	await _frames(20)  # contato do soco em 0,25 s (Duelo_PlantCounter)
	_check(rival.hp < rhp, "soco acerta o rival aberto (%.0f → %.0f)" % [rhp, rival.hp])
	_check(player.combat.stats["counters"] >= 1, "contra-ataque registrado (dano ×1,5)")
	_check(rival.state == "stagger", "rival reage ao golpe")
	# Encadear soco → chute
	await _setup_fight(Vector3(0, 0.05, 3.0), Vector3(1.1, 0.05, 3.0))
	rival.armor_time = 0.0
	rival.state = "stagger"
	rival.state_time = 2.0
	rhp = rival.hp
	await _tap("punch")
	await _frames(9)
	await _tap("kick")
	await _frames(45)  # emenda em 0,417 s + contato do chute em 0,333 s
	_check(player.combat.stats["chains"] >= 1 and player.combat.stats["kick_hits"] >= 1, "soco encadeia chute (%.0f → %.0f)" % [rhp, rival.hp])
	# Golpe fora de alcance erra
	await _setup_fight(Vector3(0, 0.05, 3.0), Vector3(3.5, 0.05, 3.0))
	rival.state = "stagger"
	rival.state_time = 2.0
	rhp = rival.hp
	await _tap("kick")
	await _frames(30)
	_check(rival.hp == rhp, "chute fora de alcance erra (rival a 3,5 m)")
	# Sem esquivar, o golpe do rival acerta
	await _setup_fight(Vector3(0, 0.05, 3.0), Vector3(1.2, 0.05, 3.0))
	rival.melee_cd = 0.0
	rival.ranged_cd = 99.0
	hp_before = player.combat.hp
	await _wait_state("melee_recover", 120)
	_check(player.combat.hp < hp_before, "parado, o golpe do rival acerta (%.0f → %.0f)" % [hp_before, player.combat.hp])

	# Bola de fogo: acerta parado, erra alvo que se move
	await _setup_fight(Vector3(-2.0, 0.05, 3.0), Vector3(3.0, 0.05, 3.0))
	rival.state = "stagger"
	rival.state_time = 3.0
	player.face_point(rival.global_position)
	rhp = rival.hp
	var ch: float = player.combat.chakra
	await _tap("jutsu")
	var spent: float = ch - player.combat.chakra
	await _frames(90)  # selo + liberação (0,83 s) e voo de ~0,4 s
	_check(rival.hp < rhp, "Bola de Fogo acerta alvo parado a 5 m (%.0f → %.0f)" % [rhp, rival.hp])
	_check(spent > 24.0 and spent < 25.1, "Bola de Fogo gasta 25 de chakra (%.1f)" % spent)
	_check(player.combat.tech_cd > 1.0, "recarga iniciada (%.1f s restantes de 3 s)" % player.combat.tech_cd)
	var r: String = player.combat.try_cast()
	_check(r == "cooldown", "durante a recarga a técnica não sai (%s)" % r)
	await _setup_fight(Vector3(-2.0, 0.05, 3.0), Vector3(3.0, 0.05, 3.0))
	rival.state = "stagger"
	rival.state_time = 3.0
	player.face_point(rival.global_position)
	rhp = rival.hp
	await _tap("jutsu")
	# A direção fica fixada no disparo (pacote): o rival sai da linha depois.
	for i in 90:
		if _player_projectile():
			break
		await _frames(1)
	rival.global_position += Vector3(0, 0, 1.6)  # rival sai da linha
	await _frames(40)
	_check(rival.hp == rhp, "Bola de Fogo erra quando o rival sai da linha")
	await _setup_fight(Vector3(-2.0, 0.05, 3.0), Vector3(3.0, 0.05, 3.0))
	player.combat.chakra = 10.0
	r = player.combat.try_cast()
	_check(r == "chakra", "sem chakra suficiente a técnica não sai (%s)" % r)
	_check(player.combat.chakra == 10.0, "tentativa sem chakra não gasta nada")
	await _frames(60)
	_check(player.combat.chakra > 14.0, "chakra recupera durante o duelo (%.1f)" % player.combat.chakra)

	# Projétil do rival: pular e esquivar
	await _setup_fight(Vector3(-3.0, 0.05, 3.0), Vector3(3.0, 0.05, 3.0))
	rival.state = "move"
	rival.ranged_cd = 0.0
	rival.melee_cd = 99.0
	rival._start_ranged(GameState.combat["rival"]["ranged"])
	_check(rival.aim_line.visible and rival.alert.visible, "rival sinaliza disparo: \"!\" violeta e linha de mira")
	hp_before = player.combat.hp
	var jumped := false
	for i in 120:
		await _frames(1)
		var pr := _rival_projectile()
		if pr and not jumped and pr.global_position.distance_to(player.global_position + Vector3(0, 0.5, 0)) < 2.4:
			await _tap("jump")
			jumped = true
		if jumped and not pr:
			break
	await _until_floor()
	_check(jumped and player.combat.hp == hp_before, "salto passa por cima do disparo do rival")
	await _setup_fight(Vector3(-3.0, 0.05, 3.0), Vector3(3.0, 0.05, 3.0))
	rival.state = "move"
	rival._start_ranged(GameState.combat["rival"]["ranged"])
	hp_before = player.combat.hp
	await _frames(110)
	_check(player.combat.hp < hp_before, "parado, o disparo do rival acerta")

	print("\n-- Sair do treino")
	await _tap("leave_training")
	_check(duel.state == "result" and duel.last_result == "left", "X encerra o treino")
	_check(player.combat.technique.is_empty(), "técnica emprestada devolvida ao sair")
	await _frames(150)
	_check(duel.state == "idle" and not duel.panel_root.visible, "volta ao pátio sem a interface de duelo")
	_check(FileAccess.get_file_as_string(SAVE) == before, "entrar, lutar e sair não altera o arquivo da ficha")


# ------------------------------------------- pacote do primeiro duelo

func _package() -> Dictionary:
	var path := ProjectSettings.globalize_path("res://").path_join("../docs/troca_duelo.json").simplify_path()
	if not FileAccess.file_exists(path):
		# No pacote exportado não há docs/: usa a cópia em tests/fixtures (exportada junto).
		path = "res://tests/fixtures/troca_duelo.json"
	if not FileAccess.file_exists(path):
		return {}
	var d = JSON.parse_string(FileAccess.get_file_as_string(path))
	return d if d is Dictionary else {}


func _pkg(pkg: Dictionary, actor: String, clip: String, ev: String) -> float:
	for c in pkg.get("atores", {}).get(actor, {}).get("clipes", []):
		if c["nome"] == clip:
			return float(c["duracao_s"]) if ev == "duracao" else float(c["eventos_s"].get(ev, -1.0))
	return -1.0


## Segura o rival parado (sem atacar) para medir golpes.
func _hold_rival(t := 3.0) -> void:
	rival.state = "stagger"
	rival.state_time = t
	rival.melee_cd = 99.0
	rival.ranged_cd = 99.0


func _package_duel() -> void:
	print("\n-- Pacote do primeiro duelo: tempos do pacote nos dados")
	_fresh_profile("katon")
	await _load_main()
	var before := FileAccess.get_file_as_string(SAVE)
	var pc: Dictionary = GameState.combat["player"]
	var kt: Dictionary = GameState.training_technique("katon")
	var pkg := _package()
	var tol := 0.0006
	_check(not pkg.is_empty(), "docs/troca_duelo.json lido")
	if not pkg.is_empty():
		var pairs := [
			["soco: contato", float(pc["punch"]["contact"]), _pkg(pkg, "G", "Duelo_PlantCounter", "contato")],
			["soco: emenda", float(pc["punch"]["chain_from"]), _pkg(pkg, "G", "Duelo_PlantCounter", "emenda")],
			["soco: duração", float(pc["punch"]["duration"]), _pkg(pkg, "G", "Duelo_PlantCounter", "duracao")],
			["chute: contato", float(pc["kick"]["contact"]), _pkg(pkg, "G", "Duelo_KickToBlock", "bloqueio")],
			["chute: duração", float(pc["kick"]["duration"]), _pkg(pkg, "G", "Duelo_KickToBlock", "duracao")],
			["Katon: selo", float(kt["anim"]["seal_event"]), _pkg(pkg, "G", "Duelo_RetreatSeal", "selo")],
			["Katon: boca", float(kt["anim"]["release_event"]), _pkg(pkg, "G", "Duelo_KatonRelease", "boca")],
			["Katon: pés firmes", float(kt["anim"]["release_from"]), _pkg(pkg, "G", "Duelo_KatonRelease", "pes_firmes")],
			["rival: reação ao soco", float(GameState.combat["rival"]["reactions"]["punch"]["from"]), _pkg(pkg, "R", "Duelo_CounterImpact", "impacto")],
		]
		for pr in pairs:
			_check(absf(pr[1] - pr[2]) < tol, "%s %.4f s = pacote %.4f s" % pr)
		var ol: Array = pkg["katon"]["origem_local_m"]
		var ml: Array = kt["anim"]["origin_local"]
		_check(pkg["katon"]["osso"] == kt["anim"]["origin_bone"] and Vector3(ol[0], ol[1], ol[2]).distance_to(Vector3(ml[0], ml[1], ml[2])) < 0.0001,
			"Katon sai do osso %s no ponto local do pacote" % kt["anim"]["origin_bone"])
	var av: StudentAvatar = player.avatar
	_check(absf(av.clip_length(pc["punch"]["clip"]) - float(pc["punch"]["duration"])) < 0.01, "duração do soco = clipe %s (%.3f s)" % [pc["punch"]["clip"], av.clip_length(pc["punch"]["clip"])])
	_check(absf(av.clip_length(pc["kick"]["clip"]) - float(pc["kick"]["duration"])) < 0.01, "duração do chute = clipe %s (%.3f s)" % [pc["kick"]["clip"], av.clip_length(pc["kick"]["clip"])])

	duel.start_duel()
	await _frames(90)
	print("\n-- Soco e chute medidos no jogo")
	await _setup_fight(Vector3(0, 0.05, 3.0), Vector3(1.1, 0.05, 3.0))
	_check(av.current_clip() == "CombatGuard", "no duelo, parado, o estudante fica em guarda (CombatGuard)")
	_hold_rival()
	player.combat.contact_log.clear()
	await _tap("punch")
	_check(av.current_clip() == "Duelo_PlantCounter", "soco toca Duelo_PlantCounter")
	var free_at := 0
	for i in 60:
		if player.can_act():
			break
		free_at += 1
		await _frames(1)
	var t_free := free_at * DT
	measured["soco devolve o controle"] = "%.3f s (clipe 0,458 s)" % t_free
	_check(t_free <= float(pc["punch"]["duration"]) + 2.5 * DT, "soco não trava além do clipe: controle volta em %.3f s" % t_free)
	var log: Array = player.combat.contact_log
	_check(log.size() == 1 and absf(log[0]["t"] - 0.25) <= DT + 0.001, "contato do soco em %.3f s (pacote 0,250)" % (log[0]["t"] if log.size() > 0 else -1.0))
	measured["contato do soco"] = "%.3f s" % (log[0]["t"] if log.size() > 0 else -1.0)
	_check(rival.last_reaction == "Duelo_CounterImpact", "rival reage ao soco com Duelo_CounterImpact (a partir de 0,25 s)")

	# Emenda: K em vários instantes do soco sempre vira chute na emenda.
	for wait in [1, 8, 16, 22]:
		await _setup_fight(Vector3(0, 0.05, 3.0), Vector3(1.1, 0.05, 3.0))
		_hold_rival()
		player.combat.contact_log.clear()
		var chains0: int = player.combat.stats["chains"]
		await _tap("punch")
		await _frames(wait)
		await _tap("kick")
		_check(player.combat.action == "punch" or player.combat.action == "kick", "K aos %.2f s do soco: soco continua até a emenda" % ((wait + 2) * DT))
		await _frames(50)
		var at: float = player.combat.last_chain_at
		var kick_t := -1.0
		for e in player.combat.contact_log:
			if e["kind"] == "kick":
				kick_t = e["t"]
		_check(player.combat.stats["chains"] == chains0 + 1 and at >= 0.4167 - 0.001 and at <= 0.4167 + DT + 0.001,
			"K aos %.2f s do soco: chute emendado em %.3f s (emenda 0,417)" % [(wait + 2) * DT, at])
		_check(absf(kick_t - 0.3333) <= DT + 0.001, "chute emendado: contato em %.3f s (pacote 0,333)" % kick_t)
	measured["contato do chute"] = "%.3f s" % float(player.combat.contact_log[-1]["t"] if player.combat.contact_log.size() > 0 else -1.0)
	# K logo depois do fim do soco ainda sai (buffer de entrada).
	await _setup_fight(Vector3(0, 0.05, 3.0), Vector3(1.1, 0.05, 3.0))
	_hold_rival()
	await _tap("punch")
	await _frames(26)
	await _tap("kick")
	await _frames(4)
	_check(player.combat.action == "kick", "K no último quadro do soco: chute sai (fila/buffer)")
	await _frames(40)

	print("\n-- Recuo do chute")
	await _setup_fight(Vector3(-1.0, 0.05, 3.0), Vector3(0.1, 0.05, 3.0))
	_hold_rival()
	var p0 := rival.global_position
	var hs0: int = rival.avatar.hitstops
	player.combat.contact_log.clear()
	await _tap("kick")
	_check(av.current_clip() == "Duelo_KickToBlock", "chute toca Duelo_KickToBlock")
	for i in 40:
		if player.combat.contact_log.size() > 0:
			break
		await _frames(1)
	await _frames(1)
	_check(rival.last_reaction == "HitReact" and rival.avatar.current_clip() == "HitReact", "rival reage ao chute com HitReact")
	_check(rival.avatar.hitstops > hs0, "impacto do chute congela a pose por um instante")
	# Maior afastamento (depois do atordoamento o rival volta a andar).
	var recoil := 0.0
	for i in 40:
		await _frames(1)
		recoil = maxf(recoil, (rival.global_position - p0).dot(Vector3.RIGHT))
	measured["recuo do chute"] = "%.2f m" % recoil
	_check(recoil >= 1.2 and recoil <= 1.6, "chute empurra o rival %.2f m para trás (alvo %.1f m)" % [recoil, float(pc["kick"]["push_m"])])
	await _setup_fight(Vector3(-1.0, 0.05, 3.0), Vector3(0.0, 0.05, 3.0))
	_hold_rival()
	p0 = rival.global_position
	await _tap("punch")
	var precoil := 0.0
	for i in 40:
		await _frames(1)
		precoil = maxf(precoil, (rival.global_position - p0).dot(Vector3.RIGHT))
	measured["recuo do soco"] = "%.2f m" % precoil
	_check(precoil > 0.15 and precoil < recoil * 0.5, "soco empurra menos que o chute (%.2f m)" % precoil)

	print("\n-- Cancelar e esquivar")
	await _setup_fight(Vector3(0, 0.05, 3.0), Vector3(1.1, 0.05, 3.0))
	_hold_rival()
	await _tap("punch")
	await _frames(3)
	_set_move(Vector2(0, 1))
	await _tap("dodge")
	_check(not player.is_dashing(), "antes do contato o soco não é cancelado pela esquiva")
	await _frames(14)
	await _tap("dodge")
	_release_all()
	_check(player.is_dashing() and player.combat.stats["dodge_cancels"] >= 1, "depois do contato, Ctrl/C cancela o soco em esquiva")
	_check(player.last_dodge_clip in ["DodgeL", "DodgeR"] and av.current_clip() == player.last_dodge_clip, "esquiva toca %s" % player.last_dodge_clip)
	await _frames(30)

	print("\n-- Reação do estudante ao apanhar")
	await _setup_fight(Vector3(0, 0.05, 3.0), Vector3(1.2, 0.05, 3.0))
	rival.melee_cd = 0.0
	rival.ranged_cd = 99.0
	var hits0: int = player.combat.stats["hits_taken"]
	var phs0: int = av.hitstops
	var pf0: int = av.flashes
	await _wait_state("melee_windup", 120)
	await _frames(2)
	_check(rival.avatar.current_clip() == "RivalMelee" and rival.ring.visible and rival.alert.text == "!", "rival avisa com RivalMelee, círculo e \"!\"")
	var pp0 := player.global_position
	await _wait_state("melee_recover", 60)
	await _frames(1)
	_check(player.combat.stats["hits_taken"] == hits0 + 1, "golpe do rival acerta o estudante parado")
	_check(av.current_clip() == "Duelo_DeflectedRecoil", "estudante toca a reação Duelo_DeflectedRecoil")
	_check(av.hitstops > phs0 and av.flashes > pf0, "impacto: pose congelada e clarão no estudante")
	var back := 0
	for i in 60:
		if player.can_act():
			break
		back += 1
		await _frames(1)
	measured["controle de volta após apanhar"] = "%.2f s" % (back * DT)
	_check(back * DT <= 0.4, "controle volta em %.2f s depois do golpe" % (back * DT))
	await _frames(20)
	var shove := Vector2(player.global_position.x - pp0.x, player.global_position.z - pp0.z).length()
	measured["empurrão ao apanhar"] = "%.2f m" % shove
	_check(shove > 0.15 and shove < 0.8, "pequeno empurrão ao apanhar (%.2f m)" % shove)
	rival.melee_cd = 99.0
	_hold_rival()
	_set_move(Vector2(-1, 0))
	await _frames(12)
	_check(av.current_clip() in ["Run", "SprintNinja"], "andando depois da reação: volta para Run (%s)" % av.current_clip())
	_release_all()
	await _frames(20)

	print("\n-- Katon pela boca e queimadura")
	await _setup_fight(Vector3(-2.0, 0.05, 3.0), Vector3(3.0, 0.05, 3.0))
	_hold_rival(4.0)
	var rhp: float = rival.hp
	await _tap("jutsu")
	_check(av.current_clip() == "Duelo_RetreatSeal", "Katon começa com Duelo_RetreatSeal")
	await _frames(26)
	_check(av.current_clip() == "Duelo_KatonRelease", "depois do selo toca Duelo_KatonRelease")
	var proj: Node3D = null
	for i in 60:
		proj = _player_projectile()
		if proj:
			break
		await _frames(1)
	var rel: Dictionary = player.combat.last_release
	var ct: float = player.combat.cast_time_of(kt)
	_check(proj != null and absf(float(rel.get("t", -1.0)) - ct) <= DT + 0.001, "projétil sai em %.3f s do cast (selo %.3f + boca %.3f)" % [float(rel.get("t", -1.0)),
		float(kt["anim"]["seal_event"]) - float(kt["anim"]["seal_from"]), float(kt["anim"]["release_event"]) - float(kt["anim"]["release_from"])])
	measured["Katon: do botão à saída"] = "%.3f s" % float(rel.get("t", -1.0))
	var mouth: Vector3 = av.bone_point("Head", Vector3(0, 0.051126, 0.123))
	var origin: Vector3 = rel.get("origin", Vector3.ZERO)
	_check(origin.distance_to(mouth) < 0.08 and origin.y > 0.9 and origin.y < 1.4, "Katon sai da boca (osso Head): y=%.2f, %.3f m do ponto" % [origin.y, origin.distance_to(mouth)])
	var hp_after_hit := -1.0
	var burn_frames := 0
	var embers_seen := false
	var hud_seen := false
	for i in int(4.0 / DT):
		await _frames(1)
		if rival.is_burning():
			if hp_after_hit < 0.0:
				hp_after_hit = rival.hp + rival.burn_dealt
			burn_frames += 1
			embers_seen = embers_seen or rival.embers.emitting
			hud_seen = hud_seen or (duel.burn_label.visible and duel.burn_label.text.begins_with("Queimando"))
		elif hp_after_hit >= 0.0:
			break
	await get_tree().process_frame
	var kb: Dictionary = kt["burn"]
	var total: float = float(kb["damage_per_tick"]) * round(float(kb["duration"]) / float(kb["tick"]))
	measured["queimadura"] = "%.1f de dano em %.2f s" % [rival.burn_dealt, burn_frames * DT]
	_check(rival.burns_applied == 1 and absf(rhp - hp_after_hit - float(kt["damage"])) < 0.01, "Katon acerta: %d de dano direto e aplica queimadura" % int(kt["damage"]))
	_check(absf(rival.burn_dealt - total) < 0.01, "queimadura: %.1f de dano no total (%d por tick)" % [rival.burn_dealt, int(kb["damage_per_tick"])])
	_check(absf(burn_frames * DT - float(kb["duration"])) <= 2.5 * DT, "queimadura dura %.2f s (alvo %.1f)" % [burn_frames * DT, float(kb["duration"])])
	_check(absf(rival.hp - (rhp - float(kt["damage"]) - total)) < 0.01, "vida do rival: %.0f → %.0f" % [rhp, rival.hp])
	_check(embers_seen and not rival.embers.emitting, "brasas no rival enquanto queima, apagam no fim")
	_check(hud_seen and not duel.burn_label.visible, "interface mostra \"Queimando\" e some no fim")

	await _tap("leave_training")
	await _frames(150)
	_check(FileAccess.get_file_as_string(SAVE) == before, "duelo com os clipes do pacote não grava a ficha")


# ------------------------------------------------------ cinco naturezas

func _natures() -> void:
	print("\n-- Uma ficha por natureza")
	for nature in GameState.nature_ids():
		_fresh_profile(nature)
		await _load_main()
		_check(duel.active_nature() == nature, "ficha %s: treino usa a natureza da ficha" % nature)
		duel.start_duel()
		var t: Dictionary = player.combat.technique
		_check(t.get("nature", "") == nature, "ficha %s: técnica de treino %s" % [nature, t.get("name", "?")])
		await _frames(90)
		match nature:
			"katon":
				_check(t["kind"] == "projectile", "Katon é projétil")
			"futon":
				await _setup_fight(Vector3(-1.0, 0.05, 3.0), Vector3(0.8, 0.05, 3.0))
				rival.state = "move"
				player.face_point(rival.global_position)
				var d0: float = _dist()
				await _tap("jutsu")
				await _frames(70)
				measured["Rajada: distância aberta"] = "%.1f → %.1f m" % [d0, _dist()]
				_check(_dist() > d0 + 2.5, "Fūton Rajada empurra o rival (%.1f → %.1f m)" % [d0, _dist()])
			"raiton":
				await _setup_fight(Vector3(-3.0, 0.05, 3.0), Vector3(2.0, 0.05, 3.0))
				rival.state = "stagger"
				rival.state_time = 3.0
				player.face_point(rival.global_position)
				var rhp: float = rival.hp
				var d0: float = _dist()
				await _tap("jutsu")
				var px := player.global_position.x
				await _frames(40)
				var moved := player.global_position.x - px
				measured["Investida: avanço até o alvo"] = "%.1f m" % moved
				_check(rival.hp < rhp and moved > 3.5, "Raiton Investida avança %.1f m em linha reta e acerta" % moved)
				await _setup_fight(Vector3(-3.0, 0.05, 3.0), Vector3(2.0, 0.05, 4.8))
				rival.state = "stagger"
				rival.state_time = 3.0
				player.face_direction(PI / 2)  # olha para +X, rival fora da linha
				player.combat.tech_cd = 0.0
				await _tap("jutsu")
				await _frames(30)
				_check(player.combat.stats["dash_misses"] == 1 and player.move_lock > 0.3, "Investida que erra deixa recuperação (%.2f s restantes)" % player.move_lock)
				var p0 := player.global_position
				_set_move(Vector2(0, -1))
				await _frames(10)
				_check(player.global_position.distance_to(p0) < 0.05, "durante a recuperação o aluno não se move")
				await _frames(40)
				_check(player.global_position.distance_to(p0) > 0.3, "depois da recuperação volta a andar")
				_release_all()
			"doton":
				await _setup_fight(Vector3(-3.0, 0.05, 3.0), Vector3(3.0, 0.05, 3.0))
				rival.state = "move"
				rival.ranged_cd = 99.0
				rival.melee_cd = 99.0
				player.face_point(rival.global_position)
				await _tap("jutsu")
				await _frames(30)
				var walls := get_tree().get_nodes_in_group("earth_wall")
				_check(walls.size() == 1, "Doton Muralha cria cobertura")
				var hp0: float = player.combat.hp
				rival._start_ranged(GameState.combat["rival"]["ranged"])
				await _frames(90)
				_check(rival.stats["projectiles_blocked"] == 1 and player.combat.hp == hp0, "muralha bloqueia o disparo do rival")
				await _frames(int(6.5 / DT))
				_check(get_tree().get_nodes_in_group("earth_wall").is_empty(), "muralha some depois de 6 s")
			"suiton":
				await _setup_fight(Vector3(-3.0, 0.05, 3.0), Vector3(2.0, 0.05, 3.0))
				rival.state = "stagger"
				rival.state_time = 0.2
				player.face_point(rival.global_position)
				var rhp: float = rival.hp
				await _tap("jutsu")
				await _frames(60)
				_check(rival.is_slowed() and rival.hp < rhp, "Suiton Onda acerta e deixa o rival lento")
				rival.state = "move"
				rival.melee_cd = 99.0
				rival.ranged_cd = 99.0
				player.global_position = rival.global_position + Vector3(5, 0, 0)
				await _frames(20)
				var spd := Vector2(rival.velocity.x, rival.velocity.z).length()
				measured["rival lento"] = "%.2f m/s (normal %.1f)" % [spd, float(GameState.combat["rival"]["move_speed"])]
				_check(spd < 2.0, "rival lento anda a %.2f m/s" % spd)
		# Gasto e recarga valem para todas
		var c = player.combat
		await _setup_fight(Vector3(-3.0, 0.05, 3.0), Vector3(3.0, 0.05, 3.0))
		c.tech_cd = 0.0
		c.chakra = 100.0
		rival.state = "stagger"
		rival.state_time = 2.0
		player.face_point(rival.global_position)
		_check(c.try_cast() == "ok" and c.chakra == 100.0 - float(t["chakra_cost"]), "ficha %s: gasta %d de chakra" % [nature, int(t["chakra_cost"])])
		await _frames(30)
		c.action = ""
		player.move_lock = 0.0
		player.dash_time = 0.0
		_check(c.try_cast() == "cooldown", "ficha %s: respeita recarga de %.0f s" % [nature, float(t["cooldown"])])
		c.chakra = 5.0
		c.tech_cd = 0.0
		_check(c.try_cast() == "chakra", "ficha %s: recusa sem chakra" % nature)
		await _tap("leave_training")
		_check(c.technique.is_empty() and not GameState.profile["learned_techniques"].has(t["id"]), "ficha %s: técnica devolvida, não aprendida" % nature)
		_check(GameState.nature_id() == nature, "ficha %s: natureza continua a mesma" % nature)


# ------------------------------------------------- vitória e revanche

func _results_and_rematch() -> void:
	print("\n-- Vitória, derrota e revanche pelos controles")
	_fresh_profile("katon")
	await _load_main()
	_place(rival.global_position + Vector3(1.3, 0, 0))
	await _frames(10)
	await _tap("interact")
	await _frames(90)
	await _setup_fight(Vector3(0, 0.05, 3.0), Vector3(1.1, 0.05, 3.0))
	rival.state = "stagger"
	rival.state_time = 2.0
	rival.hp = 5.0
	await _tap("punch")
	await _frames(20)
	_check(duel.last_result == "won" and duel.banner.visible and duel.banner.text.begins_with("Vitória"), "vitória: rival cai e aparece \"Vitória!\"")
	_check(player.combat.technique.is_empty(), "técnica devolvida ao vencer")
	await _frames(160)
	_place(rival.global_position + Vector3(1.3, 0, 0))
	await _frames(10)
	_check(player.current_prompt().contains("Revanche"), "dica de revanche: \"%s\"" % player.current_prompt())
	await _tap("interact")
	_check(duel.state == "fight" and rival.hp == rival.max_hp and player.combat.hp == player.combat.max_hp, "revanche começa com vida cheia dos dois")
	await _frames(90)
	# Derrota
	await _setup_fight(Vector3(0, 0.05, 3.0), Vector3(1.2, 0.05, 3.0))
	player.combat.hp = 5.0
	rival.melee_cd = 0.0
	rival.ranged_cd = 99.0
	rival.state = "move"
	await _wait_state("melee_recover", 120)
	await _frames(2)
	_check(duel.last_result == "lost" and duel.banner.text.begins_with("Derrota"), "derrota: vida zera e aparece \"Derrota\"")
	_set_move(Vector2(1, 0))
	await _frames(20)
	_release_all()
	_check(player.combat.is_down(), "derrotado não anda até o fim do aviso")
	await _frames(160)
	_check(not player.combat.is_down() and player.combat.hp == player.combat.max_hp, "após a derrota volta a andar com vida cheia")
	_place(rival.global_position + Vector3(1.3, 0, 0))
	await _frames(10)
	await _tap("interact")
	_check(duel.state == "fight", "revanche depois da derrota")
	_check(duel.wins == 1 and duel.losses == 1, "placar da sessão: 1 vitória, 1 derrota")
	await _tap("leave_training")
	await _frames(150)


# --------------------------------------------- ficha depois do treino

func _save_untouched() -> void:
	print("\n-- Ficha e missão depois dos duelos")
	GameState.delete_save()
	GameState.confirm_appearance({"hair": "topknot", "skin": "pele_escura", "outfit": "roxa_menta"}, "Kaito")
	GameState.accept_mission(MID)
	GameState.collect_mission_item(MID)
	var nature := GameState.nature_id()
	var before := FileAccess.get_file_as_string(SAVE)
	await _load_main()
	_place(rival.global_position + Vector3(1.3, 0, 0))
	await _frames(10)
	await _tap("interact")
	await _frames(100)
	await _tap("jutsu")
	await _frames(30)
	await _tap("leave_training")
	await _frames(150)
	_check(FileAccess.get_file_as_string(SAVE) == before, "duelo não grava nada na ficha")
	_check(GameState.get_mission_state(MID) == "collected", "missão D continua com o pergaminho coletado")
	main.queue_free()
	await get_tree().process_frame
	GameState.reload_from_disk()
	await _load_main()
	_check(GameState.nature_id() == nature, "reabrir mantém a natureza (%s)" % nature)
	_check(GameState.profile["appearance"]["hair"] == "topknot" and player.avatar.snapshot()["hair"] == "topknot", "reabrir mantém a aparência")
	player.global_position = Vector3(3.3, 0.05, 1.35)
	await _frames(10)
	await _tap("interact")
	_check(_p("xp") == 100 and _p("training_points") == 1, "entrega depois do treino paga 100 XP e 1 ponto")
	await _tap("interact")
	_check(not GameState.deliver_mission(MID) and _p("xp") == 100 and _p("training_points") == 1, "segunda entrega recusada")


# --------------------------------------------------------------- apoio

func _fresh_profile(nature: String) -> void:
	GameState.delete_save()
	GameState.confirm_appearance({"hair": "swept"}, "Teste")
	var next := GameState.profile.duplicate(true)
	next["origin"]["nature"] = nature
	GameState._commit(next)


func _load_main() -> void:
	if main and is_instance_valid(main):
		main.queue_free()
		await get_tree().process_frame
	main = MAIN.instantiate()
	add_child(main)
	player = main.get_node("Player")
	duel = main.duel
	duel.seed_value = 7
	rival = duel.rival
	player.cam_yaw.rotation.y = 0
	await _frames(5)


func _setup_fight(pp: Vector3, rp: Vector3) -> void:
	if duel.state != "fight":
		duel.start_duel()
	for n in get_tree().get_nodes_in_group("projectiles"):
		n.queue_free()
	for n in get_tree().get_nodes_in_group("earth_wall"):
		n.queue_free()
	_release_all()
	player.global_position = pp
	player.velocity = Vector3.ZERO
	player.move_lock = 0.0
	player.dash_time = 0.0
	player.dodge_cd = 0.0
	player.combat.action = ""
	player.combat.hp = player.combat.max_hp
	player.combat.chakra = player.combat.max_chakra
	player.combat.tech_cd = 0.0
	rival.global_position = rp
	rival.velocity = Vector3.ZERO
	rival.knock = Vector3.ZERO
	rival.ai_velocity = Vector2.ZERO
	rival.slide_time = 0.0
	rival.stop_burn()
	rival.hp = rival.max_hp
	rival.armor_time = 0.0
	rival.slow_time = 0.0
	rival.slow_factor = 1.0
	rival._hide_telegraphs()
	rival.state = "move"
	player.face_point(rp)
	await _frames(3)


func _approach_rival(dist: float) -> void:
	var d := rival.global_position - player.global_position
	d.y = 0
	player.global_position = rival.global_position - d.normalized() * dist
	player.face_point(rival.global_position)
	await _frames(1)


func _wait_state(s: String, max_frames: int) -> void:
	for i in max_frames:
		if rival.state == s:
			return
		await _frames(1)


func _player_projectile() -> Node3D:
	for n in get_tree().get_nodes_in_group("projectiles"):
		if n.team == "player" and not n.done:
			return n
	return null


func _rival_projectile() -> Node3D:
	for n in get_tree().get_nodes_in_group("projectiles"):
		if n.team == "rival" and not n.done:
			return n
	return null


func _dist() -> float:
	var d := rival.global_position - player.global_position
	d.y = 0
	return d.length()


func _measure_speed(dir: Vector2, run: bool, seconds: float) -> float:
	if run:
		Input.action_press("run")
	_set_move(dir)
	await _frames(int(seconds / DT))
	var v := Vector2(player.velocity.x, player.velocity.z).length()
	_release_all()
	await _frames(40)
	return v


func _jump_and_measure(release := true) -> Array:
	var y0 := player.global_position.y
	var apex := y0
	await _tap("jump")
	var frames := 1
	while frames < 120:
		await _frames(1)
		frames += 1
		apex = maxf(apex, player.global_position.y)
		if player.is_on_floor() and player.velocity.y <= 0.0:
			break
	if release:
		_release_all()
	return [apex - y0, frames * DT]


func _until_floor() -> void:
	for i in 120:
		await _frames(1)
		if player.is_on_floor():
			return


func _place(p: Vector3) -> void:
	_release_all()
	player.global_position = p
	player.velocity = Vector3.ZERO
	player.cam_yaw.rotation.y = 0


func _tap(action: String) -> void:
	Input.action_press(action)
	await get_tree().physics_frame
	await get_tree().process_frame
	Input.action_release(action)
	await get_tree().physics_frame


func _set_move(d: Vector2) -> void:
	# Câmera em yaw 0: frente = -Z, direita = +X.
	var n := d.normalized()
	Input.action_press("move_right", n.x) if n.x > 0 else Input.action_release("move_right")
	Input.action_press("move_left", -n.x) if n.x < 0 else Input.action_release("move_left")
	Input.action_press("move_back", n.y) if n.y > 0 else Input.action_release("move_back")
	Input.action_press("move_forward", -n.y) if n.y < 0 else Input.action_release("move_forward")


func _release_all() -> void:
	for a in ["move_right", "move_left", "move_back", "move_forward", "run", "jump", "dodge", "punch", "kick", "jutsu"]:
		Input.action_release(a)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _p(k: String) -> int:
	return int(GameState.profile[k])


func _disk() -> Dictionary:
	var d = JSON.parse_string(FileAccess.get_file_as_string(SAVE))
	return d if d is Dictionary else {}


func _write(d: Dictionary) -> void:
	for p in [SAVE, SAVE + ".bak"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)
	var f := FileAccess.open(SAVE, FileAccess.WRITE)
	f.store_string(JSON.stringify(d))
	f.close()


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
	print(("  OK   " if ok else "  FALHA ") + label)
