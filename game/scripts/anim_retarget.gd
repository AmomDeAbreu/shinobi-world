extends RefCounted
class_name AnimRetarget
## Copia clipes de um esqueleto para outro com os mesmos nomes de osso e as
## mesmas posições de junta, mas eixos locais diferentes (rolagem dos ossos).
##
## Caso de uso: o pacote do primeiro duelo traz a V02 do estudante
## (AcademiaV02Rig, 15 ossos: os 13 do StudentRig + Hand_L/Hand_R) sem Idle
## nem Run. O rival vermelho usa StudentRig com a mesma proporção da V02 (as
## juntas ficam nos mesmos pontos em repouso), e traz Idle, Run, salto etc.
##
## Método: para cada osso, a rotação global de pose do clipe de origem é
## escrita como "delta sobre o repouso" (D = G_pose · G_repouso⁻¹) e aplicada
## ao repouso do destino (G' = D · G'_repouso). Como as juntas coincidem, a
## malha do destino se deforma exatamente como a da origem. Ossos que só
## existem no destino (mãos) ficam no repouso local e acompanham o pai.

const SAMPLE_FPS := 30.0


## Transforms globais de repouso por nome de osso (só rotação interessa).
static func rest_globals(sk: Skeleton3D) -> Dictionary:
	var out := {}
	var order := _parent_first(sk)
	var glob := {}
	for i in order:
		var p := sk.get_bone_parent(i)
		var t := sk.get_bone_rest(i)
		glob[i] = (glob[p] * t) if p >= 0 else t
		out[sk.get_bone_name(i)] = glob[i]
	return out


static func _parent_first(sk: Skeleton3D) -> Array:
	var order := []
	var placed := {}
	while order.size() < sk.get_bone_count():
		for i in sk.get_bone_count():
			if placed.has(i):
				continue
			var p := sk.get_bone_parent(i)
			if p < 0 or placed.has(p):
				order.append(i)
				placed[i] = true
	return order


## Devolve um Animation novo, com trilhas no caminho "dst_prefix:Osso".
## src_prefix é o caminho do Skeleton3D usado nas trilhas da origem.
static func retarget(src: Animation, src_sk: Skeleton3D, src_prefix: String, dst_sk: Skeleton3D, dst_prefix: String) -> Animation:
	var src_rest := rest_globals(src_sk)
	var dst_rest := rest_globals(dst_sk)
	# Trilhas da origem por osso
	var rot_track := {}
	var pos_track := {}
	for t in src.get_track_count():
		var path := String(src.track_get_path(t))
		if not path.begins_with(src_prefix + ":"):
			continue
		var bone := path.trim_prefix(src_prefix + ":")
		match src.track_get_type(t):
			Animation.TYPE_ROTATION_3D:
				rot_track[bone] = t
			Animation.TYPE_POSITION_3D:
				pos_track[bone] = t
	var out := Animation.new()
	out.length = src.length
	out.loop_mode = src.loop_mode
	var dst_order := _parent_first(dst_sk)
	var out_rot := {}
	for i in dst_order:
		var bn := dst_sk.get_bone_name(i)
		if rot_track.has(bn) or src_sk.find_bone(bn) >= 0:
			var ti := out.add_track(Animation.TYPE_ROTATION_3D)
			out.track_set_path(ti, NodePath("%s:%s" % [dst_prefix, bn]))
			out_rot[i] = ti
	var out_pos := {}
	for bn in pos_track:
		if dst_sk.find_bone(bn) < 0:
			continue
		var ti := out.add_track(Animation.TYPE_POSITION_3D)
		out.track_set_path(ti, NodePath("%s:%s" % [dst_prefix, bn]))
		out_pos[bn] = ti
	var src_order := _parent_first(src_sk)
	var n := int(ceil(src.length * SAMPLE_FPS))
	for k in n + 1:
		var time := minf(k / SAMPLE_FPS, src.length)
		# Rotação global de pose de cada osso da origem
		var g_src := {}
		var delta := {}
		for i in src_order:
			var bn := src_sk.get_bone_name(i)
			var q_local: Quaternion = src.rotation_track_interpolate(rot_track[bn], time) if rot_track.has(bn) else src_sk.get_bone_rest(i).basis.get_rotation_quaternion()
			var p := src_sk.get_bone_parent(i)
			g_src[i] = (g_src[p] * q_local) if p >= 0 else q_local
			var rest_q: Quaternion = (src_rest[bn] as Transform3D).basis.get_rotation_quaternion()
			delta[bn] = (g_src[i] as Quaternion) * rest_q.inverse()
		# Destino: aplica o delta ao repouso e volta para o espaço local
		var g_dst := {}
		for i in dst_order:
			var bn := dst_sk.get_bone_name(i)
			var p := dst_sk.get_bone_parent(i)
			var parent_q: Quaternion = g_dst[p] if p >= 0 else Quaternion.IDENTITY
			if delta.has(bn):
				var rest_q: Quaternion = (dst_rest[bn] as Transform3D).basis.get_rotation_quaternion()
				g_dst[i] = ((delta[bn] as Quaternion) * rest_q).normalized()
			else:
				g_dst[i] = (parent_q * dst_sk.get_bone_rest(i).basis.get_rotation_quaternion()).normalized()
			if out_rot.has(i):
				out.rotation_track_insert_key(out_rot[i], time, (parent_q.inverse() * (g_dst[i] as Quaternion)).normalized())
		for bn in out_pos:
			# Raiz (Hips): mesma posição de repouso nos dois esqueletos.
			out.position_track_insert_key(out_pos[bn], time, src.position_track_interpolate(pos_track[bn], time))
	return out
