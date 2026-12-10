extends RefCounted
class_name JutsuFx
## Efeitos provisórios das técnicas de treino (forma simples que indica
## alcance e direção). Serão trocados pelos efeitos do Codex 2 (Lote 1/2).


static func _mat(c: Color, alpha := 1.0, emission := 1.2) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(c, alpha)
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = emission
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if alpha < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


static func combat_message(tree: SceneTree, text: String, color: Color) -> void:
	tree.call_group("duel_messages", "combat_message", text, color)


## Alvo com "take_hit"; altura do corpo para colisão com projéteis.
static func body_hit(target: Node3D, p: Vector3, radius: float) -> bool:
	if target == null or not is_instance_valid(target):
		return false
	var b := target.global_position
	var flat := Vector2(p.x - b.x, p.z - b.z).length()
	return flat < 0.32 + radius and p.y > b.y - radius and p.y < b.y + 1.3 + radius


# ------------------------------------------------------------ projétil

class Projectile extends Node3D:
	signal hit(target: Node)
	signal blocked(collider: Object)
	var team := ""
	var vel := Vector3.ZERO
	var max_range := 14.0
	var radius := 0.3
	var info := {}
	var targets: Array = []
	var travelled := 0.0
	var done := false

	func setup(p_team: String, pos: Vector3, p_vel: Vector3, p_range: float, p_radius: float, color: Color, p_info: Dictionary, p_targets: Array) -> void:
		team = p_team
		position = pos
		vel = p_vel
		max_range = p_range
		radius = p_radius
		info = p_info
		targets = p_targets
		add_to_group("projectiles")
		var mi := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = radius
		sm.height = radius * 2
		mi.mesh = sm
		mi.material_override = JutsuFx._mat(color, 1.0, 2.0)
		add_child(mi)
		var halo := MeshInstance3D.new()
		var hs := SphereMesh.new()
		hs.radius = radius * 1.6
		hs.height = radius * 3.2
		halo.mesh = hs
		halo.material_override = JutsuFx._mat(color.lerp(Color.WHITE, 0.2), 0.3, 1.0)
		add_child(halo)
		var trail := CPUParticles3D.new()
		trail.amount = 24
		trail.lifetime = 0.35
		trail.local_coords = false
		trail.direction = -p_vel.normalized()
		trail.spread = 20
		trail.initial_velocity_min = 0.5
		trail.initial_velocity_max = 1.5
		trail.gravity = Vector3(0, 1.0, 0)
		trail.scale_amount_min = 0.4
		trail.scale_amount_max = 0.8
		var pm := SphereMesh.new()
		pm.radius = radius * 0.5
		pm.height = radius
		trail.mesh = pm
		trail.material_override = JutsuFx._mat(color.lerp(Color(1, 0.9, 0.4), 0.3), 0.7, 1.5)
		add_child(trail)

	func _physics_process(delta: float) -> void:
		if done:
			return
		var step := vel * delta
		var from := global_position
		var to := from + step
		var q := PhysicsRayQueryParameters3D.create(from, to + step.normalized() * radius, 1)
		var res := get_world_3d().direct_space_state.intersect_ray(q)
		if not res.is_empty():
			global_position = res["position"]
			var c = res["collider"]
			blocked.emit(c)
			if c is Node and (c as Node).is_in_group("earth_wall"):
				JutsuFx.combat_message(get_tree(), "Bloqueado pela muralha!", Color(0.9, 0.75, 0.5))
			_finish()
			return
		global_position = to
		travelled += step.length()
		for t in targets:
			if JutsuFx.body_hit(t, global_position, radius):
				if t.take_hit(info.merged({"from": global_position - vel.normalized()})):
					hit.emit(t)
				elif t.has_method("is_invulnerable") and t.is_invulnerable():
					continue  # esquivou: o projétil segue
				_finish()
				return
		if travelled >= max_range:
			_finish()

	func _finish() -> void:
		done = true
		var tw := create_tween()
		tw.tween_property(self, "scale", Vector3.ONE * 1.8, 0.12)
		tw.tween_property(self, "scale", Vector3.ONE * 0.01, 0.1)
		tw.tween_callback(queue_free)


# ------------------------------------------------------------- rajada

class Gust extends Node3D:
	var life := 0.35
	var t := 0.0
	var mi: MeshInstance3D

	func setup(pos: Vector3, dir: Vector3, reach: float, color: Color) -> void:
		position = pos + Vector3(0, 0.6, 0)
		mi = MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.15
		cm.bottom_radius = reach * 0.55
		cm.height = reach
		cm.radial_segments = 16
		mi.mesh = cm
		mi.material_override = JutsuFx._mat(color, 0.45, 1.0)
		# Cilindro deitado, abrindo na direção do golpe.
		mi.rotation = Vector3(PI / 2, 0, 0)
		mi.position = Vector3(0, 0, reach * 0.5)
		var pivot := Node3D.new()
		pivot.rotation.y = atan2(dir.x, dir.z)
		add_child(pivot)
		pivot.add_child(mi)
		pivot.scale = Vector3(1, 1, 0.2)
		var tw := create_tween()
		tw.tween_property(pivot, "scale", Vector3.ONE, life * 0.6)
		tw.parallel().tween_property(mi.material_override, "albedo_color:a", 0.0, life)
		tw.tween_callback(queue_free)


# --------------------------------------------------- faíscas (Raiton)

class Sparks extends CPUParticles3D:
	var follow: Node3D
	var life := 0.4

	func setup(p_follow: Node3D, p_life: float, color: Color) -> void:
		follow = p_follow
		life = p_life
		amount = 60
		lifetime = 0.3
		local_coords = false
		emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		emission_sphere_radius = 0.45
		direction = Vector3.UP
		spread = 180
		initial_velocity_min = 1.0
		initial_velocity_max = 3.0
		gravity = Vector3.ZERO
		var bm := BoxMesh.new()
		bm.size = Vector3(0.04, 0.22, 0.04)
		mesh = bm
		material_override = JutsuFx._mat(color, 1.0, 3.0)

	func _process(delta: float) -> void:
		life -= delta
		if is_instance_valid(follow):
			global_position = follow.global_position + Vector3(0, 0.6, 0)
		if life <= 0.0:
			emitting = false
			if life < -0.4:
				queue_free()


# --------------------------------------------------- muralha (Doton)

class EarthWall extends StaticBody3D:
	var duration := 6.0
	var age := 0.0
	var h := 1.7
	var mesh_node: MeshInstance3D

	func setup(pos: Vector3, dir: Vector3, width: float, height: float, thickness: float, p_duration: float) -> void:
		duration = p_duration
		h = height
		add_to_group("earth_wall")
		collision_layer = 1
		collision_mask = 0
		position = Vector3(pos.x, 0, pos.z)
		rotation.y = atan2(dir.x, dir.z)
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(width, height, thickness)
		cs.shape = box
		cs.position.y = height / 2
		add_child(cs)
		mesh_node = MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = box.size
		mesh_node.mesh = bm
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.55, 0.42, 0.28)
		m.roughness = 1.0
		mesh_node.material_override = m
		mesh_node.position.y = height / 2 - height
		add_child(mesh_node)
		var tw := create_tween()
		tw.tween_property(mesh_node, "position:y", height / 2, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	func _physics_process(delta: float) -> void:
		age += delta
		if age >= duration and not is_queued_for_deletion():
			set_physics_process(false)
			collision_layer = 0
			var tw := create_tween()
			tw.tween_property(mesh_node, "position:y", -h / 2, 0.3)
			tw.tween_callback(queue_free)


# --------------------------------------------- onda rasteira (Suiton)

class Wave extends Node3D:
	signal hit(target: Node)
	var dir := Vector3.FORWARD
	var speed := 9.0
	var max_range := 8.0
	var width := 2.6
	var info := {}
	var targets: Array = []
	var travelled := 0.0
	var already: Array = []
	var mi: MeshInstance3D

	func setup(pos: Vector3, p_dir: Vector3, p_speed: float, p_range: float, p_width: float, color: Color, p_info: Dictionary, p_targets: Array) -> void:
		position = Vector3(pos.x, 0.02, pos.z)
		dir = p_dir.normalized()
		speed = p_speed
		max_range = p_range
		width = p_width
		info = p_info
		targets = p_targets
		rotation.y = atan2(dir.x, dir.z)
		mi = MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.5
		cm.bottom_radius = 0.5
		cm.height = 1.0
		mi.mesh = cm
		mi.scale = Vector3(width, 0.45, 0.9)
		mi.position.y = 0.2
		mi.material_override = JutsuFx._mat(color, 0.6, 0.8)
		add_child(mi)

	func _physics_process(delta: float) -> void:
		var step := speed * delta
		global_position += dir * step
		travelled += step
		for t in targets:
			if t == null or not is_instance_valid(t) or already.has(t):
				continue
			var rel: Vector3 = t.global_position - global_position
			var along := rel.dot(dir)
			var side := absf(rel.dot(dir.cross(Vector3.UP)))
			# Rasteira: quem está no ar passa por cima.
			if along > -0.6 and along < 0.5 and side < width * 0.5 + 0.3 and t.global_position.y < 0.5:
				already.append(t)
				if t.take_hit(info.merged({"from": global_position - dir})):
					hit.emit(t)
		if travelled >= max_range:
			set_physics_process(false)
			var tw := create_tween()
			tw.tween_property(mi, "scale:y", 0.01, 0.2)
			tw.tween_callback(queue_free)
