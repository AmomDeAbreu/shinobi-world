extends Node
## Estado do personagem e das missões. Única fonte de verdade para XP,
## pontos, técnicas, origem e graduação. Cada transição que muda saldo ou
## graduação fica em um só lugar e é idempotente:
##   deliver_mission()   → paga a missão uma vez
##   learn_technique()   → marca a técnica como aprendida e debita uma vez
##   take_genin_exam()   → promove a Genin uma vez
## Nada muda em memória se a gravação falhar.

signal profile_changed
signal mission_state_changed(mission_id: String, state: String)
signal notify(text: String)
signal technique_learned(technique_id: String)
signal rank_changed(rank: String)

const STATE_AVAILABLE := "available"
const STATE_ACTIVE := "active"
const STATE_COLLECTED := "collected"
const STATE_COMPLETED := "completed"

const DEFAULT_SAVE_PATH := "user://personagens/estudante_01.json"
## Versão 2 estendida na etapa 2 (aldeia, clã, potencial de linhagem,
## técnicas aprendidas, graduação). Os campos novos são completados por
## presença, sem trocar o número: fichas da rodada 1 continuam válidas.
const SAVE_VERSION := 2
const RANK_STUDENT := "student"
const RANK_GENIN := "genin"

var save_path := DEFAULT_SAVE_PATH
var missions: Dictionary = {}
var progression: Dictionary = {}
var profile: Dictionary = {}
var jutsus: Dictionary = {}
var combat: Dictionary = {}
var origins: Dictionary = {}
## Novo jogo escolhido no menu: a ficha em memória é nova, mas a do disco só
## é substituída quando o criador confirmar (a anterior vai para .bak).
var pending_new_game := false
## Origem sorteada nesta sessão e ainda não mostrada no pátio.
var origin_to_reveal := false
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
	origins = _read_json("res://data/origins.json")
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
	pending_new_game = false
	if _is_valid_profile(data):
		profile = _normalize(data)
		has_saved_profile = true
		# Ficha confirmada antes do sorteio de natureza (rodada 1) ou de aldeia e
		# clã (etapa 2): completa só os campos que faltam, uma única vez.
		if not needs_character_creation() and not is_origin_complete(profile):
			var next := profile.duplicate(true)
			draw_missing_origin(next)
			if _commit(next):
				origin_to_reveal = true
				print("[Ficha] origem completada para ficha anterior: %s" % str(next["origin"]))
	else:
		profile = new_profile()
		has_saved_profile = false
	profile_changed.emit()


func reload_from_disk() -> void:
	load_or_create()


func needs_character_creation() -> bool:
	return not bool(profile.get("appearance_confirmed", false))


## Menu · Continuar: há ficha válida gravada (no arquivo ou no .bak).
func can_continue() -> bool:
	return has_saved_profile and not pending_new_game


## Menu · Novo jogo: começa uma ficha nova em memória. O disco só muda quando
## o criador confirmar; até lá, voltar ao menu (cancel_new_game) recupera a
## ficha anterior.
func begin_new_game() -> void:
	var had := has_saved_profile
	profile = new_profile()
	has_saved_profile = false
	pending_new_game = had or FileAccess.file_exists(save_path)
	origin_to_reveal = false
	profile_changed.emit()


func cancel_new_game() -> void:
	load_or_create()


## Cópia da ficha substituída por um Novo jogo (não entra no rodízio do .bak).
func replaced_backup_path() -> String:
	return save_path + ".novo_jogo.bak"


## Resumo curto da ficha para o menu.
func profile_summary(p: Dictionary = profile) -> String:
	if p.is_empty():
		return ""
	var parts := ["%s" % p.get("name", "Estudante"), rank_name(p), "Nível %d" % int(p.get("level", 1)), "%d XP" % int(p.get("xp", 0))]
	var v := village_label(p.get("origin", {}).get("village", ""))
	if v != "":
		parts.append(v)
	var s := " · ".join(parts)
	if not bool(p.get("appearance_confirmed", false)):
		s += "\n(aparência a confirmar no criador)"
	return s


func backup_path() -> String:
	return save_path + ".bak"


func delete_save() -> void:
	for p in [save_path, backup_path(), save_path + ".tmp", replaced_backup_path()]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)
	profile = new_profile()
	has_saved_profile = false
	pending_new_game = false
	profile_changed.emit()


## Confirma a aparência e o nome. Conserva nível, XP, pontos, técnicas e
## missões de uma ficha existente. Só aplica se a gravação der certo.
func confirm_appearance(app: Dictionary, char_name := "") -> bool:
	var next := profile.duplicate(true)
	next["appearance"] = StudentAvatar.sanitize(app)
	next["appearance_confirmed"] = true
	var drew := not is_origin_complete(next)
	draw_missing_origin(next)
	if char_name.strip_edges() != "":
		next["name"] = char_name.strip_edges().left(24)
	if pending_new_game and FileAccess.file_exists(save_path):
		# Novo jogo sobre ficha existente: guarda uma cópia fora do rodízio.
		DirAccess.copy_absolute(save_path, replaced_backup_path())
	if not _commit(next):
		return false
	pending_new_game = false
	if drew:
		origin_to_reveal = true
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


func village_ids() -> Array:
	return origins.get("village_order", [])


func clan_info(id: String) -> Dictionary:
	return origins.get("clans", {}).get(id, {})


func clans_of(village: String) -> Array:
	var out := []
	for id in origins.get("clan_order", []):
		if clan_info(id).get("village", "") == village:
			out.append(id)
	return out


func _valid_village(o: Dictionary) -> bool:
	return village_ids().has(o.get("village", ""))


func _valid_clan(o: Dictionary) -> bool:
	return clans_of(o.get("village", "")).has(o.get("clan", ""))


func _valid_potential(o: Dictionary) -> bool:
	var pot: String = str(o.get("bloodline_potential", ""))
	if pot == "":
		return false
	return pot == no_bloodline() or pot == clan_info(o.get("clan", "")).get("bloodline", "")


func no_bloodline() -> String:
	return origins.get("no_bloodline", "nenhum")


## Aldeia, clã elegível, natureza e potencial de linhagem já sorteados.
func is_origin_complete(p: Dictionary) -> bool:
	var o = p.get("origin", {})
	if not o is Dictionary:
		return false
	return has_nature(p) and _valid_village(o) and _valid_clan(o) and _valid_potential(o)


## Sorteia somente os campos de origem ausentes, nesta ordem: aldeia, clã
## elegível naquela aldeia, natureza e potencial de kekkei genkai. Um campo já
## definido nunca é sorteado de novo. O potencial é só a chance de linhagem:
## não ensina técnica nenhuma (learned_techniques fica intacto).
func draw_missing_origin(p: Dictionary) -> void:
	if not p.get("origin") is Dictionary:
		p["origin"] = {}
	var o: Dictionary = p["origin"]
	for k in ["village", "clan", "nature", "bloodline_potential"]:
		if not o.has(k):
			o[k] = ""
	if not _valid_village(o) and village_ids().size() > 0:
		# Clã conhecido sem aldeia: usa a aldeia do clã em vez de sortear.
		var from_clan: String = clan_info(o.get("clan", "")).get("village", "")
		o["village"] = from_clan if village_ids().has(from_clan) else _weighted(village_ids(), origins.get("villages", {}))
	if not _valid_clan(o) and _valid_village(o):
		o["clan"] = _weighted(clans_of(o["village"]), origins.get("clans", {}))
	if not has_nature(p):
		var ids := nature_ids()
		o["nature"] = ids[rng.randi_range(0, ids.size() - 1)]
	if not _valid_potential(o) and _valid_clan(o):
		var c := clan_info(o["clan"])
		var line: String = c.get("bloodline", "")
		if line != "" and rng.randf() < float(c.get("bloodline_chance", 0.0)):
			o["bloodline_potential"] = line
		else:
			o["bloodline_potential"] = no_bloodline()


func _weighted(ids: Array, table: Dictionary) -> String:
	if ids.is_empty():
		return ""
	var total := 0.0
	for id in ids:
		total += maxf(float(table.get(id, {}).get("weight", 1.0)), 0.0)
	var r := rng.randf() * total
	for id in ids:
		r -= maxf(float(table.get(id, {}).get("weight", 1.0)), 0.0)
		if r < 0.0:
			return id
	return ids[ids.size() - 1]


func village_label(id: String) -> String:
	var v: Dictionary = origins.get("villages", {}).get(id, {})
	return "" if v.is_empty() else "%s (%s)" % [v["label"], v["jp"]]


func clan_label(id: String) -> String:
	return clan_info(id).get("label", "")


func bloodline_label(id: String) -> String:
	if id == "" :
		return ""
	if id == no_bloodline():
		return "nenhum"
	return origins.get("bloodlines", {}).get(id, {}).get("label", id)


## Texto da origem para a interface.
func origin_text(p: Dictionary = profile) -> String:
	var o: Dictionary = p.get("origin", {}) if p.get("origin") is Dictionary else {}
	return "Aldeia: %s · Clã: %s\nNatureza: %s · Linhagem: %s" % [
		_or_dash(village_label(o.get("village", ""))), _or_dash(clan_label(o.get("clan", ""))),
		_or_dash(nature_label(o.get("nature", ""))), _or_dash(bloodline_label(str(o.get("bloodline_potential", ""))))]


func _or_dash(t: String) -> String:
	return t if t != "" else "a sortear"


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
		notify.emit("Nível %d! Fluxo de Chakra disponível: aperte T para aprender (%d ponto)" % [int(profile["level"]), technique_cost(exam_technique())])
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


func rank_name(p: Dictionary = profile) -> String:
	return progression.get("ranks", {}).get(p.get("rank", RANK_STUDENT), p.get("rank", ""))


func is_genin() -> bool:
	return profile.get("rank", RANK_STUDENT) == RANK_GENIN


# ------------------------------------------------- técnicas e exame Genin

func technique_info(id: String) -> Dictionary:
	return progression.get("techniques", {}).get(id, {})


func technique_cost(id: String) -> int:
	return int(technique_info(id).get("cost_points", 1))


func has_learned(id: String) -> bool:
	return profile.get("learned_techniques", []).has(id)


func is_unlocked(id: String) -> bool:
	return profile.get("unlocked_techniques", []).has(id)


## "" se pode aprender agora; senão, o motivo para mostrar ao jogador.
func learn_block_reason(id: String) -> String:
	var t := technique_info(id)
	if t.is_empty():
		return "Técnica desconhecida"
	if has_learned(id):
		return "%s já foi aprendida" % t["name"]
	if not is_unlocked(id):
		return "%s libera no nível %d" % [t["name"], int(t.get("required_level", 2))]
	if int(profile.get("training_points", 0)) < technique_cost(id):
		return "Faltam pontos de treino: custa %d, você tem %d" % [technique_cost(id), int(profile.get("training_points", 0))]
	return ""


## Único ponto que ensina uma técnica: marca como aprendida e debita o custo
## uma vez. Repetir (ou recarregar e repetir) devolve false sem tocar no saldo.
func learn_technique(id: String) -> bool:
	var reason := learn_block_reason(id)
	if reason != "":
		return false
	var next := profile.duplicate(true)
	next["training_points"] = int(next["training_points"]) - technique_cost(id)
	next["learned_techniques"].append(id)
	if not _commit(next):
		return false
	technique_learned.emit(id)
	profile_changed.emit()
	notify.emit("Técnica aprendida: %s (−%d ponto)" % [technique_info(id)["name"], technique_cost(id)])
	return true


func exam_config() -> Dictionary:
	return progression.get("genin_exam", {})


func exam_technique() -> String:
	return exam_config().get("technique", "fluxo_de_chakra")


## "" se pode fazer o exame agora; senão, o motivo.
func exam_block_reason() -> String:
	if profile.get("rank", RANK_STUDENT) != exam_config().get("from_rank", RANK_STUDENT):
		return "Você já é %s" % rank_name()
	var tid := exam_technique()
	if not has_learned(tid):
		return "Aprenda %s antes do exame" % technique_info(tid).get("name", tid)
	return ""


## Único ponto que promove a Genin. Chamado pelo círculo de treino quando o
## jogador usa a técnica do exame dentro dele. Idempotente.
func take_genin_exam() -> bool:
	if exam_block_reason() != "":
		return false
	var next := profile.duplicate(true)
	next["rank"] = exam_config().get("to_rank", RANK_GENIN)
	if not _commit(next):
		return false
	rank_changed.emit(profile["rank"])
	profile_changed.emit()
	return true


## Passo atual da primeira sessão da Academia, para o HUD:
## "mission", "learn", "exam" ou "genin".
func academy_step() -> String:
	if is_genin():
		return "genin"
	if has_learned(exam_technique()):
		return "exam"
	if is_unlocked(exam_technique()):
		return "learn"
	return "mission"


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
	for k in ["unlocked_techniques", "learned_techniques"]:
		if not p[k] is Array:
			p[k] = []
	if not p["origin"] is Dictionary:
		p["origin"] = {}
	# Garante as liberações do nível atual (fichas antigas), sem mudar o nível.
	var unlocks: Dictionary = progression.get("unlocks_by_level", {})
	for l in range(2, int(p["level"]) + 1):
		for tech in unlocks.get(str(l), []):
			if not p["unlocked_techniques"].has(tech):
				p["unlocked_techniques"].append(tech)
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
		"learn_technique": [KEY_T],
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
