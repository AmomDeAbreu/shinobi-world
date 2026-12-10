extends Node
## Estado do personagem e das missões. Única fonte de verdade para XP,
## pontos e estados de missão. A recompensa só é paga em deliver_mission().

signal profile_changed
signal mission_state_changed(mission_id: String, state: String)
signal notify(text: String)

const STATE_AVAILABLE := "available"
const STATE_ACTIVE := "active"
const STATE_COLLECTED := "collected"
const STATE_COMPLETED := "completed"

const DEFAULT_SAVE_PATH := "user://personagens/estudante_01.json"
const SAVE_VERSION := 2

var save_path := DEFAULT_SAVE_PATH
var missions: Dictionary = {}
var progression: Dictionary = {}
var profile: Dictionary = {}
var jutsus: Dictionary = {}
var combat: Dictionary = {}
## Gerador do sorteio de origem (os testes podem fixar a semente).
var rng := RandomNumberGenerator.new()
## true quando a ficha atual veio do disco (ou já foi gravada nesta sessão)
var has_saved_profile := false
var last_save_error := ""


func _ready() -> void:
	_register_inputs()
	missions = _read_json("res://data/missions.json")
	progression = _read_json("res://data/progression.json")
	jutsus = _read_json("res://data/jutsus.json")
	combat = _read_json("res://data/combat.json")
	rng.randomize()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--save="):
			save_path = arg.trim_prefix("--save=")
		elif arg == "--reset-save":
			delete_save()
	load_or_create()


# ---------------------------------------------------------------- perfil

func new_profile() -> Dictionary:
	return {
		"save_version": SAVE_VERSION,
		"character_id": "estudante_01",
		"name": "Estudante",
		# Origem e aparência ficam com a tela de criação (M1 · passo 1).
		"origin": {"village": "", "clan": "", "nature": "", "bloodline_potential": ""},
		"appearance": StudentAvatar.default_appearance(),
		"appearance_confirmed": false,
		"level": 1,
		"xp": 0,
		"training_points": 0,
		"rank": "student",
		"missions_completed": {"D": 0, "C": 0, "B": 0, "A": 0, "S": 0},
		"mission_states": {},
		"unlocked_techniques": [],
		"learned_techniques": [],
	}


## Carrega a ficha. Sem arquivo válido, cria uma em memória e só grava
## quando a aparência for confirmada no criador.
func load_or_create() -> void:
	var data := _read_json(save_path)
	if not _is_valid_profile(data):
		if not data.is_empty() or FileAccess.file_exists(save_path):
			push_warning("Save principal inválido, tentando o backup")
		data = _read_json(backup_path())
	if _is_valid_profile(data):
		profile = _normalize(data)
		has_saved_profile = true
		# Ficha confirmada antes do sorteio de natureza: completa uma única vez.
		if not needs_character_creation() and not has_nature(profile):
			var next := profile.duplicate(true)
			draw_missing_origin(next)
			if _commit(next):
				print("[Ficha] natureza sorteada para ficha anterior: %s" % next["origin"]["nature"])
	else:
		profile = new_profile()
		has_saved_profile = false
	profile_changed.emit()


func reload_from_disk() -> void:
	load_or_create()


func needs_character_creation() -> bool:
	return not bool(profile.get("appearance_confirmed", false))


func backup_path() -> String:
	return save_path + ".bak"


func delete_save() -> void:
	for p in [save_path, backup_path(), save_path + ".tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)
	profile = new_profile()
	has_saved_profile = false
	profile_changed.emit()


## Confirma a aparência e o nome. Conserva nível, XP, pontos, técnicas e
## missões de uma ficha existente. Só aplica se a gravação der certo.
func confirm_appearance(app: Dictionary, char_name := "") -> bool:
	var next := profile.duplicate(true)
	next["appearance"] = StudentAvatar.sanitize(app)
	next["appearance_confirmed"] = true
	draw_missing_origin(next)
	if char_name.strip_edges() != "":
		next["name"] = char_name.strip_edges().left(24)
	if not _commit(next):
		return false
	profile_changed.emit()
	return true


func save() -> bool:
	return _commit(profile)


## Grava a ficha candidata e só então a torna a ficha atual.
## Escreve em .tmp, relê e valida, guarda a anterior em .bak e troca.
func _commit(next: Dictionary) -> bool:
	last_save_error = ""
	if not _write_safely(next):
		if last_save_error == "":
			last_save_error = "Falha ao gravar"
		push_error(last_save_error)
		notify.emit("Não foi possível salvar. O progresso anterior foi mantido.")
		return false
	profile = next
	has_saved_profile = true
	return true


func _write_safely(data: Dictionary) -> bool:
	if _fail_next_save:
		_fail_next_save = false
		last_save_error = "Falha simulada de gravação (teste)"
		return false
	DirAccess.make_dir_recursive_absolute(save_path.get_base_dir())
	var tmp := save_path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		last_save_error = "Não foi possível abrir %s" % tmp
		return false
	f.store_string(JSON.stringify(data, "\t"))
	f.flush()
	f.close()
	if not _is_valid_profile(_read_json(tmp)):
		last_save_error = "Gravação corrompida em %s" % tmp
		return false
	if FileAccess.file_exists(save_path) and _is_valid_profile(_read_json(save_path)):
		if FileAccess.file_exists(backup_path()):
			DirAccess.remove_absolute(backup_path())
		DirAccess.rename_absolute(save_path, backup_path())
	elif FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(save_path)
	if DirAccess.rename_absolute(tmp, save_path) != OK:
		last_save_error = "Não foi possível substituir %s" % save_path
		return false
	return true


## Só para testes: faz a próxima gravação falhar.
var _fail_next_save := false


func _is_valid_profile(d: Dictionary) -> bool:
	return d.has("character_id") and d.has("xp") and d.has("mission_states") and d.has("level")


# ------------------------------------------------------ origem e natureza

func nature_ids() -> Array:
	return jutsus.get("nature_order", [])


func has_nature(p: Dictionary) -> bool:
	var o = p.get("origin", {})
	return o is Dictionary and nature_ids().has(o.get("nature", ""))


## Sorteia somente os campos de origem ausentes. Natureza já definida nunca
## é sorteada de novo. Aldeia e clã entram na rodada 2 (ver docs/ROADMAP.md).
func draw_missing_origin(p: Dictionary) -> void:
	if not p.get("origin") is Dictionary:
		p["origin"] = {}
	for k in ["village", "clan", "nature", "bloodline_potential"]:
		if not p["origin"].has(k):
			p["origin"][k] = ""
	if not has_nature(p):
		var ids := nature_ids()
		p["origin"]["nature"] = ids[rng.randi_range(0, ids.size() - 1)]


func nature_id() -> String:
	return profile.get("origin", {}).get("nature", "")


func nature_info(id: String) -> Dictionary:
	return jutsus.get("natures", {}).get(id, {})


func nature_label(id: String) -> String:
	var n := nature_info(id)
	return "" if n.is_empty() else "%s (%s)" % [n["label"], n["jp"]]


## Técnica básica emprestada no treino para a natureza dada.
func training_technique(nature: String) -> Dictionary:
	var tid: String = jutsus.get("training_technique_by_nature", {}).get(nature, "")
	var t: Dictionary = jutsus.get("techniques", {}).get(tid, {}).duplicate(true)
	if not t.is_empty():
		t["id"] = tid
	return t


# --------------------------------------------------------------- missões

func get_mission(mission_id: String) -> Dictionary:
	return missions.get(mission_id, {})


func get_mission_state(mission_id: String) -> String:
	return profile.get("mission_states", {}).get(mission_id, STATE_AVAILABLE)


func get_objective_text(mission_id: String) -> String:
	var m := get_mission(mission_id)
	return m.get("objectives", {}).get(get_mission_state(mission_id), "")


func accept_mission(mission_id: String) -> bool:
	return _transition(mission_id, STATE_AVAILABLE, STATE_ACTIVE)


func collect_mission_item(mission_id: String) -> bool:
	return _transition(mission_id, STATE_ACTIVE, STATE_COLLECTED)


## Único ponto que credita recompensa. Só passa de "collected" para
## "completed"; qualquer outra chamada (segunda entrega, recarga) devolve false
## sem tocar em XP, pontos ou contadores.
func deliver_mission(mission_id: String) -> bool:
	var m := get_mission(mission_id)
	if m.is_empty() or get_mission_state(mission_id) != STATE_COLLECTED:
		return false
	var rewards: Dictionary = m.get("rewards", {})
	var next := profile.duplicate(true)
	next["mission_states"][mission_id] = STATE_COMPLETED
	next["xp"] = int(next["xp"]) + int(rewards.get("xp", 0))
	next["training_points"] = int(next["training_points"]) + int(rewards.get("training_points", 0))
	var rank: String = m.get("rank", "D")
	next["missions_completed"][rank] = int(next["missions_completed"].get(rank, 0)) + 1
	var leveled := _update_level(next)
	# A recompensa só vale depois de gravada no disco.
	if not _commit(next):
		return false
	mission_state_changed.emit(mission_id, STATE_COMPLETED)
	profile_changed.emit()
	notify.emit("Missão %s concluída! +%d XP, +%d ponto de treino" % [
		m.get("title", mission_id), int(rewards.get("xp", 0)), int(rewards.get("training_points", 0))])
	if leveled:
		notify.emit("Nível %d! Técnica liberada: Fluxo de Chakra" % int(profile["level"]))
	return true


func _transition(mission_id: String, from_state: String, to_state: String) -> bool:
	if get_mission(mission_id).is_empty() or get_mission_state(mission_id) != from_state:
		return false
	var next := profile.duplicate(true)
	next["mission_states"][mission_id] = to_state
	if not _commit(next):
		return false
	mission_state_changed.emit(mission_id, to_state)
	profile_changed.emit()
	return true


func _update_level(p: Dictionary) -> bool:
	var thresholds: Array = progression.get("level_xp", [0, 100])
	var lvl := 1
	for i in thresholds.size():
		if int(p["xp"]) >= int(thresholds[i]):
			lvl = i + 1
	var old := int(p["level"])
	if lvl <= old:
		return false
	p["level"] = lvl
	var unlocks: Dictionary = progression.get("unlocks_by_level", {})
	for l in range(old + 1, lvl + 1):
		for tech in unlocks.get(str(l), []):
			if not p["unlocked_techniques"].has(tech):
				p["unlocked_techniques"].append(tech)
	return true


func rank_name() -> String:
	return progression.get("ranks", {}).get(profile.get("rank", "student"), profile.get("rank", ""))


# ------------------------------------------------------------- auxiliares

func _normalize(data: Dictionary) -> Dictionary:
	var p := new_profile()
	for k in data.keys():
		p[k] = data[k]
	# Fichas da versão 1 (M1) não tinham criador: a aparência ainda precisa
	# ser escolhida, mas o progresso é mantido.
	if int(data.get("save_version", 1)) < 2:
		p["appearance_confirmed"] = false
	p["appearance"] = StudentAvatar.sanitize(p.get("appearance", {}) if p.get("appearance") is Dictionary else {})
	p["save_version"] = SAVE_VERSION
	# JSON devolve números como float: volta os totais para int.
	for k in ["level", "xp", "training_points"]:
		p[k] = int(p[k])
	var mc: Dictionary = new_profile()["missions_completed"]
	for k in p["missions_completed"].keys():
		mc[k] = int(p["missions_completed"][k])
	p["missions_completed"] = mc
	return p


func _read_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
	return parsed if parsed is Dictionary else {}


func _register_inputs() -> void:
	var keys := {
		"move_forward": [KEY_W, KEY_UP],
		"move_back": [KEY_S, KEY_DOWN],
		"move_left": [KEY_A],
		"move_right": [KEY_D],
		"cam_left": [KEY_LEFT, KEY_Q],
		"cam_right": [KEY_RIGHT],
		"run": [KEY_SHIFT],
		"jump": [KEY_SPACE],
		"dodge": [KEY_CTRL, KEY_C],
		"punch": [KEY_J],
		"kick": [KEY_K],
		"jutsu": [KEY_R, KEY_1],
		"leave_training": [KEY_X],
		"test_nature": [KEY_F6],
		"interact": [KEY_E, KEY_F],
		"release_mouse": [KEY_ESCAPE],
		"reset_save": [KEY_F8],
	}
	for action in keys:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action)
		for k in keys[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = k
			InputMap.action_add_event(action, ev)
	for pair in [["punch", MOUSE_BUTTON_LEFT], ["kick", MOUSE_BUTTON_RIGHT]]:
		var mb := InputEventMouseButton.new()
		mb.button_index = pair[1]
		InputMap.action_add_event(pair[0], mb)
